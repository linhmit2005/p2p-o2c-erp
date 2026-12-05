/*==============================================================================
  File:        demo/06_Invoicing_Demo.sql
  Project:     Mini ERP SQL Server 2022
  Mục tiêu:    Demo Lập & Ghi sổ Hóa đơn (theo chính sách 1 Phiếu giao/nhận <-> 1 Hóa đơn):
               - Lập & Post Supplier Invoice từ Goods Receipt ở bước 03 (1.500.000.000 VNĐ).
               - Lập & Post Sales Invoice từ Delivery ở bước 05 (342.000.000 VNĐ).
  Điều kiện:   Đã chạy demo/03_Goods_Receipt_And_Inventory_Demo.sql và 05_Delivery_Demo.sql.
  Stored Procs:
    - purchasing.usp_CreateSupplierInvoice / purchasing.usp_PostSupplierInvoice
    - sales.usp_CreateSalesInvoice         / sales.usp_PostSalesInvoice
  Kết quả kỳ vọng:
    - SupplierInvoice: Posted / Unpaid, TotalAmount = 1.500.000.000, DueDate = +30 ngày.
    - SalesInvoice:    Posted / Unpaid, TotalAmount =   342.000.000, DueDate = +30 ngày.
    - Đơn giá và chiết khấu 5% được copy nguyên từ SO (BR15).
==============================================================================*/

USE MiniERP;
GO
SET NOCOUNT ON;
GO

DECLARE @GRID       BIGINT;
DECLARE @DelID      BIGINT;
DECLARE @SInvID     BIGINT, @SInvNum     VARCHAR(30);
DECLARE @SalesInvID BIGINT, @SalesInvNum VARCHAR(30);

-- 1. Tìm Goods Receipt & Delivery của kịch bản Demo
SELECT TOP (1) @GRID = GoodsReceiptID
FROM purchasing.GoodsReceipts
WHERE Notes LIKE N'[[]DEMO-E2E]%' AND Status = 'Confirmed'
ORDER BY GoodsReceiptID DESC;

SELECT TOP (1) @DelID = DeliveryID
FROM sales.Deliveries
WHERE Notes LIKE N'[[]DEMO-E2E]%' AND Status = 'Confirmed'
ORDER BY DeliveryID DESC;

IF @GRID IS NULL OR @DelID IS NULL
    THROW 59004, N'Chưa có GR hoặc Delivery [DEMO-E2E] đã Confirmed. Hãy chạy bước 03 và 05 trước.', 1;

-- 2. Lập & Ghi sổ Hóa đơn nhà cung cấp (AP = 1.500.000.000 VNĐ)
EXEC purchasing.usp_CreateSupplierInvoice
    @GoodsReceiptID    = @GRID,
    @CreatedBy         = 7, -- Accountant
    @InvoiceDate       = '2026-12-02',
    @Notes             = N'Hóa đơn mua 100 Laptop Dell',
    @SupplierInvoiceID = @SInvID  OUTPUT,
    @InvoiceNumber     = @SInvNum OUTPUT;

EXEC purchasing.usp_PostSupplierInvoice @SupplierInvoiceID = @SInvID, @PostedBy = 7;

-- 3. Lập & Ghi sổ Hóa đơn bán hàng (AR = 342.000.000 VNĐ)
EXEC sales.usp_CreateSalesInvoice
    @DeliveryID     = @DelID,
    @CreatedBy      = 7, -- Accountant
    @InvoiceDate    = '2026-12-04',
    @Notes          = N'[DEMO-E2E] Hóa đơn bán 20 Laptop Dell (CK 5%)',
    @SalesInvoiceID = @SalesInvID  OUTPUT,
    @InvoiceNumber  = @SalesInvNum OUTPUT;

EXEC sales.usp_PostSalesInvoice @SalesInvoiceID = @SalesInvID, @PostedBy = 7;

-- 4. Kiểm tra 2 hóa đơn và tách biệt DocumentStatus / PaymentStatus
PRINT N'--- Hóa đơn Nhà cung cấp (AP) ---';
SELECT InvoiceNumber, InvoiceDate, DueDate, DocumentStatus, PaymentStatus,
       TotalAmount, PaidAmount, (TotalAmount - PaidAmount) AS RemainingPayable
FROM purchasing.SupplierInvoices
WHERE SupplierInvoiceID = @SInvID;

PRINT N'--- Hóa đơn Bán hàng (AR) & Chi tiết bảo toàn giá/chiết khấu (BR15) ---';
SELECT si.InvoiceNumber, si.InvoiceDate, si.DueDate, si.DocumentStatus, si.PaymentStatus,
       si.TotalAmount, si.PaidAmount, (si.TotalAmount - si.PaidAmount) AS RemainingReceivable,
       d.Quantity, d.UnitPrice, d.DiscountPercent, d.LineTotal
FROM sales.SalesInvoices si
JOIN sales.SalesInvoiceDetails d ON d.SalesInvoiceID = si.SalesInvoiceID
WHERE si.SalesInvoiceID = @SalesInvID;
GO
