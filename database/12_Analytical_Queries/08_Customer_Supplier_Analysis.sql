/*==============================================================================
  File:        database/12_Analytical_Queries/08_Customer_Supplier_Analysis.sql
  Group E-4:   Customer Retention (New vs Returning) & Supplier Fulfillment (2 Queries)
==============================================================================*/

USE MiniERP;
GO

-- CS01: Khách hàng Mới vs Khách hàng Quay lại theo tháng (2026)
WITH FirstBuy AS (
    SELECT CustomerID, DATEFROMPARTS(YEAR(MIN(InvoiceDate)), MONTH(MIN(InvoiceDate)), 1) AS FirstMonth
    FROM sales.SalesInvoices WHERE DocumentStatus = 'Posted'
    GROUP BY CustomerID
),
MonthlyActivity AS (
    SELECT DISTINCT DATEFROMPARTS(YEAR(si.InvoiceDate), MONTH(si.InvoiceDate), 1) AS ActMonth,
                    si.CustomerID, fb.FirstMonth
    FROM sales.SalesInvoices si
    JOIN FirstBuy fb ON fb.CustomerID = si.CustomerID
    WHERE si.DocumentStatus = 'Posted'
)
SELECT YEAR(ActMonth) AS SalesYear, MONTH(ActMonth) AS SalesMonth,
       COUNT(CustomerID) AS ActiveCustomers,
       SUM(CASE WHEN ActMonth = FirstMonth THEN 1 ELSE 0 END) AS NewCustomers,
       SUM(CASE WHEN ActMonth > FirstMonth THEN 1 ELSE 0 END) AS ReturningCustomers
FROM MonthlyActivity
GROUP BY ActMonth
ORDER BY SalesYear, SalesMonth;
GO

-- CS02: Đánh giá Nhà cung cấp (Số PO hợp lệ, PO còn mở & Tỷ lệ giao hàng đủ)
WITH POStats AS (
    SELECT po.PurchaseOrderID, po.SupplierID, po.Status, po.TotalAmount,
           SUM(pod.QuantityOrdered) AS QtyOrdered, SUM(pod.QuantityReceived) AS QtyReceived
    FROM purchasing.PurchaseOrders po
    JOIN purchasing.PurchaseOrderDetails pod ON pod.PurchaseOrderID = po.PurchaseOrderID
    WHERE po.Status IN ('Approved', 'PartiallyReceived', 'Completed')
    GROUP BY po.PurchaseOrderID, po.SupplierID, po.Status, po.TotalAmount
)
SELECT s.SupplierCode, s.SupplierName,
       COUNT(p.PurchaseOrderID)                                                    AS ValidPOCount,
       SUM(CASE WHEN p.Status IN ('Approved','PartiallyReceived') THEN 1 ELSE 0 END) AS OpenPOCount,
       ISNULL(SUM(p.TotalAmount), 0.00)                                            AS TotalPOValue,
       CAST(100.0 * ISNULL(SUM(p.QtyReceived), 0) / NULLIF(SUM(p.QtyOrdered), 0) AS DECIMAL(5,2)) AS ReceiveRatePct
FROM md.Suppliers s
LEFT JOIN POStats p ON p.SupplierID = s.SupplierID
GROUP BY s.SupplierID, s.SupplierCode, s.SupplierName
ORDER BY TotalPOValue DESC;
GO
