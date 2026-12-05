/*==============================================================================
  Schema:      audit (2 tables)
  Tables:      AuditLogs, DocumentStatusHistory
==============================================================================*/

USE MiniERP;
GO

-- 33. audit.AuditLogs
CREATE TABLE audit.AuditLogs
(
    AuditLogID  BIGINT IDENTITY(1,1) NOT NULL,
    EventTime   DATETIME2(3)         NOT NULL CONSTRAINT DF_AuditLogs_EventTime DEFAULT (SYSDATETIME()),
    SchemaName  VARCHAR(50)          NOT NULL,
    TableName   VARCHAR(100)         NOT NULL,
    ActionType  VARCHAR(20)          NOT NULL,
    RecordKey   VARCHAR(100)         NOT NULL,
    OldValues   NVARCHAR(MAX)        NULL,
    NewValues   NVARCHAR(MAX)        NULL,
    PerformedBy NVARCHAR(128)        NOT NULL CONSTRAINT DF_AuditLogs_PerformedBy DEFAULT (SUSER_SNAME()),
    HostName    NVARCHAR(128)        NULL     CONSTRAINT DF_AuditLogs_HostName DEFAULT (HOST_NAME()),

    CONSTRAINT PK_AuditLogs PRIMARY KEY CLUSTERED (AuditLogID),
    CONSTRAINT CK_AuditLogs_ActionType CHECK (ActionType IN ('INSERT','UPDATE','DELETE'))
);
GO

-- 34. audit.DocumentStatusHistory
CREATE TABLE audit.DocumentStatusHistory
(
    HistoryID      BIGINT IDENTITY(1,1) NOT NULL,
    DocumentType   VARCHAR(30)          NOT NULL,
    DocumentID     BIGINT               NOT NULL,
    DocumentNumber VARCHAR(30)          NOT NULL,
    OldStatus      VARCHAR(30)          NULL,
    NewStatus      VARCHAR(30)          NOT NULL,
    ChangedBy      INT                  NOT NULL,
    ChangedAt      DATETIME2(3)         NOT NULL CONSTRAINT DF_DocHist_ChangedAt DEFAULT (SYSDATETIME()),
    Reason         NVARCHAR(300)        NULL,

    CONSTRAINT PK_DocumentStatusHistory PRIMARY KEY CLUSTERED (HistoryID),
    CONSTRAINT CK_DocHist_DocumentType CHECK (DocumentType IN (
        'PO','GR','SUPPLIER_INV',
        'SO','DELIVERY','SALES_INV',
        'STOCK_TRANSFER','STOCK_ADJUSTMENT',
        'CUST_RECEIPT','SUPP_PAYMENT'
    ))
);
GO

