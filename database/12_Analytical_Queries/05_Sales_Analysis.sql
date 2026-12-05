/*==============================================================================
  File:        database/12_Analytical_Queries/05_Sales_Analysis.sql
  Group E-1:   Sales KPIs — Quarterly Revenue/Collection & Product Margin (2 Queries)
==============================================================================*/

USE MiniERP;
GO

-- S01: Doanh thu hóa đơn, Thực thu, Tỷ lệ thu hồi & AOV theo Quý (tách bạch Revenue vs Cash)
SELECT
    YEAR(InvoiceDate)                                                          AS SalesYear,
    DATEPART(QUARTER, InvoiceDate)                                             AS SalesQuarter,
    COUNT(SalesInvoiceID)                                                      AS PostedInvoices,
    SUM(TotalAmount)                                                           AS InvoicedRevenue,
    SUM(PaidAmount)                                                            AS CollectedCash,
    SUM(TotalAmount - PaidAmount)                                              AS RemainingAR,
    CAST(100.0 * SUM(PaidAmount) / NULLIF(SUM(TotalAmount), 0) AS DECIMAL(5,2)) AS CollectionRatePct,
    CAST(SUM(TotalAmount) / NULLIF(COUNT(SalesInvoiceID), 0) AS DECIMAL(18,2))  AS AOV
FROM sales.SalesInvoices
WHERE DocumentStatus = 'Posted'
GROUP BY YEAR(InvoiceDate), DATEPART(QUARTER, InvoiceDate)
ORDER BY SalesYear, SalesQuarter;
GO

-- S02: Hiệu quả bán hàng theo Sản phẩm (Doanh thu gộp, Chiết khấu, Doanh thu thuần & Biên LN StandardCost)
SELECT
    p.ProductCode, p.ProductName,
    SUM(d.Quantity)                                                              AS QtySold,
    CAST(SUM(d.Quantity * d.UnitPrice) AS DECIMAL(18,2))                         AS GrossRevenue,
    CAST(SUM(d.Quantity * d.UnitPrice) - SUM(d.LineTotal) AS DECIMAL(18,2))      AS DiscountGiven,
    SUM(d.LineTotal)                                                             AS NetRevenue,
    CAST(SUM(d.LineTotal) - SUM(d.Quantity * p.StandardCost) AS DECIMAL(18,2))   AS EstGrossProfit,
    CAST(100.0 * (SUM(d.LineTotal) - SUM(d.Quantity * p.StandardCost))
         / NULLIF(SUM(d.LineTotal), 0) AS DECIMAL(5,2))                          AS EstGrossMarginPct
FROM sales.SalesInvoiceDetails d
JOIN sales.SalesInvoices si ON si.SalesInvoiceID = d.SalesInvoiceID
JOIN md.Products p          ON p.ProductID       = d.ProductID
WHERE si.DocumentStatus = 'Posted'
GROUP BY p.ProductCode, p.ProductName
ORDER BY NetRevenue DESC;
GO
