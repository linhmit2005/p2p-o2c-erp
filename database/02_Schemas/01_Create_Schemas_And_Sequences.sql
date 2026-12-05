
/*  Description: Create 7 domain schemas and 10 concurrency-safe SEQUENCE objects
  for business document numbering (avoiding MAX()+1 race conditions).
*/

USE MiniERP;
GO

-- 1. CREATE SCHEMAS (7)

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'md')         EXEC(N'CREATE SCHEMA md');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'purchasing') EXEC(N'CREATE SCHEMA purchasing');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'sales')      EXEC(N'CREATE SCHEMA sales');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'inventory')  EXEC(N'CREATE SCHEMA inventory');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'finance')    EXEC(N'CREATE SCHEMA finance');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'security')   EXEC(N'CREATE SCHEMA security');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'audit')      EXEC(N'CREATE SCHEMA audit');
GO

-- 2. CREATE SEQUENCES (10)
-- Format used by Stored Procedures: e.g. 'PO-2026-' + RIGHT('000000' + CAST(NEXT VALUE FOR ... AS VARCHAR(20)), 6)

IF OBJECT_ID(N'purchasing.seq_PONumber', N'SO') IS NULL
    CREATE SEQUENCE purchasing.seq_PONumber AS BIGINT START WITH 1 INCREMENT BY 1 CACHE 50;

IF OBJECT_ID(N'purchasing.seq_GRNumber', N'SO') IS NULL
    CREATE SEQUENCE purchasing.seq_GRNumber AS BIGINT START WITH 1 INCREMENT BY 1 CACHE 50;

IF OBJECT_ID(N'purchasing.seq_SupplierInvoiceNumber', N'SO') IS NULL
    CREATE SEQUENCE purchasing.seq_SupplierInvoiceNumber AS BIGINT START WITH 1 INCREMENT BY 1 CACHE 50;

IF OBJECT_ID(N'sales.seq_SONumber', N'SO') IS NULL
    CREATE SEQUENCE sales.seq_SONumber AS BIGINT START WITH 1 INCREMENT BY 1 CACHE 50;

IF OBJECT_ID(N'sales.seq_DeliveryNumber', N'SO') IS NULL
    CREATE SEQUENCE sales.seq_DeliveryNumber AS BIGINT START WITH 1 INCREMENT BY 1 CACHE 50;

IF OBJECT_ID(N'sales.seq_SalesInvoiceNumber', N'SO') IS NULL
    CREATE SEQUENCE sales.seq_SalesInvoiceNumber AS BIGINT START WITH 1 INCREMENT BY 1 CACHE 50;

IF OBJECT_ID(N'inventory.seq_TransferNumber', N'SO') IS NULL
    CREATE SEQUENCE inventory.seq_TransferNumber AS BIGINT START WITH 1 INCREMENT BY 1 CACHE 50;

IF OBJECT_ID(N'inventory.seq_AdjustmentNumber', N'SO') IS NULL
    CREATE SEQUENCE inventory.seq_AdjustmentNumber AS BIGINT START WITH 1 INCREMENT BY 1 CACHE 50;

IF OBJECT_ID(N'finance.seq_CustomerReceiptNumber', N'SO') IS NULL
    CREATE SEQUENCE finance.seq_CustomerReceiptNumber AS BIGINT START WITH 1 INCREMENT BY 1 CACHE 50;

IF OBJECT_ID(N'finance.seq_SupplierPaymentNumber', N'SO') IS NULL
    CREATE SEQUENCE finance.seq_SupplierPaymentNumber AS BIGINT START WITH 1 INCREMENT BY 1 CACHE 50;
GO

