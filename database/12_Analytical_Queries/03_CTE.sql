/*==============================================================================
  File:        database/12_Analytical_Queries/03_CTE.sql
  Group C:     Multi-step CTEs & Recursive CTE (3 Queries)
==============================================================================*/

USE MiniERP;
GO

-- C01: Doanh thu 12 tháng liên tục năm 2026 & Tăng trưởng MoM (xử lý tháng 05/2026 = 0 trước LAG)
WITH Months2026 AS
(
    SELECT CAST('2026-01-01' AS DATE) AS MonthStart
    UNION ALL
    SELECT DATEADD(MONTH, 1, MonthStart) FROM Months2026 WHERE MonthStart < '2026-12-01'
),
MonthlyRev AS
(
    SELECT DATEFROMPARTS(YEAR(InvoiceDate), MONTH(InvoiceDate), 1) AS MonthStart,
           SUM(TotalAmount) AS Revenue
    FROM sales.SalesInvoices
    WHERE DocumentStatus = 'Posted' AND InvoiceDate >= '2026-01-01' AND InvoiceDate < '2027-01-01'
    GROUP BY YEAR(InvoiceDate), MONTH(InvoiceDate)
),
WithPrev AS
(
    SELECT YEAR(m.MonthStart) AS SalesYear, MONTH(m.MonthStart) AS SalesMonth,
           ISNULL(r.Revenue, 0.00) AS Revenue,
           LAG(ISNULL(r.Revenue, 0.00)) OVER (ORDER BY m.MonthStart) AS PrevMonthRevenue
    FROM Months2026 m
    LEFT JOIN MonthlyRev r ON r.MonthStart = m.MonthStart
)
SELECT SalesYear, SalesMonth, Revenue, PrevMonthRevenue,
       Revenue - PrevMonthRevenue AS MoMChange,
       CASE WHEN PrevMonthRevenue IS NULL OR PrevMonthRevenue = 0 THEN NULL
            ELSE CAST(100.0 * (Revenue - PrevMonthRevenue) / PrevMonthRevenue AS DECIMAL(10,2))
       END AS MoMGrowthPct
FROM WithPrev
ORDER BY SalesYear, SalesMonth;
GO

-- C02: Đối chiếu Sổ cái InventoryTransactions với InventoryBalances (Grain: WarehouseID, ProductID)
WITH LedgerAgg AS
(
    SELECT WarehouseID, ProductID,
           SUM(CASE WHEN QuantityChange > 0 THEN QuantityChange ELSE 0 END)      AS TotalIn,
           SUM(CASE WHEN QuantityChange < 0 THEN ABS(QuantityChange) ELSE 0 END) AS TotalOut
    FROM inventory.InventoryTransactions
    GROUP BY WarehouseID, ProductID
)
SELECT w.WarehouseCode, p.ProductCode,
       ISNULL(l.TotalIn, 0)  AS TotalIn,
       ISNULL(l.TotalOut, 0) AS TotalOut,
       ISNULL(l.TotalIn, 0) - ISNULL(l.TotalOut, 0) AS LedgerOnHand,
       b.QuantityOnHand                              AS BalanceOnHand,
       (ISNULL(l.TotalIn, 0) - ISNULL(l.TotalOut, 0)) - b.QuantityOnHand AS Variance
FROM inventory.InventoryBalances b
JOIN md.Warehouses w ON w.WarehouseID = b.WarehouseID
JOIN md.Products p   ON p.ProductID   = b.ProductID
LEFT JOIN LedgerAgg l ON l.WarehouseID = b.WarehouseID AND l.ProductID = b.ProductID
ORDER BY w.WarehouseCode, p.ProductCode;
GO

-- C03: Recursive CTE duyệt cây danh mục sản phẩm (Parent -> Child) kèm doanh thu nhóm
WITH CategoryTree AS
(
    SELECT CategoryID, CategoryName, ParentCategoryID, CategoryName AS RootCategory,
           0 AS Depth, CAST(CategoryName AS NVARCHAR(400)) AS CategoryPath
    FROM md.Categories WHERE ParentCategoryID IS NULL
    UNION ALL
    SELECT c.CategoryID, c.CategoryName, c.ParentCategoryID, ct.RootCategory,
           ct.Depth + 1, CAST(ct.CategoryPath + N' > ' + c.CategoryName AS NVARCHAR(400))
    FROM md.Categories c
    JOIN CategoryTree ct ON c.ParentCategoryID = ct.CategoryID
),
CatRev AS
(
    SELECT p.CategoryID, SUM(d.LineTotal) AS Revenue
    FROM sales.SalesInvoiceDetails d
    JOIN sales.SalesInvoices si ON si.SalesInvoiceID = d.SalesInvoiceID
    JOIN md.Products p          ON p.ProductID       = d.ProductID
    WHERE si.DocumentStatus = 'Posted'
    GROUP BY p.CategoryID
)
SELECT ct.Depth, ct.RootCategory, ct.CategoryPath, ISNULL(r.Revenue, 0.00) AS DirectRevenue
FROM CategoryTree ct
LEFT JOIN CatRev r ON r.CategoryID = ct.CategoryID
ORDER BY ct.RootCategory, ct.Depth, ct.CategoryPath;
GO
