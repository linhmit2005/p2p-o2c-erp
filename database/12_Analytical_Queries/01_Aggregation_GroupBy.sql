/*==============================================================================
  File:        database/12_Analytical_Queries/01_Aggregation_GroupBy.sql
  Group A:     Aggregation — GROUP BY, HAVING, CASE WHEN, Safe Division (3 Queries)
==============================================================================*/

USE MiniERP;
GO

-- A01: Doanh thu, Thực thu & AOV theo tháng (Chỉ tính hóa đơn Posted; Grain: 1 dòng/tháng)
SELECT
    YEAR(InvoiceDate)                                                           AS SalesYear,
    MONTH(InvoiceDate)                                                          AS SalesMonth,
    COUNT(SalesInvoiceID)                                                       AS PostedInvoices,
    SUM(TotalAmount)                                                            AS MonthlyRevenue,
    SUM(PaidAmount)                                                             AS MonthlyCollected,
    CAST(SUM(TotalAmount) / NULLIF(COUNT(SalesInvoiceID), 0) AS DECIMAL(18,2))  AS AvgInvoiceValue
FROM sales.SalesInvoices
WHERE DocumentStatus = 'Posted'
GROUP BY YEAR(InvoiceDate), MONTH(InvoiceDate)
ORDER BY SalesYear, SalesMonth;
GO

-- A02: Tỷ lệ đơn bán bị hủy theo tháng (Conditional Aggregation; Grain: 1 dòng/tháng)
SELECT
    YEAR(OrderDate)                                                                     AS OrderYear,
    MONTH(OrderDate)                                                                    AS OrderMonth,
    COUNT(SalesOrderID)                                                                 AS TotalOrders,
    SUM(CASE WHEN Status = 'Cancelled' THEN 1 ELSE 0 END)                               AS CancelledOrders,
    CAST(100.0 * SUM(CASE WHEN Status = 'Cancelled' THEN 1 ELSE 0 END)
         / NULLIF(COUNT(SalesOrderID), 0) AS DECIMAL(5,2))                              AS CancelRatePct
FROM sales.SalesOrders
GROUP BY YEAR(OrderDate), MONTH(OrderDate)
ORDER BY OrderYear, OrderMonth;
GO

-- A03: Nhà cung cấp có tổng giá trị hóa đơn mua >= 250M VNĐ (HAVING; Grain: 1 dòng/Supplier)
SELECT
    s.SupplierCode,
    s.SupplierName,
    COUNT(si.SupplierInvoiceID) AS PostedBillCount,
    SUM(si.TotalAmount)         AS TotalPurchaseValue,
    SUM(si.PaidAmount)          AS TotalPaid
FROM purchasing.SupplierInvoices si
JOIN md.Suppliers s ON s.SupplierID = si.SupplierID
WHERE si.DocumentStatus = 'Posted'
GROUP BY s.SupplierID, s.SupplierCode, s.SupplierName
HAVING SUM(si.TotalAmount) >= 250000000.00
ORDER BY TotalPurchaseValue DESC;
GO
