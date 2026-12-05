# Purchase-to-Pay & Order-to-Cash ERP Database

Hệ thống cơ sở dữ liệu giao dịch (OLTP) xây dựng hoàn toàn bằng T-SQL trên SQL Server, mô phỏng nghiệp vụ lõi của một công ty thương mại thiết bị công nghệ: mua hàng, bán hàng, quản lý kho, công nợ phải thu và phải trả.

## Công nghệ

- Microsoft SQL Server 2025
- T-SQL
- SQL Server Management Studio 

## Tính năng chính

- 34 bảng trong 7 schema:
  `md`, `purchasing`, `sales`, `inventory`, `finance`, `security` và `audit`
- 10 SQL sequence dùng để sinh mã chứng từ
- Stored Procedure cho nghiệp vụ mua hàng, bán hàng, kho hàng và tài chính
- Giữ chỗ tồn kho và đối chiếu tồn kho
- Chuyển kho nguyên tử với cơ chế khóa tránh deadlock
- Điều chỉnh kho có bước duyệt và xác nhận
- 5 view vận hành và 2 inline table-valued function
- Ghi audit bằng trigger
- 6 database role và 6 demo user không có thông tin đăng nhập
- Phân vùng hàng tháng cho `inventory.InventoryTransactions`
- 4 nonclustered index tùy chỉnh và index alignment theo partition
- Script demo cho luồng nghiệp vụ end-to-end, exception, RBAC và hiệu năng

## Cấu trúc repository

```text
database/
  01_Database/
  02_Schemas/
  03_Tables/
  04_Constraints/
  05_Indexes/
  06_Partitioning/
  07_Functions/
  08_Stored_Procedures/
  09_Views/
  10_Triggers/
  11_Security/
  12_Analytical_Queries/
data/
demo/
docs/
performance/
tests/
```

## Thiết lập database

Tạo database và chạy các script theo thứ tự sau:

### 1. Database

```sql
database/01_Database/01_Create_Database.sql
```

Script này tạo database `MiniERP` và đặt recovery model thành `FULL`.

### 2. Schema và sequence

```sql
database/02_Schemas/01_Create_Schemas_And_Sequences.sql
```

### 3. Partitioning

```sql
database/06_Partitioning/01_Create_Partition_Function_And_Scheme.sql
```

Chạy script này trước khi tạo `inventory.InventoryTransactions`.

### 4. Bảng

Chạy tất cả file trong:

```text
database/03_Tables/
```

Chạy theo thứ tự số từ `01_Create_MasterData_Tables.sql` đến `07_Create_Audit_Tables.sql`.

### 5. Constraint và index

Chạy các file sau:

```text
database/04_Constraints/01_Create_Foreign_Keys.sql
database/05_Indexes/Create_Indexes.sql
```

### 6. Function, view, procedure và trigger

Chạy theo thứ tự sau:

```text
database/07_Functions/01_Create_Functions.sql
database/08_Stored_Procedures/01_Purchasing_Procedures.sql
database/08_Stored_Procedures/02_Sales_Procedures.sql
database/08_Stored_Procedures/03_Inventory_Procedures.sql
database/08_Stored_Procedures/04_Finance_Procedures.sql
database/09_Views/01_Create_Views.sql
database/10_Triggers/01_Create_Triggers.sql
```

### 7. Dữ liệu mẫu

Chạy:

```text
data/master_data.sql
data/transaction_data.sql
```

### 8. Bảo mật

Chạy:

```text
database/11_Security/01_Create_Roles_And_Permissions.sql
```

Các demo user là database user được tạo bằng `WITHOUT LOGIN`. Chúng được dùng cho test `EXECUTE AS` và không chứa thông tin đăng nhập.


## Demo

Chạy các script demo sau khi đã cài database, dữ liệu mẫu, procedure, view và security.

Chạy `demo/01_Master_Data_Demo.sql` đến `demo/09_Exception_And_Concurrency_Demo.sql` theo thứ tự số.

Demo exception và concurrency bao gồm:

- Thao tác mua hàng và bán hàng không hợp lệ
- Xác nhận trùng
- Hủy không hợp lệ
- Tồn kho không đủ
- Phân bổ quá số tiền còn nợ
- Phân bổ chéo giữa các khách hàng
- Rollback chuyển kho
- Duyệt đơn bán đồng thời

Để kiểm tra RBAC, chạy:

```text
tests/01_Test_RBAC_Permissions.sql
```

Script này cũng liên quan đến kiểm tra trigger ghi audit.

## Truy vấn phân tích

Chạy các file trong:

```text
database/12_Analytical_Queries/
```

Các file bao gồm aggregation, join, CTE, window function, phân tích bán hàng, tồn kho, tài chính, khách hàng và nhà cung cấp.

## Benchmark hiệu năng

Chạy:

```text
performance/index_partition_benchmark_200k_rows.sql
```

Bật Actual Execution Plan trong SSMS trước khi chạy. Script tạo các bảng benchmark riêng và so sánh bảng thông thường với bảng đã phân vùng.

Kết quả đã chạy trên SQL Server Ubuntu hiện tại được lưu tại `performance/benchmark_evidence.md`.

## Tài liệu

- `docs/01_business_requirements.md`
- `docs/02_use_cases.md`
- `docs/03_business_process.md`
- `docs/04_erd.md`
- `docs/05_data_dictionary.md`
