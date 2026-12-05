/*==============================================================================
  Description: Create all 74 Foreign Key constraints (NO ACTION on delete
               to prevent accidental cascading deletes of financial/stock history).
==============================================================================*/

USE MiniERP;
GO

ALTER TABLE md.Categories ADD CONSTRAINT FK_Categories_Parent FOREIGN KEY (ParentCategoryID) REFERENCES md.Categories (CategoryID);
ALTER TABLE md.Products ADD CONSTRAINT FK_Products_Categories FOREIGN KEY (CategoryID) REFERENCES md.Categories (CategoryID);
ALTER TABLE md.Products ADD CONSTRAINT FK_Products_Units FOREIGN KEY (UnitID) REFERENCES md.Units (UnitID);
ALTER TABLE purchasing.PurchaseOrders ADD CONSTRAINT FK_PO_Suppliers FOREIGN KEY (SupplierID) REFERENCES md.Suppliers (SupplierID);
ALTER TABLE purchasing.PurchaseOrders ADD CONSTRAINT FK_PO_Warehouses FOREIGN KEY (WarehouseID) REFERENCES md.Warehouses (WarehouseID);
ALTER TABLE purchasing.PurchaseOrders ADD CONSTRAINT FK_PO_CreatedBy FOREIGN KEY (CreatedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE purchasing.PurchaseOrders ADD CONSTRAINT FK_PO_ApprovedBy FOREIGN KEY (ApprovedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE purchasing.PurchaseOrderDetails ADD CONSTRAINT FK_PODetails_PO FOREIGN KEY (PurchaseOrderID) REFERENCES purchasing.PurchaseOrders (PurchaseOrderID);
ALTER TABLE purchasing.PurchaseOrderDetails ADD CONSTRAINT FK_PODetails_Products FOREIGN KEY (ProductID) REFERENCES md.Products (ProductID);
ALTER TABLE purchasing.GoodsReceipts ADD CONSTRAINT FK_GR_PO FOREIGN KEY (PurchaseOrderID) REFERENCES purchasing.PurchaseOrders (PurchaseOrderID);
ALTER TABLE purchasing.GoodsReceipts ADD CONSTRAINT FK_GR_Warehouses FOREIGN KEY (WarehouseID) REFERENCES md.Warehouses (WarehouseID);
ALTER TABLE purchasing.GoodsReceipts ADD CONSTRAINT FK_GR_ReceivedBy FOREIGN KEY (ReceivedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE purchasing.GoodsReceipts ADD CONSTRAINT FK_GR_ConfirmedBy FOREIGN KEY (ConfirmedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE purchasing.GoodsReceiptDetails ADD CONSTRAINT FK_GRDetails_GR FOREIGN KEY (GoodsReceiptID) REFERENCES purchasing.GoodsReceipts (GoodsReceiptID);
ALTER TABLE purchasing.GoodsReceiptDetails ADD CONSTRAINT FK_GRDetails_PODetails FOREIGN KEY (PurchaseOrderDetailID) REFERENCES purchasing.PurchaseOrderDetails (PurchaseOrderDetailID);
ALTER TABLE purchasing.GoodsReceiptDetails ADD CONSTRAINT FK_GRDetails_Products FOREIGN KEY (ProductID) REFERENCES md.Products (ProductID);
ALTER TABLE purchasing.SupplierInvoices ADD CONSTRAINT FK_SuppInv_Suppliers FOREIGN KEY (SupplierID) REFERENCES md.Suppliers (SupplierID);
ALTER TABLE purchasing.SupplierInvoices ADD CONSTRAINT FK_SuppInv_GR FOREIGN KEY (GoodsReceiptID) REFERENCES purchasing.GoodsReceipts (GoodsReceiptID);
ALTER TABLE purchasing.SupplierInvoices ADD CONSTRAINT FK_SuppInv_CreatedBy FOREIGN KEY (CreatedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE purchasing.SupplierInvoices ADD CONSTRAINT FK_SuppInv_PostedBy FOREIGN KEY (PostedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE purchasing.SupplierInvoiceDetails ADD CONSTRAINT FK_SuppInvDetails_Inv FOREIGN KEY (SupplierInvoiceID) REFERENCES purchasing.SupplierInvoices (SupplierInvoiceID);
ALTER TABLE purchasing.SupplierInvoiceDetails ADD CONSTRAINT FK_SuppInvDetails_GRDet FOREIGN KEY (GoodsReceiptDetailID) REFERENCES purchasing.GoodsReceiptDetails (GoodsReceiptDetailID);
ALTER TABLE purchasing.SupplierInvoiceDetails ADD CONSTRAINT FK_SuppInvDetails_Prod FOREIGN KEY (ProductID) REFERENCES md.Products (ProductID);
ALTER TABLE sales.SalesOrders ADD CONSTRAINT FK_SO_Customers FOREIGN KEY (CustomerID) REFERENCES md.Customers (CustomerID);
ALTER TABLE sales.SalesOrders ADD CONSTRAINT FK_SO_Warehouses FOREIGN KEY (WarehouseID) REFERENCES md.Warehouses (WarehouseID);
ALTER TABLE sales.SalesOrders ADD CONSTRAINT FK_SO_CreatedBy FOREIGN KEY (CreatedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE sales.SalesOrders ADD CONSTRAINT FK_SO_ApprovedBy FOREIGN KEY (ApprovedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE sales.SalesOrderDetails ADD CONSTRAINT FK_SODetails_SO FOREIGN KEY (SalesOrderID) REFERENCES sales.SalesOrders (SalesOrderID);
ALTER TABLE sales.SalesOrderDetails ADD CONSTRAINT FK_SODetails_Products FOREIGN KEY (ProductID) REFERENCES md.Products (ProductID);
ALTER TABLE sales.Deliveries ADD CONSTRAINT FK_Del_SO FOREIGN KEY (SalesOrderID) REFERENCES sales.SalesOrders (SalesOrderID);
ALTER TABLE sales.Deliveries ADD CONSTRAINT FK_Del_Warehouses FOREIGN KEY (WarehouseID) REFERENCES md.Warehouses (WarehouseID);
ALTER TABLE sales.Deliveries ADD CONSTRAINT FK_Del_DeliveredBy FOREIGN KEY (DeliveredBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE sales.Deliveries ADD CONSTRAINT FK_Del_ConfirmedBy FOREIGN KEY (ConfirmedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE sales.DeliveryDetails ADD CONSTRAINT FK_DelDetails_Del FOREIGN KEY (DeliveryID) REFERENCES sales.Deliveries (DeliveryID);
ALTER TABLE sales.DeliveryDetails ADD CONSTRAINT FK_DelDetails_SODetails FOREIGN KEY (SalesOrderDetailID) REFERENCES sales.SalesOrderDetails (SalesOrderDetailID);
ALTER TABLE sales.DeliveryDetails ADD CONSTRAINT FK_DelDetails_Products FOREIGN KEY (ProductID) REFERENCES md.Products (ProductID);
ALTER TABLE sales.SalesInvoices ADD CONSTRAINT FK_SalesInv_Customers FOREIGN KEY (CustomerID) REFERENCES md.Customers (CustomerID);
ALTER TABLE sales.SalesInvoices ADD CONSTRAINT FK_SalesInv_Del FOREIGN KEY (DeliveryID) REFERENCES sales.Deliveries (DeliveryID);
ALTER TABLE sales.SalesInvoices ADD CONSTRAINT FK_SalesInv_CreatedBy FOREIGN KEY (CreatedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE sales.SalesInvoices ADD CONSTRAINT FK_SalesInv_PostedBy FOREIGN KEY (PostedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE sales.SalesInvoiceDetails ADD CONSTRAINT FK_SalesInvDet_Inv FOREIGN KEY (SalesInvoiceID) REFERENCES sales.SalesInvoices (SalesInvoiceID);
ALTER TABLE sales.SalesInvoiceDetails ADD CONSTRAINT FK_SalesInvDet_DelDet FOREIGN KEY (DeliveryDetailID) REFERENCES sales.DeliveryDetails (DeliveryDetailID);
ALTER TABLE sales.SalesInvoiceDetails ADD CONSTRAINT FK_SalesInvDet_Prod FOREIGN KEY (ProductID) REFERENCES md.Products (ProductID);
ALTER TABLE inventory.InventoryBalances ADD CONSTRAINT FK_InvBal_Warehouses FOREIGN KEY (WarehouseID) REFERENCES md.Warehouses (WarehouseID);
ALTER TABLE inventory.InventoryBalances ADD CONSTRAINT FK_InvBal_Products FOREIGN KEY (ProductID) REFERENCES md.Products (ProductID);
ALTER TABLE inventory.InventoryTransactions ADD CONSTRAINT FK_InvTxn_Warehouses FOREIGN KEY (WarehouseID) REFERENCES md.Warehouses (WarehouseID);
ALTER TABLE inventory.InventoryTransactions ADD CONSTRAINT FK_InvTxn_Products FOREIGN KEY (ProductID) REFERENCES md.Products (ProductID);
ALTER TABLE inventory.InventoryTransactions ADD CONSTRAINT FK_InvTxn_CreatedBy FOREIGN KEY (CreatedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE inventory.StockTransfers ADD CONSTRAINT FK_StockTrf_FromWH FOREIGN KEY (FromWarehouseID) REFERENCES md.Warehouses (WarehouseID);
ALTER TABLE inventory.StockTransfers ADD CONSTRAINT FK_StockTrf_ToWH FOREIGN KEY (ToWarehouseID) REFERENCES md.Warehouses (WarehouseID);
ALTER TABLE inventory.StockTransfers ADD CONSTRAINT FK_StockTrf_CreatedBy FOREIGN KEY (CreatedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE inventory.StockTransfers ADD CONSTRAINT FK_StockTrf_ConfirmedBy FOREIGN KEY (ConfirmedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE inventory.StockTransferDetails ADD CONSTRAINT FK_StockTrfDet_Trf FOREIGN KEY (StockTransferID) REFERENCES inventory.StockTransfers (StockTransferID);
ALTER TABLE inventory.StockTransferDetails ADD CONSTRAINT FK_StockTrfDet_Prod FOREIGN KEY (ProductID) REFERENCES md.Products (ProductID);
ALTER TABLE inventory.StockAdjustments ADD CONSTRAINT FK_StockAdj_Warehouses FOREIGN KEY (WarehouseID) REFERENCES md.Warehouses (WarehouseID);
ALTER TABLE inventory.StockAdjustments ADD CONSTRAINT FK_StockAdj_CreatedBy FOREIGN KEY (CreatedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE inventory.StockAdjustments ADD CONSTRAINT FK_StockAdj_ApprovedBy FOREIGN KEY (ApprovedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE inventory.StockAdjustmentDetails ADD CONSTRAINT FK_StockAdjDet_Adj FOREIGN KEY (StockAdjustmentID) REFERENCES inventory.StockAdjustments (StockAdjustmentID);
ALTER TABLE inventory.StockAdjustmentDetails ADD CONSTRAINT FK_StockAdjDet_Prod FOREIGN KEY (ProductID) REFERENCES md.Products (ProductID);
ALTER TABLE finance.CustomerReceipts ADD CONSTRAINT FK_CustRec_Customers FOREIGN KEY (CustomerID) REFERENCES md.Customers (CustomerID);
ALTER TABLE finance.CustomerReceipts ADD CONSTRAINT FK_CustRec_CreatedBy FOREIGN KEY (CreatedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE finance.CustomerReceiptAllocations ADD CONSTRAINT FK_CustAlloc_Receipt FOREIGN KEY (CustomerReceiptID) REFERENCES finance.CustomerReceipts (CustomerReceiptID);
ALTER TABLE finance.CustomerReceiptAllocations ADD CONSTRAINT FK_CustAlloc_SalesInv FOREIGN KEY (SalesInvoiceID) REFERENCES sales.SalesInvoices (SalesInvoiceID);
ALTER TABLE finance.CustomerReceiptAllocations ADD CONSTRAINT FK_CustAlloc_AllocBy FOREIGN KEY (AllocatedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE finance.SupplierPayments ADD CONSTRAINT FK_SuppPay_Suppliers FOREIGN KEY (SupplierID) REFERENCES md.Suppliers (SupplierID);
ALTER TABLE finance.SupplierPayments ADD CONSTRAINT FK_SuppPay_CreatedBy FOREIGN KEY (CreatedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE finance.SupplierPaymentAllocations ADD CONSTRAINT FK_SuppAlloc_Payment FOREIGN KEY (SupplierPaymentID) REFERENCES finance.SupplierPayments (SupplierPaymentID);
ALTER TABLE finance.SupplierPaymentAllocations ADD CONSTRAINT FK_SuppAlloc_SuppInv FOREIGN KEY (SupplierInvoiceID) REFERENCES purchasing.SupplierInvoices (SupplierInvoiceID);
ALTER TABLE finance.SupplierPaymentAllocations ADD CONSTRAINT FK_SuppAlloc_AllocBy FOREIGN KEY (AllocatedBy) REFERENCES md.Employees (EmployeeID);
ALTER TABLE security.Users ADD CONSTRAINT FK_Users_Employees FOREIGN KEY (EmployeeID) REFERENCES md.Employees (EmployeeID);
ALTER TABLE security.UserRoles ADD CONSTRAINT FK_UserRoles_Users FOREIGN KEY (UserID) REFERENCES security.Users (UserID);
ALTER TABLE security.UserRoles ADD CONSTRAINT FK_UserRoles_Roles FOREIGN KEY (RoleID) REFERENCES security.Roles (RoleID);
ALTER TABLE security.UserRoles ADD CONSTRAINT FK_UserRoles_AssignedBy FOREIGN KEY (AssignedBy) REFERENCES security.Users (UserID);
ALTER TABLE audit.DocumentStatusHistory ADD CONSTRAINT FK_DocHist_ChangedBy FOREIGN KEY (ChangedBy) REFERENCES md.Employees (EmployeeID);
GO

