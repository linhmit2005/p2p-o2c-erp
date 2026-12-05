/*==============================================================================
  File:        demo/03_Goods_Receipt_And_Inventory_Demo.sql
  Project:     Mini ERP SQL Server 2022
  Mục tiêu:    Demo Nhập kho từ PO đã duyệt ở bước 02: Lập Goods Receipt ->
               Thêm dòng nhận 100 chiếc -> Xác nhận nhập kho nguyên tử.
  Điều kiện:   Đã chạy demo/02_Purchasing_Demo.sql.
  Stored Procs:
    - purchasing.usp_CreateGoodsReceipt
    - purchasing.usp_AddGoodsReceiptDetail
    - purchasing.usp_ConfirmGoodsReceipt
    - inventory.usp_GetInventoryBalance
  Kết quả kỳ vọng:
    - GR chuyển sang 'Confirmed'; PO tự chuyển sang 'Completed'.
    - Tồn kho Laptop Dell tại WH-HN: OnHand=100, Reserved=0, Available=100.
    - InventoryTransactions có 1 dòng RECEIPT (+100, BalanceAfter=100).
==============================================================================*/

USE MiniERP;
GO
SET NOCOUNT ON;
GO

-- Tra cứu động PO của kịch bản Demo (không hard-code ID)
DECLARE @POID    BIGINT;
DECLARE @PODetID BIGINT;

SELECT TOP (1) @POID = PurchaseOrderID
FROM purchasing.PurchaseOrders
WHERE Notes LIKE N'[[]DEMO-E2E]%' AND Status IN ('Approved', 'PartiallyReceived')
ORDER BY PurchaseOrderID DESC;

IF @POID IS NULL
    THROW 59002, N'Không tìm thấy PO [DEMO-E2E] ở trạng thái Approved. Hãy chạy 02_Purchasing_Demo.sql trước.', 1;

SELECT @PODetID = PurchaseOrderDetailID
FROM purchasing.PurchaseOrderDetails
WHERE PurchaseOrderID = @POID AND ProductID = 1;

PRINT N'--- Tồn kho TRƯỚC nhập (Kỳ vọng: OnHand=0) ---';
EXEC inventory.usp_GetInventoryBalance @WarehouseID = 1, @ProductID = 1;

-- 1. Tạo & xác nhận Goods Receipt
DECLARE @GRID    BIGINT;
DECLARE @GRNum   VARCHAR(30);
DECLARE @GRDetID BIGINT;

EXEC purchasing.usp_CreateGoodsReceipt
    @PurchaseOrderID = @POID,
    @ReceivedBy      = 6, -- Warehouse Staff
    @ReceiptDate     = '2026-12-02',
    @Notes           = N'[DEMO-E2E] Nhập đủ 100 Laptop Dell vào WH-HN',
    @GoodsReceiptID  = @GRID  OUTPUT,
    @GRNumber        = @GRNum OUTPUT;

EXEC purchasing.usp_AddGoodsReceiptDetail
    @GoodsReceiptID        = @GRID,
    @PurchaseOrderDetailID = @PODetID,
    @QuantityReceived      = 100,
    @GoodsReceiptDetailID  = @GRDetID OUTPUT;

EXEC purchasing.usp_ConfirmGoodsReceipt
    @GoodsReceiptID = @GRID,
    @ConfirmedBy    = 6;

-- 2. Đối chiếu kết quả SAU nhập
PRINT N'--- Tồn kho SAU nhập (Kỳ vọng: OnHand=100, Reserved=0, Available=100) ---';
EXEC inventory.usp_GetInventoryBalance @WarehouseID = 1, @ProductID = 1;

PRINT N'--- Trạng thái PO sau khi nhận đủ (Kỳ vọng: Completed, Ordered=100, Received=100) ---';
SELECT po.PONumber, po.Status, pod.QuantityOrdered, pod.QuantityReceived,
       (pod.QuantityOrdered - pod.QuantityReceived) AS RemainingToReceive
FROM purchasing.PurchaseOrders po
JOIN purchasing.PurchaseOrderDetails pod ON pod.PurchaseOrderID = po.PurchaseOrderID
WHERE po.PurchaseOrderID = @POID;

PRINT N'--- Sổ cái giao dịch kho (InventoryTransactions) ---';
SELECT TransactionDate, TransactionType, QuantityChange, BalanceAfter, ReferenceType, ReferenceNumber
FROM inventory.InventoryTransactions
WHERE WarehouseID = 1 AND ProductID = 1
ORDER BY InventoryTransactionID;
GO
