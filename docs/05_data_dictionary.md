# Data Dictionary - Mini ERP SQL Server

Tài liệu này mô tả đúng cấu trúc hiện tại của 34 bảng trong database `MiniERP`.

## Quy ước

- `PK`: Primary Key; `FK`: Foreign Key; `UQ`: Unique Constraint; `CK`: Check Constraint.
- Kiểu `DATETIME2(3)` dùng độ chính xác milliseconds.
- Các cột `LineTotal` và `QuantityAvailable` là computed/persisted columns.

## 1. Schema `md` - Master Data (7 bảng)

### `md.Categories`
`CategoryID PK`; `CategoryCode UQ`; `CategoryName`; `ParentCategoryID FK -> self`; `Description`; `IsActive`; `CreatedAt`; `UpdatedAt`.

### `md.Units`
`UnitID PK`; `UnitCode UQ`; `UnitName`; `IsActive`; `CreatedAt`.

### `md.Products`
`ProductID PK`; `ProductCode UQ`; `ProductName`; `CategoryID FK`; `UnitID FK`; `StandardCost`; `ListPrice`; `ReorderLevel`; `IsActive`; `CreatedAt`; `UpdatedAt`.

### `md.Customers`
`CustomerID PK`; `CustomerCode UQ`; `CustomerName`; `TaxCode`; `Phone`; `Email`; `Address`; `PaymentTermDays`; `CreditLimit`; `IsActive`; `CreatedAt`; `UpdatedAt`.

### `md.Suppliers`
`SupplierID PK`; `SupplierCode UQ`; `SupplierName`; `TaxCode`; `Phone`; `Email`; `Address`; `PaymentTermDays`; `IsActive`; `CreatedAt`; `UpdatedAt`.

### `md.Warehouses`
`WarehouseID PK`; `WarehouseCode UQ`; `WarehouseName`; `Address`; `IsActive`; `CreatedAt`.

### `md.Employees`
`EmployeeID PK`; `EmployeeCode UQ`; `FullName`; `Department`; `JobTitle`; `Email UQ`; `Phone`; `IsActive`; `CreatedAt`.

## 2. Schema `purchasing` - Mua hàng (6 bảng)

### `purchasing.PurchaseOrders`
`PurchaseOrderID PK`; `PONumber UQ`; `SupplierID FK`; `WarehouseID FK`; `OrderDate`; `ExpectedDate`; `Status`; `TotalAmount`; `Notes`; `CreatedBy FK`; `CreatedAt`; `ApprovedBy FK`; `ApprovedAt`.

`Status`: `Draft`, `Submitted`, `Approved`, `Rejected`, `PartiallyReceived`, `Completed`, `Cancelled`.

### `purchasing.PurchaseOrderDetails`
`PurchaseOrderDetailID PK`; `PurchaseOrderID FK`; `ProductID FK`; `QuantityOrdered`; `QuantityReceived`; `UnitPrice`; `DiscountPercent`; `LineTotal` là computed/persisted.

### `purchasing.GoodsReceipts`
`GoodsReceiptID PK`; `GRNumber UQ`; `PurchaseOrderID FK`; `WarehouseID FK`; `ReceiptDate`; `Status`; `Notes`; `ReceivedBy FK`; `CreatedAt`; `ConfirmedBy FK`; `ConfirmedAt`.

`Status`: `Draft`, `Confirmed`, `Cancelled`.

### `purchasing.GoodsReceiptDetails`
`GoodsReceiptDetailID PK`; `GoodsReceiptID FK`; `PurchaseOrderDetailID FK`; `ProductID FK`; `QuantityReceived`.

### `purchasing.SupplierInvoices`
`SupplierInvoiceID PK`; `InvoiceNumber UQ`; `SupplierID FK`; `GoodsReceiptID FK/UQ`; `InvoiceDate`; `DueDate`; `DocumentStatus`; `PaymentStatus`; `TotalAmount`; `PaidAmount`; `Notes`; `CreatedBy FK`; `CreatedAt`; `PostedBy FK`; `PostedAt`.

`DocumentStatus`: `Draft`, `Posted`, `Cancelled`; `PaymentStatus`: `Unpaid`, `PartiallyPaid`, `Paid`.

### `purchasing.SupplierInvoiceDetails`
`SupplierInvoiceDetailID PK`; `SupplierInvoiceID FK`; `GoodsReceiptDetailID FK`; `ProductID FK`; `Quantity`; `UnitPrice`; `DiscountPercent`; `LineTotal` là computed/persisted.

## 3. Schema `sales` - Bán hàng (6 bảng)

### `sales.SalesOrders`
`SalesOrderID PK`; `SONumber UQ`; `CustomerID FK`; `WarehouseID FK`; `OrderDate`; `RequestedDate`; `Status`; `TotalAmount`; `Notes`; `CreatedBy FK`; `CreatedAt`; `ApprovedBy FK`; `ApprovedAt`.

`Status`: `Draft`, `Submitted`, `Approved`, `Rejected`, `PartiallyDelivered`, `Completed`, `Cancelled`.

### `sales.SalesOrderDetails`
`SalesOrderDetailID PK`; `SalesOrderID FK`; `ProductID FK`; `QuantityOrdered`; `QuantityDelivered`; `UnitPrice`; `DiscountPercent`; `LineTotal` là computed/persisted.

### `sales.Deliveries`
`DeliveryID PK`; `DeliveryNumber UQ`; `SalesOrderID FK`; `WarehouseID FK`; `DeliveryDate`; `Status`; `Notes`; `DeliveredBy FK`; `CreatedAt`; `ConfirmedBy FK`; `ConfirmedAt`.

`Status`: `Draft`, `Confirmed`, `Cancelled`.

### `sales.DeliveryDetails`
`DeliveryDetailID PK`; `DeliveryID FK`; `SalesOrderDetailID FK`; `ProductID FK`; `QuantityDelivered`.

### `sales.SalesInvoices`
`SalesInvoiceID PK`; `InvoiceNumber UQ`; `CustomerID FK`; `DeliveryID FK/UQ`; `InvoiceDate`; `DueDate`; `DocumentStatus`; `PaymentStatus`; `TotalAmount`; `PaidAmount`; `Notes`; `CreatedBy FK`; `CreatedAt`; `PostedBy FK`; `PostedAt`.

`DocumentStatus`: `Draft`, `Posted`, `Cancelled`; `PaymentStatus`: `Unpaid`, `PartiallyPaid`, `Paid`.

### `sales.SalesInvoiceDetails`
`SalesInvoiceDetailID PK`; `SalesInvoiceID FK`; `DeliveryDetailID FK`; `ProductID FK`; `Quantity`; `UnitPrice`; `DiscountPercent`; `LineTotal` là computed/persisted.

## 4. Schema `inventory` - Quản lý kho (6 bảng)

### `inventory.InventoryBalances`
Khóa phức hợp `(WarehouseID, ProductID)`. Cột gồm `WarehouseID FK`, `ProductID FK`, `QuantityOnHand`, `QuantityReserved`, `QuantityAvailable` computed/persisted và `LastUpdatedAt`.

### `inventory.InventoryTransactions`
Bảng partition theo `TransactionDate` trên partition scheme `ps_InventoryTransactions_Date`. PK phức hợp `(InventoryTransactionID, TransactionDate)`.

Các cột: `InventoryTransactionID`, `TransactionDate`, `TransactionTimestamp`, `WarehouseID FK`, `ProductID FK`, `TransactionType`, `QuantityChange`, `BalanceAfter`, `ReferenceType`, `ReferenceID`, `ReferenceNumber`, `CreatedBy FK`, `Notes`.

`TransactionType`: `RECEIPT`, `ISSUE`, `TRANSFER_OUT`, `TRANSFER_IN`, `ADJUSTMENT_IN`, `ADJUSTMENT_OUT`.

`ReferenceType`: `GOODS_RECEIPT`, `DELIVERY`, `STOCK_TRANSFER`, `STOCK_ADJUSTMENT`.

### `inventory.StockTransfers`
`StockTransferID PK`; `TransferNumber UQ`, thực tế sinh dạng `TRF-YYYY-NNNNNN`; `FromWarehouseID FK`; `ToWarehouseID FK`; `TransferDate`; `Status`; `Notes`; `CreatedBy FK`; `CreatedAt`; `ConfirmedBy FK`; `ConfirmedAt`.

`Status`: `Draft`, `Confirmed`, `Cancelled`.

### `inventory.StockTransferDetails`
`StockTransferDetailID PK`; `StockTransferID FK`; `ProductID FK`; `Quantity`.

### `inventory.StockAdjustments`
`StockAdjustmentID PK`; `AdjustmentNumber UQ`, thực tế sinh dạng `ADJ-YYYY-NNNNNN`; `WarehouseID FK`; `AdjustmentDate`; `Reason`; `Status`; `CreatedBy FK`; `CreatedAt`; `ApprovedBy FK`; `ApprovedAt`; `ConfirmedAt`.

`Status`: `Draft`, `Approved`, `Confirmed`, `Rejected`, `Cancelled`. Duyệt không cập nhật tồn kho; xác nhận mới ghi ledger.

### `inventory.StockAdjustmentDetails`
`StockAdjustmentDetailID PK`; `StockAdjustmentID FK`; `ProductID FK`; `QuantityDelta`; `Notes`. `QuantityDelta <> 0`.

## 5. Schema `finance` - Công nợ & Thanh toán (4 bảng)

### `finance.CustomerReceipts`
`CustomerReceiptID PK`; `ReceiptNumber UQ`, thực tế sinh dạng `CR-YYYY-NNNNNN`; `CustomerID FK`; `ReceiptDate`; `PaymentMethod`; `Amount`; `AllocatedAmount`; `Status`; `ReferenceNo`; `Notes`; `CreatedBy FK`; `CreatedAt`.

`PaymentMethod`: `Cash`, `BankTransfer`, `Card`, `Other`; `Status`: `Posted`, `Cancelled`.

### `finance.CustomerReceiptAllocations`
`AllocationID PK`; `CustomerReceiptID FK`; `SalesInvoiceID FK`; `AllocatedAmount`; `AllocatedAt`; `AllocatedBy FK`.

### `finance.SupplierPayments`
`SupplierPaymentID PK`; `PaymentNumber UQ`, thực tế sinh dạng `SP-YYYY-NNNNNN`; `SupplierID FK`; `PaymentDate`; `PaymentMethod`; `Amount`; `AllocatedAmount`; `Status`; `ReferenceNo`; `Notes`; `CreatedBy FK`; `CreatedAt`.

`PaymentMethod`: `Cash`, `BankTransfer`, `Card`, `Other`; `Status`: `Posted`, `Cancelled`.

### `finance.SupplierPaymentAllocations`
`AllocationID PK`; `SupplierPaymentID FK`; `SupplierInvoiceID FK`; `AllocatedAmount`; `AllocatedAt`; `AllocatedBy FK`.

## 6. Schema `security` - Tài khoản và vai trò (3 bảng)

### `security.Users`
`UserID PK`; `Username UQ`; `EmployeeID FK/UQ`; `PasswordHash`; `IsActive`; `LastLoginAt`; `CreatedAt`.

Database roles và demo users được khai báo tại `11_Security/01_Create_Roles_And_Permissions.sql`; demo users tạo `WITHOUT LOGIN`.

### `security.Roles`
`RoleID PK`; `RoleName UQ`; `Description`.

### `security.UserRoles`
Khóa phức hợp `(UserID, RoleID)`; `AssignedAt`; `AssignedBy` tham chiếu `security.Users`.

## 7. Schema `audit` - Nhật ký (2 bảng)

### `audit.AuditLogs`
`AuditLogID PK`; `EventTime`; `SchemaName`; `TableName`; `ActionType`; `RecordKey`; `OldValues`; `NewValues`; `PerformedBy`; `HostName`.

`ActionType`: `INSERT`, `UPDATE`, `DELETE`.

### `audit.DocumentStatusHistory`
`HistoryID PK`; `DocumentType`; `DocumentID`; `DocumentNumber`; `OldStatus`; `NewStatus`; `ChangedBy FK -> md.Employees`; `ChangedAt`; `Reason`.

`DocumentType`: `PO`, `GR`, `SUPPLIER_INV`, `SO`, `DELIVERY`, `SALES_INV`, `STOCK_TRANSFER`, `STOCK_ADJUSTMENT`, `CUST_RECEIPT`, `SUPP_PAYMENT`.
