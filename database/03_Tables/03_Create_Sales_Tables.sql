/*
  Schema:      sales (6 tables)
  Tables:      SalesOrders, SalesOrderDetails, Deliveries, DeliveryDetails,
               SalesInvoices, SalesInvoiceDetails
*/

USE MiniERP;
GO

-- 14. sales.SalesOrders
CREATE TABLE sales.SalesOrders
(
    SalesOrderID  BIGINT IDENTITY(1,1) NOT NULL,
    SONumber      VARCHAR(30)          NOT NULL,
    CustomerID    BIGINT               NOT NULL,
    WarehouseID   INT                  NOT NULL,
    OrderDate     DATE                 NOT NULL CONSTRAINT DF_SO_OrderDate DEFAULT (CAST(SYSDATETIME() AS DATE)),
    RequestedDate DATE                 NULL,
    Status        VARCHAR(30)          NOT NULL CONSTRAINT DF_SO_Status DEFAULT ('Draft'),
    TotalAmount   DECIMAL(18,2)        NOT NULL CONSTRAINT DF_SO_TotalAmount DEFAULT (0),
    Notes         NVARCHAR(500)        NULL,
    CreatedBy     INT                  NOT NULL,
    CreatedAt     DATETIME2(3)         NOT NULL CONSTRAINT DF_SO_CreatedAt DEFAULT (SYSDATETIME()),
    ApprovedBy    INT                  NULL,
    ApprovedAt    DATETIME2(3)         NULL,

    CONSTRAINT PK_SalesOrders PRIMARY KEY CLUSTERED (SalesOrderID),
    CONSTRAINT UQ_SalesOrders_SONumber UNIQUE (SONumber),
    CONSTRAINT CK_SalesOrders_RequestedDate CHECK (RequestedDate IS NULL OR RequestedDate >= OrderDate),
    CONSTRAINT CK_SalesOrders_Status CHECK (Status IN ('Draft','Submitted','Approved','Rejected','PartiallyDelivered','Completed','Cancelled')),
    CONSTRAINT CK_SalesOrders_TotalAmount CHECK (TotalAmount >= 0)
);
GO

-- 15. sales.SalesOrderDetails
CREATE TABLE sales.SalesOrderDetails
(
    SalesOrderDetailID BIGINT IDENTITY(1,1) NOT NULL,
    SalesOrderID       BIGINT               NOT NULL,
    ProductID          BIGINT               NOT NULL,
    QuantityOrdered    DECIMAL(18,3)        NOT NULL,
    QuantityDelivered  DECIMAL(18,3)        NOT NULL CONSTRAINT DF_SODetails_QtyDelivered DEFAULT (0),
    UnitPrice          DECIMAL(18,2)        NOT NULL,
    DiscountPercent    DECIMAL(5,2)         NOT NULL CONSTRAINT DF_SODetails_Discount DEFAULT (0),
    LineTotal          AS CAST(ROUND(QuantityOrdered * UnitPrice * (1.0 - DiscountPercent / 100.0), 2) AS DECIMAL(18,2)) PERSISTED,

    CONSTRAINT PK_SalesOrderDetails PRIMARY KEY CLUSTERED (SalesOrderDetailID),
    CONSTRAINT UQ_SODetails_SO_Product UNIQUE (SalesOrderID, ProductID),
    CONSTRAINT CK_SODetails_QtyOrdered CHECK (QuantityOrdered > 0),
    CONSTRAINT CK_SODetails_QtyDelivered CHECK (QuantityDelivered >= 0 AND QuantityDelivered <= QuantityOrdered),
    CONSTRAINT CK_SODetails_UnitPrice CHECK (UnitPrice >= 0),
    CONSTRAINT CK_SODetails_Discount CHECK (DiscountPercent >= 0 AND DiscountPercent <= 100)
);
GO

-- 16. sales.Deliveries
CREATE TABLE sales.Deliveries
(
    DeliveryID     BIGINT IDENTITY(1,1) NOT NULL,
    DeliveryNumber VARCHAR(30)          NOT NULL,
    SalesOrderID   BIGINT               NOT NULL,
    WarehouseID    INT                  NOT NULL,
    DeliveryDate   DATE                 NOT NULL CONSTRAINT DF_Del_DeliveryDate DEFAULT (CAST(SYSDATETIME() AS DATE)),
    Status         VARCHAR(20)          NOT NULL CONSTRAINT DF_Del_Status DEFAULT ('Draft'),
    Notes          NVARCHAR(500)        NULL,
    DeliveredBy    INT                  NOT NULL,
    CreatedAt      DATETIME2(3)         NOT NULL CONSTRAINT DF_Del_CreatedAt DEFAULT (SYSDATETIME()),
    ConfirmedBy    INT                  NULL,
    ConfirmedAt    DATETIME2(3)         NULL,

    CONSTRAINT PK_Deliveries PRIMARY KEY CLUSTERED (DeliveryID),
    CONSTRAINT UQ_Deliveries_DeliveryNumber UNIQUE (DeliveryNumber),
    CONSTRAINT CK_Deliveries_Status CHECK (Status IN ('Draft','Confirmed','Cancelled'))
);
GO

-- 17. sales.DeliveryDetails
CREATE TABLE sales.DeliveryDetails
(
    DeliveryDetailID   BIGINT IDENTITY(1,1) NOT NULL,
    DeliveryID         BIGINT               NOT NULL,
    SalesOrderDetailID BIGINT               NOT NULL,
    ProductID          BIGINT               NOT NULL,
    QuantityDelivered  DECIMAL(18,3)        NOT NULL,

    CONSTRAINT PK_DeliveryDetails PRIMARY KEY CLUSTERED (DeliveryDetailID),
    CONSTRAINT UQ_DelDetails_Del_SODetail UNIQUE (DeliveryID, SalesOrderDetailID),
    CONSTRAINT CK_DelDetails_QtyDelivered CHECK (QuantityDelivered > 0)
);
GO

-- 18. sales.SalesInvoices
CREATE TABLE sales.SalesInvoices
(
    SalesInvoiceID BIGINT IDENTITY(1,1) NOT NULL,
    InvoiceNumber  VARCHAR(30)          NOT NULL,
    CustomerID     BIGINT               NOT NULL,
    DeliveryID     BIGINT               NOT NULL,
    InvoiceDate    DATE                 NOT NULL CONSTRAINT DF_SalesInv_InvoiceDate DEFAULT (CAST(SYSDATETIME() AS DATE)),
    DueDate        DATE                 NOT NULL,
    DocumentStatus VARCHAR(20)          NOT NULL CONSTRAINT DF_SalesInv_DocStatus DEFAULT ('Draft'),
    PaymentStatus  VARCHAR(20)          NOT NULL CONSTRAINT DF_SalesInv_PayStatus DEFAULT ('Unpaid'),
    TotalAmount    DECIMAL(18,2)        NOT NULL CONSTRAINT DF_SalesInv_TotalAmount DEFAULT (0),
    PaidAmount     DECIMAL(18,2)        NOT NULL CONSTRAINT DF_SalesInv_PaidAmount DEFAULT (0),
    Notes          NVARCHAR(500)        NULL,
    CreatedBy      INT                  NOT NULL,
    CreatedAt      DATETIME2(3)         NOT NULL CONSTRAINT DF_SalesInv_CreatedAt DEFAULT (SYSDATETIME()),
    PostedBy       INT                  NULL,
    PostedAt       DATETIME2(3)         NULL,

    CONSTRAINT PK_SalesInvoices PRIMARY KEY CLUSTERED (SalesInvoiceID),
    CONSTRAINT UQ_SalesInvoices_InvoiceNumber UNIQUE (InvoiceNumber),
    CONSTRAINT UQ_SalesInvoices_DeliveryID UNIQUE (DeliveryID),
    CONSTRAINT CK_SalesInvoices_DueDate CHECK (DueDate >= InvoiceDate),
    CONSTRAINT CK_SalesInvoices_DocStatus CHECK (DocumentStatus IN ('Draft','Posted','Cancelled')),
    CONSTRAINT CK_SalesInvoices_PayStatus CHECK (PaymentStatus IN ('Unpaid','PartiallyPaid','Paid')),
    CONSTRAINT CK_SalesInvoices_TotalAmount CHECK (TotalAmount >= 0),
    CONSTRAINT CK_SalesInvoices_PaidAmount CHECK (PaidAmount >= 0 AND PaidAmount <= TotalAmount)
);
GO

-- 19. sales.SalesInvoiceDetails
CREATE TABLE sales.SalesInvoiceDetails
(
    SalesInvoiceDetailID BIGINT IDENTITY(1,1) NOT NULL,
    SalesInvoiceID       BIGINT               NOT NULL,
    DeliveryDetailID     BIGINT               NOT NULL,
    ProductID            BIGINT               NOT NULL,
    Quantity             DECIMAL(18,3)        NOT NULL,
    UnitPrice            DECIMAL(18,2)        NOT NULL,
    DiscountPercent      DECIMAL(5,2)         NOT NULL CONSTRAINT DF_SalesInvDet_Discount DEFAULT (0),
    LineTotal            AS CAST(ROUND(Quantity * UnitPrice * (1.0 - DiscountPercent / 100.0), 2) AS DECIMAL(18,2)) PERSISTED,

    CONSTRAINT PK_SalesInvoiceDetails PRIMARY KEY CLUSTERED (SalesInvoiceDetailID),
    CONSTRAINT UQ_SalesInvDet_Inv_DelDet UNIQUE (SalesInvoiceID, DeliveryDetailID),
    CONSTRAINT CK_SalesInvDet_Qty CHECK (Quantity > 0),
    CONSTRAINT CK_SalesInvDet_UnitPrice CHECK (UnitPrice >= 0),
    CONSTRAINT CK_SalesInvDet_Discount CHECK (DiscountPercent >= 0 AND DiscountPercent <= 100)
);
GO

