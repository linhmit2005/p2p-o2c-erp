/*==============================================================================
  File:        demo/04_Sales_Order_Demo.sql
  Project:     Mini ERP SQL Server 2022
  Mục tiêu:    Demo Bán hàng & Giữ chỗ tồn kho: Tạo SO cho Customer A (20 Laptop
               Dell @ 18.000.000 VNĐ, chiết khấu 5%) -> Gửi duyệt -> Duyệt SO.
  Điều kiện:   Đã chạy demo/03_Goods_Receipt_And_Inventory_Demo.sql (tồn = 100).
  Stored Procs:
    - sales.usp_CreateSalesOrder
    - sales.usp_AddSalesOrderDetail
    - sales.usp_SubmitSalesOrder
    - sales.usp_ApproveSalesOrder
  Kết quả kỳ vọng:
    - SO ở trạng thái 'Approved', TotalAmount = 342.000.000 VNĐ (20 * 18M * 0.95).
    - Tồn kho ngay sau khi duyệt: OnHand=100, Reserved=20, Available=80.
==============================================================================*/

USE MiniERP;
GO
SET NOCOUNT ON;
GO

DECLARE @SOID    BIGINT;
DECLARE @SONum   VARCHAR(30);
DECLARE @SODetID BIGINT;

PRINT N'--- Tồn kho TRƯỚC khi duyệt SO (Kỳ vọng: OnHand=100, Reserved=0, Available=100) ---';
EXEC inventory.usp_GetInventoryBalance @WarehouseID = 1, @ProductID = 1;

-- 1. Tạo Sales Order cho Customer A (CustomerID=1), xuất từ Warehouse A (WarehouseID=1)
EXEC sales.usp_CreateSalesOrder
    @CustomerID    = 1,
    @WarehouseID   = 1,
    @CreatedBy     = 4, -- Sales Staff
    @OrderDate     = '2026-12-03',
    @RequestedDate = '2026-12-05',
    @Notes         = N'[DEMO-E2E] Bán 20 Laptop Dell cho Customer A (CK 5%)',
    @SalesOrderID  = @SOID  OUTPUT,
    @SONumber      = @SONum OUTPUT;

-- 2. Thêm dòng sản phẩm: 20 chiếc, giá 18.000.000, chiết khấu 5% -> 342.000.000 VNĐ
EXEC sales.usp_AddSalesOrderDetail
    @SalesOrderID       = @SOID,
    @ProductID          = 1,
    @QuantityOrdered    = 20,
    @UnitPrice          = 18000000.00,
    @DiscountPercent    = 5.00,
    @SalesOrderDetailID = @SODetID OUTPUT;

-- 3. Gửi duyệt & Manager phê duyệt (tự động khóa giữ chỗ QuantityReserved = 20)
EXEC sales.usp_SubmitSalesOrder  @SalesOrderID = @SOID, @SubmittedBy = 4;
EXEC sales.usp_ApproveSalesOrder @SalesOrderID = @SOID, @ApprovedBy  = 2, @Decision = 'Approve';

-- 4. Kiểm tra kết quả
PRINT N'--- Thông tin SO vừa duyệt (Kỳ vọng: Status=Approved, TotalAmount=342,000,000) ---';
SELECT so.SalesOrderID, so.SONumber, so.Status, so.TotalAmount,
       sod.QuantityOrdered, sod.QuantityDelivered, sod.UnitPrice, sod.DiscountPercent, sod.LineTotal
FROM sales.SalesOrders so
JOIN sales.SalesOrderDetails sod ON sod.SalesOrderID = so.SalesOrderID
WHERE so.SalesOrderID = @SOID;

PRINT N'--- Tồn kho SAU khi duyệt SO (Kỳ vọng: OnHand=100, Reserved=20, Available=80) ---';
EXEC inventory.usp_GetInventoryBalance @WarehouseID = 1, @ProductID = 1;
GO
