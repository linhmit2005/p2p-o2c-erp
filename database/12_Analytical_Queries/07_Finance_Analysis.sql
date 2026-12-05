/*==============================================================================
  File:        database/12_Analytical_Queries/07_Finance_Analysis.sql
  Group E-3:   Finance — AR/AP Aging Buckets (via iTVFs) & Multi-Invoice Reconciliation (3 Queries)
==============================================================================*/

USE MiniERP;
GO

-- F01: Báo cáo Tuổi nợ Phải thu (AR Aging 5 nhóm tính đến 2026-12-04)
DECLARE @AsOfDate DATE = '2026-12-04';

SELECT CustomerCode, CustomerName,
       COUNT(SalesInvoiceID) AS OpenInvoices,
       SUM(CASE WHEN AgingBucket = 'Current'    THEN OutstandingAmount ELSE 0.00 END) AS Current_NotDue,
       SUM(CASE WHEN AgingBucket = '1-30 Days'  THEN OutstandingAmount ELSE 0.00 END) AS Overdue_1_30,
       SUM(CASE WHEN AgingBucket = '31-60 Days' THEN OutstandingAmount ELSE 0.00 END) AS Overdue_31_60,
       SUM(CASE WHEN AgingBucket = '61-90 Days' THEN OutstandingAmount ELSE 0.00 END) AS Overdue_61_90,
       SUM(CASE WHEN AgingBucket = '>90 Days'   THEN OutstandingAmount ELSE 0.00 END) AS Overdue_90Plus,
       SUM(OutstandingAmount)                                                         AS TotalAR
FROM finance.fn_GetCustomerOutstanding(NULL, @AsOfDate)
GROUP BY CustomerID, CustomerCode, CustomerName
ORDER BY TotalAR DESC;
GO

-- F02: Báo cáo Tuổi nợ Phải trả (AP Aging 5 nhóm tính đến 2026-12-04)
DECLARE @AsOfDate DATE = '2026-12-04';

SELECT SupplierCode, SupplierName,
       COUNT(SupplierInvoiceID) AS OpenBills,
       SUM(CASE WHEN AgingBucket = 'Current'    THEN OutstandingPayable ELSE 0.00 END) AS Current_NotDue,
       SUM(CASE WHEN AgingBucket = '1-30 Days'  THEN OutstandingPayable ELSE 0.00 END) AS Overdue_1_30,
       SUM(CASE WHEN AgingBucket = '31-60 Days' THEN OutstandingPayable ELSE 0.00 END) AS Overdue_31_60,
       SUM(CASE WHEN AgingBucket = '61-90 Days' THEN OutstandingPayable ELSE 0.00 END) AS Overdue_61_90,
       SUM(CASE WHEN AgingBucket = '>90 Days'   THEN OutstandingPayable ELSE 0.00 END) AS Overdue_90Plus,
       SUM(OutstandingPayable)                                                         AS TotalAP
FROM finance.fn_GetSupplierOutstanding(NULL, @AsOfDate)
GROUP BY SupplierID, SupplierCode, SupplierName
ORDER BY TotalAP DESC;
GO

-- F03: Đối chiếu phân bổ phiếu thu đa hóa đơn (Pre-aggregate chống nhân bản tiền; xem CR-2026-000007)
WITH AllocAgg AS (
    SELECT CustomerReceiptID, COUNT(SalesInvoiceID) AS InvoicesCovered, SUM(AllocatedAmount) AS AllocSum
    FROM finance.CustomerReceiptAllocations
    GROUP BY CustomerReceiptID
)
SELECT cr.ReceiptNumber, cr.ReceiptDate, c.CustomerName, cr.Amount AS ReceiptAmount,
       cr.AllocatedAmount AS HeaderAllocated, ISNULL(a.AllocSum, 0.00) AS DetailAllocSum,
       ISNULL(a.InvoicesCovered, 0) AS InvoicesCovered,
       cr.AllocatedAmount - ISNULL(a.AllocSum, 0.00) AS Variance
FROM finance.CustomerReceipts cr
JOIN md.Customers c  ON c.CustomerID        = cr.CustomerID
LEFT JOIN AllocAgg a ON a.CustomerReceiptID = cr.CustomerReceiptID
WHERE cr.Status = 'Posted'
ORDER BY InvoicesCovered DESC, cr.ReceiptDate DESC;
GO
