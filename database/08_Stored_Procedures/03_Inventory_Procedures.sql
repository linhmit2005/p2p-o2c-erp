/*==============================================================================
  Procedures:
    1. inventory.usp_GetInventoryBalance
    2. inventory.usp_CreateStockTransfer
    3. inventory.usp_AddStockTransferDetail
    4. inventory.usp_ConfirmStockTransfer     (Atomic BR14 + Deadlock-free lock ordering)
    5. inventory.usp_CreateStockAdjustment
    6. inventory.usp_AddStockAdjustmentDetail
    7. inventory.usp_ApproveStockAdjustment
    8. inventory.usp_ConfirmStockAdjustment
    9. inventory.usp_ReconcileInventory
  Error Codes: 53001 - 53099
==============================================================================*/

USE MiniERP;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

--------------------------------------------------------------------------------
-- 1. inventory.usp_GetInventoryBalance
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE inventory.usp_GetInventoryBalance
    @WarehouseID INT    = NULL,
    @ProductID   BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        w.WarehouseID,
        w.WarehouseCode,
        w.WarehouseName,
        p.ProductID,
        p.ProductCode,
        p.ProductName,
        u.UnitName,
        b.QuantityOnHand,
        b.QuantityReserved,
        b.QuantityAvailable,
        p.ReorderLevel,
        CASE WHEN b.QuantityAvailable < p.ReorderLevel THEN 1 ELSE 0 END AS IsBelowReorderLevel,
        b.LastUpdatedAt
    FROM inventory.InventoryBalances b
    JOIN md.Warehouses w ON w.WarehouseID = b.WarehouseID
    JOIN md.Products p   ON p.ProductID   = b.ProductID
    JOIN md.Units u      ON u.UnitID      = p.UnitID
    WHERE (@WarehouseID IS NULL OR b.WarehouseID = @WarehouseID)
      AND (@ProductID   IS NULL OR b.ProductID   = @ProductID)
    ORDER BY w.WarehouseCode, p.ProductCode;
END;
GO

--------------------------------------------------------------------------------
-- 2. inventory.usp_CreateStockTransfer
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE inventory.usp_CreateStockTransfer
    @FromWarehouseID INT,
    @ToWarehouseID   INT,
    @CreatedBy       INT,
    @TransferDate    DATE          = NULL,
    @Notes           NVARCHAR(500) = NULL,
    @StockTransferID BIGINT        = NULL OUTPUT,
    @TransferNumber  VARCHAR(30)   = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @TransferDate = ISNULL(@TransferDate, CAST(SYSDATETIME() AS DATE));

    IF @FromWarehouseID = @ToWarehouseID
        THROW 53001, N'FromWarehouseID and ToWarehouseID must be different.', 1;

    IF NOT EXISTS (SELECT 1 FROM md.Warehouses WHERE WarehouseID = @FromWarehouseID AND IsActive = 1)
        THROW 53002, N'Source warehouse does not exist or is inactive.', 1;

    IF NOT EXISTS (SELECT 1 FROM md.Warehouses WHERE WarehouseID = @ToWarehouseID AND IsActive = 1)
        THROW 53003, N'Destination warehouse does not exist or is inactive.', 1;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @CreatedBy AND IsActive = 1)
        THROW 53004, N'Employee does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SeqVal BIGINT = NEXT VALUE FOR inventory.seq_TransferNumber;
        SET @TransferNumber = CONCAT('TRF-', YEAR(@TransferDate), '-', RIGHT('000000' + CAST(@SeqVal AS VARCHAR(20)), 6));

        INSERT INTO inventory.StockTransfers
            (TransferNumber, FromWarehouseID, ToWarehouseID, TransferDate, Status, Notes, CreatedBy)
        VALUES
            (@TransferNumber, @FromWarehouseID, @ToWarehouseID, @TransferDate, 'Draft', @Notes, @CreatedBy);

        SET @StockTransferID = SCOPE_IDENTITY();

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('STOCK_TRANSFER', @StockTransferID, @TransferNumber, NULL, 'Draft', @CreatedBy, N'Created Stock Transfer');

        COMMIT TRANSACTION;

        SELECT @StockTransferID AS StockTransferID, @TransferNumber AS TransferNumber, 'Draft' AS Status;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 3. inventory.usp_AddStockTransferDetail
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE inventory.usp_AddStockTransferDetail
    @StockTransferID       BIGINT,
    @ProductID             BIGINT,
    @Quantity              DECIMAL(18,3),
    @StockTransferDetailID BIGINT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Quantity IS NULL OR @Quantity <= 0
        THROW 53005, N'Transfer quantity must be greater than 0 (BR04).', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @Status VARCHAR(20);
        SELECT @Status = Status
        FROM inventory.StockTransfers WITH (UPDLOCK, HOLDLOCK)
        WHERE StockTransferID = @StockTransferID;

        IF @Status IS NULL
            THROW 53006, N'Stock Transfer not found.', 1;

        IF @Status <> 'Draft'
            THROW 53007, N'Lines can only be added to Draft Stock Transfers.', 1;

        IF NOT EXISTS (SELECT 1 FROM md.Products WHERE ProductID = @ProductID AND IsActive = 1)
            THROW 53008, N'Product does not exist or is inactive.', 1;

        IF EXISTS (
            SELECT 1 FROM inventory.StockTransferDetails
            WHERE StockTransferID = @StockTransferID AND ProductID = @ProductID
        )
            THROW 53009, N'Product already exists on this Stock Transfer.', 1;

        INSERT INTO inventory.StockTransferDetails (StockTransferID, ProductID, Quantity)
        VALUES (@StockTransferID, @ProductID, @Quantity);

        SET @StockTransferDetailID = SCOPE_IDENTITY();

        COMMIT TRANSACTION;

        SELECT @StockTransferDetailID AS StockTransferDetailID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 4. inventory.usp_ConfirmStockTransfer (Atomic BR14 + Deadlock-Free Locking)
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE inventory.usp_ConfirmStockTransfer
    @StockTransferID BIGINT,
    @ConfirmedBy     INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @ConfirmedBy AND IsActive = 1)
        THROW 53004, N'Employee (ConfirmedBy) does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @Status VARCHAR(20), @TransferNumber VARCHAR(30),
                @FromWH INT, @ToWH INT, @TransferDate DATE;

        SELECT @Status = Status,
               @TransferNumber = TransferNumber,
               @FromWH = FromWarehouseID,
               @ToWH = ToWarehouseID,
               @TransferDate = TransferDate
        FROM inventory.StockTransfers WITH (UPDLOCK, HOLDLOCK)
        WHERE StockTransferID = @StockTransferID;

        IF @Status IS NULL
            THROW 53006, N'Stock Transfer not found.', 1;

        IF @Status <> 'Draft'
            THROW 53010, N'Stock Transfer cannot be confirmed because it is not in Draft status (BR13).', 1;

        IF NOT EXISTS (SELECT 1 FROM inventory.StockTransferDetails WHERE StockTransferID = @StockTransferID)
            THROW 53011, N'Stock Transfer must have at least one detail line (BR02).', 1;

        -- Ensure destination balance rows exist first
        INSERT INTO inventory.InventoryBalances (WarehouseID, ProductID, QuantityOnHand, QuantityReserved)
        SELECT @ToWH, d.ProductID, 0.000, 0.000
        FROM inventory.StockTransferDetails d
        WHERE d.StockTransferID = @StockTransferID
          AND NOT EXISTS (
              SELECT 1
              FROM inventory.InventoryBalances b WITH (UPDLOCK, HOLDLOCK)
              WHERE b.WarehouseID = @ToWH AND b.ProductID = d.ProductID
          );

        -- Acquire locks in deterministic ascending (WarehouseID, ProductID) order
        -- to eliminate A->B vs B->A transfer deadlocks
        DECLARE @LockedCheck TABLE
        (
            WarehouseID INT NOT NULL,
            ProductID   BIGINT NOT NULL,
            QtyAvail    DECIMAL(18,3) NOT NULL,
            PRIMARY KEY (WarehouseID, ProductID)
        );

        INSERT INTO @LockedCheck (WarehouseID, ProductID, QtyAvail)
        SELECT b.WarehouseID, b.ProductID, b.QuantityAvailable
        FROM inventory.InventoryBalances b WITH (UPDLOCK, HOLDLOCK)
        JOIN inventory.StockTransferDetails d
            ON d.StockTransferID = @StockTransferID AND d.ProductID = b.ProductID
        WHERE b.WarehouseID IN (@FromWH, @ToWH)
        ORDER BY b.WarehouseID, b.ProductID;

        -- Validate Source Warehouse has enough AVAILABLE stock (cannot transfer reserved stock!)
        IF EXISTS (
            SELECT 1
            FROM inventory.StockTransferDetails d
            LEFT JOIN @LockedCheck lc
                ON lc.WarehouseID = @FromWH AND lc.ProductID = d.ProductID
            WHERE d.StockTransferID = @StockTransferID
              AND (lc.QtyAvail IS NULL OR lc.QtyAvail < d.Quantity)
        )
            THROW 53012, N'Insufficient available stock at source warehouse for Stock Transfer (BR05/BR14).', 1;

        -- Decrement Source Warehouse & capture BalanceAfter
        DECLARE @FromOut TABLE (ProductID BIGINT PRIMARY KEY, BalanceAfter DECIMAL(18,3));
        UPDATE b
        SET b.QuantityOnHand = b.QuantityOnHand - d.Quantity,
            b.LastUpdatedAt  = SYSDATETIME()
        OUTPUT inserted.ProductID, inserted.QuantityOnHand
        INTO @FromOut (ProductID, BalanceAfter)
        FROM inventory.InventoryBalances b
        JOIN inventory.StockTransferDetails d
            ON d.StockTransferID = @StockTransferID AND d.ProductID = b.ProductID
        WHERE b.WarehouseID = @FromWH;

        -- Increment Destination Warehouse & capture BalanceAfter
        DECLARE @ToOut TABLE (ProductID BIGINT PRIMARY KEY, BalanceAfter DECIMAL(18,3));
        UPDATE b
        SET b.QuantityOnHand = b.QuantityOnHand + d.Quantity,
            b.LastUpdatedAt  = SYSDATETIME()
        OUTPUT inserted.ProductID, inserted.QuantityOnHand
        INTO @ToOut (ProductID, BalanceAfter)
        FROM inventory.InventoryBalances b
        JOIN inventory.StockTransferDetails d
            ON d.StockTransferID = @StockTransferID AND d.ProductID = b.ProductID
        WHERE b.WarehouseID = @ToWH;

        -- Write paired TRANSFER_OUT and TRANSFER_IN ledger rows
        INSERT INTO inventory.InventoryTransactions
            (TransactionDate, TransactionTimestamp, WarehouseID, ProductID, TransactionType,
             QuantityChange, BalanceAfter, ReferenceType, ReferenceID, ReferenceNumber, CreatedBy, Notes)
        SELECT
            @TransferDate, SYSDATETIME(), @FromWH, d.ProductID, 'TRANSFER_OUT',
            -d.Quantity, fo.BalanceAfter, 'STOCK_TRANSFER', @StockTransferID, @TransferNumber, @ConfirmedBy,
            CONCAT(N'Xuất chuyển kho đến WarehouseID=', @ToWH)
        FROM inventory.StockTransferDetails d
        JOIN @FromOut fo ON fo.ProductID = d.ProductID
        WHERE d.StockTransferID = @StockTransferID
        UNION ALL
        SELECT
            @TransferDate, SYSDATETIME(), @ToWH, d.ProductID, 'TRANSFER_IN',
            d.Quantity, to_out.BalanceAfter, 'STOCK_TRANSFER', @StockTransferID, @TransferNumber, @ConfirmedBy,
            CONCAT(N'Nhập chuyển kho từ WarehouseID=', @FromWH)
        FROM inventory.StockTransferDetails d
        JOIN @ToOut to_out ON to_out.ProductID = d.ProductID
        WHERE d.StockTransferID = @StockTransferID;

        -- Mark Stock Transfer Confirmed
        UPDATE inventory.StockTransfers
        SET Status      = 'Confirmed',
            ConfirmedBy = @ConfirmedBy,
            ConfirmedAt = SYSDATETIME()
        WHERE StockTransferID = @StockTransferID;

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('STOCK_TRANSFER', @StockTransferID, @TransferNumber, @Status, 'Confirmed', @ConfirmedBy, N'Confirmed atomic Stock Transfer');

        COMMIT TRANSACTION;

        SELECT @StockTransferID AS StockTransferID, @TransferNumber AS TransferNumber, 'Confirmed' AS Status;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 5. inventory.usp_CreateStockAdjustment
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE inventory.usp_CreateStockAdjustment
    @WarehouseID       INT,
    @Reason            NVARCHAR(300),
    @CreatedBy         INT,
    @AdjustmentDate    DATE        = NULL,
    @StockAdjustmentID BIGINT      = NULL OUTPUT,
    @AdjustmentNumber  VARCHAR(30) = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @AdjustmentDate = ISNULL(@AdjustmentDate, CAST(SYSDATETIME() AS DATE));

    IF @Reason IS NULL OR LTRIM(RTRIM(@Reason)) = N''
        THROW 53013, N'Reason is mandatory for Stock Adjustments.', 1;

    IF NOT EXISTS (SELECT 1 FROM md.Warehouses WHERE WarehouseID = @WarehouseID AND IsActive = 1)
        THROW 53002, N'Warehouse does not exist or is inactive.', 1;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @CreatedBy AND IsActive = 1)
        THROW 53004, N'Employee does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SeqVal BIGINT = NEXT VALUE FOR inventory.seq_AdjustmentNumber;
        SET @AdjustmentNumber = CONCAT('ADJ-', YEAR(@AdjustmentDate), '-', RIGHT('000000' + CAST(@SeqVal AS VARCHAR(20)), 6));

        INSERT INTO inventory.StockAdjustments
            (AdjustmentNumber, WarehouseID, AdjustmentDate, Reason, Status, CreatedBy)
        VALUES
            (@AdjustmentNumber, @WarehouseID, @AdjustmentDate, @Reason, 'Draft', @CreatedBy);

        SET @StockAdjustmentID = SCOPE_IDENTITY();

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('STOCK_ADJUSTMENT', @StockAdjustmentID, @AdjustmentNumber, NULL, 'Draft', @CreatedBy, @Reason);

        COMMIT TRANSACTION;

        SELECT @StockAdjustmentID AS StockAdjustmentID, @AdjustmentNumber AS AdjustmentNumber, 'Draft' AS Status;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 6. inventory.usp_AddStockAdjustmentDetail
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE inventory.usp_AddStockAdjustmentDetail
    @StockAdjustmentID       BIGINT,
    @ProductID               BIGINT,
    @QuantityDelta           DECIMAL(18,3),
    @Notes                   NVARCHAR(300) = NULL,
    @StockAdjustmentDetailID BIGINT        = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @QuantityDelta IS NULL OR @QuantityDelta = 0
        THROW 53014, N'QuantityDelta must be non-zero (+ increase, - decrease).', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @Status VARCHAR(20);
        SELECT @Status = Status
        FROM inventory.StockAdjustments WITH (UPDLOCK, HOLDLOCK)
        WHERE StockAdjustmentID = @StockAdjustmentID;

        IF @Status IS NULL
            THROW 53015, N'Stock Adjustment not found.', 1;

        IF @Status <> 'Draft'
            THROW 53016, N'Lines can only be added to Draft Stock Adjustments.', 1;

        IF NOT EXISTS (SELECT 1 FROM md.Products WHERE ProductID = @ProductID AND IsActive = 1)
            THROW 53008, N'Product does not exist or is inactive.', 1;

        IF EXISTS (
            SELECT 1 FROM inventory.StockAdjustmentDetails
            WHERE StockAdjustmentID = @StockAdjustmentID AND ProductID = @ProductID
        )
            THROW 53017, N'Product already exists on this Stock Adjustment.', 1;

        INSERT INTO inventory.StockAdjustmentDetails (StockAdjustmentID, ProductID, QuantityDelta, Notes)
        VALUES (@StockAdjustmentID, @ProductID, @QuantityDelta, @Notes);

        SET @StockAdjustmentDetailID = SCOPE_IDENTITY();

        COMMIT TRANSACTION;

        SELECT @StockAdjustmentDetailID AS StockAdjustmentDetailID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 7. inventory.usp_ApproveStockAdjustment
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE inventory.usp_ApproveStockAdjustment
    @StockAdjustmentID BIGINT,
    @ApprovedBy        INT,
    @Decision          VARCHAR(10)   = 'Approve',
    @Reason            NVARCHAR(300) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Decision NOT IN ('Approve', 'Reject')
        THROW 53018, N'Decision must be Approve or Reject.', 1;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @ApprovedBy AND IsActive = 1)
        THROW 53004, N'Approver employee does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @Status VARCHAR(20), @AdjNumber VARCHAR(30);
        SELECT @Status = Status, @AdjNumber = AdjustmentNumber
        FROM inventory.StockAdjustments WITH (UPDLOCK, HOLDLOCK)
        WHERE StockAdjustmentID = @StockAdjustmentID;

        IF @Status IS NULL
            THROW 53015, N'Stock Adjustment not found.', 1;

        IF @Status <> 'Draft'
            THROW 53019, N'Only Draft Stock Adjustments can be approved or rejected.', 1;

        IF @Decision = 'Approve' AND NOT EXISTS (
            SELECT 1 FROM inventory.StockAdjustmentDetails WHERE StockAdjustmentID = @StockAdjustmentID
        )
            THROW 53020, N'Stock Adjustment must have at least one detail line before approval (BR02).', 1;

        DECLARE @NewStatus VARCHAR(20) = CASE WHEN @Decision = 'Approve' THEN 'Approved' ELSE 'Rejected' END;

        UPDATE inventory.StockAdjustments
        SET Status     = @NewStatus,
            ApprovedBy = @ApprovedBy,
            ApprovedAt = SYSDATETIME()
        WHERE StockAdjustmentID = @StockAdjustmentID;

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('STOCK_ADJUSTMENT', @StockAdjustmentID, @AdjNumber, @Status, @NewStatus, @ApprovedBy,
             ISNULL(@Reason, CONCAT(@NewStatus, N' by Manager')));

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 8. inventory.usp_ConfirmStockAdjustment
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE inventory.usp_ConfirmStockAdjustment
    @StockAdjustmentID BIGINT,
    @ConfirmedBy       INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @ConfirmedBy AND IsActive = 1)
        THROW 53004, N'Employee does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @Status VARCHAR(20), @AdjNumber VARCHAR(30), @WarehouseID INT, @AdjDate DATE, @Reason NVARCHAR(300);
        SELECT @Status = Status,
               @AdjNumber = AdjustmentNumber,
               @WarehouseID = WarehouseID,
               @AdjDate = AdjustmentDate,
               @Reason = Reason
        FROM inventory.StockAdjustments WITH (UPDLOCK, HOLDLOCK)
        WHERE StockAdjustmentID = @StockAdjustmentID;

        IF @Status IS NULL
            THROW 53015, N'Stock Adjustment not found.', 1;

        IF @Status <> 'Approved'
            THROW 53021, N'Stock Adjustment must be Approved before confirmation (BR03/BR13).', 1;

        -- Ensure rows exist for positive adjustments
        INSERT INTO inventory.InventoryBalances (WarehouseID, ProductID, QuantityOnHand, QuantityReserved)
        SELECT @WarehouseID, d.ProductID, 0.000, 0.000
        FROM inventory.StockAdjustmentDetails d
        WHERE d.StockAdjustmentID = @StockAdjustmentID
          AND d.QuantityDelta > 0
          AND NOT EXISTS (
              SELECT 1 FROM inventory.InventoryBalances b WITH (UPDLOCK, HOLDLOCK)
              WHERE b.WarehouseID = @WarehouseID AND b.ProductID = d.ProductID
          );

        -- Lock and validate negative deltas do not eat into QuantityReserved (BR05/BR11)
        IF EXISTS (
            SELECT 1
            FROM inventory.StockAdjustmentDetails d
            LEFT JOIN inventory.InventoryBalances b WITH (UPDLOCK, HOLDLOCK)
                ON b.WarehouseID = @WarehouseID AND b.ProductID = d.ProductID
            WHERE d.StockAdjustmentID = @StockAdjustmentID
              AND d.QuantityDelta < 0
              AND (b.ProductID IS NULL OR (b.QuantityAvailable + d.QuantityDelta) < 0)
        )
            THROW 53022, N'Negative adjustment exceeds QuantityAvailable (cannot reduce reserved or below-zero stock).', 1;

        DECLARE @BalOut TABLE (ProductID BIGINT PRIMARY KEY, BalanceAfter DECIMAL(18,3));

        UPDATE b
        SET b.QuantityOnHand = b.QuantityOnHand + d.QuantityDelta,
            b.LastUpdatedAt  = SYSDATETIME()
        OUTPUT inserted.ProductID, inserted.QuantityOnHand
        INTO @BalOut (ProductID, BalanceAfter)
        FROM inventory.InventoryBalances b
        JOIN inventory.StockAdjustmentDetails d
            ON d.StockAdjustmentID = @StockAdjustmentID AND d.ProductID = b.ProductID
        WHERE b.WarehouseID = @WarehouseID;

        INSERT INTO inventory.InventoryTransactions
            (TransactionDate, TransactionTimestamp, WarehouseID, ProductID, TransactionType,
             QuantityChange, BalanceAfter, ReferenceType, ReferenceID, ReferenceNumber, CreatedBy, Notes)
        SELECT
            @AdjDate,
            SYSDATETIME(),
            @WarehouseID,
            d.ProductID,
            CASE WHEN d.QuantityDelta > 0 THEN 'ADJUSTMENT_IN' ELSE 'ADJUSTMENT_OUT' END,
            d.QuantityDelta,
            bo.BalanceAfter,
            'STOCK_ADJUSTMENT',
            @StockAdjustmentID,
            @AdjNumber,
            @ConfirmedBy,
            ISNULL(d.Notes, @Reason)
        FROM inventory.StockAdjustmentDetails d
        JOIN @BalOut bo ON bo.ProductID = d.ProductID
        WHERE d.StockAdjustmentID = @StockAdjustmentID;

        UPDATE inventory.StockAdjustments
        SET Status      = 'Confirmed',
            ConfirmedAt = SYSDATETIME()
        WHERE StockAdjustmentID = @StockAdjustmentID;

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('STOCK_ADJUSTMENT', @StockAdjustmentID, @AdjNumber, @Status, 'Confirmed', @ConfirmedBy, N'Confirmed Stock Adjustment');

        COMMIT TRANSACTION;

        SELECT @StockAdjustmentID AS StockAdjustmentID, @AdjNumber AS AdjustmentNumber, 'Confirmed' AS Status;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 9. inventory.usp_ReconcileInventory
--    Audits InventoryBalances against InventoryTransactions AND open SO reserves
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE inventory.usp_ReconcileInventory
AS
BEGIN
    SET NOCOUNT ON;

    WITH LedgerSum AS
    (
        SELECT WarehouseID, ProductID, SUM(QuantityChange) AS ExpectedOnHand
        FROM inventory.InventoryTransactions
        GROUP BY WarehouseID, ProductID
    ),
    ReserveSum AS
    (
        SELECT so.WarehouseID, sod.ProductID, SUM(sod.QuantityOrdered - sod.QuantityDelivered) AS ExpectedReserved
        FROM sales.SalesOrders so
        JOIN sales.SalesOrderDetails sod ON sod.SalesOrderID = so.SalesOrderID
        WHERE so.Status IN ('Approved', 'PartiallyDelivered')
        GROUP BY so.WarehouseID, sod.ProductID
    ),
    Reconcile AS
    (
        SELECT
            COALESCE(b.WarehouseID, l.WarehouseID, r.WarehouseID) AS WarehouseID,
            COALESCE(b.ProductID,   l.ProductID,   r.ProductID)   AS ProductID,
            ISNULL(b.QuantityOnHand, 0)   AS BalanceOnHand,
            ISNULL(l.ExpectedOnHand, 0)   AS LedgerOnHand,
            ISNULL(b.QuantityReserved, 0) AS BalanceReserved,
            ISNULL(r.ExpectedReserved, 0) AS OpenSOReserved
        FROM inventory.InventoryBalances b
        FULL OUTER JOIN LedgerSum l
            ON l.WarehouseID = b.WarehouseID AND l.ProductID = b.ProductID
        FULL OUTER JOIN ReserveSum r
            ON r.WarehouseID = COALESCE(b.WarehouseID, l.WarehouseID)
           AND r.ProductID   = COALESCE(b.ProductID,   l.ProductID)
    )
    SELECT
        r.WarehouseID,
        w.WarehouseCode,
        r.ProductID,
        p.ProductCode,
        r.BalanceOnHand,
        r.LedgerOnHand,
        r.BalanceOnHand - r.LedgerOnHand AS OnHandDiff,
        r.BalanceReserved,
        r.OpenSOReserved,
        r.BalanceReserved - r.OpenSOReserved AS ReservedDiff
    FROM Reconcile r
    JOIN md.Warehouses w ON w.WarehouseID = r.WarehouseID
    JOIN md.Products p   ON p.ProductID   = r.ProductID
    WHERE r.BalanceOnHand <> r.LedgerOnHand
       OR r.BalanceReserved <> r.OpenSOReserved
    ORDER BY r.WarehouseID, r.ProductID;

    IF @@ROWCOUNT = 0
        PRINT N'[OK] Inventory Reconciliation Passed: 0 discrepancies across OnHand and Reserved.';
END;
GO

PRINT N'[OK] Created 9 Inventory Stored Procedures.';
GO
