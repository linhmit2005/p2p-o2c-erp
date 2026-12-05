/*==============================================================================
  File:        demo/02_Purchasing_Demo.sql
  Project:     Mini ERP SQL Server 2022
  Mục tiêu:    Demo luồng Mua hàng: Tạo PO -> Thêm 100 Laptop Dell (15.000.000 VNĐ)
               -> Gửi duyệt -> Manager phê duyệt.
  Stored Procs:
    - purchasing.usp_CreatePurchaseOrder
    - purchasing.usp_AddPurchaseOrderDetail
    - purchasing.usp_SubmitPurchaseOrder
    - purchasing.usp_ApprovePurchaseOrder
  Kết quả kỳ vọng:
    - PO ở trạng thái 'Approved', TotalAmount = 1.500.000.000 VNĐ.
    - Tồn kho vẫn bằng 0 (duyệt đơn mua chưa nhập kho).
    - DocumentStatusHistory ghi đủ 3 bước: Draft -> Submitted -> Approved.
==============================================================================*/

USE MiniERP;
GO
SET NOCOUNT ON;
GO

DECLARE @POID    BIGINT;
DECLARE @PONum   VARCHAR(30);
DECLARE @PODetID BIGINT;

-- 1. Tạo Purchase Order nháp cho Supplier A (SupplierID=1), nhận tại Warehouse A (WarehouseID=1)
EXEC purchasing.usp_CreatePurchaseOrder
    @SupplierID      = 1,
    @WarehouseID     = 1,
    @CreatedBy       = 3, -- Purchasing Staff
    @OrderDate       = '2026-12-01',
    @ExpectedDate    = '2026-12-03',
    @Notes           = N'[DEMO-E2E] Mua 100 Laptop Dell nhập Kho Hà Nội',
    @PurchaseOrderID = @POID  OUTPUT,
    @PONumber        = @PONum OUTPUT;

-- 2. Thêm dòng chi tiết: 100 Laptop Dell, đơn giá 15.000.000 VNĐ, chiết khấu 0%
EXEC purchasing.usp_AddPurchaseOrderDetail
    @PurchaseOrderID       = @POID,
    @ProductID             = 1,
    @QuantityOrdered       = 100,
    @UnitPrice             = 15000000.00,
    @DiscountPercent       = 0.00,
    @PurchaseOrderDetailID = @PODetID OUTPUT;

-- 3. Gửi duyệt & Phê duyệt bởi Manager (EmployeeID=2)
EXEC purchasing.usp_SubmitPurchaseOrder  @PurchaseOrderID = @POID, @SubmittedBy = 3;
EXEC purchasing.usp_ApprovePurchaseOrder @PurchaseOrderID = @POID, @ApprovedBy  = 2, @Decision = 'Approve';

-- 4. Kiểm tra kết quả sau bước Mua hàng
PRINT N'--- Kết quả PO vừa duyệt (Kỳ vọng: Status=Approved, TotalAmount=1,500,000,000) ---';
SELECT po.PurchaseOrderID, po.PONumber, po.Status, po.TotalAmount,
       pod.PurchaseOrderDetailID, pod.ProductID, pod.QuantityOrdered, pod.QuantityReceived,
       pod.UnitPrice, pod.DiscountPercent, pod.LineTotal
FROM purchasing.PurchaseOrders po
JOIN purchasing.PurchaseOrderDetails pod ON pod.PurchaseOrderID = po.PurchaseOrderID
WHERE po.PurchaseOrderID = @POID;

PRINT N'--- Lịch sử trạng thái PO (Draft -> Submitted -> Approved) ---';
SELECT DocumentType, DocumentNumber, OldStatus, NewStatus, ChangedBy, ChangedAt, Reason
FROM audit.DocumentStatusHistory
WHERE DocumentType = 'PO' AND DocumentID = @POID
ORDER BY HistoryID;

PRINT N'--- Xác nhận tồn kho chưa tăng trước khi nhận hàng (Kỳ vọng: 0) ---';
EXEC inventory.usp_GetInventoryBalance @WarehouseID = 1, @ProductID = 1;
GO
