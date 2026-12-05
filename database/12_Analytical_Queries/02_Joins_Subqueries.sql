/*==============================================================================
  File:        database/12_Analytical_Queries/02_Joins_Subqueries.sql
  Group B:     JOIN, NOT EXISTS & Anti-Join Edge Cases (3 Queries)
==============================================================================*/

USE MiniERP;
GO

-- B01: Đơn bán đã duyệt (Approved) nhưng chưa có giao hàng Confirmed (Seed catch: SO-2026-000011)
SELECT so.SONumber, so.OrderDate, c.CustomerName, so.TotalAmount, so.Status
FROM sales.SalesOrders so
JOIN md.Customers c ON c.CustomerID = so.CustomerID
WHERE so.Status = 'Approved'
  AND NOT EXISTS (
      SELECT 1 FROM sales.Deliveries d
      WHERE d.SalesOrderID = so.SalesOrderID AND d.Status = 'Confirmed'
  )
ORDER BY so.OrderDate;
GO

-- B02: Sản phẩm đang kinh doanh nhưng chưa từng phát sinh bán (Seed catch: NET-FW-FORTI40)
SELECT p.ProductCode, p.ProductName, c.CategoryName, p.ListPrice
FROM md.Products p
JOIN md.Categories c ON c.CategoryID = p.CategoryID
WHERE p.IsActive = 1
  AND NOT EXISTS (
      SELECT 1
      FROM sales.SalesInvoiceDetails d
      JOIN sales.SalesInvoices si ON si.SalesInvoiceID = d.SalesInvoiceID
      WHERE d.ProductID = p.ProductID AND si.DocumentStatus = 'Posted'
  )
ORDER BY p.ProductCode;
GO

-- B03: Khách hàng chưa phát sinh đơn hàng trong năm 2026 (Seed catch: CUST-008)
SELECT c.CustomerCode, c.CustomerName, c.Phone, c.Email
FROM md.Customers c
WHERE c.IsActive = 1
  AND NOT EXISTS (
      SELECT 1 FROM sales.SalesOrders so
      WHERE so.CustomerID = c.CustomerID
        AND so.Status <> 'Cancelled'
        AND so.OrderDate >= '2026-01-01' AND so.OrderDate < '2027-01-01'
  )
ORDER BY c.CustomerCode;
GO
