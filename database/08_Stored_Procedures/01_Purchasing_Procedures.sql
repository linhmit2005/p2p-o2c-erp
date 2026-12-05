/*==============================================================================
  Procedures:
    1. purchasing.usp_CreatePurchaseOrder
    2. purchasing.usp_AddPurchaseOrderDetail
    3. purchasing.usp_SubmitPurchaseOrder
    4. purchasing.usp_ApprovePurchaseOrder
    5. purchasing.usp_CancelPurchaseOrder
    6. purchasing.usp_CreateGoodsReceipt
    7. purchasing.usp_AddGoodsReceiptDetail
    8. purchasing.usp_ConfirmGoodsReceipt
    9. purchasing.usp_CreateSupplierInvoice
   10. purchasing.usp_PostSupplierInvoice
  Error Codes: 51001 - 51099
==============================================================================*/

USE MiniERP;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

--------------------------------------------------------------------------------
-- 1. purchasing.usp_CreatePurchaseOrder
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE purchasing.usp_CreatePurchaseOrder
    @SupplierID      BIGINT,
    @WarehouseID     INT,
    @CreatedBy       INT,
    @OrderDate       DATE          = NULL,
    @ExpectedDate    DATE          = NULL,
    @Notes           NVARCHAR(500) = NULL,
    @PurchaseOrderID BIGINT        = NULL OUTPUT,
    @PONumber        VARCHAR(30)   = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @OrderDate = ISNULL(@OrderDate, CAST(SYSDATETIME() AS DATE));

    IF NOT EXISTS (SELECT 1 FROM md.Suppliers WHERE SupplierID = @SupplierID AND IsActive = 1)
        THROW 51001, N'Supplier does not exist or is inactive.', 1;

    IF NOT EXISTS (SELECT 1 FROM md.Warehouses WHERE WarehouseID = @WarehouseID AND IsActive = 1)
        THROW 51002, N'Warehouse does not exist or is inactive.', 1;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @CreatedBy AND IsActive = 1)
        THROW 51003, N'Employee (CreatedBy) does not exist or is inactive.', 1;

    IF @ExpectedDate IS NOT NULL AND @ExpectedDate < @OrderDate
        THROW 51004, N'ExpectedDate cannot be earlier than OrderDate.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SeqVal BIGINT = NEXT VALUE FOR purchasing.seq_PONumber;
        SET @PONumber = CONCAT('PO-', YEAR(@OrderDate), '-', RIGHT('000000' + CAST(@SeqVal AS VARCHAR(20)), 6));

        INSERT INTO purchasing.PurchaseOrders
            (PONumber, SupplierID, WarehouseID, OrderDate, ExpectedDate, Status, TotalAmount, Notes, CreatedBy)
        VALUES
            (@PONumber, @SupplierID, @WarehouseID, @OrderDate, @ExpectedDate, 'Draft', 0.00, @Notes, @CreatedBy);

        SET @PurchaseOrderID = SCOPE_IDENTITY();

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('PO', @PurchaseOrderID, @PONumber, NULL, 'Draft', @CreatedBy, N'Created Purchase Order');

        COMMIT TRANSACTION;

        SELECT @PurchaseOrderID AS PurchaseOrderID, @PONumber AS PONumber, 'Draft' AS Status;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 2. purchasing.usp_AddPurchaseOrderDetail
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE purchasing.usp_AddPurchaseOrderDetail
    @PurchaseOrderID       BIGINT,
    @ProductID             BIGINT,
    @QuantityOrdered       DECIMAL(18,3),
    @UnitPrice             DECIMAL(18,2) = NULL,
    @DiscountPercent       DECIMAL(5,2)  = 0.00,
    @PurchaseOrderDetailID BIGINT        = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @QuantityOrdered IS NULL OR @QuantityOrdered <= 0
        THROW 51005, N'QuantityOrdered must be greater than 0 (BR04).', 1;

    IF @DiscountPercent < 0 OR @DiscountPercent > 100
        THROW 51006, N'DiscountPercent must be between 0 and 100.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @POStatus VARCHAR(30);
        SELECT @POStatus = Status
        FROM purchasing.PurchaseOrders WITH (UPDLOCK, HOLDLOCK)
        WHERE PurchaseOrderID = @PurchaseOrderID;

        IF @POStatus IS NULL
            THROW 51007, N'Purchase Order not found.', 1;

        IF @POStatus <> 'Draft'
            THROW 51008, N'Lines can only be added when Purchase Order is in Draft status (BR03/BR09).', 1;

        DECLARE @DefaultCost DECIMAL(18,2);
        SELECT @DefaultCost = StandardCost
        FROM md.Products
        WHERE ProductID = @ProductID AND IsActive = 1;

        IF @DefaultCost IS NULL
            THROW 51009, N'Product does not exist or is inactive.', 1;

        SET @UnitPrice = ISNULL(@UnitPrice, @DefaultCost);
        IF @UnitPrice < 0
            THROW 51010, N'UnitPrice cannot be negative.', 1;

        IF EXISTS (
            SELECT 1 FROM purchasing.PurchaseOrderDetails
            WHERE PurchaseOrderID = @PurchaseOrderID AND ProductID = @ProductID
        )
            THROW 51011, N'Product already exists on this Purchase Order.', 1;

        INSERT INTO purchasing.PurchaseOrderDetails
            (PurchaseOrderID, ProductID, QuantityOrdered, UnitPrice, DiscountPercent)
        VALUES
            (@PurchaseOrderID, @ProductID, @QuantityOrdered, @UnitPrice, @DiscountPercent);

        SET @PurchaseOrderDetailID = SCOPE_IDENTITY();

        UPDATE purchasing.PurchaseOrders
        SET TotalAmount = (
            SELECT ISNULL(SUM(LineTotal), 0.00)
            FROM purchasing.PurchaseOrderDetails
            WHERE PurchaseOrderID = @PurchaseOrderID
        )
        WHERE PurchaseOrderID = @PurchaseOrderID;

        COMMIT TRANSACTION;

        SELECT @PurchaseOrderDetailID AS PurchaseOrderDetailID, @PurchaseOrderID AS PurchaseOrderID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 3. purchasing.usp_SubmitPurchaseOrder
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE purchasing.usp_SubmitPurchaseOrder
    @PurchaseOrderID BIGINT,
    @SubmittedBy     INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @SubmittedBy AND IsActive = 1)
        THROW 51003, N'Employee does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @Status VARCHAR(30), @PONumber VARCHAR(30);
        SELECT @Status = Status, @PONumber = PONumber
        FROM purchasing.PurchaseOrders WITH (UPDLOCK, HOLDLOCK)
        WHERE PurchaseOrderID = @PurchaseOrderID;

        IF @Status IS NULL
            THROW 51007, N'Purchase Order not found.', 1;

        IF @Status <> 'Draft'
            THROW 51012, N'Only Draft Purchase Orders can be submitted (BR03).', 1;

        IF NOT EXISTS (SELECT 1 FROM purchasing.PurchaseOrderDetails WHERE PurchaseOrderID = @PurchaseOrderID)
            THROW 51013, N'Purchase Order must have at least one detail line before submitting (BR02).', 1;

        UPDATE purchasing.PurchaseOrders
        SET Status = 'Submitted'
        WHERE PurchaseOrderID = @PurchaseOrderID;

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('PO', @PurchaseOrderID, @PONumber, @Status, 'Submitted', @SubmittedBy, N'Submitted for approval');

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 4. purchasing.usp_ApprovePurchaseOrder (Supports Approve / Reject)
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE purchasing.usp_ApprovePurchaseOrder
    @PurchaseOrderID BIGINT,
    @ApprovedBy      INT,
    @Decision        VARCHAR(10)   = 'Approve', -- 'Approve' | 'Reject'
    @Reason          NVARCHAR(300) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Decision NOT IN ('Approve', 'Reject')
        THROW 51014, N'Decision must be Approve or Reject.', 1;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @ApprovedBy AND IsActive = 1)
        THROW 51003, N'Approver employee does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @Status VARCHAR(30), @PONumber VARCHAR(30);
        SELECT @Status = Status, @PONumber = PONumber
        FROM purchasing.PurchaseOrders WITH (UPDLOCK, HOLDLOCK)
        WHERE PurchaseOrderID = @PurchaseOrderID;

        IF @Status IS NULL
            THROW 51007, N'Purchase Order not found.', 1;

        IF @Status <> 'Submitted'
            THROW 51015, N'Only Submitted Purchase Orders can be approved or rejected (BR03).', 1;

        DECLARE @NewStatus VARCHAR(30) = CASE WHEN @Decision = 'Approve' THEN 'Approved' ELSE 'Rejected' END;

        UPDATE purchasing.PurchaseOrders
        SET Status     = @NewStatus,
            ApprovedBy = @ApprovedBy,
            ApprovedAt = SYSDATETIME()
        WHERE PurchaseOrderID = @PurchaseOrderID;

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('PO', @PurchaseOrderID, @PONumber, @Status, @NewStatus, @ApprovedBy,
             ISNULL(@Reason, CASE WHEN @Decision = 'Approve' THEN N'Approved by Manager' ELSE N'Rejected by Manager' END));

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 5. purchasing.usp_CancelPurchaseOrder
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE purchasing.usp_CancelPurchaseOrder
    @PurchaseOrderID BIGINT,
    @CancelledBy     INT,
    @Reason          NVARCHAR(300) = N'Cancelled by user'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @CancelledBy AND IsActive = 1)
        THROW 51003, N'Employee does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @Status VARCHAR(30), @PONumber VARCHAR(30);
        SELECT @Status = Status, @PONumber = PONumber
        FROM purchasing.PurchaseOrders WITH (UPDLOCK, HOLDLOCK)
        WHERE PurchaseOrderID = @PurchaseOrderID;

        IF @Status IS NULL
            THROW 51007, N'Purchase Order not found.', 1;

        IF @Status NOT IN ('Draft', 'Submitted', 'Approved')
            THROW 51016, N'Cannot cancel Purchase Order in its current status (BR03/BR09).', 1;

        IF EXISTS (
            SELECT 1 FROM purchasing.GoodsReceipts WITH (HOLDLOCK)
            WHERE PurchaseOrderID = @PurchaseOrderID AND Status = 'Confirmed'
        )
            THROW 51017, N'Cannot cancel Purchase Order that already has confirmed Goods Receipts (BR09).', 1;

        UPDATE purchasing.PurchaseOrders
        SET Status = 'Cancelled'
        WHERE PurchaseOrderID = @PurchaseOrderID;

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('PO', @PurchaseOrderID, @PONumber, @Status, 'Cancelled', @CancelledBy, @Reason);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 6. purchasing.usp_CreateGoodsReceipt
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE purchasing.usp_CreateGoodsReceipt
    @PurchaseOrderID BIGINT,
    @ReceivedBy      INT,
    @WarehouseID     INT           = NULL,
    @ReceiptDate     DATE          = NULL,
    @Notes           NVARCHAR(500) = NULL,
    @GoodsReceiptID  BIGINT        = NULL OUTPUT,
    @GRNumber        VARCHAR(30)   = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @ReceiptDate = ISNULL(@ReceiptDate, CAST(SYSDATETIME() AS DATE));

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @ReceivedBy AND IsActive = 1)
        THROW 51003, N'Employee (ReceivedBy) does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @POStatus VARCHAR(30), @POWarehouseID INT;
        SELECT @POStatus = Status, @POWarehouseID = WarehouseID
        FROM purchasing.PurchaseOrders WITH (HOLDLOCK)
        WHERE PurchaseOrderID = @PurchaseOrderID;

        IF @POStatus IS NULL
            THROW 51007, N'Purchase Order not found.', 1;

        IF @POStatus NOT IN ('Approved', 'PartiallyReceived')
            THROW 51018, N'Goods Receipt can only be created for Approved or PartiallyReceived Purchase Orders.', 1;

        SET @WarehouseID = ISNULL(@WarehouseID, @POWarehouseID);
        IF NOT EXISTS (SELECT 1 FROM md.Warehouses WHERE WarehouseID = @WarehouseID AND IsActive = 1)
            THROW 51002, N'Warehouse does not exist or is inactive.', 1;

        DECLARE @SeqVal BIGINT = NEXT VALUE FOR purchasing.seq_GRNumber;
        SET @GRNumber = CONCAT('GR-', YEAR(@ReceiptDate), '-', RIGHT('000000' + CAST(@SeqVal AS VARCHAR(20)), 6));

        INSERT INTO purchasing.GoodsReceipts
            (GRNumber, PurchaseOrderID, WarehouseID, ReceiptDate, Status, Notes, ReceivedBy)
        VALUES
            (@GRNumber, @PurchaseOrderID, @WarehouseID, @ReceiptDate, 'Draft', @Notes, @ReceivedBy);

        SET @GoodsReceiptID = SCOPE_IDENTITY();

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('GR', @GoodsReceiptID, @GRNumber, NULL, 'Draft', @ReceivedBy, N'Created Goods Receipt');

        COMMIT TRANSACTION;

        SELECT @GoodsReceiptID AS GoodsReceiptID, @GRNumber AS GRNumber, 'Draft' AS Status;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 7. purchasing.usp_AddGoodsReceiptDetail
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE purchasing.usp_AddGoodsReceiptDetail
    @GoodsReceiptID        BIGINT,
    @PurchaseOrderDetailID BIGINT,
    @QuantityReceived      DECIMAL(18,3),
    @GoodsReceiptDetailID  BIGINT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @QuantityReceived IS NULL OR @QuantityReceived <= 0
        THROW 51019, N'QuantityReceived must be greater than 0 (BR04).', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @GRStatus VARCHAR(20), @GR_POID BIGINT;
        SELECT @GRStatus = Status, @GR_POID = PurchaseOrderID
        FROM purchasing.GoodsReceipts WITH (UPDLOCK, HOLDLOCK)
        WHERE GoodsReceiptID = @GoodsReceiptID;

        IF @GRStatus IS NULL
            THROW 51020, N'Goods Receipt not found.', 1;

        IF @GRStatus <> 'Draft'
            THROW 51021, N'Lines can only be added to Draft Goods Receipts (BR03/BR09).', 1;

        DECLARE @POD_POID BIGINT, @ProductID BIGINT, @QtyOrdered DECIMAL(18,3), @QtyAlreadyRec DECIMAL(18,3);
        SELECT @POD_POID = PurchaseOrderID,
               @ProductID = ProductID,
               @QtyOrdered = QuantityOrdered,
               @QtyAlreadyRec = QuantityReceived
        FROM purchasing.PurchaseOrderDetails
        WHERE PurchaseOrderDetailID = @PurchaseOrderDetailID;

        IF @POD_POID IS NULL OR @POD_POID <> @GR_POID
            THROW 51022, N'PurchaseOrderDetailID does not belong to this Goods Receipt''s Purchase Order.', 1;

        IF (@QtyAlreadyRec + @QuantityReceived) > @QtyOrdered
            THROW 51023, N'QuantityReceived exceeds remaining ordered quantity on Purchase Order line (BR06).', 1;

        IF EXISTS (
            SELECT 1 FROM purchasing.GoodsReceiptDetails
            WHERE GoodsReceiptID = @GoodsReceiptID AND PurchaseOrderDetailID = @PurchaseOrderDetailID
        )
            THROW 51024, N'This Purchase Order line already exists on the Goods Receipt.', 1;

        INSERT INTO purchasing.GoodsReceiptDetails
            (GoodsReceiptID, PurchaseOrderDetailID, ProductID, QuantityReceived)
        VALUES
            (@GoodsReceiptID, @PurchaseOrderDetailID, @ProductID, @QuantityReceived);

        SET @GoodsReceiptDetailID = SCOPE_IDENTITY();

        COMMIT TRANSACTION;

        SELECT @GoodsReceiptDetailID AS GoodsReceiptDetailID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 8. purchasing.usp_ConfirmGoodsReceipt (Atomic Stock-In + PO Status Update)
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE purchasing.usp_ConfirmGoodsReceipt
    @GoodsReceiptID BIGINT,
    @ConfirmedBy    INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @ConfirmedBy AND IsActive = 1)
        THROW 51003, N'Employee (ConfirmedBy) does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1. Lock GR Header to prevent concurrent double confirmation (BR13)
        DECLARE @GRStatus VARCHAR(20), @GRNumber VARCHAR(30), @POID BIGINT, @WarehouseID INT, @ReceiptDate DATE;
        SELECT @GRStatus = Status,
               @GRNumber = GRNumber,
               @POID = PurchaseOrderID,
               @WarehouseID = WarehouseID,
               @ReceiptDate = ReceiptDate
        FROM purchasing.GoodsReceipts WITH (UPDLOCK, HOLDLOCK)
        WHERE GoodsReceiptID = @GoodsReceiptID;

        IF @GRStatus IS NULL
            THROW 51020, N'Goods Receipt not found.', 1;

        IF @GRStatus <> 'Draft'
            THROW 51025, N'Goods Receipt cannot be confirmed because it is not in Draft status (BR13).', 1;

        IF NOT EXISTS (SELECT 1 FROM purchasing.GoodsReceiptDetails WHERE GoodsReceiptID = @GoodsReceiptID)
            THROW 51026, N'Goods Receipt must have at least one detail line before confirmation (BR02).', 1;

        -- 2. Lock PO Header & PO Details in deterministic order
        DECLARE @POStatus VARCHAR(30), @PONumber VARCHAR(30);
        SELECT @POStatus = Status, @PONumber = PONumber
        FROM purchasing.PurchaseOrders WITH (UPDLOCK, HOLDLOCK)
        WHERE PurchaseOrderID = @POID;

        IF @POStatus NOT IN ('Approved', 'PartiallyReceived')
            THROW 51027, N'Parent Purchase Order is not in Approved or PartiallyReceived status.', 1;

        -- Lock all PO details belonging to this PO and validate BR06 (no over-receive under concurrency)
        IF EXISTS (
            SELECT 1
            FROM purchasing.GoodsReceiptDetails grd
            JOIN purchasing.PurchaseOrderDetails pod WITH (UPDLOCK, HOLDLOCK)
                ON pod.PurchaseOrderDetailID = grd.PurchaseOrderDetailID
            WHERE grd.GoodsReceiptID = @GoodsReceiptID
              AND (pod.QuantityReceived + grd.QuantityReceived) > pod.QuantityOrdered
        )
            THROW 51028, N'Cumulative received quantity exceeds Purchase Order ordered quantity (BR06).', 1;

        -- 3. Update PO Details QuantityReceived
        UPDATE pod
        SET pod.QuantityReceived = pod.QuantityReceived + grd.QuantityReceived
        FROM purchasing.PurchaseOrderDetails pod
        JOIN purchasing.GoodsReceiptDetails grd
            ON pod.PurchaseOrderDetailID = grd.PurchaseOrderDetailID
        WHERE grd.GoodsReceiptID = @GoodsReceiptID;

        -- 4. Aggregate quantities by ProductID for inventory update
        DECLARE @Incoming TABLE
        (
            ProductID BIGINT PRIMARY KEY,
            QtyIn     DECIMAL(18,3) NOT NULL
        );

        INSERT INTO @Incoming (ProductID, QtyIn)
        SELECT ProductID, SUM(QuantityReceived)
        FROM purchasing.GoodsReceiptDetails
        WHERE GoodsReceiptID = @GoodsReceiptID
        GROUP BY ProductID;

        -- Ensure InventoryBalances rows exist (concurrency-safe upsert guard)
        INSERT INTO inventory.InventoryBalances (WarehouseID, ProductID, QuantityOnHand, QuantityReserved)
        SELECT @WarehouseID, i.ProductID, 0.000, 0.000
        FROM @Incoming i
        WHERE NOT EXISTS (
            SELECT 1
            FROM inventory.InventoryBalances b WITH (UPDLOCK, HOLDLOCK)
            WHERE b.WarehouseID = @WarehouseID AND b.ProductID = i.ProductID
        );

        -- Update InventoryBalances and capture exact BalanceAfter
        DECLARE @BalOut TABLE
        (
            ProductID    BIGINT PRIMARY KEY,
            BalanceAfter DECIMAL(18,3) NOT NULL
        );

        UPDATE b
        SET b.QuantityOnHand = b.QuantityOnHand + i.QtyIn,
            b.LastUpdatedAt  = SYSDATETIME()
        OUTPUT inserted.ProductID, inserted.QuantityOnHand
        INTO @BalOut (ProductID, BalanceAfter)
        FROM inventory.InventoryBalances b WITH (UPDLOCK, HOLDLOCK)
        JOIN @Incoming i ON b.ProductID = i.ProductID
        WHERE b.WarehouseID = @WarehouseID;

        -- 5. Write immutable ledger entries to partitioned InventoryTransactions
        INSERT INTO inventory.InventoryTransactions
            (TransactionDate, TransactionTimestamp, WarehouseID, ProductID, TransactionType,
             QuantityChange, BalanceAfter, ReferenceType, ReferenceID, ReferenceNumber, CreatedBy, Notes)
        SELECT
            @ReceiptDate,
            SYSDATETIME(),
            @WarehouseID,
            i.ProductID,
            'RECEIPT',
            i.QtyIn,
            bo.BalanceAfter,
            'GOODS_RECEIPT',
            @GoodsReceiptID,
            @GRNumber,
            @ConfirmedBy,
            CONCAT(N'Nhập kho theo ', @GRNumber, N' (', @PONumber, N')')
        FROM @Incoming i
        JOIN @BalOut bo ON bo.ProductID = i.ProductID;

        -- 6. Mark Goods Receipt as Confirmed
        UPDATE purchasing.GoodsReceipts
        SET Status      = 'Confirmed',
            ConfirmedBy = @ConfirmedBy,
            ConfirmedAt = SYSDATETIME()
        WHERE GoodsReceiptID = @GoodsReceiptID;

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('GR', @GoodsReceiptID, @GRNumber, @GRStatus, 'Confirmed', @ConfirmedBy, N'Confirmed Goods Receipt and updated stock');

        -- 7. Update parent PO Status (Completed vs PartiallyReceived)
        DECLARE @NewPOStatus VARCHAR(30);
        IF EXISTS (
            SELECT 1 FROM purchasing.PurchaseOrderDetails
            WHERE PurchaseOrderID = @POID AND QuantityReceived < QuantityOrdered
        )
            SET @NewPOStatus = 'PartiallyReceived';
        ELSE
            SET @NewPOStatus = 'Completed';

        IF @NewPOStatus <> @POStatus
        BEGIN
            UPDATE purchasing.PurchaseOrders
            SET Status = @NewPOStatus
            WHERE PurchaseOrderID = @POID;

            INSERT INTO audit.DocumentStatusHistory
                (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
            VALUES
                ('PO', @POID, @PONumber, @POStatus, @NewPOStatus, @ConfirmedBy, CONCAT(N'Updated from ', @GRNumber));
        END;

        COMMIT TRANSACTION;

        SELECT @GoodsReceiptID AS GoodsReceiptID, @GRNumber AS GRNumber, 'Confirmed' AS GRStatus, @NewPOStatus AS POStatus;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 9. purchasing.usp_CreateSupplierInvoice (1 Confirmed GR -> 1 Supplier Invoice)
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE purchasing.usp_CreateSupplierInvoice
    @GoodsReceiptID    BIGINT,
    @CreatedBy         INT,
    @InvoiceDate       DATE          = NULL,
    @Notes             NVARCHAR(500) = NULL,
    @SupplierInvoiceID BIGINT        = NULL OUTPUT,
    @InvoiceNumber     VARCHAR(30)   = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @InvoiceDate = ISNULL(@InvoiceDate, CAST(SYSDATETIME() AS DATE));

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @CreatedBy AND IsActive = 1)
        THROW 51003, N'Employee (CreatedBy) does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @GRStatus VARCHAR(20), @SupplierID BIGINT, @PaymentTermDays INT;
        SELECT @GRStatus = gr.Status,
               @SupplierID = po.SupplierID,
               @PaymentTermDays = s.PaymentTermDays
        FROM purchasing.GoodsReceipts gr WITH (HOLDLOCK)
        JOIN purchasing.PurchaseOrders po ON po.PurchaseOrderID = gr.PurchaseOrderID
        JOIN md.Suppliers s ON s.SupplierID = po.SupplierID
        WHERE gr.GoodsReceiptID = @GoodsReceiptID;

        IF @GRStatus IS NULL
            THROW 51020, N'Goods Receipt not found.', 1;

        IF @GRStatus <> 'Confirmed'
            THROW 51029, N'Supplier Invoice can only be created from a Confirmed Goods Receipt.', 1;

        IF EXISTS (SELECT 1 FROM purchasing.SupplierInvoices WHERE GoodsReceiptID = @GoodsReceiptID)
            THROW 51030, N'A Supplier Invoice already exists for this Goods Receipt.', 1;

        DECLARE @DueDate DATE = DATEADD(DAY, @PaymentTermDays, @InvoiceDate);
        DECLARE @SeqVal BIGINT = NEXT VALUE FOR purchasing.seq_SupplierInvoiceNumber;
        SET @InvoiceNumber = CONCAT('SINV-', YEAR(@InvoiceDate), '-', RIGHT('000000' + CAST(@SeqVal AS VARCHAR(20)), 6));

        INSERT INTO purchasing.SupplierInvoices
            (InvoiceNumber, SupplierID, GoodsReceiptID, InvoiceDate, DueDate,
             DocumentStatus, PaymentStatus, TotalAmount, PaidAmount, Notes, CreatedBy)
        VALUES
            (@InvoiceNumber, @SupplierID, @GoodsReceiptID, @InvoiceDate, @DueDate,
             'Draft', 'Unpaid', 0.00, 0.00, @Notes, @CreatedBy);

        SET @SupplierInvoiceID = SCOPE_IDENTITY();

        -- Copy historical UnitPrice and DiscountPercent from PO Details (BR15)
        INSERT INTO purchasing.SupplierInvoiceDetails
            (SupplierInvoiceID, GoodsReceiptDetailID, ProductID, Quantity, UnitPrice, DiscountPercent)
        SELECT
            @SupplierInvoiceID,
            grd.GoodsReceiptDetailID,
            grd.ProductID,
            grd.QuantityReceived,
            pod.UnitPrice,
            pod.DiscountPercent
        FROM purchasing.GoodsReceiptDetails grd
        JOIN purchasing.PurchaseOrderDetails pod ON pod.PurchaseOrderDetailID = grd.PurchaseOrderDetailID
        WHERE grd.GoodsReceiptID = @GoodsReceiptID;

        UPDATE purchasing.SupplierInvoices
        SET TotalAmount = (
            SELECT ISNULL(SUM(LineTotal), 0.00)
            FROM purchasing.SupplierInvoiceDetails
            WHERE SupplierInvoiceID = @SupplierInvoiceID
        )
        WHERE SupplierInvoiceID = @SupplierInvoiceID;

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('SUPPLIER_INV', @SupplierInvoiceID, @InvoiceNumber, NULL, 'Draft', @CreatedBy, N'Created Supplier Invoice from Goods Receipt');

        COMMIT TRANSACTION;

        SELECT @SupplierInvoiceID AS SupplierInvoiceID, @InvoiceNumber AS InvoiceNumber, @DueDate AS DueDate;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 10. purchasing.usp_PostSupplierInvoice
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE purchasing.usp_PostSupplierInvoice
    @SupplierInvoiceID BIGINT,
    @PostedBy          INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @PostedBy AND IsActive = 1)
        THROW 51003, N'Employee (PostedBy) does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @DocStatus VARCHAR(20), @InvNumber VARCHAR(30);
        SELECT @DocStatus = DocumentStatus, @InvNumber = InvoiceNumber
        FROM purchasing.SupplierInvoices WITH (UPDLOCK, HOLDLOCK)
        WHERE SupplierInvoiceID = @SupplierInvoiceID;

        IF @DocStatus IS NULL
            THROW 51031, N'Supplier Invoice not found.', 1;

        IF @DocStatus <> 'Draft'
            THROW 51032, N'Only Draft Supplier Invoices can be posted (BR13).', 1;

        UPDATE purchasing.SupplierInvoices
        SET DocumentStatus = 'Posted',
            PostedBy       = @PostedBy,
            PostedAt       = SYSDATETIME()
        WHERE SupplierInvoiceID = @SupplierInvoiceID;

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('SUPPLIER_INV', @SupplierInvoiceID, @InvNumber, @DocStatus, 'Posted', @PostedBy, N'Posted Supplier Invoice (AP recognized)');

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

PRINT N'[OK] Created 10 Purchasing Stored Procedures.';
GO
