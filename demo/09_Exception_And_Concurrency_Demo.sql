/*==============================================================================
  File:        demo/09_Exception_And_Concurrency_Demo.sql
  Project:     Mini ERP SQL Server 2022
  Mục tiêu:    Chứng minh Business Rules, Transaction Rollback và Concurrency Control:
               - PART 1: Chạy tự động 8 kịch bản lỗi (BR02, BR05, BR08, BR09, BR13,
                         BR14, cross-customer, reserve & release).
               - PART 2: Kịch bản mở 2 cửa sổ SSMS (Session A & Session B) kiểm thử
                         đồng thời khóa UPDLOCK trên Laptop Dell (tồn khả dụng = 80).
  Điều kiện:   Đã chạy xong demo/01 -> 07 (để Laptop Dell có tồn khả dụng = 80).
==============================================================================*/

USE MiniERP;
GO
SET NOCOUNT ON;
GO

PRINT N'=====================================================================';
PRINT N'  PART 1: AUTOMATED BUSINESS RULE & TRANSACTION EXCEPTION TESTS';
PRINT N'=====================================================================';

-- TEST 1 (BR02): Gửi duyệt PO rỗng -> PHẢI BỊ CHẶN (51013)
BEGIN TRY
    DECLARE @EmptyPOID BIGINT, @EmptyPONum VARCHAR(30);
    EXEC purchasing.usp_CreatePurchaseOrder @SupplierID=1, @WarehouseID=1, @CreatedBy=3,
         @PurchaseOrderID=@EmptyPOID OUTPUT, @PONumber=@EmptyPONum OUTPUT;
    EXEC purchasing.usp_SubmitPurchaseOrder @PurchaseOrderID=@EmptyPOID, @SubmittedBy=3;
    PRINT N'[FAIL] Test 1: Empty PO should have been rejected!';
END TRY
BEGIN CATCH
    PRINT CONCAT(N'[PASS] Test 1 (BR02 Empty PO blocked): Error ', ERROR_NUMBER(), N' - ', ERROR_MESSAGE());
END CATCH;

-- TEST 2 (BR05): Duyệt SO vượt tồn kho khả dụng (đặt 9999 chiếc) -> PHẢI BỊ CHẶN (52016)
BEGIN TRY
    DECLARE @BigSOID BIGINT, @BigSONum VARCHAR(30), @BigSODet BIGINT;
    EXEC sales.usp_CreateSalesOrder @CustomerID=1, @WarehouseID=1, @CreatedBy=4,
         @SalesOrderID=@BigSOID OUTPUT, @SONumber=@BigSONum OUTPUT;
    EXEC sales.usp_AddSalesOrderDetail @SalesOrderID=@BigSOID, @ProductID=2, @QuantityOrdered=9999,
         @SalesOrderDetailID=@BigSODet OUTPUT;
    EXEC sales.usp_SubmitSalesOrder @SalesOrderID=@BigSOID, @SubmittedBy=4;
    EXEC sales.usp_ApproveSalesOrder @SalesOrderID=@BigSOID, @ApprovedBy=2, @Decision='Approve';
    PRINT N'[FAIL] Test 2: Over-stock SO should have been rejected!';
END TRY
BEGIN CATCH
    PRINT CONCAT(N'[PASS] Test 2 (BR05 Sell over available stock blocked): Error ', ERROR_NUMBER(), N' - ', ERROR_MESSAGE());
END CATCH;

-- TEST 3 (BR13): Xác nhận lặp Delivery đã Confirmed (DeliveryID=1) -> PHẢI BỊ CHẶN (52026)
BEGIN TRY
    EXEC sales.usp_ConfirmDelivery @DeliveryID = 1, @ConfirmedBy = 6;
    PRINT N'[FAIL] Test 3: Double confirmation should have been rejected!';
END TRY
BEGIN CATCH
    PRINT CONCAT(N'[PASS] Test 3 (BR13 Double Delivery confirm blocked): Error ', ERROR_NUMBER(), N' - ', ERROR_MESSAGE());
END CATCH;

-- TEST 4 (BR09): Hủy Sales Order đã hoàn thành (SalesOrderID=1) -> PHẢI BỊ CHẶN (52017)
BEGIN TRY
    EXEC sales.usp_CancelSalesOrder @SalesOrderID = 1, @CancelledBy = 4;
    PRINT N'[FAIL] Test 4: Cancelling Completed SO should have been rejected!';
END TRY
BEGIN CATCH
    PRINT CONCAT(N'[PASS] Test 4 (BR09 Cancel Completed SO blocked): Error ', ERROR_NUMBER(), N' - ', ERROR_MESSAGE());
END CATCH;

-- TEST 5 (BR14): Chuyển kho vượt tồn kho nguồn -> PHẢI ROLLBACK TOÀN BỘ (53012)
BEGIN TRY
    DECLARE @TrfID BIGINT, @TrfNum VARCHAR(30), @TrfDet BIGINT;
    EXEC inventory.usp_CreateStockTransfer @FromWarehouseID=3, @ToWarehouseID=1, @CreatedBy=6,
         @StockTransferID=@TrfID OUTPUT, @TransferNumber=@TrfNum OUTPUT;
    EXEC inventory.usp_AddStockTransferDetail @StockTransferID=@TrfID, @ProductID=3, @Quantity=500,
         @StockTransferDetailID=@TrfDet OUTPUT;
    EXEC inventory.usp_ConfirmStockTransfer @StockTransferID=@TrfID, @ConfirmedBy=6;
    PRINT N'[FAIL] Test 5: Over-stock transfer should have failed!';
END TRY
BEGIN CATCH
    PRINT CONCAT(N'[PASS] Test 5 (BR14 Over-stock Transfer rolled back): Error ', ERROR_NUMBER(), N' - ', ERROR_MESSAGE());
END CATCH;

-- TEST 6 (BR08): Phân bổ phiếu thu vượt dư nợ hóa đơn -> PHẢI BỊ CHẶN (54012)
BEGIN TRY
    DECLARE @TestCRID BIGINT, @TestCRNum VARCHAR(30);
    EXEC finance.usp_RecordCustomerReceipt @CustomerID=5, @Amount=500000000.00, @PaymentMethod='BankTransfer', @CreatedBy=7,
         @CustomerReceiptID=@TestCRID OUTPUT, @ReceiptNumber=@TestCRNum OUTPUT;
    -- Invoice 5 thuộc Customer 5 (Total=118,000,000); thử phân bổ 200,000,000
    EXEC finance.usp_AllocateCustomerReceipt @CustomerReceiptID=@TestCRID, @SalesInvoiceID=5,
         @AllocatedAmount=200000000.00, @AllocatedBy=7;
    PRINT N'[FAIL] Test 6: Over-allocation should have failed!';
END TRY
BEGIN CATCH
    PRINT CONCAT(N'[PASS] Test 6 (BR08 Over-allocation blocked): Error ', ERROR_NUMBER(), N' - ', ERROR_MESSAGE());
END CATCH;

-- TEST 7: Phân bổ nhầm phiếu thu của Customer 5 vào hóa đơn của Customer 1 -> PHẢI BỊ CHẶN (54010)
BEGIN TRY
    EXEC finance.usp_AllocateCustomerReceipt @CustomerReceiptID=@TestCRID, @SalesInvoiceID=6,
         @AllocatedAmount=10000000.00, @AllocatedBy=7;
    PRINT N'[FAIL] Test 7: Cross-customer allocation should have failed!';
END TRY
BEGIN CATCH
    PRINT CONCAT(N'[PASS] Test 7 (Cross-customer allocation blocked): Error ', ERROR_NUMBER(), N' - ', ERROR_MESSAGE());
END CATCH;

-- TEST 8: Duyệt SO (tăng QuantityReserved) rồi Hủy SO -> PHẢI NHẢ ĐÚNG QuantityReserved
DECLARE @ResBefore DECIMAL(18,3), @ResDuring DECIMAL(18,3), @ResAfter DECIMAL(18,3);
SELECT @ResBefore = QuantityReserved FROM inventory.InventoryBalances WHERE WarehouseID = 2 AND ProductID = 8;

DECLARE @CancelSOID BIGINT, @CancelSONum VARCHAR(30), @CancelSODet BIGINT;
EXEC sales.usp_CreateSalesOrder @CustomerID=3, @WarehouseID=2, @CreatedBy=5,
     @SalesOrderID=@CancelSOID OUTPUT, @SONumber=@CancelSONum OUTPUT;
EXEC sales.usp_AddSalesOrderDetail @SalesOrderID=@CancelSOID, @ProductID=8, @QuantityOrdered=5,
     @SalesOrderDetailID=@CancelSODet OUTPUT;
EXEC sales.usp_SubmitSalesOrder @SalesOrderID=@CancelSOID, @SubmittedBy=5;
EXEC sales.usp_ApproveSalesOrder @SalesOrderID=@CancelSOID, @ApprovedBy=2, @Decision='Approve';

SELECT @ResDuring = QuantityReserved FROM inventory.InventoryBalances WHERE WarehouseID = 2 AND ProductID = 8;

EXEC sales.usp_CancelSalesOrder @SalesOrderID=@CancelSOID, @CancelledBy=5, @Reason=N'Test reservation release';

SELECT @ResAfter = QuantityReserved FROM inventory.InventoryBalances WHERE WarehouseID = 2 AND ProductID = 8;

IF (@ResDuring = @ResBefore + 5) AND (@ResAfter = @ResBefore)
    PRINT CONCAT(N'[PASS] Test 8 (SO Reserve & Release): Before=', @ResBefore, N', AfterApprove=', @ResDuring, N', AfterCancel=', @ResAfter);
ELSE
    PRINT N'[FAIL] Test 8: Reservation did not release properly!';

-- Đối chiếu cuối cùng
EXEC inventory.usp_ReconcileInventory;
GO

/*==============================================================================
  PART 2: TWO-SESSION REAL CONCURRENCY TEST (MỞ 2 CỬA SỔ SSMS CHẠY ĐỒNG THỜI)
================================================================================
  Bối cảnh: Laptop Dell (ProductID=1) tại WH-HN (WarehouseID=1) còn Available = 80.
            Tạo 2 đơn bán SO_A (50 chiếc) và SO_B (50 chiếc).
            Session A và Session B duyệt đồng thời -> CHỈ 1 ĐƠN THÀNH CÔNG,
            đơn còn lại phải chờ UPDLOCK rồi báo lỗi 52016 (không bao giờ âm tồn).

  --- BƯỚC 1: Chạy 1 lần để chuẩn bị 2 đơn Submitted ---
  DECLARE @SO_A BIGINT, @SO_B BIGINT, @NumA VARCHAR(30), @NumB VARCHAR(30), @Det BIGINT;
  EXEC sales.usp_CreateSalesOrder @CustomerID=1, @WarehouseID=1, @CreatedBy=4, @SalesOrderID=@SO_A OUTPUT, @SONumber=@NumA OUTPUT;
  EXEC sales.usp_AddSalesOrderDetail @SalesOrderID=@SO_A, @ProductID=1, @QuantityOrdered=50, @SalesOrderDetailID=@Det OUTPUT;
  EXEC sales.usp_SubmitSalesOrder @SalesOrderID=@SO_A, @SubmittedBy=4;

  EXEC sales.usp_CreateSalesOrder @CustomerID=2, @WarehouseID=1, @CreatedBy=5, @SalesOrderID=@SO_B OUTPUT, @SONumber=@NumB OUTPUT;
  EXEC sales.usp_AddSalesOrderDetail @SalesOrderID=@SO_B, @ProductID=1, @QuantityOrdered=50, @SalesOrderDetailID=@Det OUTPUT;
  EXEC sales.usp_SubmitSalesOrder @SalesOrderID=@SO_B, @SubmittedBy=5;
  SELECT @SO_A AS SO_A_ID, @SO_B AS SO_B_ID;

  --- BƯỚC 2: Dán vào Cửa sổ SSMS 1 (Session A) - thay <SO_A_ID> ---
  USE MiniERP;
  BEGIN TRAN;
      SELECT QuantityOnHand, QuantityReserved, QuantityAvailable
      FROM inventory.InventoryBalances WITH (UPDLOCK, HOLDLOCK)
      WHERE WarehouseID = 1 AND ProductID = 1;
      WAITFOR DELAY '00:00:08';
      EXEC sales.usp_ApproveSalesOrder @SalesOrderID = <SO_A_ID>, @ApprovedBy = 2, @Decision = 'Approve';
  COMMIT TRAN;

  --- BƯỚC 3: Trong vòng 8 giây, chạy ở Cửa sổ SSMS 2 (Session B) - thay <SO_B_ID> ---
  USE MiniERP;
  EXEC sales.usp_ApproveSalesOrder @SalesOrderID = <SO_B_ID>, @ApprovedBy = 2, @Decision = 'Approve';

  --- BƯỚC 4: Kiểm tra tồn kho & đối chiếu ---
  EXEC inventory.usp_GetInventoryBalance @WarehouseID = 1, @ProductID = 1;
  EXEC inventory.usp_ReconcileInventory;
==============================================================================*/
