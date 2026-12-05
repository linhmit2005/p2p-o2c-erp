# Entity-Relationship Diagram (ERD) & Database Design Specification

**Phiên bản:** 1.0  
**Tổng số Schema:** 7 (`md`, `purchasing`, `sales`, `inventory`, `finance`, `security`, `audit`)  
**Tổng số bảng:** 34 bảng  
**Chuẩn hóa:** 3NF (Third Normal Form) kết hợp lưu trữ snapshot giá/chiết khấu tại thời điểm giao dịch và tách biệt số dư hiện tại (`InventoryBalances`) với lịch sử biến động (`InventoryTransactions`).

---

## 1. Kiến trúc Schema và danh sách 34 bảng

| Schema | Số bảng | Danh sách bảng |
|---|---:|---|
| `md` | 7 | `Categories`, `Units`, `Products`, `Customers`, `Suppliers`, `Warehouses`, `Employees` |
| `purchasing` | 6 | `PurchaseOrders`, `PurchaseOrderDetails`, `GoodsReceipts`, `GoodsReceiptDetails`, `SupplierInvoices`, `SupplierInvoiceDetails` |
| `sales` | 6 | `SalesOrders`, `SalesOrderDetails`, `Deliveries`, `DeliveryDetails`, `SalesInvoices`, `SalesInvoiceDetails` |
| `inventory` | 6 | `InventoryBalances`, `InventoryTransactions`, `StockTransfers`, `StockTransferDetails`, `StockAdjustments`, `StockAdjustmentDetails` |
| `finance` | 4 | `CustomerReceipts`, `CustomerReceiptAllocations`, `SupplierPayments`, `SupplierPaymentAllocations` |
| `security` | 3 | `Users`, `Roles`, `UserRoles` |
| `audit` | 2 | `AuditLogs`, `DocumentStatusHistory` |

---

## 2. Sơ đồ ERD theo phân hệ (Mermaid)

### 2.1. Master Data (`md`)
```mermaid
erDiagram
    Categories ||--o{ Products : "classifies"
    Units ||--o{ Products : "measures"

    Categories {
        int CategoryID PK
        varchar CategoryCode UK
        nvarchar CategoryName
        bit IsActive
    }
    Units {
        int UnitID PK
        varchar UnitCode UK
        nvarchar UnitName
        bit IsActive
    }
    Products {
        bigint ProductID PK
        varchar ProductCode UK
        nvarchar ProductName
        int CategoryID FK
        int UnitID FK
        decimal StandardCost
        decimal ListPrice
        decimal ReorderLevel
        bit IsActive
    }
    Customers {
        bigint CustomerID PK
        varchar CustomerCode UK
        nvarchar CustomerName
        int PaymentTermDays
        bit IsActive
    }
    Suppliers {
        bigint SupplierID PK
        varchar SupplierCode UK
        nvarchar SupplierName
        int PaymentTermDays
        bit IsActive
    }
    Warehouses {
        int WarehouseID PK
        varchar WarehouseCode UK
        nvarchar WarehouseName
        bit IsActive
    }
    Employees {
        int EmployeeID PK
        varchar EmployeeCode UK
        nvarchar FullName
        nvarchar Department
        bit IsActive
    }
```

### 2.2. Purchasing (`purchasing`) & Accounts Payable (`finance`)
```mermaid
erDiagram
    Suppliers ||--o{ PurchaseOrders : "receives"
    PurchaseOrders ||--|{ PurchaseOrderDetails : "contains"
    PurchaseOrders ||--o{ GoodsReceipts : "fulfilled_by"
    GoodsReceipts ||--|{ GoodsReceiptDetails : "contains"
    PurchaseOrderDetails ||--o{ GoodsReceiptDetails : "tracks_received_qty"
    GoodsReceipts ||--o| SupplierInvoices : "billed_by_1_to_1"
    SupplierInvoices ||--|{ SupplierInvoiceDetails : "contains"
    Suppliers ||--o{ SupplierPayments : "paid_by"
    SupplierPayments ||--o{ SupplierPaymentAllocations : "allocates"
    SupplierInvoices ||--o{ SupplierPaymentAllocations : "settled_by"
```

### 2.3. Sales (`sales`) & Accounts Receivable (`finance`)
```mermaid
erDiagram
    Customers ||--o{ SalesOrders : "places"
    Warehouses ||--o{ SalesOrders : "reserves_from"
    SalesOrders ||--|{ SalesOrderDetails : "contains"
    SalesOrders ||--o{ Deliveries : "fulfilled_by"
    Deliveries ||--|{ DeliveryDetails : "contains"
    SalesOrderDetails ||--o{ DeliveryDetails : "tracks_delivered_qty"
    Deliveries ||--o| SalesInvoices : "billed_by_1_to_1"
    SalesInvoices ||--|{ SalesInvoiceDetails : "contains"
    Customers ||--o{ CustomerReceipts : "pays"
    CustomerReceipts ||--o{ CustomerReceiptAllocations : "allocates"
    SalesInvoices ||--o{ CustomerReceiptAllocations : "settled_by"
```

### 2.4. Inventory (`inventory`)
```mermaid
erDiagram
    Warehouses ||--o{ InventoryBalances : "holds"
    Products ||--o{ InventoryBalances : "tracked_in"
    Warehouses ||--o{ InventoryTransactions : "logs"
    Products ||--o{ InventoryTransactions : "moves"
    Warehouses ||--o{ StockTransfers : "from_warehouse"
    Warehouses ||--o{ StockTransfers : "to_warehouse"
    StockTransfers ||--|{ StockTransferDetails : "contains"
    Warehouses ||--o{ StockAdjustments : "adjusts"
    StockAdjustments ||--|{ StockAdjustmentDetails : "contains"
```

### 2.5. Security (`security`) & Audit (`audit`)
```mermaid
erDiagram
    Employees ||--o| Users : "maps_to"
    Users ||--o{ UserRoles : "assigned"
    Roles ||--o{ UserRoles : "grants"
    Employees ||--o{ DocumentStatusHistory : "changes_status"
    AuditLogs {
        bigint AuditLogID PK
        varchar TableName
        varchar RecordKey
        varchar ActionType
        nvarchar PerformedBy
    }
    DocumentStatusHistory {
        bigint HistoryID PK
        varchar DocumentType
        bigint DocumentID
        varchar DocumentNumber
        int ChangedBy FK
    }
```

---

## 3. Các quyết định kỹ thuật quan trọng trong thiết kế ERD

### 3.1. Khóa chính phức hợp cho bảng Partitioned (`inventory.InventoryTransactions`)
- Bảng `inventory.InventoryTransactions` được định hướng phân vùng (Table Partitioning) theo tháng dựa trên cột `TransactionDate` (`DATE`).
- Theo yêu cầu của SQL Server, mọi `PRIMARY KEY` hoặc `UNIQUE INDEX` aligned với Partition Scheme bắt buộc phải chứa Partition Key.
- Vì vậy, khóa chính của bảng này được thiết kế ngay từ đầu là khóa phức hợp: **`PK_InventoryTransactions (InventoryTransactionID, TransactionDate)`**.

### 3.2. Cơ chế giữ chỗ tồn kho (`QuantityReserved`)
- `sales.SalesOrders` chứa `WarehouseID` ngay ở bảng Header để khi Manager duyệt đơn (`usp_ApproveSalesOrder`), hệ thống biết chính xác kho cần khóa và cộng `QuantityReserved`.
- `inventory.InventoryBalances` có cột tính toán (Computed Column) `QuantityAvailable AS (QuantityOnHand - QuantityReserved)` và các ràng buộc `CHECK`:
  - `QuantityOnHand >= 0`
  - `QuantityReserved >= 0`
  - `QuantityReserved <= QuantityOnHand`

### 3.3. Quan hệ 1–1 giữa Phiếu giao/nhận và Hóa đơn
- `sales.SalesInvoices.DeliveryID` có ràng buộc `UNIQUE` (1 Delivery chỉ được lập tối đa 1 SalesInvoice).
- `purchasing.SupplierInvoices.GoodsReceiptID` có ràng buộc `UNIQUE` (1 GoodsReceipt chỉ được lập tối đa 1 SupplierInvoice).
- Nhờ thiết kế này, 1 đơn hàng (SO/PO) vẫn có thể tách thành nhiều hóa đơn theo từng đợt giao/nhận mà không cần bảng trung gian nhiều-nhiều phức tạp.

### 3.4. Cơ chế sinh mã chứng từ an toàn cho Concurrency
- Toàn bộ mã chứng từ nghiệp vụ (`PO-2026-000001`, `SO-2026-000001`, `GR-...`, `DL-...`, `SI-...`, `PI-...`, `CR-...`, `SP-...`, `ST-...`, `SA-...`) sẽ được sinh bằng **`SEQUENCE`** của SQL Server thay vì `MAX() + 1` để tránh trùng khóa và deadlock khi nhiều session chạy đồng thời.

### 3.5. Bảo toàn lịch sử giá và chiết khấu (BR15)
- `UnitPrice` và `DiscountPercent` được lưu trực tiếp trên `PurchaseOrderDetails`, `SalesOrderDetails`, `SupplierInvoiceDetails`, `SalesInvoiceDetails`.
- Thành tiền dòng được tính bằng Computed Column `PERSISTED`:
  `LineTotal AS CAST(Quantity * UnitPrice * (1 - DiscountPercent / 100.0) AS DECIMAL(18,2)) PERSISTED`.