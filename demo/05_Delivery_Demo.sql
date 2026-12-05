/*==============================================================================
  File:        demo/05_Delivery_Demo.sql
  Project:     Mini ERP SQL Server 2022
  Mục tiêu:    Demo Giao hàng & Xuất kho: Lập Delivery từ SO ở bước 04 -> Thêm dòng
               giao 20 chiếc -> Xác nhận xuất kho (trừ đồng thời OnHand & Reserved).
  Điều kiện:   Đã chạy demo/04_Sales_Order_Demo.sql.
  Stored Procs:
    - sales.usp_CreateDelivery
    - sales.usp_AddDeliveryDetail
    - sales.usp_ConfirmDelivery
  Kết quả kỳ vọng:
    - Delivery chuyển 'Confirmed'; SO chuyển 'Completed'.
    - Tồn kho sau xuất: OnHand=80, Reserved=0, Available=80.
    - InventoryTransactions có thêm dòng ISSUE (-20, BalanceAfter=80).
==============================================================================*/

USE MiniERP;
GO
SET NOCOUNT ON;
GO

-- Tra cứu động SO của kịch bản Demo
DECLARE @SOID    BIGINT;
DECLARE @SODetID BIGINT;

SELECT TOP (1) @SOID = SalesOrderID
FROM sales.SalesOrders
WHERE Notes LIKE N'[[]DEMO-E2E]%' AND Status IN ('Approved', 'PartiallyDelivered')
ORDER BY SalesOrderID DESC;

IF @SOID IS NULL
    THROW 59003, N'Không tìm thấy SO [DEMO-E2E] ở trạng thái Approved. Hãy chạy 04_Sales_Order_Demo.sql trước.', 1;

SELECT @SODetID = SalesOrderDetailID
FROM sales.SalesOrderDetails
WHERE SalesOrderID = @SOID AND ProductID = 1;

PRINT N'--- Tồn kho TRƯỚC khi giao (Kỳ vọng: OnHand=100, Reserved=20, Available=80) ---';
EXEC inventory.usp_GetInventoryBalance @WarehouseID = 1, @ProductID = 1;

-- 1. Tạo & xác nhận Delivery
DECLARE @DelID    BIGINT;
DECLARE @DelNum   VARCHAR(30);
DECLARE @DelDetID BIGINT;

EXEC sales.usp_CreateDelivery
    @SalesOrderID   = @SOID,
    @DeliveredBy    = 6, -- Warehouse Staff
    @DeliveryDate   = '2026-12-04',
    @Notes          = N'[DEMO-E2E] Giao đủ 20 Laptop Dell cho Customer A',
    @DeliveryID     = @DelID  OUTPUT,
    @DeliveryNumber = @DelNum OUTPUT;

EXEC sales.usp_AddDeliveryDetail
    @DeliveryID         = @DelID,
    @SalesOrderDetailID = @SODetID,
    @QuantityDelivered  = 20,
    @DeliveryDetailID   = @DelDetID OUTPUT;

EXEC sales.usp_ConfirmDelivery
    @DeliveryID  = @DelID,
    @ConfirmedBy = 6;

-- 2. Kiểm tra kết quả SAU giao hàng
PRINT N'--- Tồn kho SAU khi giao (Kỳ vọng: OnHand=80, Reserved=0, Available=80) ---';
EXEC inventory.usp_GetInventoryBalance @WarehouseID = 1, @ProductID = 1;

PRINT N'--- Trạng thái SO sau giao (Kỳ vọng: Completed, Ordered=20, Delivered=20) ---';
SELECT so.SONumber, so.Status, sod.QuantityOrdered, sod.QuantityDelivered,
       (sod.QuantityOrdered - sod.QuantityDelivered) AS RemainingToDeliver
FROM sales.SalesOrders so
JOIN sales.SalesOrderDetails sod ON sod.SalesOrderID = so.SalesOrderID
WHERE so.SalesOrderID = @SOID;

PRINT N'--- Sổ cái giao dịch kho Laptop Dell (Kỳ vọng: +100 RECEIPT và -20 ISSUE) ---';
SELECT TransactionDate, TransactionType, QuantityChange, BalanceAfter, ReferenceType, ReferenceNumber
FROM inventory.InventoryTransactions
WHERE WarehouseID = 1 AND ProductID = 1
ORDER BY InventoryTransactionID;
GO
