# Use Cases Specification — Mini ERP SQL Server

Tài liệu này liệt kê các Use Cases cốt lõi của hệ thống Mini ERP, làm cơ sở để thiết kế Stored Procedures, Views và kịch bản kiểm thử chức năng (Functional Testing).

---

## 1. Phân hệ Purchasing (Mua hàng)

| ID | Tên Use Case | Actor chính | Mô tả ngắn | Stored Procedure dự kiến |
|---|---|---|---|---|
| UC-P01 | Tạo đơn mua hàng | Purchasing Staff | Tạo header PO ở trạng thái `Draft` với mã tự sinh từ `SEQUENCE` | `purchasing.usp_CreatePurchaseOrder` |
| UC-P02 | Thêm dòng chi tiết PO | Purchasing Staff | Thêm sản phẩm, số lượng, đơn giá mua, chiết khấu vào PO nháp | `purchasing.usp_AddPurchaseOrderDetail` |
| UC-P03 | Gửi duyệt PO | Purchasing Staff | Kiểm tra PO có ít nhất 1 dòng chi tiết (BR02), chuyển sang `Submitted` | `purchasing.usp_SubmitPurchaseOrder` |
| UC-P04 | Phê duyệt / Từ chối PO | Manager | Chuyển PO từ `Submitted` sang `Approved` hoặc `Rejected` | `purchasing.usp_ApprovePurchaseOrder` |
| UC-P05 | Hủy đơn mua hàng | Purchasing Staff | Hủy PO ở trạng thái `Draft`/`Submitted`/`Approved` (chưa có nhập kho) | `purchasing.usp_CancelPurchaseOrder` |
| UC-P06 | Tạo phiếu nhập kho | Warehouse Staff | Tạo `GoodsReceipt` nháp tham chiếu 1 PO đã `Approved`/`PartiallyReceived` | `purchasing.usp_CreateGoodsReceipt` |
| UC-P07 | Xác nhận nhập kho | Warehouse Staff | Kiểm tra số lượng nhận không vượt đặt (BR06), ghi `InventoryTransactions`, tăng `QuantityOnHand`, cập nhật trạng thái PO | `purchasing.usp_ConfirmGoodsReceipt` |
| UC-P08 | Lập & ghi sổ hóa đơn mua | Accountant | Tạo `SupplierInvoice` ở trạng thái `Draft`, sau đó ghi sổ (`Posted`) với một hóa đơn cho 1 `GoodsReceipt` đã `Confirmed` | `purchasing.usp_CreateSupplierInvoice`, `purchasing.usp_PostSupplierInvoice` |

---

## 2. Phân hệ Sales (Bán hàng)

| ID | Tên Use Case | Actor chính | Mô tả ngắn | Stored Procedure dự kiến |
|---|---|---|---|---|
| UC-S01 | Tạo đơn bán hàng | Sales Staff | Tạo header SO (kèm `WarehouseID`) ở trạng thái `Draft` | `sales.usp_CreateSalesOrder` |
| UC-S02 | Thêm dòng chi tiết SO | Sales Staff | Thêm sản phẩm, số lượng, đơn giá bán, chiết khấu vào SO nháp | `sales.usp_AddSalesOrderDetail` |
| UC-S03 | Gửi duyệt SO | Sales Staff | Kiểm tra SO có ít nhất 1 dòng chi tiết, chuyển sang `Submitted` | `sales.usp_SubmitSalesOrder` |
| UC-S04 | Phê duyệt / Từ chối SO | Manager | Kiểm tra tồn khả dụng, cộng `QuantityReserved` tại kho tương ứng và chuyển SO sang `Approved` (hoặc `Rejected`) | `sales.usp_ApproveSalesOrder` |
| UC-S05 | Hủy đơn bán hàng | Sales Staff | Hủy SO chưa giao hàng; nếu SO đang `Approved` phải trừ trả lại `QuantityReserved` | `sales.usp_CancelSalesOrder` |
| UC-S06 | Tạo phiếu giao hàng | Warehouse Staff | Tạo `Delivery` nháp tham chiếu 1 SO đã `Approved`/`PartiallyDelivered` | `sales.usp_CreateDelivery` |
| UC-S07 | Xác nhận giao hàng | Warehouse Staff | Khóa dòng tồn kho, kiểm tra số lượng giao (BR07), ghi `InventoryTransactions`, trừ `QuantityOnHand` & `QuantityReserved`, cập nhật trạng thái SO | `sales.usp_ConfirmDelivery` |
| UC-S08 | Lập & ghi sổ hóa đơn bán | Accountant | Tạo `SalesInvoice` ở trạng thái `Draft`, sau đó ghi sổ (`Posted`) với một hóa đơn cho 1 `Delivery` đã `Confirmed` | `sales.usp_CreateSalesInvoice`, `sales.usp_PostSalesInvoice` |

---

## 3. Phân hệ Inventory (Quản lý kho)

| ID | Tên Use Case | Actor chính | Mô tả ngắn | Stored Procedure dự kiến |
|---|---|---|---|---|
| UC-I01 | Tra cứu tồn kho | Warehouse / Sales / Manager | Xem `QuantityOnHand`, `QuantityReserved`, `QuantityAvailable` theo sản phẩm và kho | `inventory.usp_GetInventoryBalance` / `vw_InventorySummary` |
| UC-I02 | Tạo & xác nhận chuyển kho | Warehouse Staff | Tạo `StockTransfer` ở trạng thái `Draft`, thêm dòng sản phẩm, rồi xác nhận; transaction trừ kho nguồn và cộng kho đích | `inventory.usp_CreateStockTransfer`, `inventory.usp_AddStockTransferDetail`, `inventory.usp_ConfirmStockTransfer` |
| UC-I03 | Tạo phiếu điều chỉnh kho | Warehouse Staff | Lập `StockAdjustment` nháp kèm lý do và các dòng `QuantityDelta` (+ tăng, - giảm) | `inventory.usp_CreateStockAdjustment`, `inventory.usp_AddStockAdjustmentDetail` |
| UC-I04 | Duyệt điều chỉnh kho | Manager | Chuyển `StockAdjustment` từ `Draft` sang `Approved` hoặc `Rejected`; bước này chưa cập nhật tồn kho | `inventory.usp_ApproveStockAdjustment` |
| UC-I05 | Đối chiếu sổ kho | Warehouse / Manager | So sánh tổng biến động trong `InventoryTransactions` với số dư hiện tại trong `InventoryBalances` | `inventory.usp_ReconcileInventory` |
| UC-I06 | Xác nhận điều chỉnh kho | Warehouse Staff | Xác nhận phiếu `Approved`, ghi `InventoryTransactions` và cập nhật `QuantityOnHand` mà không vượt/trừ phần giữ chỗ | `inventory.usp_ConfirmStockAdjustment` |

---

## 4. Phân hệ Finance (Công nợ & Thanh toán)

| ID | Tên Use Case | Actor chính | Mô tả ngắn | Stored Procedure dự kiến |
|---|---|---|---|---|
| UC-F01 | Ghi nhận phiếu thu | Accountant | Tạo `CustomerReceipt` ghi nhận số tiền khách hàng thanh toán | `finance.usp_RecordCustomerReceipt` |
| UC-F02 | Phân bổ phiếu thu | Accountant | Phân bổ số tiền từ `CustomerReceipt` vào 1 hoặc nhiều `SalesInvoices`; kiểm tra không vượt số dư hóa đơn và số dư phiếu thu; cập nhật `PaymentStatus` | `finance.usp_AllocateCustomerReceipt` |
| UC-F03 | Ghi nhận phiếu chi | Accountant | Tạo `SupplierPayment` ghi nhận số tiền chi trả nhà cung cấp | `finance.usp_RecordSupplierPayment` |
| UC-F04 | Phân bổ phiếu chi | Accountant | Phân bổ số tiền từ `SupplierPayment` vào 1 hoặc nhiều `SupplierInvoices`; cập nhật `PaymentStatus` | `finance.usp_AllocateSupplierPayment` |
| UC-F05 | Tra cứu công nợ | Accountant / Manager | Xem danh sách hóa đơn còn dư nợ, số ngày quá hạn và tổng công nợ theo khách hàng/NCC | `finance.usp_GetCustomerOutstanding`, `finance.usp_GetSupplierOutstanding` |

---

## 5. Phân hệ Security, Audit & Reporting

| ID | Tên Use Case | Actor chính | Mô tả ngắn |
|---|---|---|---|
| UC-A01 | Quản lý tài khoản & vai trò | Admin | Tạo user, gán role và kiểm soát quyền `EXECUTE` |
| UC-A02 | Tra cứu lịch sử trạng thái | Admin / Manager | Xem lịch sử chuyển trạng thái chứng từ trong `audit.DocumentStatusHistory` |
| UC-A03 | Truy vấn báo cáo phân tích | Manager / Accountant | Chạy bộ truy vấn phân tích doanh thu, tồn kho, mua hàng, công nợ và khách hàng (`12_Analytical_Queries`) |