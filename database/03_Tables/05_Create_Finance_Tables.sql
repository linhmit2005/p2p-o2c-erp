/*==============================================================================
  Schema:      finance (4 tables)
  Tables:      CustomerReceipts, CustomerReceiptAllocations,
               SupplierPayments, SupplierPaymentAllocations
==============================================================================*/

USE MiniERP;
GO

-- 26. finance.CustomerReceipts
CREATE TABLE finance.CustomerReceipts
(
    CustomerReceiptID BIGINT IDENTITY(1,1) NOT NULL,
    ReceiptNumber     VARCHAR(30)          NOT NULL,
    CustomerID        BIGINT               NOT NULL,
    ReceiptDate       DATE                 NOT NULL CONSTRAINT DF_CustRec_Date DEFAULT (CAST(SYSDATETIME() AS DATE)),
    PaymentMethod     VARCHAR(30)          NOT NULL,
    Amount            DECIMAL(18,2)        NOT NULL,
    AllocatedAmount   DECIMAL(18,2)        NOT NULL CONSTRAINT DF_CustRec_Allocated DEFAULT (0),
    Status            VARCHAR(20)          NOT NULL CONSTRAINT DF_CustRec_Status DEFAULT ('Posted'),
    ReferenceNo       VARCHAR(50)          NULL,
    Notes             NVARCHAR(500)        NULL,
    CreatedBy         INT                  NOT NULL,
    CreatedAt         DATETIME2(3)         NOT NULL CONSTRAINT DF_CustRec_CreatedAt DEFAULT (SYSDATETIME()),

    CONSTRAINT PK_CustomerReceipts PRIMARY KEY CLUSTERED (CustomerReceiptID),
    CONSTRAINT UQ_CustomerReceipts_ReceiptNumber UNIQUE (ReceiptNumber),
    CONSTRAINT CK_CustomerReceipts_PaymentMethod CHECK (PaymentMethod IN ('Cash','BankTransfer','Card','Other')),
    CONSTRAINT CK_CustomerReceipts_Amount CHECK (Amount > 0),
    CONSTRAINT CK_CustomerReceipts_Allocated CHECK (AllocatedAmount >= 0 AND AllocatedAmount <= Amount),
    CONSTRAINT CK_CustomerReceipts_Status CHECK (Status IN ('Posted','Cancelled'))
);
GO

-- 27. finance.CustomerReceiptAllocations
CREATE TABLE finance.CustomerReceiptAllocations
(
    AllocationID      BIGINT IDENTITY(1,1) NOT NULL,
    CustomerReceiptID BIGINT               NOT NULL,
    SalesInvoiceID    BIGINT               NOT NULL,
    AllocatedAmount   DECIMAL(18,2)        NOT NULL,
    AllocatedAt       DATETIME2(3)         NOT NULL CONSTRAINT DF_CustAlloc_At DEFAULT (SYSDATETIME()),
    AllocatedBy       INT                  NOT NULL,

    CONSTRAINT PK_CustomerReceiptAllocations PRIMARY KEY CLUSTERED (AllocationID),
    CONSTRAINT UQ_CustAlloc_Receipt_Invoice UNIQUE (CustomerReceiptID, SalesInvoiceID),
    CONSTRAINT CK_CustAlloc_Amount CHECK (AllocatedAmount > 0)
);
GO

-- 28. finance.SupplierPayments
CREATE TABLE finance.SupplierPayments
(
    SupplierPaymentID BIGINT IDENTITY(1,1) NOT NULL,
    PaymentNumber     VARCHAR(30)          NOT NULL,
    SupplierID        BIGINT               NOT NULL,
    PaymentDate       DATE                 NOT NULL CONSTRAINT DF_SuppPay_Date DEFAULT (CAST(SYSDATETIME() AS DATE)),
    PaymentMethod     VARCHAR(30)          NOT NULL,
    Amount            DECIMAL(18,2)        NOT NULL,
    AllocatedAmount   DECIMAL(18,2)        NOT NULL CONSTRAINT DF_SuppPay_Allocated DEFAULT (0),
    Status            VARCHAR(20)          NOT NULL CONSTRAINT DF_SuppPay_Status DEFAULT ('Posted'),
    ReferenceNo       VARCHAR(50)          NULL,
    Notes             NVARCHAR(500)        NULL,
    CreatedBy         INT                  NOT NULL,
    CreatedAt         DATETIME2(3)         NOT NULL CONSTRAINT DF_SuppPay_CreatedAt DEFAULT (SYSDATETIME()),

    CONSTRAINT PK_SupplierPayments PRIMARY KEY CLUSTERED (SupplierPaymentID),
    CONSTRAINT UQ_SupplierPayments_PaymentNumber UNIQUE (PaymentNumber),
    CONSTRAINT CK_SupplierPayments_PaymentMethod CHECK (PaymentMethod IN ('Cash','BankTransfer','Card','Other')),
    CONSTRAINT CK_SupplierPayments_Amount CHECK (Amount > 0),
    CONSTRAINT CK_SupplierPayments_Allocated CHECK (AllocatedAmount >= 0 AND AllocatedAmount <= Amount),
    CONSTRAINT CK_SupplierPayments_Status CHECK (Status IN ('Posted','Cancelled'))
);
GO

-- 29. finance.SupplierPaymentAllocations
CREATE TABLE finance.SupplierPaymentAllocations
(
    AllocationID      BIGINT IDENTITY(1,1) NOT NULL,
    SupplierPaymentID BIGINT               NOT NULL,
    SupplierInvoiceID BIGINT               NOT NULL,
    AllocatedAmount   DECIMAL(18,2)        NOT NULL,
    AllocatedAt       DATETIME2(3)         NOT NULL CONSTRAINT DF_SuppAlloc_At DEFAULT (SYSDATETIME()),
    AllocatedBy       INT                  NOT NULL,

    CONSTRAINT PK_SupplierPaymentAllocations PRIMARY KEY CLUSTERED (AllocationID),
    CONSTRAINT UQ_SuppAlloc_Payment_Invoice UNIQUE (SupplierPaymentID, SupplierInvoiceID),
    CONSTRAINT CK_SuppAlloc_Amount CHECK (AllocatedAmount > 0)
);
GO

