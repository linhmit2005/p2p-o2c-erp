/*==============================================================================
  File:        database/12_Analytical_Queries/04_Window_Functions.sql
  Group D:     Window Functions — ROW_NUMBER, Running Total, Pareto Share (3 Queries)
==============================================================================*/

USE MiniERP;
GO

-- D01: Lấy đơn bán gần nhất của mỗi khách hàng (ROW_NUMBER + tie-breaker SalesOrderID DESC)
WITH RankedSO AS
(
    SELECT so.SONumber, so.OrderDate, so.Status, so.TotalAmount,
           c.CustomerCode, c.CustomerName,
           ROW_NUMBER() OVER (
               PARTITION BY so.CustomerID
               ORDER BY so.OrderDate DESC, so.SalesOrderID DESC
           ) AS rn
    FROM sales.SalesOrders so
    JOIN md.Customers c ON c.CustomerID = so.CustomerID
    WHERE so.Status <> 'Cancelled'
)
SELECT CustomerCode, CustomerName, SONumber, OrderDate, Status, TotalAmount
FROM RankedSO
WHERE rn = 1
ORDER BY OrderDate DESC;
GO

-- D02: Doanh thu lũy kế YTD theo tháng (SUM OVER với ROWS frame tường minh)
WITH MonthlyRev AS
(
    SELECT YEAR(InvoiceDate) AS SalesYear, MONTH(InvoiceDate) AS SalesMonth,
           SUM(TotalAmount)  AS MonthlyRevenue
    FROM sales.SalesInvoices
    WHERE DocumentStatus = 'Posted'
    GROUP BY YEAR(InvoiceDate), MONTH(InvoiceDate)
)
SELECT SalesYear, SalesMonth, MonthlyRevenue,
       SUM(MonthlyRevenue) OVER (
           PARTITION BY SalesYear ORDER BY SalesMonth
           ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS YTDCumulativeRevenue
FROM MonthlyRev
ORDER BY SalesYear, SalesMonth;
GO

-- D03: Xếp hạng & Tỷ trọng doanh thu sản phẩm (DENSE_RANK + Pareto Cumulative Share %)
WITH ProdRev AS
(
    SELECT p.ProductCode, p.ProductName, SUM(d.LineTotal) AS ProductRevenue
    FROM sales.SalesInvoiceDetails d
    JOIN sales.SalesInvoices si ON si.SalesInvoiceID = d.SalesInvoiceID
    JOIN md.Products p          ON p.ProductID       = d.ProductID
    WHERE si.DocumentStatus = 'Posted'
    GROUP BY p.ProductCode, p.ProductName
)
SELECT DENSE_RANK() OVER (ORDER BY ProductRevenue DESC) AS RevenueRank,
       ProductCode, ProductName, ProductRevenue,
       CAST(100.0 * ProductRevenue / NULLIF(SUM(ProductRevenue) OVER (), 0) AS DECIMAL(5,2)) AS SharePct,
       CAST(100.0 * SUM(ProductRevenue) OVER (
                ORDER BY ProductRevenue DESC, ProductCode
                ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
            ) / NULLIF(SUM(ProductRevenue) OVER (), 0) AS DECIMAL(5,2)) AS CumulativeSharePct
FROM ProdRev
ORDER BY RevenueRank, ProductCode;
GO
