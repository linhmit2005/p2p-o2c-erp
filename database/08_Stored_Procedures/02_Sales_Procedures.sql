/*==============================================================================
  Procedures:
    1. sales.usp_CreateSalesOrder
    2. sales.usp_AddSalesOrderDetail
    3. sales.usp_SubmitSalesOrder
    4. sales.usp_ApproveSalesOrder      (Locks & reserves QuantityReserved)
    5. sales.usp_CancelSalesOrder       (Releases QuantityReserved if Approved)
    6. sales.usp_CreateDelivery
    7. sales.usp_AddDeliveryDetail
    8. sales.usp_ConfirmDelivery        (Decrements OnHand & Reserved atomically)
    9. sales.usp_CreateSalesInvoice
   10. sales.usp_PostSalesInvoice
  Error Codes: 52001 - 52099
==============================================================================*/

USE MiniERP;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

--------------------------------------------------------------------------------
-- 1. sales.usp_CreateSalesOrder
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE sales.usp_CreateSalesOrder
    @CustomerID    BIGINT,
    @WarehouseID   INT,
    @CreatedBy     INT,
    @OrderDate     DATE          = NULL,
    @RequestedDate DATE          = NULL,
    @Notes         NVARCHAR(500) = NULL,
    @SalesOrderID  BIGINT        = NULL OUTPUT,
    @SONumber      VARCHAR(30)   = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @OrderDate = ISNULL(@OrderDate, CAST(SYSDATETIME() AS DATE));

    IF NOT EXISTS (SELECT 1 FROM md.Customers WHERE CustomerID = @CustomerID AND IsActive = 1)
        THROW 52001, N'Customer does not exist or is inactive.', 1;

    IF NOT EXISTS (SELECT 1 FROM md.Warehouses WHERE WarehouseID = @WarehouseID AND IsActive = 1)
        THROW 52002, N'Warehouse does not exist or is inactive.', 1;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @CreatedBy AND IsActive = 1)
        THROW 52003, N'Employee (CreatedBy) does not exist or is inactive.', 1;

    IF @RequestedDate IS NOT NULL AND @RequestedDate < @OrderDate
        THROW 52004, N'RequestedDate cannot be earlier than OrderDate.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SeqVal BIGINT = NEXT VALUE FOR sales.seq_SONumber;
        SET @SONumber = CONCAT('SO-', YEAR(@OrderDate), '-', RIGHT('000000' + CAST(@SeqVal AS VARCHAR(20)), 6));

        INSERT INTO sales.SalesOrders
            (SONumber, CustomerID, WarehouseID, OrderDate, RequestedDate, Status, TotalAmount, Notes, CreatedBy)
        VALUES
            (@SONumber, @CustomerID, @WarehouseID, @OrderDate, @RequestedDate, 'Draft', 0.00, @Notes, @CreatedBy);

        SET @SalesOrderID = SCOPE_IDENTITY();

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('SO', @SalesOrderID, @SONumber, NULL, 'Draft', @CreatedBy, N'Created Sales Order');

        COMMIT TRANSACTION;

        SELECT @SalesOrderID AS SalesOrderID, @SONumber AS SONumber, 'Draft' AS Status;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 2. sales.usp_AddSalesOrderDetail
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE sales.usp_AddSalesOrderDetail
    @SalesOrderID       BIGINT,
    @ProductID          BIGINT,
    @QuantityOrdered    DECIMAL(18,3),
    @UnitPrice          DECIMAL(18,2) = NULL,
    @DiscountPercent    DECIMAL(5,2)  = 0.00,
    @SalesOrderDetailID BIGINT        = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @QuantityOrdered IS NULL OR @QuantityOrdered <= 0
        THROW 52005, N'QuantityOrdered must be greater than 0 (BR04).', 1;

    IF @DiscountPercent < 0 OR @DiscountPercent > 100
        THROW 52006, N'DiscountPercent must be between 0 and 100.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SOStatus VARCHAR(30);
        SELECT @SOStatus = Status
        FROM sales.SalesOrders WITH (UPDLOCK, HOLDLOCK)
        WHERE SalesOrderID = @SalesOrderID;

        IF @SOStatus IS NULL
            THROW 52007, N'Sales Order not found.', 1;

        IF @SOStatus <> 'Draft'
            THROW 52008, N'Lines can only be added when Sales Order is in Draft status (BR03/BR09).', 1;

        DECLARE @DefaultPrice DECIMAL(18,2);
        SELECT @DefaultPrice = ListPrice
        FROM md.Products
        WHERE ProductID = @ProductID AND IsActive = 1;

        IF @DefaultPrice IS NULL
            THROW 52009, N'Product does not exist or is inactive.', 1;

        SET @UnitPrice = ISNULL(@UnitPrice, @DefaultPrice);
        IF @UnitPrice < 0
            THROW 52010, N'UnitPrice cannot be negative.', 1;

        IF EXISTS (
            SELECT 1 FROM sales.SalesOrderDetails
            WHERE SalesOrderID = @SalesOrderID AND ProductID = @ProductID
        )
            THROW 52011, N'Product already exists on this Sales Order.', 1;

        INSERT INTO sales.SalesOrderDetails
            (SalesOrderID, ProductID, QuantityOrdered, UnitPrice, DiscountPercent)
        VALUES
            (@SalesOrderID, @ProductID, @QuantityOrdered, @UnitPrice, @DiscountPercent);

        SET @SalesOrderDetailID = SCOPE_IDENTITY();

        UPDATE sales.SalesOrders
        SET TotalAmount = (
            SELECT ISNULL(SUM(LineTotal), 0.00)
            FROM sales.SalesOrderDetails
            WHERE SalesOrderID = @SalesOrderID
        )
        WHERE SalesOrderID = @SalesOrderID;

        COMMIT TRANSACTION;

        SELECT @SalesOrderDetailID AS SalesOrderDetailID, @SalesOrderID AS SalesOrderID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 3. sales.usp_SubmitSalesOrder
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE sales.usp_SubmitSalesOrder
    @SalesOrderID BIGINT,
    @SubmittedBy  INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @SubmittedBy AND IsActive = 1)
        THROW 52003, N'Employee does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @Status VARCHAR(30), @SONumber VARCHAR(30);
        SELECT @Status = Status, @SONumber = SONumber
        FROM sales.SalesOrders WITH (UPDLOCK, HOLDLOCK)
        WHERE SalesOrderID = @SalesOrderID;

        IF @Status IS NULL
            THROW 52007, N'Sales Order not found.', 1;

        IF @Status <> 'Draft'
            THROW 52012, N'Only Draft Sales Orders can be submitted (BR03).', 1;

        IF NOT EXISTS (SELECT 1 FROM sales.SalesOrderDetails WHERE SalesOrderID = @SalesOrderID)
            THROW 52013, N'Sales Order must have at least one detail line before submitting (BR02).', 1;

        UPDATE sales.SalesOrders
        SET Status = 'Submitted'
        WHERE SalesOrderID = @SalesOrderID;

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('SO', @SalesOrderID, @SONumber, @Status, 'Submitted', @SubmittedBy, N'Submitted for approval');

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 4. sales.usp_ApproveSalesOrder
--    Concurrency-safe stock reservation: locks InventoryBalances (UPDLOCK, HOLDLOCK)
--    in deterministic ProductID order, checks QuantityAvailable >= QuantityOrdered,
--    and increments QuantityReserved atomically.
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE sales.usp_ApproveSalesOrder
    @SalesOrderID BIGINT,
    @ApprovedBy   INT,
    @Decision     VARCHAR(10)   = 'Approve', -- 'Approve' | 'Reject'
    @Reason       NVARCHAR(300) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Decision NOT IN ('Approve', 'Reject')
        THROW 52014, N'Decision must be Approve or Reject.', 1;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @ApprovedBy AND IsActive = 1)
        THROW 52003, N'Approver employee does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @Status VARCHAR(30), @SONumber VARCHAR(30), @WarehouseID INT;
        SELECT @Status = Status, @SONumber = SONumber, @WarehouseID = WarehouseID
        FROM sales.SalesOrders WITH (UPDLOCK, HOLDLOCK)
        WHERE SalesOrderID = @SalesOrderID;

        IF @Status IS NULL
            THROW 52007, N'Sales Order not found.', 1;

        IF @Status <> 'Submitted'
            THROW 52015, N'Only Submitted Sales Orders can be approved or rejected (BR03).', 1;

        IF @Decision = 'Approve'
        BEGIN
            -- Lock all relevant InventoryBalances rows in deterministic order (WarehouseID, ProductID)
            DECLARE @LockedCheck TABLE
            (
                ProductID     BIGINT PRIMARY KEY,
                QtyOrdered    DECIMAL(18,3) NOT NULL,
                QtyAvailable  DECIMAL(18,3) NULL
            );

            INSERT INTO @LockedCheck (ProductID, QtyOrdered, QtyAvailable)
            SELECT
                sod.ProductID,
                sod.QuantityOrdered,
                b.QuantityAvailable
            FROM sales.SalesOrderDetails sod
            LEFT JOIN inventory.InventoryBalances b WITH (UPDLOCK, HOLDLOCK)
                ON b.WarehouseID = @WarehouseID AND b.ProductID = sod.ProductID
            WHERE sod.SalesOrderID = @SalesOrderID
            ORDER BY sod.ProductID;

            -- Enforce BR05: Available stock must cover every line
            IF EXISTS (
                SELECT 1 FROM @LockedCheck
                WHERE QtyAvailable IS NULL OR QtyAvailable < QtyOrdered
            )
            BEGIN
                DECLARE @ShortMsg NVARCHAR(400);
                SELECT TOP (1) @ShortMsg = CONCAT(
                    N'Insufficient available stock at WarehouseID=', @WarehouseID,
                    N' for ProductID=', ProductID,
                    N' (Requested=', QtyOrdered, N', Available=', ISNULL(QtyAvailable, 0), N') (BR05).'
                )
                FROM @LockedCheck
                WHERE QtyAvailable IS NULL OR QtyAvailable < QtyOrdered
                ORDER BY ProductID;

                THROW 52016, @ShortMsg, 1;
            END;

            -- Reserve stock atomically
            UPDATE b
            SET b.QuantityReserved = b.QuantityReserved + lc.QtyOrdered,
                b.LastUpdatedAt    = SYSDATETIME()
            FROM inventory.InventoryBalances b
            JOIN @LockedCheck lc ON b.ProductID = lc.ProductID
            WHERE b.WarehouseID = @WarehouseID;

            UPDATE sales.SalesOrders
            SET Status     = 'Approved',
                ApprovedBy = @ApprovedBy,
                ApprovedAt = SYSDATETIME()
            WHERE SalesOrderID = @SalesOrderID;

            INSERT INTO audit.DocumentStatusHistory
                (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
            VALUES
                ('SO', @SalesOrderID, @SONumber, @Status, 'Approved', @ApprovedBy,
                 ISNULL(@Reason, N'Approved and reserved available inventory'));
        END
        ELSE
        BEGIN
            UPDATE sales.SalesOrders
            SET Status     = 'Rejected',
                ApprovedBy = @ApprovedBy,
                ApprovedAt = SYSDATETIME()
            WHERE SalesOrderID = @SalesOrderID;

            INSERT INTO audit.DocumentStatusHistory
                (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
            VALUES
                ('SO', @SalesOrderID, @SONumber, @Status, 'Rejected', @ApprovedBy,
                 ISNULL(@Reason, N'Rejected by Manager'));
        END;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 5. sales.usp_CancelSalesOrder (Releases QuantityReserved if SO was Approved)
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE sales.usp_CancelSalesOrder
    @SalesOrderID BIGINT,
    @CancelledBy  INT,
    @Reason       NVARCHAR(300) = N'Cancelled by user'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @CancelledBy AND IsActive = 1)
        THROW 52003, N'Employee does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @Status VARCHAR(30), @SONumber VARCHAR(30), @WarehouseID INT;
        SELECT @Status = Status, @SONumber = SONumber, @WarehouseID = WarehouseID
        FROM sales.SalesOrders WITH (UPDLOCK, HOLDLOCK)
        WHERE SalesOrderID = @SalesOrderID;

        IF @Status IS NULL
            THROW 52007, N'Sales Order not found.', 1;

        IF @Status NOT IN ('Draft', 'Submitted', 'Approved')
            THROW 52017, N'Cannot cancel Sales Order in its current status (BR03/BR09).', 1;

        IF EXISTS (
            SELECT 1 FROM sales.Deliveries WITH (HOLDLOCK)
            WHERE SalesOrderID = @SalesOrderID AND Status = 'Confirmed'
        )
            THROW 52018, N'Cannot cancel Sales Order that already has confirmed Deliveries (BR09).', 1;

        -- If SO was Approved, release all reserved stock back to QuantityAvailable
        IF @Status = 'Approved'
        BEGIN
            UPDATE b
            SET b.QuantityReserved = b.QuantityReserved - sod.QuantityOrdered,
                b.LastUpdatedAt    = SYSDATETIME()
            FROM inventory.InventoryBalances b WITH (UPDLOCK, HOLDLOCK)
            JOIN sales.SalesOrderDetails sod
                ON b.ProductID = sod.ProductID
            WHERE sod.SalesOrderID = @SalesOrderID
              AND b.WarehouseID = @WarehouseID;
        END;

        UPDATE sales.SalesOrders
        SET Status = 'Cancelled'
        WHERE SalesOrderID = @SalesOrderID;

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('SO', @SalesOrderID, @SONumber, @Status, 'Cancelled', @CancelledBy, @Reason);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 6. sales.usp_CreateDelivery
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE sales.usp_CreateDelivery
    @SalesOrderID   BIGINT,
    @DeliveredBy    INT,
    @DeliveryDate   DATE          = NULL,
    @Notes          NVARCHAR(500) = NULL,
    @DeliveryID     BIGINT        = NULL OUTPUT,
    @DeliveryNumber VARCHAR(30)   = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @DeliveryDate = ISNULL(@DeliveryDate, CAST(SYSDATETIME() AS DATE));

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @DeliveredBy AND IsActive = 1)
        THROW 52003, N'Employee (DeliveredBy) does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SOStatus VARCHAR(30), @SOWarehouseID INT;
        SELECT @SOStatus = Status, @SOWarehouseID = WarehouseID
        FROM sales.SalesOrders WITH (HOLDLOCK)
        WHERE SalesOrderID = @SalesOrderID;

        IF @SOStatus IS NULL
            THROW 52007, N'Sales Order not found.', 1;

        IF @SOStatus NOT IN ('Approved', 'PartiallyDelivered')
            THROW 52019, N'Delivery can only be created for Approved or PartiallyDelivered Sales Orders.', 1;

        DECLARE @SeqVal BIGINT = NEXT VALUE FOR sales.seq_DeliveryNumber;
        SET @DeliveryNumber = CONCAT('DEL-', YEAR(@DeliveryDate), '-', RIGHT('000000' + CAST(@SeqVal AS VARCHAR(20)), 6));

        -- WarehouseID always matches SO WarehouseID where stock is reserved
        INSERT INTO sales.Deliveries
            (DeliveryNumber, SalesOrderID, WarehouseID, DeliveryDate, Status, Notes, DeliveredBy)
        VALUES
            (@DeliveryNumber, @SalesOrderID, @SOWarehouseID, @DeliveryDate, 'Draft', @Notes, @DeliveredBy);

        SET @DeliveryID = SCOPE_IDENTITY();

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('DELIVERY', @DeliveryID, @DeliveryNumber, NULL, 'Draft', @DeliveredBy, N'Created Delivery');

        COMMIT TRANSACTION;

        SELECT @DeliveryID AS DeliveryID, @DeliveryNumber AS DeliveryNumber, 'Draft' AS Status;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 7. sales.usp_AddDeliveryDetail
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE sales.usp_AddDeliveryDetail
    @DeliveryID         BIGINT,
    @SalesOrderDetailID BIGINT,
    @QuantityDelivered  DECIMAL(18,3),
    @DeliveryDetailID   BIGINT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @QuantityDelivered IS NULL OR @QuantityDelivered <= 0
        THROW 52020, N'QuantityDelivered must be greater than 0 (BR04).', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @DelStatus VARCHAR(20), @Del_SOID BIGINT;
        SELECT @DelStatus = Status, @Del_SOID = SalesOrderID
        FROM sales.Deliveries WITH (UPDLOCK, HOLDLOCK)
        WHERE DeliveryID = @DeliveryID;

        IF @DelStatus IS NULL
            THROW 52021, N'Delivery not found.', 1;

        IF @DelStatus <> 'Draft'
            THROW 52022, N'Lines can only be added to Draft Deliveries (BR03/BR09).', 1;

        DECLARE @SOD_SOID BIGINT, @ProductID BIGINT, @QtyOrdered DECIMAL(18,3), @QtyAlreadyDel DECIMAL(18,3);
        SELECT @SOD_SOID = SalesOrderID,
               @ProductID = ProductID,
               @QtyOrdered = QuantityOrdered,
               @QtyAlreadyDel = QuantityDelivered
        FROM sales.SalesOrderDetails
        WHERE SalesOrderDetailID = @SalesOrderDetailID;

        IF @SOD_SOID IS NULL OR @SOD_SOID <> @Del_SOID
            THROW 52023, N'SalesOrderDetailID does not belong to this Delivery''s Sales Order.', 1;

        IF (@QtyAlreadyDel + @QuantityDelivered) > @QtyOrdered
            THROW 52024, N'QuantityDelivered exceeds remaining ordered quantity on Sales Order line (BR07).', 1;

        IF EXISTS (
            SELECT 1 FROM sales.DeliveryDetails
            WHERE DeliveryID = @DeliveryID AND SalesOrderDetailID = @SalesOrderDetailID
        )
            THROW 52025, N'This Sales Order line already exists on the Delivery.', 1;

        INSERT INTO sales.DeliveryDetails
            (DeliveryID, SalesOrderDetailID, ProductID, QuantityDelivered)
        VALUES
            (@DeliveryID, @SalesOrderDetailID, @ProductID, @QuantityDelivered);

        SET @DeliveryDetailID = SCOPE_IDENTITY();

        COMMIT TRANSACTION;

        SELECT @DeliveryDetailID AS DeliveryDetailID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 8. sales.usp_ConfirmDelivery
--    Atomic Stock-Out: prevents double confirmation (BR13), locks SO details &
--    InventoryBalances, decrements BOTH QuantityOnHand and QuantityReserved,
--    writes ISSUE entries to partitioned InventoryTransactions, updates SO status.
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE sales.usp_ConfirmDelivery
    @DeliveryID  BIGINT,
    @ConfirmedBy INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @ConfirmedBy AND IsActive = 1)
        THROW 52003, N'Employee (ConfirmedBy) does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1. Lock Delivery Header (prevents double confirmation - BR13)
        DECLARE @DelStatus VARCHAR(20), @DelNumber VARCHAR(30), @SOID BIGINT, @WarehouseID INT, @DeliveryDate DATE;
        SELECT @DelStatus = Status,
               @DelNumber = DeliveryNumber,
               @SOID = SalesOrderID,
               @WarehouseID = WarehouseID,
               @DeliveryDate = DeliveryDate
        FROM sales.Deliveries WITH (UPDLOCK, HOLDLOCK)
        WHERE DeliveryID = @DeliveryID;

        IF @DelStatus IS NULL
            THROW 52021, N'Delivery not found.', 1;

        IF @DelStatus <> 'Draft'
            THROW 52026, N'Delivery cannot be confirmed because it is not in Draft status (BR13).', 1;

        IF NOT EXISTS (SELECT 1 FROM sales.DeliveryDetails WHERE DeliveryID = @DeliveryID)
            THROW 52027, N'Delivery must have at least one detail line before confirmation (BR02).', 1;

        -- 2. Lock parent SO Header & SO Details
        DECLARE @SOStatus VARCHAR(30), @SONumber VARCHAR(30);
        SELECT @SOStatus = Status, @SONumber = SONumber
        FROM sales.SalesOrders WITH (UPDLOCK, HOLDLOCK)
        WHERE SalesOrderID = @SOID;

        IF @SOStatus NOT IN ('Approved', 'PartiallyDelivered')
            THROW 52028, N'Parent Sales Order is not in Approved or PartiallyDelivered status.', 1;

        -- Enforce BR07 under concurrency (two Deliveries on same SO cannot exceed QuantityOrdered)
        IF EXISTS (
            SELECT 1
            FROM sales.DeliveryDetails dd
            JOIN sales.SalesOrderDetails sod WITH (UPDLOCK, HOLDLOCK)
                ON sod.SalesOrderDetailID = dd.SalesOrderDetailID
            WHERE dd.DeliveryID = @DeliveryID
              AND (sod.QuantityDelivered + dd.QuantityDelivered) > sod.QuantityOrdered
        )
            THROW 52029, N'Cumulative delivered quantity exceeds Sales Order ordered quantity (BR07).', 1;

        -- 3. Update SO Details QuantityDelivered
        UPDATE sod
        SET sod.QuantityDelivered = sod.QuantityDelivered + dd.QuantityDelivered
        FROM sales.SalesOrderDetails sod
        JOIN sales.DeliveryDetails dd
            ON sod.SalesOrderDetailID = dd.SalesOrderDetailID
        WHERE dd.DeliveryID = @DeliveryID;

        -- 4. Aggregate outgoing quantities by ProductID
        DECLARE @Outgoing TABLE
        (
            ProductID BIGINT PRIMARY KEY,
            QtyOut    DECIMAL(18,3) NOT NULL
        );

        INSERT INTO @Outgoing (ProductID, QtyOut)
        SELECT ProductID, SUM(QuantityDelivered)
        FROM sales.DeliveryDetails
        WHERE DeliveryID = @DeliveryID
        GROUP BY ProductID;

        -- Lock InventoryBalances rows and validate physical & reserved stock
        IF EXISTS (
            SELECT 1
            FROM @Outgoing o
            LEFT JOIN inventory.InventoryBalances b WITH (UPDLOCK, HOLDLOCK)
                ON b.WarehouseID = @WarehouseID AND b.ProductID = o.ProductID
            WHERE b.ProductID IS NULL
               OR b.QuantityOnHand < o.QtyOut
               OR b.QuantityReserved < o.QtyOut
        )
            THROW 52030, N'Insufficient physical or reserved stock to confirm Delivery (BR05/BR11).', 1;

        -- Decrement BOTH QuantityOnHand and QuantityReserved atomically
        DECLARE @BalOut TABLE
        (
            ProductID    BIGINT PRIMARY KEY,
            BalanceAfter DECIMAL(18,3) NOT NULL
        );

        UPDATE b
        SET b.QuantityOnHand   = b.QuantityOnHand   - o.QtyOut,
            b.QuantityReserved = b.QuantityReserved - o.QtyOut,
            b.LastUpdatedAt    = SYSDATETIME()
        OUTPUT inserted.ProductID, inserted.QuantityOnHand
        INTO @BalOut (ProductID, BalanceAfter)
        FROM inventory.InventoryBalances b
        JOIN @Outgoing o ON b.ProductID = o.ProductID
        WHERE b.WarehouseID = @WarehouseID;

        -- 5. Write immutable ISSUE entries to partitioned InventoryTransactions
        INSERT INTO inventory.InventoryTransactions
            (TransactionDate, TransactionTimestamp, WarehouseID, ProductID, TransactionType,
             QuantityChange, BalanceAfter, ReferenceType, ReferenceID, ReferenceNumber, CreatedBy, Notes)
        SELECT
            @DeliveryDate,
            SYSDATETIME(),
            @WarehouseID,
            o.ProductID,
            'ISSUE',
            -o.QtyOut,
            bo.BalanceAfter,
            'DELIVERY',
            @DeliveryID,
            @DelNumber,
            @ConfirmedBy,
            CONCAT(N'Xuất giao hàng theo ', @DelNumber, N' (', @SONumber, N')')
        FROM @Outgoing o
        JOIN @BalOut bo ON bo.ProductID = o.ProductID;

        -- 6. Mark Delivery Confirmed
        UPDATE sales.Deliveries
        SET Status      = 'Confirmed',
            ConfirmedBy = @ConfirmedBy,
            ConfirmedAt = SYSDATETIME()
        WHERE DeliveryID = @DeliveryID;

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('DELIVERY', @DeliveryID, @DelNumber, @DelStatus, 'Confirmed', @ConfirmedBy, N'Confirmed Delivery and issued stock');

        -- 7. Update parent SO Status (Completed vs PartiallyDelivered)
        DECLARE @NewSOStatus VARCHAR(30);
        IF EXISTS (
            SELECT 1 FROM sales.SalesOrderDetails
            WHERE SalesOrderID = @SOID AND QuantityDelivered < QuantityOrdered
        )
            SET @NewSOStatus = 'PartiallyDelivered';
        ELSE
            SET @NewSOStatus = 'Completed';

        IF @NewSOStatus <> @SOStatus
        BEGIN
            UPDATE sales.SalesOrders
            SET Status = @NewSOStatus
            WHERE SalesOrderID = @SOID;

            INSERT INTO audit.DocumentStatusHistory
                (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
            VALUES
                ('SO', @SOID, @SONumber, @SOStatus, @NewSOStatus, @ConfirmedBy, CONCAT(N'Updated from ', @DelNumber));
        END;

        COMMIT TRANSACTION;

        SELECT @DeliveryID AS DeliveryID, @DelNumber AS DeliveryNumber, 'Confirmed' AS DeliveryStatus, @NewSOStatus AS SOStatus;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 9. sales.usp_CreateSalesInvoice (1 Confirmed Delivery -> 1 Sales Invoice)
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE sales.usp_CreateSalesInvoice
    @DeliveryID     BIGINT,
    @CreatedBy      INT,
    @InvoiceDate    DATE          = NULL,
    @Notes          NVARCHAR(500) = NULL,
    @SalesInvoiceID BIGINT        = NULL OUTPUT,
    @InvoiceNumber  VARCHAR(30)   = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @InvoiceDate = ISNULL(@InvoiceDate, CAST(SYSDATETIME() AS DATE));

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @CreatedBy AND IsActive = 1)
        THROW 52003, N'Employee (CreatedBy) does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @DelStatus VARCHAR(20), @CustomerID BIGINT, @PaymentTermDays INT;
        SELECT @DelStatus = d.Status,
               @CustomerID = so.CustomerID,
               @PaymentTermDays = c.PaymentTermDays
        FROM sales.Deliveries d WITH (HOLDLOCK)
        JOIN sales.SalesOrders so ON so.SalesOrderID = d.SalesOrderID
        JOIN md.Customers c ON c.CustomerID = so.CustomerID
        WHERE d.DeliveryID = @DeliveryID;

        IF @DelStatus IS NULL
            THROW 52021, N'Delivery not found.', 1;

        IF @DelStatus <> 'Confirmed'
            THROW 52031, N'Sales Invoice can only be created from a Confirmed Delivery.', 1;

        IF EXISTS (SELECT 1 FROM sales.SalesInvoices WHERE DeliveryID = @DeliveryID)
            THROW 52032, N'A Sales Invoice already exists for this Delivery.', 1;

        DECLARE @DueDate DATE = DATEADD(DAY, @PaymentTermDays, @InvoiceDate);
        DECLARE @SeqVal BIGINT = NEXT VALUE FOR sales.seq_SalesInvoiceNumber;
        SET @InvoiceNumber = CONCAT('INV-', YEAR(@InvoiceDate), '-', RIGHT('000000' + CAST(@SeqVal AS VARCHAR(20)), 6));

        INSERT INTO sales.SalesInvoices
            (InvoiceNumber, CustomerID, DeliveryID, InvoiceDate, DueDate,
             DocumentStatus, PaymentStatus, TotalAmount, PaidAmount, Notes, CreatedBy)
        VALUES
            (@InvoiceNumber, @CustomerID, @DeliveryID, @InvoiceDate, @DueDate,
             'Draft', 'Unpaid', 0.00, 0.00, @Notes, @CreatedBy);

        SET @SalesInvoiceID = SCOPE_IDENTITY();

        -- Copy historical UnitPrice and DiscountPercent from SO Details (BR15)
        INSERT INTO sales.SalesInvoiceDetails
            (SalesInvoiceID, DeliveryDetailID, ProductID, Quantity, UnitPrice, DiscountPercent)
        SELECT
            @SalesInvoiceID,
            dd.DeliveryDetailID,
            dd.ProductID,
            dd.QuantityDelivered,
            sod.UnitPrice,
            sod.DiscountPercent
        FROM sales.DeliveryDetails dd
        JOIN sales.SalesOrderDetails sod ON sod.SalesOrderDetailID = dd.SalesOrderDetailID
        WHERE dd.DeliveryID = @DeliveryID;

        UPDATE sales.SalesInvoices
        SET TotalAmount = (
            SELECT ISNULL(SUM(LineTotal), 0.00)
            FROM sales.SalesInvoiceDetails
            WHERE SalesInvoiceID = @SalesInvoiceID
        )
        WHERE SalesInvoiceID = @SalesInvoiceID;

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('SALES_INV', @SalesInvoiceID, @InvoiceNumber, NULL, 'Draft', @CreatedBy, N'Created Sales Invoice from Delivery');

        COMMIT TRANSACTION;

        SELECT @SalesInvoiceID AS SalesInvoiceID, @InvoiceNumber AS InvoiceNumber, @DueDate AS DueDate;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 10. sales.usp_PostSalesInvoice
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE sales.usp_PostSalesInvoice
    @SalesInvoiceID BIGINT,
    @PostedBy       INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @PostedBy AND IsActive = 1)
        THROW 52003, N'Employee (PostedBy) does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @DocStatus VARCHAR(20), @InvNumber VARCHAR(30);
        SELECT @DocStatus = DocumentStatus, @InvNumber = InvoiceNumber
        FROM sales.SalesInvoices WITH (UPDLOCK, HOLDLOCK)
        WHERE SalesInvoiceID = @SalesInvoiceID;

        IF @DocStatus IS NULL
            THROW 52033, N'Sales Invoice not found.', 1;

        IF @DocStatus <> 'Draft'
            THROW 52034, N'Only Draft Sales Invoices can be posted (BR13).', 1;

        UPDATE sales.SalesInvoices
        SET DocumentStatus = 'Posted',
            PostedBy       = @PostedBy,
            PostedAt       = SYSDATETIME()
        WHERE SalesInvoiceID = @SalesInvoiceID;

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('SALES_INV', @SalesInvoiceID, @InvNumber, @DocStatus, 'Posted', @PostedBy, N'Posted Sales Invoice (Revenue & AR recognized)');

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

PRINT N'[OK] Created 10 Sales Stored Procedures.';
GO
