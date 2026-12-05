/*==============================================================================
  Procedures:
    1. finance.usp_RecordCustomerReceipt
    2. finance.usp_AllocateCustomerReceipt    (Locks Receipt & Invoice; enforces BR08)
    3. finance.usp_RecordSupplierPayment
    4. finance.usp_AllocateSupplierPayment    (Locks Payment & Invoice; enforces BR08)
    5. finance.usp_GetCustomerOutstanding
    6. finance.usp_GetSupplierOutstanding
  Error Codes: 54001 - 54099
==============================================================================*/

USE MiniERP;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

--------------------------------------------------------------------------------
-- 1. finance.usp_RecordCustomerReceipt
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE finance.usp_RecordCustomerReceipt
    @CustomerID        BIGINT,
    @Amount            DECIMAL(18,2),
    @PaymentMethod     VARCHAR(30),
    @CreatedBy         INT,
    @ReceiptDate       DATE          = NULL,
    @ReferenceNo       VARCHAR(50)   = NULL,
    @Notes             NVARCHAR(500) = NULL,
    @CustomerReceiptID BIGINT        = NULL OUTPUT,
    @ReceiptNumber     VARCHAR(30)   = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @ReceiptDate = ISNULL(@ReceiptDate, CAST(SYSDATETIME() AS DATE));

    IF @Amount IS NULL OR @Amount <= 0
        THROW 54001, N'Receipt amount must be greater than 0.', 1;

    IF @PaymentMethod NOT IN ('Cash', 'BankTransfer', 'Card', 'Other')
        THROW 54002, N'Invalid PaymentMethod.', 1;

    IF NOT EXISTS (SELECT 1 FROM md.Customers WHERE CustomerID = @CustomerID AND IsActive = 1)
        THROW 54003, N'Customer does not exist or is inactive.', 1;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @CreatedBy AND IsActive = 1)
        THROW 54004, N'Employee does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SeqVal BIGINT = NEXT VALUE FOR finance.seq_CustomerReceiptNumber;
        SET @ReceiptNumber = CONCAT('CR-', YEAR(@ReceiptDate), '-', RIGHT('000000' + CAST(@SeqVal AS VARCHAR(20)), 6));

        INSERT INTO finance.CustomerReceipts
            (ReceiptNumber, CustomerID, ReceiptDate, PaymentMethod, Amount, AllocatedAmount, Status, ReferenceNo, Notes, CreatedBy)
        VALUES
            (@ReceiptNumber, @CustomerID, @ReceiptDate, @PaymentMethod, @Amount, 0.00, 'Posted', @ReferenceNo, @Notes, @CreatedBy);

        SET @CustomerReceiptID = SCOPE_IDENTITY();

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('CUST_RECEIPT', @CustomerReceiptID, @ReceiptNumber, NULL, 'Posted', @CreatedBy, N'Recorded Customer Receipt');

        COMMIT TRANSACTION;

        SELECT @CustomerReceiptID AS CustomerReceiptID, @ReceiptNumber AS ReceiptNumber, @Amount AS Amount;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 2. finance.usp_AllocateCustomerReceipt (Concurrency-Safe AR Allocation - BR08)
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE finance.usp_AllocateCustomerReceipt
    @CustomerReceiptID BIGINT,
    @SalesInvoiceID    BIGINT,
    @AllocatedAmount   DECIMAL(18,2),
    @AllocatedBy       INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @AllocatedAmount IS NULL OR @AllocatedAmount <= 0
        THROW 54005, N'AllocatedAmount must be greater than 0.', 1;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @AllocatedBy AND IsActive = 1)
        THROW 54004, N'Employee (AllocatedBy) does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1. Lock CustomerReceipt row
        DECLARE @RecCustID BIGINT, @RecStatus VARCHAR(20), @RecAmt DECIMAL(18,2), @RecAlloc DECIMAL(18,2);
        SELECT @RecCustID = CustomerID,
               @RecStatus = Status,
               @RecAmt    = Amount,
               @RecAlloc  = AllocatedAmount
        FROM finance.CustomerReceipts WITH (UPDLOCK, HOLDLOCK)
        WHERE CustomerReceiptID = @CustomerReceiptID;

        IF @RecCustID IS NULL
            THROW 54006, N'Customer Receipt not found.', 1;

        IF @RecStatus <> 'Posted'
            THROW 54007, N'Customer Receipt must be in Posted status.', 1;

        -- 2. Lock SalesInvoice row
        DECLARE @InvCustID BIGINT, @InvDocStatus VARCHAR(20), @InvTotal DECIMAL(18,2), @InvPaid DECIMAL(18,2);
        SELECT @InvCustID    = CustomerID,
               @InvDocStatus = DocumentStatus,
               @InvTotal     = TotalAmount,
               @InvPaid      = PaidAmount
        FROM sales.SalesInvoices WITH (UPDLOCK, HOLDLOCK)
        WHERE SalesInvoiceID = @SalesInvoiceID;

        IF @InvCustID IS NULL
            THROW 54008, N'Sales Invoice not found.', 1;

        IF @InvDocStatus <> 'Posted'
            THROW 54009, N'Can only allocate payments to Posted Sales Invoices.', 1;

        -- 3. Validate matching Customer
        IF @RecCustID <> @InvCustID
            THROW 54010, N'Customer Receipt and Sales Invoice belong to different customers.', 1;

        -- 4. Validate unallocated receipt funds & remaining invoice balance (BR08)
        IF (@RecAlloc + @AllocatedAmount) > @RecAmt
            THROW 54011, N'Allocation exceeds unallocated balance of Customer Receipt (BR08).', 1;

        IF (@InvPaid + @AllocatedAmount) > @InvTotal
            THROW 54012, N'Allocation exceeds remaining outstanding balance of Sales Invoice (BR08).', 1;

        -- 5. Insert Allocation (or prevent duplicate pair)
        IF EXISTS (
            SELECT 1 FROM finance.CustomerReceiptAllocations
            WHERE CustomerReceiptID = @CustomerReceiptID AND SalesInvoiceID = @SalesInvoiceID
        )
            THROW 54013, N'This Receipt has already been allocated to this Sales Invoice.', 1;

        INSERT INTO finance.CustomerReceiptAllocations
            (CustomerReceiptID, SalesInvoiceID, AllocatedAmount, AllocatedBy)
        VALUES
            (@CustomerReceiptID, @SalesInvoiceID, @AllocatedAmount, @AllocatedBy);

        -- 6. Update Receipt AllocatedAmount
        UPDATE finance.CustomerReceipts
        SET AllocatedAmount = AllocatedAmount + @AllocatedAmount
        WHERE CustomerReceiptID = @CustomerReceiptID;

        -- 7. Update SalesInvoice PaidAmount & PaymentStatus
        DECLARE @NewPaid DECIMAL(18,2) = @InvPaid + @AllocatedAmount;
        DECLARE @NewPayStatus VARCHAR(20) = CASE WHEN @NewPaid >= @InvTotal THEN 'Paid' ELSE 'PartiallyPaid' END;

        UPDATE sales.SalesInvoices
        SET PaidAmount    = @NewPaid,
            PaymentStatus = @NewPayStatus
        WHERE SalesInvoiceID = @SalesInvoiceID;

        COMMIT TRANSACTION;

        SELECT
            @SalesInvoiceID           AS SalesInvoiceID,
            @InvTotal                 AS InvoiceTotal,
            @NewPaid                  AS TotalPaid,
            (@InvTotal - @NewPaid)    AS RemainingOutstanding,
            @NewPayStatus             AS PaymentStatus;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 3. finance.usp_RecordSupplierPayment
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE finance.usp_RecordSupplierPayment
    @SupplierID        BIGINT,
    @Amount            DECIMAL(18,2),
    @PaymentMethod     VARCHAR(30),
    @CreatedBy         INT,
    @PaymentDate       DATE          = NULL,
    @ReferenceNo       VARCHAR(50)   = NULL,
    @Notes             NVARCHAR(500) = NULL,
    @SupplierPaymentID BIGINT        = NULL OUTPUT,
    @PaymentNumber     VARCHAR(30)   = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @PaymentDate = ISNULL(@PaymentDate, CAST(SYSDATETIME() AS DATE));

    IF @Amount IS NULL OR @Amount <= 0
        THROW 54014, N'Payment amount must be greater than 0.', 1;

    IF @PaymentMethod NOT IN ('Cash', 'BankTransfer', 'Card', 'Other')
        THROW 54002, N'Invalid PaymentMethod.', 1;

    IF NOT EXISTS (SELECT 1 FROM md.Suppliers WHERE SupplierID = @SupplierID AND IsActive = 1)
        THROW 54015, N'Supplier does not exist or is inactive.', 1;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @CreatedBy AND IsActive = 1)
        THROW 54004, N'Employee does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SeqVal BIGINT = NEXT VALUE FOR finance.seq_SupplierPaymentNumber;
        SET @PaymentNumber = CONCAT('SP-', YEAR(@PaymentDate), '-', RIGHT('000000' + CAST(@SeqVal AS VARCHAR(20)), 6));

        INSERT INTO finance.SupplierPayments
            (PaymentNumber, SupplierID, PaymentDate, PaymentMethod, Amount, AllocatedAmount, Status, ReferenceNo, Notes, CreatedBy)
        VALUES
            (@PaymentNumber, @SupplierID, @PaymentDate, @PaymentMethod, @Amount, 0.00, 'Posted', @ReferenceNo, @Notes, @CreatedBy);

        SET @SupplierPaymentID = SCOPE_IDENTITY();

        INSERT INTO audit.DocumentStatusHistory
            (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, Reason)
        VALUES
            ('SUPP_PAYMENT', @SupplierPaymentID, @PaymentNumber, NULL, 'Posted', @CreatedBy, N'Recorded Supplier Payment');

        COMMIT TRANSACTION;

        SELECT @SupplierPaymentID AS SupplierPaymentID, @PaymentNumber AS PaymentNumber, @Amount AS Amount;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 4. finance.usp_AllocateSupplierPayment (Concurrency-Safe AP Allocation - BR08)
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE finance.usp_AllocateSupplierPayment
    @SupplierPaymentID BIGINT,
    @SupplierInvoiceID BIGINT,
    @AllocatedAmount   DECIMAL(18,2),
    @AllocatedBy       INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @AllocatedAmount IS NULL OR @AllocatedAmount <= 0
        THROW 54005, N'AllocatedAmount must be greater than 0.', 1;

    IF NOT EXISTS (SELECT 1 FROM md.Employees WHERE EmployeeID = @AllocatedBy AND IsActive = 1)
        THROW 54004, N'Employee (AllocatedBy) does not exist or is inactive.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @PaySupID BIGINT, @PayStatus VARCHAR(20), @PayAmt DECIMAL(18,2), @PayAlloc DECIMAL(18,2);
        SELECT @PaySupID  = SupplierID,
               @PayStatus = Status,
               @PayAmt    = Amount,
               @PayAlloc  = AllocatedAmount
        FROM finance.SupplierPayments WITH (UPDLOCK, HOLDLOCK)
        WHERE SupplierPaymentID = @SupplierPaymentID;

        IF @PaySupID IS NULL
            THROW 54016, N'Supplier Payment not found.', 1;

        IF @PayStatus <> 'Posted'
            THROW 54017, N'Supplier Payment must be in Posted status.', 1;

        DECLARE @InvSupID BIGINT, @InvDocStatus VARCHAR(20), @InvTotal DECIMAL(18,2), @InvPaid DECIMAL(18,2);
        SELECT @InvSupID     = SupplierID,
               @InvDocStatus = DocumentStatus,
               @InvTotal     = TotalAmount,
               @InvPaid      = PaidAmount
        FROM purchasing.SupplierInvoices WITH (UPDLOCK, HOLDLOCK)
        WHERE SupplierInvoiceID = @SupplierInvoiceID;

        IF @InvSupID IS NULL
            THROW 54018, N'Supplier Invoice not found.', 1;

        IF @InvDocStatus <> 'Posted'
            THROW 54019, N'Can only allocate payments to Posted Supplier Invoices.', 1;

        IF @PaySupID <> @InvSupID
            THROW 54020, N'Supplier Payment and Supplier Invoice belong to different suppliers.', 1;

        IF (@PayAlloc + @AllocatedAmount) > @PayAmt
            THROW 54021, N'Allocation exceeds unallocated balance of Supplier Payment (BR08).', 1;

        IF (@InvPaid + @AllocatedAmount) > @InvTotal
            THROW 54022, N'Allocation exceeds remaining payable balance of Supplier Invoice (BR08).', 1;

        IF EXISTS (
            SELECT 1 FROM finance.SupplierPaymentAllocations
            WHERE SupplierPaymentID = @SupplierPaymentID AND SupplierInvoiceID = @SupplierInvoiceID
        )
            THROW 54023, N'This Payment has already been allocated to this Supplier Invoice.', 1;

        INSERT INTO finance.SupplierPaymentAllocations
            (SupplierPaymentID, SupplierInvoiceID, AllocatedAmount, AllocatedBy)
        VALUES
            (@SupplierPaymentID, @SupplierInvoiceID, @AllocatedAmount, @AllocatedBy);

        UPDATE finance.SupplierPayments
        SET AllocatedAmount = AllocatedAmount + @AllocatedAmount
        WHERE SupplierPaymentID = @SupplierPaymentID;

        DECLARE @NewPaid DECIMAL(18,2) = @InvPaid + @AllocatedAmount;
        DECLARE @NewPayStatus VARCHAR(20) = CASE WHEN @NewPaid >= @InvTotal THEN 'Paid' ELSE 'PartiallyPaid' END;

        UPDATE purchasing.SupplierInvoices
        SET PaidAmount    = @NewPaid,
            PaymentStatus = @NewPayStatus
        WHERE SupplierInvoiceID = @SupplierInvoiceID;

        COMMIT TRANSACTION;

        SELECT
            @SupplierInvoiceID        AS SupplierInvoiceID,
            @InvTotal                 AS InvoiceTotal,
            @NewPaid                  AS TotalPaid,
            (@InvTotal - @NewPaid)    AS RemainingPayable,
            @NewPayStatus             AS PaymentStatus;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

--------------------------------------------------------------------------------
-- 5. finance.usp_GetCustomerOutstanding
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE finance.usp_GetCustomerOutstanding
    @CustomerID BIGINT = NULL,
    @AsOfDate   DATE   = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @AsOfDate = ISNULL(@AsOfDate, CAST(SYSDATETIME() AS DATE));

    SELECT
        c.CustomerID,
        c.CustomerCode,
        c.CustomerName,
        si.SalesInvoiceID,
        si.InvoiceNumber,
        si.InvoiceDate,
        si.DueDate,
        si.TotalAmount,
        si.PaidAmount,
        (si.TotalAmount - si.PaidAmount) AS OutstandingAmount,
        si.PaymentStatus,
        CASE
            WHEN (si.TotalAmount - si.PaidAmount) = 0 THEN 0
            WHEN @AsOfDate <= si.DueDate THEN 0
            ELSE DATEDIFF(DAY, si.DueDate, @AsOfDate)
        END AS DaysOverdue
    FROM sales.SalesInvoices si
    JOIN md.Customers c ON c.CustomerID = si.CustomerID
    WHERE si.DocumentStatus = 'Posted'
      AND (si.TotalAmount - si.PaidAmount) > 0
      AND (@CustomerID IS NULL OR si.CustomerID = @CustomerID)
    ORDER BY si.DueDate, si.SalesInvoiceID;
END;
GO

--------------------------------------------------------------------------------
-- 6. finance.usp_GetSupplierOutstanding
--------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE finance.usp_GetSupplierOutstanding
    @SupplierID BIGINT = NULL,
    @AsOfDate   DATE   = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @AsOfDate = ISNULL(@AsOfDate, CAST(SYSDATETIME() AS DATE));

    SELECT
        s.SupplierID,
        s.SupplierCode,
        s.SupplierName,
        si.SupplierInvoiceID,
        si.InvoiceNumber,
        si.InvoiceDate,
        si.DueDate,
        si.TotalAmount,
        si.PaidAmount,
        (si.TotalAmount - si.PaidAmount) AS OutstandingPayable,
        si.PaymentStatus,
        CASE
            WHEN (si.TotalAmount - si.PaidAmount) = 0 THEN 0
            WHEN @AsOfDate <= si.DueDate THEN 0
            ELSE DATEDIFF(DAY, si.DueDate, @AsOfDate)
        END AS DaysOverdue
    FROM purchasing.SupplierInvoices si
    JOIN md.Suppliers s ON s.SupplierID = si.SupplierID
    WHERE si.DocumentStatus = 'Posted'
      AND (si.TotalAmount - si.PaidAmount) > 0
      AND (@SupplierID IS NULL OR si.SupplierID = @SupplierID)
    ORDER BY si.DueDate, si.SupplierInvoiceID;
END;
GO

PRINT N'[OK] Created 6 Finance Stored Procedures.';
GO
