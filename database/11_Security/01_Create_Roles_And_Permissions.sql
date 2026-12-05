/*==============================================================================
  File:        database/11_Security/01_Create_Roles_And_Permissions.sql
  Project:     Mini ERP SQL Server 2022 (Lean Edition)
  Stage:       Stage 5 - Role-Based Access Control (6 Roles, 6 Users WITHOUT LOGIN)
  Description: Grants least-privilege EXECUTE on 35 SPs, SELECT on 5 Views & 2 iTVFs;
               explicitly DENIES direct DML on transaction schemas.
==============================================================================*/

USE MiniERP;
GO
SET NOCOUNT ON;
GO

-- 1. Roles
IF DATABASE_PRINCIPAL_ID(N'role_Admin')      IS NULL CREATE ROLE role_Admin;
IF DATABASE_PRINCIPAL_ID(N'role_Manager')    IS NULL CREATE ROLE role_Manager;
IF DATABASE_PRINCIPAL_ID(N'role_Purchasing') IS NULL CREATE ROLE role_Purchasing;
IF DATABASE_PRINCIPAL_ID(N'role_Sales')      IS NULL CREATE ROLE role_Sales;
IF DATABASE_PRINCIPAL_ID(N'role_Warehouse')  IS NULL CREATE ROLE role_Warehouse;
IF DATABASE_PRINCIPAL_ID(N'role_Accountant') IS NULL CREATE ROLE role_Accountant;
GO

-- 2. Portable Demo Users (WITHOUT LOGIN -> zero credentials in GitHub)
IF DATABASE_PRINCIPAL_ID(N'usr_admin')      IS NULL CREATE USER usr_admin      WITHOUT LOGIN;
IF DATABASE_PRINCIPAL_ID(N'usr_manager')    IS NULL CREATE USER usr_manager    WITHOUT LOGIN;
IF DATABASE_PRINCIPAL_ID(N'usr_purchasing') IS NULL CREATE USER usr_purchasing WITHOUT LOGIN;
IF DATABASE_PRINCIPAL_ID(N'usr_sales')      IS NULL CREATE USER usr_sales      WITHOUT LOGIN;
IF DATABASE_PRINCIPAL_ID(N'usr_warehouse')  IS NULL CREATE USER usr_warehouse  WITHOUT LOGIN;
IF DATABASE_PRINCIPAL_ID(N'usr_accountant') IS NULL CREATE USER usr_accountant WITHOUT LOGIN;
GO

ALTER ROLE role_Admin      ADD MEMBER usr_admin;
ALTER ROLE role_Manager    ADD MEMBER usr_manager;
ALTER ROLE role_Purchasing ADD MEMBER usr_purchasing;
ALTER ROLE role_Sales      ADD MEMBER usr_sales;
ALTER ROLE role_Warehouse  ADD MEMBER usr_warehouse;
ALTER ROLE role_Accountant ADD MEMBER usr_accountant;
GO

-- 3. Role Permissions
-- role_Admin
GRANT SELECT, INSERT, UPDATE ON SCHEMA::md       TO role_Admin;
GRANT SELECT, INSERT, UPDATE ON SCHEMA::security TO role_Admin;
GRANT SELECT                 ON SCHEMA::audit    TO role_Admin;
GRANT SELECT ON inventory.vw_InventorySummary      TO role_Admin;
GRANT SELECT ON sales.vw_SalesOrderSummary         TO role_Admin;
GRANT SELECT ON purchasing.vw_PurchaseOrderSummary TO role_Admin;
GRANT SELECT ON finance.vw_CustomerOutstanding     TO role_Admin;
GRANT SELECT ON finance.vw_SupplierOutstanding     TO role_Admin;

-- role_Manager
GRANT SELECT ON SCHEMA::md    TO role_Manager;
GRANT SELECT ON SCHEMA::audit TO role_Manager;
GRANT SELECT ON inventory.vw_InventorySummary      TO role_Manager;
GRANT SELECT ON sales.vw_SalesOrderSummary         TO role_Manager;
GRANT SELECT ON purchasing.vw_PurchaseOrderSummary TO role_Manager;
GRANT SELECT ON finance.vw_CustomerOutstanding     TO role_Manager;
GRANT SELECT ON finance.vw_SupplierOutstanding     TO role_Manager;
GRANT SELECT ON finance.fn_GetCustomerOutstanding  TO role_Manager;
GRANT SELECT ON finance.fn_GetSupplierOutstanding  TO role_Manager;
GRANT EXECUTE ON purchasing.usp_ApprovePurchaseOrder  TO role_Manager;
GRANT EXECUTE ON sales.usp_ApproveSalesOrder          TO role_Manager;
GRANT EXECUTE ON inventory.usp_ApproveStockAdjustment TO role_Manager;
GRANT EXECUTE ON inventory.usp_GetInventoryBalance    TO role_Manager;
GRANT EXECUTE ON inventory.usp_ReconcileInventory     TO role_Manager;
GRANT EXECUTE ON finance.usp_GetCustomerOutstanding   TO role_Manager;
GRANT EXECUTE ON finance.usp_GetSupplierOutstanding   TO role_Manager;

-- role_Purchasing
GRANT SELECT ON SCHEMA::md TO role_Purchasing;
GRANT SELECT ON purchasing.vw_PurchaseOrderSummary TO role_Purchasing;
GRANT SELECT ON inventory.vw_InventorySummary      TO role_Purchasing;
GRANT EXECUTE ON purchasing.usp_CreatePurchaseOrder    TO role_Purchasing;
GRANT EXECUTE ON purchasing.usp_AddPurchaseOrderDetail TO role_Purchasing;
GRANT EXECUTE ON purchasing.usp_SubmitPurchaseOrder    TO role_Purchasing;
GRANT EXECUTE ON purchasing.usp_CancelPurchaseOrder    TO role_Purchasing;

-- role_Sales
GRANT SELECT ON SCHEMA::md TO role_Sales;
GRANT SELECT ON sales.vw_SalesOrderSummary    TO role_Sales;
GRANT SELECT ON inventory.vw_InventorySummary TO role_Sales;
GRANT EXECUTE ON sales.usp_CreateSalesOrder        TO role_Sales;
GRANT EXECUTE ON sales.usp_AddSalesOrderDetail     TO role_Sales;
GRANT EXECUTE ON sales.usp_SubmitSalesOrder        TO role_Sales;
GRANT EXECUTE ON sales.usp_CancelSalesOrder        TO role_Sales;
GRANT EXECUTE ON inventory.usp_GetInventoryBalance TO role_Sales;

-- role_Warehouse
GRANT SELECT ON SCHEMA::md TO role_Warehouse;
GRANT SELECT ON inventory.vw_InventorySummary      TO role_Warehouse;
GRANT SELECT ON purchasing.vw_PurchaseOrderSummary TO role_Warehouse;
GRANT SELECT ON sales.vw_SalesOrderSummary         TO role_Warehouse;
GRANT EXECUTE ON purchasing.usp_CreateGoodsReceipt      TO role_Warehouse;
GRANT EXECUTE ON purchasing.usp_AddGoodsReceiptDetail   TO role_Warehouse;
GRANT EXECUTE ON purchasing.usp_ConfirmGoodsReceipt     TO role_Warehouse;
GRANT EXECUTE ON sales.usp_CreateDelivery               TO role_Warehouse;
GRANT EXECUTE ON sales.usp_AddDeliveryDetail            TO role_Warehouse;
GRANT EXECUTE ON sales.usp_ConfirmDelivery              TO role_Warehouse;
GRANT EXECUTE ON inventory.usp_GetInventoryBalance      TO role_Warehouse;
GRANT EXECUTE ON inventory.usp_CreateStockTransfer      TO role_Warehouse;
GRANT EXECUTE ON inventory.usp_AddStockTransferDetail   TO role_Warehouse;
GRANT EXECUTE ON inventory.usp_ConfirmStockTransfer     TO role_Warehouse;
GRANT EXECUTE ON inventory.usp_CreateStockAdjustment    TO role_Warehouse;
GRANT EXECUTE ON inventory.usp_AddStockAdjustmentDetail TO role_Warehouse;
GRANT EXECUTE ON inventory.usp_ConfirmStockAdjustment   TO role_Warehouse;
GRANT EXECUTE ON inventory.usp_ReconcileInventory       TO role_Warehouse;

-- role_Accountant
GRANT SELECT ON SCHEMA::md TO role_Accountant;
GRANT SELECT ON finance.vw_CustomerOutstanding    TO role_Accountant;
GRANT SELECT ON finance.vw_SupplierOutstanding    TO role_Accountant;
GRANT SELECT ON finance.fn_GetCustomerOutstanding TO role_Accountant;
GRANT SELECT ON finance.fn_GetSupplierOutstanding TO role_Accountant;
GRANT EXECUTE ON purchasing.usp_CreateSupplierInvoice TO role_Accountant;
GRANT EXECUTE ON purchasing.usp_PostSupplierInvoice   TO role_Accountant;
GRANT EXECUTE ON sales.usp_CreateSalesInvoice         TO role_Accountant;
GRANT EXECUTE ON sales.usp_PostSalesInvoice           TO role_Accountant;
GRANT EXECUTE ON finance.usp_RecordCustomerReceipt    TO role_Accountant;
GRANT EXECUTE ON finance.usp_AllocateCustomerReceipt  TO role_Accountant;
GRANT EXECUTE ON finance.usp_RecordSupplierPayment    TO role_Accountant;
GRANT EXECUTE ON finance.usp_AllocateSupplierPayment  TO role_Accountant;
GRANT EXECUTE ON finance.usp_GetCustomerOutstanding   TO role_Accountant;
GRANT EXECUTE ON finance.usp_GetSupplierOutstanding   TO role_Accountant;
GO

-- 4. Explicit DENY direct DML on transaction schemas (forces SP usage via ownership chaining)
DENY INSERT, UPDATE, DELETE ON SCHEMA::purchasing TO role_Manager, role_Purchasing, role_Sales, role_Warehouse, role_Accountant;
DENY INSERT, UPDATE, DELETE ON SCHEMA::sales      TO role_Manager, role_Purchasing, role_Sales, role_Warehouse, role_Accountant;
DENY INSERT, UPDATE, DELETE ON SCHEMA::inventory  TO role_Manager, role_Purchasing, role_Sales, role_Warehouse, role_Accountant;
DENY INSERT, UPDATE, DELETE ON SCHEMA::finance    TO role_Manager, role_Purchasing, role_Sales, role_Warehouse, role_Accountant;
GO

PRINT N'[OK] RBAC Roles, Users & least-privilege permissions configured.';
GO
