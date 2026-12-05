/*==============================================================================
  File:        demo/07_Payment_Demo.sql
  Project:     Mini ERP SQL Server 2022
  Mục tiêu:    Demo Thu tiền một phần & Phân bổ công nợ AR:
               Customer A chuyển khoản 200.000.000 VNĐ -> phân bổ vào Hóa đơn
               342.000.000 VNĐ lập ở bước 06.
  Điều kiện:   Đã chạy demo/06_Invoicing_Demo.sql.
  Stored Procs:
    - finance.usp_RecordCustomerReceipt
    - finance.usp_AllocateCustomerReceipt
    - finance.usp_GetCustomerOutstanding
  Kết quả kỳ vọng:
    - SalesInvoice: TotalAmount = 342.000.000, PaidAmount = 200.000.000,
      RemainingOutstanding = 142.000.000, PaymentStatus = 'PartiallyPaid'.
==============================================================================*/

USE MiniERP;
GO
SET NOCOUNT ON;
GO

DECLARE @SalesInvID BIGINT;
DECLARE @CRID       BIGINT;
DECLARE @CRNum      VARCHAR(30);

-- 1. Tra cứu động Hóa đơn bán của kịch bản Demo
SELECT TOP (1) @SalesInvID = SalesInvoiceID
FROM sales.SalesInvoices
WHERE Notes LIKE N'[[]DEMO-E2E]%' AND DocumentStatus = 'Posted'
ORDER BY SalesInvoiceID DESC;

IF @SalesInvID IS NULL
    THROW 59005, N'Không tìm thấy Sales Invoice [DEMO-E2E] ở trạng thái Posted. Hãy chạy 06_Invoicing_Demo.sql trước.', 1;

-- 2. Ghi nhận phiếu thu 200.000.000 VNĐ từ Customer A
EXEC finance.usp_RecordCustomerReceipt
    @CustomerID        = 1,
    @Amount            = 200000000.00,
    @PaymentMethod     = 'BankTransfer',
    @CreatedBy         = 7, -- Accountant
    @ReceiptDate       = '2026-12-04',
    @ReferenceNo       = 'VCB-DEMO-200M',
    @Notes             = N'[DEMO-E2E] Khách hàng Alpha thanh toán đợt 1 (200M)',
    @CustomerReceiptID = @CRID  OUTPUT,
    @ReceiptNumber     = @CRNum OUTPUT;

-- 3. Phân bổ 200.000.000 VNĐ vào Hóa đơn bán
EXEC finance.usp_AllocateCustomerReceipt
    @CustomerReceiptID = @CRID,
    @SalesInvoiceID    = @SalesInvID,
    @AllocatedAmount   = 200000000.00,
    @AllocatedBy       = 7;

-- 4. Đối chiếu công nợ khách hàng Customer A
PRINT N'--- Công nợ phải thu còn lại của Customer A (Kỳ vọng hóa đơn demo còn 142,000,000) ---';
EXEC finance.usp_GetCustomerOutstanding @CustomerID = 1, @AsOfDate = '2026-12-04';
GO
