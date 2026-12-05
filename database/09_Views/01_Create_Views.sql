/*==============================================================================
  File:        database/09_Views/01_Create_Views.sql
  Project:     Mini ERP SQL Server 2022 (Lean Edition)
  Stage:       Stage 5 - Core Operational Views (5 Views, 1 per domain)
    1. inventory.vw_InventorySummary
    2. sales.vw_SalesOrderSummary
    3. purchasing.vw_PurchaseOrderSummary
    4. finance.vw_CustomerOutstanding
    5. finance.vw_SupplierOutstanding
  Note: Dropped vw_MonthlySales (covered directly by Analytical Queries).
==============================================================================*/

USE MiniERP;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

DROP VIEW IF EXISTS sales.vw_MonthlySales;
GO

-- 1. inventory.vw_InventorySummary (Grain: WarehouseID, ProductID)
CREATE OR ALTER VIEW inventory.vw_InventorySummary
AS
SELECT
    w.WarehouseID,
    w.WarehouseCode,
    w.WarehouseName,
    p.ProductID,
    p.ProductCode,
    p.ProductName,
    c.CategoryName,
    u.UnitName,
    b.QuantityOnHand,
    b.QuantityReserved,
    b.QuantityAvailable,
    p.ReorderLevel,
    CASE WHEN b.QuantityAvailable < p.ReorderLevel THEN 1 ELSE 0 END AS IsBelowReorderLevel,
    CAST(b.QuantityOnHand * p.StandardCost AS DECIMAL(18,2))         AS EstimatedStockValue,
    b.LastUpdatedAt
FROM inventory.InventoryBalances b
JOIN md.Warehouses w ON w.WarehouseID = b.WarehouseID
JOIN md.Products p   ON p.ProductID   = b.ProductID
JOIN md.Categories c ON c.CategoryID  = p.CategoryID
JOIN md.Units u      ON u.UnitID      = p.UnitID;
GO

-- 2. sales.vw_SalesOrderSummary (Grain: SalesOrderID, zero fan-out)
CREATE OR ALTER VIEW sales.vw_SalesOrderSummary
AS
WITH LineAgg AS
(
    SELECT SalesOrderID,
           COUNT(*)                                  AS LineCount,
           SUM(QuantityOrdered)                      AS TotalQtyOrdered,
           SUM(QuantityDelivered)                    AS TotalQtyDelivered,
           SUM(QuantityOrdered - QuantityDelivered)  AS TotalQtyRemaining
    FROM sales.SalesOrderDetails
    GROUP BY SalesOrderID
)
SELECT
    so.SalesOrderID, so.SONumber, so.OrderDate, so.RequestedDate,
    c.CustomerCode, c.CustomerName, w.WarehouseCode, so.Status,
    ISNULL(la.LineCount, 0)         AS LineCount,
    ISNULL(la.TotalQtyOrdered, 0)   AS TotalQtyOrdered,
    ISNULL(la.TotalQtyDelivered, 0) AS TotalQtyDelivered,
    ISNULL(la.TotalQtyRemaining, 0) AS TotalQtyRemaining,
    so.TotalAmount
FROM sales.SalesOrders so
JOIN md.Customers c  ON c.CustomerID   = so.CustomerID
JOIN md.Warehouses w ON w.WarehouseID  = so.WarehouseID
LEFT JOIN LineAgg la ON la.SalesOrderID = so.SalesOrderID;
GO

-- 3. purchasing.vw_PurchaseOrderSummary (Grain: PurchaseOrderID, zero fan-out)
CREATE OR ALTER VIEW purchasing.vw_PurchaseOrderSummary
AS
WITH LineAgg AS
(
    SELECT PurchaseOrderID,
           COUNT(*)                                AS LineCount,
           SUM(QuantityOrdered)                    AS TotalQtyOrdered,
           SUM(QuantityReceived)                   AS TotalQtyReceived,
           SUM(QuantityOrdered - QuantityReceived) AS TotalQtyRemaining
    FROM purchasing.PurchaseOrderDetails
    GROUP BY PurchaseOrderID
)
SELECT
    po.PurchaseOrderID, po.PONumber, po.OrderDate, po.ExpectedDate,
    s.SupplierCode, s.SupplierName, w.WarehouseCode, po.Status,
    ISNULL(la.LineCount, 0)         AS LineCount,
    ISNULL(la.TotalQtyOrdered, 0)   AS TotalQtyOrdered,
    ISNULL(la.TotalQtyReceived, 0)  AS TotalQtyReceived,
    ISNULL(la.TotalQtyRemaining, 0) AS TotalQtyRemaining,
    po.TotalAmount
FROM purchasing.PurchaseOrders po
JOIN md.Suppliers s  ON s.SupplierID    = po.SupplierID
JOIN md.Warehouses w ON w.WarehouseID   = po.WarehouseID
LEFT JOIN LineAgg la ON la.PurchaseOrderID = po.PurchaseOrderID;
GO

-- 4. finance.vw_CustomerOutstanding (Grain: CustomerID, Posted invoices only)
CREATE OR ALTER VIEW finance.vw_CustomerOutstanding
AS
SELECT
    c.CustomerID, c.CustomerCode, c.CustomerName, c.PaymentTermDays,
    COUNT(si.SalesInvoiceID)                                          AS PostedInvoiceCount,
    ISNULL(SUM(si.TotalAmount), 0.00)                                 AS TotalInvoiced,
    ISNULL(SUM(si.PaidAmount), 0.00)                                  AS TotalCollected,
    ISNULL(SUM(si.TotalAmount - si.PaidAmount), 0.00)                 AS TotalOutstanding,
    MIN(CASE WHEN si.TotalAmount > si.PaidAmount THEN si.DueDate END) AS EarliestOpenDueDate
FROM md.Customers c
LEFT JOIN sales.SalesInvoices si
    ON si.CustomerID = c.CustomerID AND si.DocumentStatus = 'Posted'
GROUP BY c.CustomerID, c.CustomerCode, c.CustomerName, c.PaymentTermDays;
GO

-- 5. finance.vw_SupplierOutstanding (Grain: SupplierID, Posted invoices only)
CREATE OR ALTER VIEW finance.vw_SupplierOutstanding
AS
SELECT
    s.SupplierID, s.SupplierCode, s.SupplierName, s.PaymentTermDays,
    COUNT(si.SupplierInvoiceID)                                       AS PostedInvoiceCount,
    ISNULL(SUM(si.TotalAmount), 0.00)                                 AS TotalInvoiced,
    ISNULL(SUM(si.PaidAmount), 0.00)                                  AS TotalPaid,
    ISNULL(SUM(si.TotalAmount - si.PaidAmount), 0.00)                 AS TotalPayable,
    MIN(CASE WHEN si.TotalAmount > si.PaidAmount THEN si.DueDate END) AS EarliestOpenDueDate
FROM md.Suppliers s
LEFT JOIN purchasing.SupplierInvoices si
    ON si.SupplierID = s.SupplierID AND si.DocumentStatus = 'Posted'
GROUP BY s.SupplierID, s.SupplierCode, s.SupplierName, s.PaymentTermDays;
GO

PRINT N'[OK] Created 5 core Views.';
GO
