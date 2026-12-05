/*
  Schema:      inventory (6 tables)
  Tables:      InventoryBalances, InventoryTransactions (PARTITIONED),
               StockTransfers, StockTransferDetails,
               StockAdjustments, StockAdjustmentDetails
  Prerequisite: database/06_Partitioning/01_Create_Partition_Function_And_Scheme.sql
*/

USE MiniERP;
GO

-- 20. inventory.InventoryBalances
CREATE TABLE inventory.InventoryBalances
(
    WarehouseID       INT           NOT NULL,
    ProductID         BIGINT        NOT NULL,
    QuantityOnHand    DECIMAL(18,3) NOT NULL CONSTRAINT DF_InvBal_OnHand DEFAULT (0),
    QuantityReserved  DECIMAL(18,3) NOT NULL CONSTRAINT DF_InvBal_Reserved DEFAULT (0),
    QuantityAvailable AS (QuantityOnHand - QuantityReserved) PERSISTED,
    LastUpdatedAt     DATETIME2(3)  NOT NULL CONSTRAINT DF_InvBal_LastUpdated DEFAULT (SYSDATETIME()),

    CONSTRAINT PK_InventoryBalances PRIMARY KEY CLUSTERED (WarehouseID, ProductID),
    CONSTRAINT CK_InvBal_OnHand CHECK (QuantityOnHand >= 0),
    CONSTRAINT CK_InvBal_Reserved CHECK (QuantityReserved >= 0 AND QuantityReserved <= QuantityOnHand)
);
GO

-- 21. inventory.InventoryTransactions (PARTITIONED by TransactionDate)
CREATE TABLE inventory.InventoryTransactions
(
    InventoryTransactionID BIGINT IDENTITY(1,1) NOT NULL,
    TransactionDate        DATE                 NOT NULL CONSTRAINT DF_InvTxn_TxnDate DEFAULT (CAST(SYSDATETIME() AS DATE)),
    TransactionTimestamp   DATETIME2(3)         NOT NULL CONSTRAINT DF_InvTxn_TxnTimestamp DEFAULT (SYSDATETIME()),
    WarehouseID            INT                  NOT NULL,
    ProductID              BIGINT               NOT NULL,
    TransactionType        VARCHAR(20)          NOT NULL,
    QuantityChange         DECIMAL(18,3)        NOT NULL,
    BalanceAfter           DECIMAL(18,3)        NOT NULL,
    ReferenceType          VARCHAR(30)          NOT NULL,
    ReferenceID            BIGINT               NOT NULL,
    ReferenceNumber        VARCHAR(30)          NOT NULL,
    CreatedBy              INT                  NOT NULL,
    Notes                  NVARCHAR(300)        NULL,

    -- Composite PK required to align Clustered Index with Partition Scheme
    CONSTRAINT PK_InventoryTransactions PRIMARY KEY CLUSTERED (InventoryTransactionID, TransactionDate),
    CONSTRAINT CK_InvTxn_Type CHECK (TransactionType IN ('RECEIPT','ISSUE','TRANSFER_OUT','TRANSFER_IN','ADJUSTMENT_IN','ADJUSTMENT_OUT')),
    CONSTRAINT CK_InvTxn_QtyChange CHECK (QuantityChange <> 0),
    CONSTRAINT CK_InvTxn_BalanceAfter CHECK (BalanceAfter >= 0),
    CONSTRAINT CK_InvTxn_RefType CHECK (ReferenceType IN ('GOODS_RECEIPT','DELIVERY','STOCK_TRANSFER','STOCK_ADJUSTMENT'))
) ON ps_InventoryTransactions_Date(TransactionDate);
GO

-- 22. inventory.StockTransfers
CREATE TABLE inventory.StockTransfers
(
    StockTransferID BIGINT IDENTITY(1,1) NOT NULL,
    TransferNumber  VARCHAR(30)          NOT NULL,
    FromWarehouseID INT                  NOT NULL,
    ToWarehouseID   INT                  NOT NULL,
    TransferDate    DATE                 NOT NULL CONSTRAINT DF_StockTrf_Date DEFAULT (CAST(SYSDATETIME() AS DATE)),
    Status          VARCHAR(20)          NOT NULL CONSTRAINT DF_StockTrf_Status DEFAULT ('Draft'),
    Notes           NVARCHAR(500)        NULL,
    CreatedBy       INT                  NOT NULL,
    CreatedAt       DATETIME2(3)         NOT NULL CONSTRAINT DF_StockTrf_CreatedAt DEFAULT (SYSDATETIME()),
    ConfirmedBy     INT                  NULL,
    ConfirmedAt     DATETIME2(3)         NULL,

    CONSTRAINT PK_StockTransfers PRIMARY KEY CLUSTERED (StockTransferID),
    CONSTRAINT UQ_StockTransfers_TransferNumber UNIQUE (TransferNumber),
    CONSTRAINT CK_StockTransfers_DiffWarehouses CHECK (FromWarehouseID <> ToWarehouseID),
    CONSTRAINT CK_StockTransfers_Status CHECK (Status IN ('Draft','Confirmed','Cancelled'))
);
GO

-- 23. inventory.StockTransferDetails
CREATE TABLE inventory.StockTransferDetails
(
    StockTransferDetailID BIGINT IDENTITY(1,1) NOT NULL,
    StockTransferID       BIGINT               NOT NULL,
    ProductID             BIGINT               NOT NULL,
    Quantity              DECIMAL(18,3)        NOT NULL,

    CONSTRAINT PK_StockTransferDetails PRIMARY KEY CLUSTERED (StockTransferDetailID),
    CONSTRAINT UQ_StockTrfDet_Trf_Prod UNIQUE (StockTransferID, ProductID),
    CONSTRAINT CK_StockTrfDet_Qty CHECK (Quantity > 0)
);
GO

-- 24. inventory.StockAdjustments
CREATE TABLE inventory.StockAdjustments
(
    StockAdjustmentID BIGINT IDENTITY(1,1) NOT NULL,
    AdjustmentNumber  VARCHAR(30)          NOT NULL,
    WarehouseID       INT                  NOT NULL,
    AdjustmentDate    DATE                 NOT NULL CONSTRAINT DF_StockAdj_Date DEFAULT (CAST(SYSDATETIME() AS DATE)),
    Reason            NVARCHAR(300)        NOT NULL,
    Status            VARCHAR(20)          NOT NULL CONSTRAINT DF_StockAdj_Status DEFAULT ('Draft'),
    CreatedBy         INT                  NOT NULL,
    CreatedAt         DATETIME2(3)         NOT NULL CONSTRAINT DF_StockAdj_CreatedAt DEFAULT (SYSDATETIME()),
    ApprovedBy        INT                  NULL,
    ApprovedAt        DATETIME2(3)         NULL,
    ConfirmedAt       DATETIME2(3)         NULL,

    CONSTRAINT PK_StockAdjustments PRIMARY KEY CLUSTERED (StockAdjustmentID),
    CONSTRAINT UQ_StockAdjustments_AdjNumber UNIQUE (AdjustmentNumber),
    CONSTRAINT CK_StockAdjustments_Status CHECK (Status IN ('Draft','Approved','Confirmed','Rejected','Cancelled'))
);
GO

-- 25. inventory.StockAdjustmentDetails
CREATE TABLE inventory.StockAdjustmentDetails
(
    StockAdjustmentDetailID BIGINT IDENTITY(1,1) NOT NULL,
    StockAdjustmentID       BIGINT               NOT NULL,
    ProductID               BIGINT               NOT NULL,
    QuantityDelta           DECIMAL(18,3)        NOT NULL,
    Notes                   NVARCHAR(300)        NULL,

    CONSTRAINT PK_StockAdjustmentDetails PRIMARY KEY CLUSTERED (StockAdjustmentDetailID),
    CONSTRAINT UQ_StockAdjDet_Adj_Prod UNIQUE (StockAdjustmentID, ProductID),
    CONSTRAINT CK_StockAdjDet_QtyDelta CHECK (QuantityDelta <> 0)
);
GO

