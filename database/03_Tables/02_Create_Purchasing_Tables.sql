/*
  Schema:      purchasing (6 tables)
  Tables:      PurchaseOrders, PurchaseOrderDetails, GoodsReceipts,
               GoodsReceiptDetails, SupplierInvoices, SupplierInvoiceDetails
*/

USE MiniERP;
GO

-- 8. purchasing.PurchaseOrders
CREATE TABLE purchasing.PurchaseOrders
(
    PurchaseOrderID BIGINT IDENTITY(1,1) NOT NULL,
    PONumber        VARCHAR(30)          NOT NULL,
    SupplierID      BIGINT               NOT NULL,
    WarehouseID     INT                  NOT NULL,
    OrderDate       DATE                 NOT NULL CONSTRAINT DF_PO_OrderDate DEFAULT (CAST(SYSDATETIME() AS DATE)),
    ExpectedDate    DATE                 NULL,
    Status          VARCHAR(30)          NOT NULL CONSTRAINT DF_PO_Status DEFAULT ('Draft'),
    TotalAmount     DECIMAL(18,2)        NOT NULL CONSTRAINT DF_PO_TotalAmount DEFAULT (0),
    Notes           NVARCHAR(500)        NULL,
    CreatedBy       INT                  NOT NULL,
    CreatedAt       DATETIME2(3)         NOT NULL CONSTRAINT DF_PO_CreatedAt DEFAULT (SYSDATETIME()),
    ApprovedBy      INT                  NULL,
    ApprovedAt      DATETIME2(3)         NULL,

    CONSTRAINT PK_PurchaseOrders PRIMARY KEY CLUSTERED (PurchaseOrderID),
    CONSTRAINT UQ_PurchaseOrders_PONumber UNIQUE (PONumber),
    CONSTRAINT CK_PurchaseOrders_ExpectedDate CHECK (ExpectedDate IS NULL OR ExpectedDate >= OrderDate),
    CONSTRAINT CK_PurchaseOrders_Status CHECK (Status IN ('Draft','Submitted','Approved','Rejected','PartiallyReceived','Completed','Cancelled')),
    CONSTRAINT CK_PurchaseOrders_TotalAmount CHECK (TotalAmount >= 0)
);
GO

-- 9. purchasing.PurchaseOrderDetails
CREATE TABLE purchasing.PurchaseOrderDetails
(
    PurchaseOrderDetailID BIGINT IDENTITY(1,1) NOT NULL,
    PurchaseOrderID       BIGINT               NOT NULL,
    ProductID             BIGINT               NOT NULL,
    QuantityOrdered       DECIMAL(18,3)        NOT NULL,
    QuantityReceived      DECIMAL(18,3)        NOT NULL CONSTRAINT DF_PODetails_QtyReceived DEFAULT (0),
    UnitPrice             DECIMAL(18,2)        NOT NULL,
    DiscountPercent       DECIMAL(5,2)         NOT NULL CONSTRAINT DF_PODetails_Discount DEFAULT (0),
    LineTotal             AS CAST(ROUND(QuantityOrdered * UnitPrice * (1.0 - DiscountPercent / 100.0), 2) AS DECIMAL(18,2)) PERSISTED,

    CONSTRAINT PK_PurchaseOrderDetails PRIMARY KEY CLUSTERED (PurchaseOrderDetailID),
    CONSTRAINT UQ_PODetails_PO_Product UNIQUE (PurchaseOrderID, ProductID),
    CONSTRAINT CK_PODetails_QtyOrdered CHECK (QuantityOrdered > 0),
    CONSTRAINT CK_PODetails_QtyReceived CHECK (QuantityReceived >= 0 AND QuantityReceived <= QuantityOrdered),
    CONSTRAINT CK_PODetails_UnitPrice CHECK (UnitPrice >= 0),
    CONSTRAINT CK_PODetails_Discount CHECK (DiscountPercent >= 0 AND DiscountPercent <= 100)
);
GO

-- 10. purchasing.GoodsReceipts
CREATE TABLE purchasing.GoodsReceipts
(
    GoodsReceiptID  BIGINT IDENTITY(1,1) NOT NULL,
    GRNumber        VARCHAR(30)          NOT NULL,
    PurchaseOrderID BIGINT               NOT NULL,
    WarehouseID     INT                  NOT NULL,
    ReceiptDate     DATE                 NOT NULL CONSTRAINT DF_GR_ReceiptDate DEFAULT (CAST(SYSDATETIME() AS DATE)),
    Status          VARCHAR(20)          NOT NULL CONSTRAINT DF_GR_Status DEFAULT ('Draft'),
    Notes           NVARCHAR(500)        NULL,
    ReceivedBy      INT                  NOT NULL,
    CreatedAt       DATETIME2(3)         NOT NULL CONSTRAINT DF_GR_CreatedAt DEFAULT (SYSDATETIME()),
    ConfirmedBy     INT                  NULL,
    ConfirmedAt     DATETIME2(3)         NULL,

    CONSTRAINT PK_GoodsReceipts PRIMARY KEY CLUSTERED (GoodsReceiptID),
    CONSTRAINT UQ_GoodsReceipts_GRNumber UNIQUE (GRNumber),
    CONSTRAINT CK_GoodsReceipts_Status CHECK (Status IN ('Draft','Confirmed','Cancelled'))
);
GO

-- 11. purchasing.GoodsReceiptDetails
CREATE TABLE purchasing.GoodsReceiptDetails
(
    GoodsReceiptDetailID  BIGINT IDENTITY(1,1) NOT NULL,
    GoodsReceiptID        BIGINT               NOT NULL,
    PurchaseOrderDetailID BIGINT               NOT NULL,
    ProductID             BIGINT               NOT NULL,
    QuantityReceived      DECIMAL(18,3)        NOT NULL,

    CONSTRAINT PK_GoodsReceiptDetails PRIMARY KEY CLUSTERED (GoodsReceiptDetailID),
    CONSTRAINT UQ_GRDetails_GR_PODetail UNIQUE (GoodsReceiptID, PurchaseOrderDetailID),
    CONSTRAINT CK_GRDetails_QtyReceived CHECK (QuantityReceived > 0)
);
GO

-- 12. purchasing.SupplierInvoices
CREATE TABLE purchasing.SupplierInvoices
(
    SupplierInvoiceID BIGINT IDENTITY(1,1) NOT NULL,
    InvoiceNumber     VARCHAR(30)          NOT NULL,
    SupplierID        BIGINT               NOT NULL,
    GoodsReceiptID    BIGINT               NOT NULL,
    InvoiceDate       DATE                 NOT NULL CONSTRAINT DF_SuppInv_InvoiceDate DEFAULT (CAST(SYSDATETIME() AS DATE)),
    DueDate           DATE                 NOT NULL,
    DocumentStatus    VARCHAR(20)          NOT NULL CONSTRAINT DF_SuppInv_DocStatus DEFAULT ('Draft'),
    PaymentStatus     VARCHAR(20)          NOT NULL CONSTRAINT DF_SuppInv_PayStatus DEFAULT ('Unpaid'),
    TotalAmount       DECIMAL(18,2)        NOT NULL CONSTRAINT DF_SuppInv_TotalAmount DEFAULT (0),
    PaidAmount        DECIMAL(18,2)        NOT NULL CONSTRAINT DF_SuppInv_PaidAmount DEFAULT (0),
    Notes             NVARCHAR(500)        NULL,
    CreatedBy         INT                  NOT NULL,
    CreatedAt         DATETIME2(3)         NOT NULL CONSTRAINT DF_SuppInv_CreatedAt DEFAULT (SYSDATETIME()),
    PostedBy          INT                  NULL,
    PostedAt          DATETIME2(3)         NULL,

    CONSTRAINT PK_SupplierInvoices PRIMARY KEY CLUSTERED (SupplierInvoiceID),
    CONSTRAINT UQ_SupplierInvoices_InvoiceNumber UNIQUE (InvoiceNumber),
    CONSTRAINT UQ_SupplierInvoices_GoodsReceiptID UNIQUE (GoodsReceiptID),
    CONSTRAINT CK_SupplierInvoices_DueDate CHECK (DueDate >= InvoiceDate),
    CONSTRAINT CK_SupplierInvoices_DocStatus CHECK (DocumentStatus IN ('Draft','Posted','Cancelled')),
    CONSTRAINT CK_SupplierInvoices_PayStatus CHECK (PaymentStatus IN ('Unpaid','PartiallyPaid','Paid')),
    CONSTRAINT CK_SupplierInvoices_TotalAmount CHECK (TotalAmount >= 0),
    CONSTRAINT CK_SupplierInvoices_PaidAmount CHECK (PaidAmount >= 0 AND PaidAmount <= TotalAmount)
);
GO

-- 13. purchasing.SupplierInvoiceDetails
CREATE TABLE purchasing.SupplierInvoiceDetails
(
    SupplierInvoiceDetailID BIGINT IDENTITY(1,1) NOT NULL,
    SupplierInvoiceID       BIGINT               NOT NULL,
    GoodsReceiptDetailID    BIGINT               NOT NULL,
    ProductID               BIGINT               NOT NULL,
    Quantity                DECIMAL(18,3)        NOT NULL,
    UnitPrice               DECIMAL(18,2)        NOT NULL,
    DiscountPercent         DECIMAL(5,2)         NOT NULL CONSTRAINT DF_SuppInvDet_Discount DEFAULT (0),
    LineTotal               AS CAST(ROUND(Quantity * UnitPrice * (1.0 - DiscountPercent / 100.0), 2) AS DECIMAL(18,2)) PERSISTED,

    CONSTRAINT PK_SupplierInvoiceDetails PRIMARY KEY CLUSTERED (SupplierInvoiceDetailID),
    CONSTRAINT UQ_SuppInvDet_Inv_GRDet UNIQUE (SupplierInvoiceID, GoodsReceiptDetailID),
    CONSTRAINT CK_SuppInvDet_Qty CHECK (Quantity > 0),
    CONSTRAINT CK_SuppInvDet_UnitPrice CHECK (UnitPrice >= 0),
    CONSTRAINT CK_SuppInvDet_Discount CHECK (DiscountPercent >= 0 AND DiscountPercent <= 100)
);
GO


