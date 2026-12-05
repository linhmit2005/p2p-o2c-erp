/*==============================================================================
  File:        demo/08_Reporting_Demo.sql
  Project:     Mini ERP SQL Server 2022
  Mục tiêu:    Chạy nhanh bộ truy vấn đối chiếu & báo cáo vận hành sau luồng Demo
               End-to-End (Tồn kho, Sổ kho, Công nợ AR/AP, Đối chiếu toàn hệ thống).
  Lưu ý:       Bộ truy vấn phân tích chuyên sâu (GROUP BY, CTE, Window Functions,
               Aging, Sales/Inventory/Finance Analysis) nằm tại:
               database/12_Analytical_Queries/ (triển khai ở Chặng 5).
==============================================================================*/

USE MiniERP;
GO
SET NOCOUNT ON;
GO

PRINT N'=== 1. TỔNG HỢP TỒN KHO LAPTOP DELL (Kỳ vọng: OnHand=80, Reserved=0, Available=80) ===';
EXEC inventory.usp_GetInventoryBalance @WarehouseID = 1, @ProductID = 1;

PRINT N'=== 2. LỊCH SỬ BIẾN ĐỘNG KHO LAPTOP DELL (Kỳ vọng: +100 RECEIPT, -20 ISSUE) ===';
SELECT TransactionDate, TransactionType, QuantityChange, BalanceAfter, ReferenceType, ReferenceNumber, Notes
FROM inventory.InventoryTransactions
WHERE WarehouseID = 1 AND ProductID = 1
ORDER BY InventoryTransactionID;

PRINT N'=== 3. TỔNG HỢP CÔNG NỢ PHẢI THU (AR) TOÀN CÔNG TY ===';
EXEC finance.usp_GetCustomerOutstanding @CustomerID = NULL, @AsOfDate = '2026-12-04';

PRINT N'=== 4. TỔNG HỢP CÔNG NỢ PHẢI TRẢ (AP) TOÀN CÔNG TY ===';
EXEC finance.usp_GetSupplierOutstanding @SupplierID = NULL, @AsOfDate = '2026-12-04';

PRINT N'=== 5. DOANH THU HÓA ĐƠN ĐÃ GHI SỔ THEO THÁNG (NĂM 2026) ===';
SELECT
    YEAR(InvoiceDate)  AS SalesYear,
    MONTH(InvoiceDate) AS SalesMonth,
    COUNT(*)           AS PostedInvoiceCount,
    SUM(TotalAmount)   AS InvoicedRevenue,
    SUM(PaidAmount)    AS CollectedCash,
    SUM(TotalAmount - PaidAmount) AS RemainingAR
FROM sales.SalesInvoices
WHERE DocumentStatus = 'Posted'
GROUP BY YEAR(InvoiceDate), MONTH(InvoiceDate)
ORDER BY SalesYear, SalesMonth;

PRINT N'=== 6. ĐỐI CHIẾU TOÀN VẸN TỒN KHO (Kỳ vọng: 0 dòng sai lệch) ===';
EXEC inventory.usp_ReconcileInventory;
GO
