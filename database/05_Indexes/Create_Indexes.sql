/*==============================================================================
  File:        database/05_Indexes/01_Create_Indexes.sql
  Project:     Mini ERP SQL Server 2022 (Lean Edition)
  Stage:       Stage 6 - Indexing & Performance Tuning
  Description: Creates 4 high-impact, workload-driven Nonclustered Indexes
               (Covering, Filtered, and Partition-Aligned) without over-indexing.
==============================================================================*/

USE MiniERP;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 1. Covering Index: Tra cứu lịch sử đơn bán theo Khách hàng & Ngày (giảm Key Lookup)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_SalesOrders_Customer_OrderDate'
      AND object_id = OBJECT_ID(N'sales.SalesOrders')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_SalesOrders_Customer_OrderDate
    ON sales.SalesOrders (CustomerID, OrderDate DESC)
    INCLUDE (SONumber, Status, TotalAmount, WarehouseID);
    PRINT N'[OK] Created IX_SalesOrders_Customer_OrderDate (Covering Index).';
END
GO

-- 2. Filtered Index: Tối ưu báo cáo Công nợ Phải thu & Tuổi nợ AR (chỉ đánh index hóa đơn còn nợ)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_SalesInvoices_OpenAR'
      AND object_id = OBJECT_ID(N'sales.SalesInvoices')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_SalesInvoices_OpenAR
    ON sales.SalesInvoices (CustomerID, DueDate)
    INCLUDE (InvoiceNumber, InvoiceDate, TotalAmount, PaidAmount, PaymentStatus)
    WHERE DocumentStatus = 'Posted' AND PaymentStatus <> 'Paid';
    PRINT N'[OK] Created IX_SalesInvoices_OpenAR (Filtered Index).';
END
GO

-- 3. Filtered Index: Tối ưu báo cáo Công nợ Phải trả & Tuổi nợ AP
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_SupplierInvoices_OpenAP'
      AND object_id = OBJECT_ID(N'purchasing.SupplierInvoices')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_SupplierInvoices_OpenAP
    ON purchasing.SupplierInvoices (SupplierID, DueDate)
    INCLUDE (InvoiceNumber, InvoiceDate, TotalAmount, PaidAmount, PaymentStatus)
    WHERE DocumentStatus = 'Posted' AND PaymentStatus <> 'Paid';
    PRINT N'[OK] Created IX_SupplierInvoices_OpenAP (Filtered Index).';
END
GO

-- 4. Partition-Aligned Nonclustered Index trên bảng Partitioned inventory.InventoryTransactions
--    Hỗ trợ truy vấn thẻ kho theo (WarehouseID, ProductID, TransactionDate) + Partition Elimination
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_InvTxn_WH_Prod_Date'
      AND object_id = OBJECT_ID(N'inventory.InventoryTransactions')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_InvTxn_WH_Prod_Date
    ON inventory.InventoryTransactions (WarehouseID, ProductID, TransactionDate)
    INCLUDE (TransactionType, QuantityChange, BalanceAfter, ReferenceNumber)
    ON ps_InventoryTransactions_Date(TransactionDate);
    PRINT N'[OK] Created IX_InvTxn_WH_Prod_Date (Partition-Aligned Covering Index).';
END
GO