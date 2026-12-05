# Business Process Flows & Document State Machine

Tài liệu này mô tả chi tiết 4 luồng nghiệp vụ cốt lõi, vòng đời trạng thái chứng từ (State Machine) và kịch bản vận hành End-to-End dùng để kiểm chứng xuyên suốt hệ thống.

---

## 1. Bốn quy trình nghiệp vụ cốt lõi

### 1.1. Procure-to-Stock (Mua hàng → Nhập kho → Hóa đơn mua)
1. **Purchasing Staff** tạo `PurchaseOrder` (`Draft`) và thêm các dòng `PurchaseOrderDetails` (số lượng, đơn giá mua, chiết khấu).
2. **Purchasing Staff** gửi duyệt (`Submitted`). Hệ thống kiểm tra PO có ít nhất 1 dòng chi tiết.
3. **Manager** phê duyệt (`Approved`) hoặc từ chối (`Rejected`). Duyệt PO không làm thay đổi tồn kho.
4. Khi hàng về kho, **Warehouse Staff** tạo `GoodsReceipt` (`Draft`) tham chiếu PO đã duyệt (có thể nhận 1 phần hoặc toàn bộ).
5. **Warehouse Staff** xác nhận phiếu nhập (`Confirmed`). Trong cùng 1 transaction:
   - Kiểm tra `TotalReceived + CurrentReceive <= QuantityOrdered`.
   - Ghi dòng `IN` vào `inventory.InventoryTransactions`.
   - Cộng `QuantityOnHand` trong `inventory.InventoryBalances`.
   - Cập nhật trạng thái PO thành `PartiallyReceived` hoặc `Completed`.
6. **Accountant** tạo và ghi sổ `SupplierInvoice` tham chiếu trực tiếp `GoodsReceipt` đã xác nhận (`DocumentStatus = Posted`, `PaymentStatus = Unpaid`).

### 1.2. Order-to-Cash (Bán hàng → Giữ chỗ → Giao hàng → Hóa đơn → Thu tiền)
1. **Sales Staff** tạo `SalesOrder` (`Draft`, chọn rõ `WarehouseID`) và thêm các dòng `SalesOrderDetails` (số lượng, đơn giá bán, chiết khấu).
2. **Sales Staff** gửi duyệt (`Submitted`).
3. **Manager** phê duyệt (`Approved`). Trong cùng 1 transaction:
   - Khóa dòng tồn kho tương ứng tại `WarehouseID`.
   - Kiểm tra `QuantityOnHand - QuantityReserved >= QuantityOrdered` cho từng sản phẩm.
   - Cộng `QuantityReserved += QuantityOrdered`.
4. **Warehouse Staff** tạo `Delivery` (`Draft`) tham chiếu SO đã duyệt.
5. **Warehouse Staff** xác nhận giao hàng (`Confirmed`). Trong cùng 1 transaction:
   - Kiểm tra `TotalDelivered + CurrentDeliver <= QuantityOrdered`.
   - Khóa dòng tồn kho, ghi dòng `OUT` vào `inventory.InventoryTransactions`.
   - Trừ đồng thời `QuantityOnHand -= CurrentDeliver` và `QuantityReserved -= CurrentDeliver`.
   - Cập nhật trạng thái SO thành `PartiallyDelivered` hoặc `Completed`.
6. **Accountant** tạo và ghi sổ `SalesInvoice` tham chiếu trực tiếp `Delivery` đã xác nhận (`DocumentStatus = Posted`, `PaymentStatus = Unpaid`).
7. Khi khách hàng thanh toán, **Accountant** ghi nhận `CustomerReceipt` và phân bổ vào một hoặc nhiều `SalesInvoices`. Hệ thống tự động cập nhật `PaymentStatus` (`PartiallyPaid` hoặc `Paid`).

### 1.3. Inventory Control (Chuyển kho & Điều chỉnh kho)
- **Chuyển kho (`StockTransfers`):** Khóa cả 2 dòng tồn kho (kho nguồn và kho đích, sắp xếp theo `(WarehouseID, ProductID)` để tránh deadlock), kiểm tra tồn khả dụng tại kho nguồn, ghi 2 dòng `InventoryTransactions` (`TRANSFER_OUT` và `TRANSFER_IN`) và cập nhật `QuantityOnHand` tại cả 2 kho trong cùng transaction.
- **Điều chỉnh kho (`StockAdjustments`):** Warehouse Staff lập phiếu `Draft` và thêm dòng `QuantityDelta` → Manager duyệt thành `Approved` hoặc `Rejected` → Warehouse Staff xác nhận phiếu `Approved` để ghi `InventoryTransactions` (`ADJUSTMENT_IN` hoặc `ADJUSTMENT_OUT`) và cập nhật `QuantityOnHand` trong cùng transaction (bảo đảm không vượt vào phần giữ chỗ và không để tồn kho âm).

### 1.4. Accounts Receivable & Payable (Công nợ)
- Công nợ chỉ phát sinh từ hóa đơn có `DocumentStatus = 'Posted'`.
- Số dư còn lại của hóa đơn: `OutstandingAmount = TotalAmount - SUM(AllocatedAmount)`.
- Một phiếu thu/chi có thể phân bổ cho nhiều hóa đơn; một hóa đơn có thể nhận tiền từ nhiều phiếu thu/chi.

---

## 2. Vòng đời trạng thái chứng từ (Document State Machine)

| Chứng từ | Luồng chuyển trạng thái hợp lệ | Lưu ý quan trọng |
|---|---|---|
| **PurchaseOrders** | `Draft` → `Submitted` → `Approved` → `PartiallyReceived` → `Completed`<br>`Submitted` → `Rejected`<br>`Draft` / `Submitted` / `Approved` (chưa nhập kho) → `Cancelled` | Có thể đi thẳng `Approved` → `Completed` nếu nhận đủ trong 1 lần |
| **SalesOrders** | `Draft` → `Submitted` → `Approved` → `PartiallyDelivered` → `Completed`<br>`Submitted` → `Rejected`<br>`Draft` / `Submitted` / `Approved` (chưa giao hàng) → `Cancelled` | Hủy ở trạng thái `Approved` **bắt buộc** trừ trả lại `QuantityReserved` |
| **GoodsReceipts / Deliveries / StockTransfers** | `Draft` → `Confirmed` | Đã `Confirmed` thì bất biến, chống xác nhận lặp (BR13). Các giá trị `Cancelled` có trong CHECK constraint nhưng hiện chưa có Stored Procedure hủy riêng. |
| **StockAdjustments** | `Draft` → `Approved` → `Confirmed`<br>`Draft` → `Rejected` | Duyệt chỉ đổi trạng thái sang `Approved`; tồn kho chỉ cập nhật ở bước `Confirmed`. Giá trị `Cancelled` có trong CHECK nhưng chưa có Stored Procedure hủy riêng. |
| **SalesInvoices / SupplierInvoices** | **`DocumentStatus`:** `Draft` → `Posted`<br>**`PaymentStatus`:** `Unpaid` → `PartiallyPaid` → `Paid` | Tách độc lập trạng thái chứng từ và trạng thái thanh toán. Giá trị `Cancelled` có trong CHECK nhưng hiện chưa có Stored Procedure hủy riêng. |

---

## 3. Kịch bản End-to-End chuẩn (Business Demonstration)

Kịch bản này dùng sản phẩm **Laptop Dell** tại **Warehouse A** để kiểm chứng tính nhất quán xuyên suốt 4 phân hệ.

### Trạng thái ban đầu
- `Warehouse A` — `Laptop Dell`: `OnHand = 0`, `Reserved = 0`, `Available = 0`.

### Bước 1 — Mua hàng & Nhập kho
- Tạo PO cho `Supplier A`: **100** Laptop Dell, đơn giá **15.000.000 VNĐ**, chiết khấu **0%** → Gửi duyệt → Duyệt (`Approved`).
- Tạo & xác nhận `GoodsReceipt` nhận đủ **100** chiếc (`Confirmed`, PO → `Completed`).
- Lập & ghi sổ `SupplierInvoice`: **1.500.000.000 VNĐ**, hạn thanh toán +30 ngày (`Posted` / `Unpaid`).
- **Đối chiếu kho:** `OnHand = 100`, `Reserved = 0`, `Available = 100`.

### Bước 2 — Bán hàng & Giữ chỗ
- Tạo SO cho `Customer A` (xuất từ `Warehouse A`): **20** Laptop Dell, đơn giá **18.000.000 VNĐ**, chiết khấu **5%** (đơn giá sau chiết khấu: 17.100.000 VNĐ; thành tiền: **342.000.000 VNĐ**) → Gửi duyệt → Manager duyệt (`Approved`).
- **Đối chiếu kho ngay sau khi duyệt SO:** `OnHand = 100`, `Reserved = 20`, `Available = 80`.

### Bước 3 — Giao hàng & Trừ tồn
- Tạo & xác nhận `Delivery` giao đủ **20** chiếc (`Confirmed`, SO → `Completed`).
- **Đối chiếu kho sau khi giao:** `OnHand = 80`, `Reserved = 0`, `Available = 80`.
- **Đối chiếu sổ kho (`InventoryTransactions`):** 1 dòng `IN` (+100) và 1 dòng `OUT` (-20); tổng biến động = `80` khớp với `InventoryBalances`.

### Bước 4 — Lập hóa đơn & Thu tiền một phần
- Lập & ghi sổ `SalesInvoice` tham chiếu `Delivery` trên: giá trị **342.000.000 VNĐ**, hạn thanh toán +30 ngày (`Posted` / `Unpaid`).
- Ghi nhận `CustomerReceipt` trị giá **200.000.000 VNĐ** và phân bổ toàn bộ vào `SalesInvoice` trên.
- **Đối chiếu công nợ:** Giá trị hóa đơn = `342.000.000`, Đã thu = `200.000.000`, Còn phải thu = **`142.000.000`**, `PaymentStatus = PartiallyPaid`.