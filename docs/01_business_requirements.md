# Business Requirements Document (BRD) — Mini ERP SQL Server

**Phiên bản:** 1.0  
**Hệ quản trị CSDL:** Microsoft SQL Server 2025 Developer Edition  
**Định hướng:** OLTP Database System (SQL-only, vận hành qua Stored Procedures & SSMS)

---

## 1. Bối cảnh và mục tiêu

### 1.1. Bối cảnh doanh nghiệp
Doanh nghiệp giả định là một công ty thương mại kinh doanh thiết bị công nghệ/máy tính, hoạt động với một pháp nhân duy nhất và vận hành nhiều kho hàng. Các hoạt động phát sinh thường xuyên bao gồm:
- Mua hàng từ nhiều nhà cung cấp và nhập kho theo một hoặc nhiều đợt.
- Bán hàng cho nhiều khách hàng, kiểm soát tồn kho khả dụng (giữ chỗ khi duyệt đơn) và giao hàng theo một hoặc nhiều đợt.
- Chuyển hàng giữa các kho và thực hiện điều chỉnh tồn kho có phê duyệt.
- Lập hóa đơn theo từng lần giao/nhận hàng, theo dõi công nợ phải thu (AR), công nợ phải trả (AP) và phân bổ thanh toán.

### 1.2. Mục tiêu hệ thống
- Xây dựng cơ sở dữ liệu quan hệ chuẩn hóa (3NF) bảo đảm toàn vẹn dữ liệu ở tầng database.
- Điều phối toàn bộ quy trình nghiệp vụ cốt lõi thông qua Stored Procedures, Transactions và cơ chế kiểm soát đồng thời (Concurrency Control).
- Cung cấp bộ Views, Functions và truy vấn phân tích (Analytical Queries) trực tiếp trên dữ liệu OLTP để phục vụ báo cáo vận hành.

---

## 2. Phạm vi dự án (Scope)

### 2.1. Trong phạm vi (In-Scope)
- **Master Data (`md`):** Danh mục sản phẩm, đơn vị tính, sản phẩm, khách hàng, nhà cung cấp, kho hàng, nhân viên.
- **Purchasing (`purchasing`):** Đơn mua hàng (PO), phiếu nhập kho (Goods Receipt), hóa đơn nhà cung cấp (Supplier Invoice).
- **Sales (`sales`):** Đơn bán hàng (SO), phiếu giao/xuất kho (Delivery), hóa đơn bán hàng (Sales Invoice).
- **Inventory (`inventory`):** Số dư tồn kho (tồn thực tế & giữ chỗ), lịch sử biến động kho, chuyển kho (`StockTransfers`), điều chỉnh kho (`StockAdjustments`).
- **Finance (`finance`):** Phiếu thu khách hàng & phân bổ hóa đơn bán (AR), phiếu chi nhà cung cấp & phân bổ hóa đơn mua (AP).
- **Security & Audit (`security`, `audit`):** Tài khoản, vai trò, phân quyền qua Database Roles, nhật ký thao tác và lịch sử chuyển trạng thái chứng từ.
- **Reporting & Analytics:** Bộ truy vấn báo cáo doanh thu, tồn kho, mua hàng, công nợ và khách hàng.

### 2.2. Ngoài phạm vi (Out-of-Scope ở phiên bản 1.0)
- Đa công ty / đa chi nhánh, đa tiền tệ (chỉ sử dụng 1 đồng tiền duy nhất: **VNĐ**).
- Tính thuế VAT, kế toán tổng hợp (General Ledger), tính lương, quản lý tài sản cố định, sản xuất (MRP).
- Quản lý lô hàng (Batch/Lot), số seri (Serial Number) và hạn sử dụng (Expiry Date).
- Quy trình kiểm kê định kỳ tách biệt (chênh lệch tồn kho được xử lý trực tiếp qua `StockAdjustments`).
- Giao diện người dùng (Web/Desktop Frontend).

---

## 3. Các quyết định thiết kế nghiệp vụ đã chốt (Design Decisions)

| Mã | Hạng mục | Quyết định đã chốt |
|---|---|---|
| DD01 | Phạm vi kho | Giữ **Chuyển kho** (`StockTransfers` / `StockTransferDetails`) và **Điều chỉnh kho** (`StockAdjustments`); không triển khai Kiểm kê định kỳ. |
| DD02 | Chính sách lập hóa đơn | Lập hóa đơn theo **Phiếu giao/nhận đã xác nhận**: 1 `Delivery` ↔ tối đa 1 `SalesInvoice`; 1 `GoodsReceipt` ↔ tối đa 1 `SupplierInvoice`. |
| DD03 | Quan hệ Đơn ↔ Giao/Nhận | 1 `GoodsReceipt` chỉ thuộc 1 `PO`; 1 `Delivery` chỉ thuộc 1 `SO`. Một PO/SO có thể nhận/giao thành nhiều đợt. |
| DD04 | Tồn kho khả dụng | Lưu đồng thời `QuantityOnHand` và `QuantityReserved`. `Available = QuantityOnHand - QuantityReserved`. Duyệt SO sẽ cộng `QuantityReserved`; xác nhận Delivery sẽ trừ cả hai. |
| DD05 | Chính sách hủy chứng từ | Chỉ cho phép `Cancel` khi chứng từ chưa phát sinh giao dịch kho/hóa đơn. Chứng từ kho đã `Confirmed` không được sửa/hủy trực tiếp; sai sót xử lý qua `StockAdjustments`. |
| DD06 | Đơn vị tính, Tiền tệ & Chiết khấu | 1 đồng tiền (VNĐ), không thuế VAT, mỗi sản phẩm 1 đơn vị tính cố định. Hỗ trợ **chiết khấu theo phần trăm (`DiscountPercent`)** trên từng dòng chi tiết chứng từ. |
| DD07 | Hạn thanh toán & Ngưỡng tồn | Bổ sung `PaymentTermDays` (khách hàng/NCC) và `DueDate` (hóa đơn) để phục vụ báo cáo tuổi nợ (Aging); bổ sung `ReorderLevel` trên `Products` để cảnh báo tồn kho. |

---

## 4. Actors và Ma trận phân quyền (RBAC Matrix)

Mỗi vai trò nghiệp vụ được ánh xạ thành một Database Role trong SQL Server và chỉ được cấp quyền `EXECUTE` trên nhóm Stored Procedures tương ứng (hạn chế tối đa quyền `INSERT/UPDATE/DELETE` trực tiếp lên bảng giao dịch).

| Actor | Database Role | Trách nhiệm và quyền hạn chính |
|---|---|---|
| Admin | `role_Admin` | Quản trị danh mục (`md.*`), người dùng, vai trò (`security.*`), xem nhật ký (`audit.*`) |
| Manager | `role_Manager` | Phê duyệt / từ chối PO, SO, StockAdjustment; xem toàn bộ Views & báo cáo phân tích |
| Purchasing Staff | `role_Purchasing` | Tạo, sửa nháp, gửi duyệt, hủy PO; theo dõi tiến độ nhận hàng |
| Sales Staff | `role_Sales` | Tạo, sửa nháp, gửi duyệt, hủy SO; tra cứu tồn kho khả dụng (`vw_InventorySummary`) |
| Warehouse Staff | `role_Warehouse` | Tạo & xác nhận GoodsReceipt, Delivery, StockTransfer; lập StockAdjustment nháp |
| Accountant | `role_Accountant` | Tạo & ghi sổ (`Post`) SalesInvoice, SupplierInvoice; ghi nhận & phân bổ Thu/Chi; tra cứu công nợ |

---

## 5. Quy tắc nghiệp vụ (Business Rules)

| Mã | Quy tắc nghiệp vụ | Cơ chế bảo vệ chính |
|---|---|---|
| BR01 | Mã sản phẩm, khách hàng, nhà cung cấp và mã chứng từ phải duy nhất | `UNIQUE` Constraint + `SEQUENCE` |
| BR02 | Đơn mua/bán phải có ít nhất 1 dòng chi tiết trước khi gửi duyệt | Stored Procedure validation |
| BR03 | Chỉ chứng từ ở trạng thái hợp lệ mới được chuyển sang trạng thái tiếp theo | Stored Procedure + State Machine |
| BR04 | Số lượng giao dịch và đơn giá phải hợp lệ (`Quantity > 0`, `UnitPrice >= 0`, `0 <= DiscountPercent <= 100`) | `CHECK` Constraint |
| BR05 | Không được duyệt SO hoặc xuất kho vượt quá tồn kho khả dụng (`Available = OnHand - Reserved`) | Stored Procedure + Locking (`UPDLOCK`) |
| BR06 | Tổng số lượng đã nhận trên các GoodsReceipt không vượt quá số lượng đặt trên PO | Stored Procedure validation |
| BR07 | Tổng số lượng đã giao trên các Delivery không vượt quá số lượng đặt trên SO | Stored Procedure validation |
| BR08 | Không được phân bổ thanh toán vượt quá số dư còn lại của hóa đơn | Stored Procedure + Locking |
| BR09 | Chứng từ đã hoàn thành/xác nhận không được sửa hoặc xóa vật lý | Role permissions + Stored Procedure |
| BR10 | Mọi giao dịch kho trong `InventoryTransactions` phải có chứng từ nguồn rõ ràng (`ReferenceType`, `ReferenceID`) | `NOT NULL` + `CHECK` + Stored Procedure |
| BR11 | Số dư tồn kho không được âm và lượng giữ chỗ không vượt tồn thực tế (`OnHand >= 0`, `Reserved >= 0`, `Reserved <= OnHand`) | `CHECK` Constraint |
| BR12 | Các thao tác quan trọng phải lưu người thực hiện và thời điểm | Audit columns + `AuditLogs` / `DocumentStatusHistory` |
| BR13 | Một chứng từ không được xác nhận lặp gây ghi nhận giao dịch kho/công nợ hai lần | Transaction + Row Lock + Status Check |
| BR14 | Chuyển kho phải trừ kho nguồn và cộng kho đích nguyên tử trong cùng transaction | `BEGIN TRAN` + `XACT_ABORT ON` |
| BR15 | Đơn giá và chiết khấu trên dòng chứng từ phải được lưu tại thời điểm phát sinh, không phụ thuộc giá hiện tại của sản phẩm | Lưu snapshot `UnitPrice`, `DiscountPercent` trên bảng Detail |
