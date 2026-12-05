/*==============================================================================
  File:        demo/01_Master_Data_Demo.sql
  Project:     Mini ERP SQL Server 2022
  Mục tiêu:    Kiểm tra dữ liệu danh mục phục vụ kịch bản End-to-End (Supplier A,
               Customer A, Warehouse A, sản phẩm Laptop Dell và tồn kho ban đầu = 0).
  Thay đổi DL: Không làm thay đổi dữ liệu (Read-only verification).
==============================================================================*/

USE MiniERP;
GO
SET NOCOUNT ON;
GO

PRINT N'--- 1. Nhà cung cấp (Supplier A) ---';
SELECT SupplierID, SupplierCode, SupplierName, PaymentTermDays, IsActive
FROM md.Suppliers
WHERE SupplierID = 1;

PRINT N'--- 2. Khách hàng (Customer A) ---';
SELECT CustomerID, CustomerCode, CustomerName, PaymentTermDays, CreditLimit, IsActive
FROM md.Customers
WHERE CustomerID = 1;

PRINT N'--- 3. Kho hàng (Warehouse A - WH-HN) ---';
SELECT WarehouseID, WarehouseCode, WarehouseName, Address, IsActive
FROM md.Warehouses
WHERE WarehouseID = 1;

PRINT N'--- 4. Sản phẩm demo (Laptop Dell) ---';
SELECT p.ProductID, p.ProductCode, p.ProductName, c.CategoryName, u.UnitName,
       p.StandardCost, p.ListPrice, p.ReorderLevel
FROM md.Products p
JOIN md.Categories c ON c.CategoryID = p.CategoryID
JOIN md.Units u      ON u.UnitID      = p.UnitID
WHERE p.ProductID = 1;

PRINT N'--- 5. Tồn kho ban đầu (Kỳ vọng: OnHand=0, Reserved=0, Available=0) ---';
EXEC inventory.usp_GetInventoryBalance @WarehouseID = 1, @ProductID = 1;
GO
