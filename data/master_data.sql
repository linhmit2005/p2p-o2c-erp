/*==============================================================================
    Description: Seed master data (Categories with 2-level hierarchy, Units,
               12 IT Products, 3 Warehouses, 8 Customers, 5 Suppliers,
               7 Employees, 6 Roles, 7 Users & UserRoles).
  Note:        ProductID = 1 (LAP-DELL-XPS15) at WarehouseID = 1 (WH-HN) is
               reserved at 0 opening stock for the End-to-End Business Demo.
==============================================================================*/

USE MiniERP;
GO
SET NOCOUNT ON;
GO

--------------------------------------------------------------------------------
-- 1. md.Categories (2-level hierarchy to support Recursive CTE analysis)
--------------------------------------------------------------------------------
SET IDENTITY_INSERT md.Categories ON;
INSERT INTO md.Categories (CategoryID, CategoryCode, CategoryName, ParentCategoryID, Description)
VALUES
    (1, 'CAT-COMP',    N'Thiết bị máy tính',      NULL, N'Nhóm thiết bị máy tính và hiển thị'),
    (2, 'CAT-NET',     N'Thiết bị mạng',          NULL, N'Nhóm thiết bị hạ tầng mạng doanh nghiệp'),
    (3, 'CAT-LAPTOP',  N'Laptop doanh nghiệp',    1,    N'Máy tính xách tay phân khúc văn phòng và kỹ thuật'),
    (4, 'CAT-MONITOR', N'Màn hình máy tính',      1,    N'Màn hình đồ họa và văn phòng'),
    (5, 'CAT-ACC',     N'Phụ kiện & Ngoại vi',    1,    N'Bàn phím, chuột, dock kết nối'),
    (6, 'CAT-ROUTER',  N'Router & Firewall',      2,    N'Thiết bị định tuyến và tường lửa'),
    (7, 'CAT-SWITCH',  N'Switch mạng',            2,    N'Thiết bị chuyển mạch L2/L3');
SET IDENTITY_INSERT md.Categories OFF;
GO

--------------------------------------------------------------------------------
-- 2. md.Units
--------------------------------------------------------------------------------
SET IDENTITY_INSERT md.Units ON;
INSERT INTO md.Units (UnitID, UnitCode, UnitName)
VALUES
    (1, 'PCS', N'Chiếc'),
    (2, 'SET', N'Bộ'),
    (3, 'BOX', N'Hộp'),
    (4, 'MTR', N'Mét');
SET IDENTITY_INSERT md.Units OFF;
GO

--------------------------------------------------------------------------------
-- 3. md.Products (12 products; Product 1 = Laptop Dell for E2E demo; Product 12 = unsold item for B03)
--------------------------------------------------------------------------------
SET IDENTITY_INSERT md.Products ON;
INSERT INTO md.Products (ProductID, ProductCode, ProductName, CategoryID, UnitID, StandardCost, ListPrice, ReorderLevel)
VALUES
    (1,  'LAP-DELL-XPS15',  N'Laptop Dell Latitude / XPS Demo',    3, 1, 15000000.00, 18000000.00, 10.000),
    (2,  'LAP-THINK-X1',    N'Laptop Lenovo ThinkPad X1 Carbon',   3, 1, 26000000.00, 32000000.00,  8.000),
    (3,  'LAP-HP-PRO450',   N'Laptop HP ProBook 450 G10',          3, 1, 14500000.00, 17500000.00, 12.000),
    (4,  'LAP-MAC-M3',      N'Apple MacBook Pro 14 M3',            3, 1, 34000000.00, 40000000.00,  5.000),
    (5,  'MON-DELL-U27',    N'Màn hình Dell UltraSharp 27 4K',     4, 1,  9500000.00, 12000000.00, 15.000),
    (6,  'MON-LG-27UP',     N'Màn hình LG 27 inch IPS',            4, 1,  5500000.00,  7200000.00, 15.000),
    (7,  'ACC-LOGI-MX3',    N'Chuột không dây Logitech MX Master', 5, 1,  1800000.00,  2400000.00, 25.000),
    (8,  'ACC-KEY-K2',      N'Bàn phím cơ Keychron K2 Pro',        5, 1,  1900000.00,  2500000.00, 20.000),
    (9,  'ACC-DOCK-WD19',   N'Dock chuyển đổi Dell WD19S',         5, 2,  3800000.00,  4900000.00, 10.000),
    (10, 'NET-CISCO-RV340', N'Router Cisco RV340 Dual WAN',        6, 1,  5200000.00,  6800000.00,  8.000),
    (11, 'NET-SW-24P',      N'Switch Cisco 24 Port Gigabit',       7, 1,  4800000.00,  6200000.00, 10.000),
    (12, 'NET-FW-FORTI40',  N'Firewall FortiGate 40F (Chưa bán)',  6, 1, 11000000.00, 14500000.00,  5.000);
SET IDENTITY_INSERT md.Products OFF;
GO

--------------------------------------------------------------------------------
-- 4. md.Warehouses (3 warehouses)
--------------------------------------------------------------------------------
SET IDENTITY_INSERT md.Warehouses ON;
INSERT INTO md.Warehouses (WarehouseID, WarehouseCode, WarehouseName, Address)
VALUES
    (1, 'WH-HN',  N'Kho Hà Nội (Warehouse A)',          N'KCN Bắc Thăng Long, Đông Anh, Hà Nội'),
    (2, 'WH-HCM', N'Kho TP. Hồ Chí Minh (Warehouse B)', N'KCN Tân Bình, Quận Tân Phú, TP.HCM'),
    (3, 'WH-DN',  N'Kho Đà Nẵng (Warehouse C)',         N'KCN Hòa Khánh, Quận Liên Chiểu, Đà Nẵng');
SET IDENTITY_INSERT md.Warehouses OFF;
GO

--------------------------------------------------------------------------------
-- 5. md.Customers (8 customers; Customer 1 = Customer A; Customer 8 = inactive buyer for B04)
--------------------------------------------------------------------------------
SET IDENTITY_INSERT md.Customers ON;
INSERT INTO md.Customers (CustomerID, CustomerCode, CustomerName, TaxCode, Phone, Email, Address, PaymentTermDays, CreditLimit)
VALUES
    (1, 'CUST-001', N'Công ty TNHH Công nghệ Alpha (Customer A)', '0101234561', '0901000001', 'ap@alpha-tech.vn',    N'Cầu Giấy, Hà Nội',       30, 2000000000.00),
    (2, 'CUST-002', N'Công ty CP Giải pháp Số Sao Việt',          '0101234562', '0901000002', 'finance@saoviet.vn',  N'Đống Đa, Hà Nội',        30, 1500000000.00),
    (3, 'CUST-003', N'Công ty TNHH Thương mại Minh Phát',         '0301234563', '0901000003', 'buy@minhphat.vn',     N'Quận 1, TP.HCM',         15, 1000000000.00),
    (4, 'CUST-004', N'Tập đoàn Bán lẻ Đông Dương',                '0301234564', '0901000004', 'proc@dongduong.vn',   N'Quận 7, TP.HCM',         45, 3000000000.00),
    (5, 'CUST-005', N'Công ty CP Hệ thống Thông tin Miền Trung',  '0401234565', '0901000005', 'ketoan@mientrung.vn', N'Hải Châu, Đà Nẵng',      30,  800000000.00),
    (6, 'CUST-006', N'Công ty TNHH Phần mềm Nam Bắc',             '0101234566', '0901000006', 'acct@nambac.vn',      N'Thanh Xuân, Hà Nội',     30, 1200000000.00),
    (7, 'CUST-007', N'Công ty CP Logistics Đại Dương',            '0301234567', '0901000007', 'ap@daiduonglog.vn',   N'Bình Thạnh, TP.HCM',     60, 1800000000.00),
    (8, 'CUST-008', N'Công ty TNHH Tư vấn Khởi Nguyên (Chưa mua)','0101234568', '0901000008', 'info@khoinguyen.vn',  N'Ba Đình, Hà Nội',        30,  500000000.00);
SET IDENTITY_INSERT md.Customers OFF;
GO

--------------------------------------------------------------------------------
-- 6. md.Suppliers (5 suppliers; Supplier 1 = Supplier A)
--------------------------------------------------------------------------------
SET IDENTITY_INSERT md.Suppliers ON;
INSERT INTO md.Suppliers (SupplierID, SupplierCode, SupplierName, TaxCode, Phone, Email, Address, PaymentTermDays)
VALUES
    (1, 'SUP-001', N'Công ty Phân phối Dell Việt Nam (Supplier A)', '0109988771', '02439990001', 'sales@dell-dist.vn',    N'Nam Từ Liêm, Hà Nội', 30),
    (2, 'SUP-002', N'Công ty CP Phân phối Công nghệ FPT Synnex',    '0109988772', '02439990002', 'b2b@synnex-demo.vn',    N'Cầu Giấy, Hà Nội',    30),
    (3, 'SUP-003', N'Công ty TNHH Thiết bị Hiển thị Toàn Cầu',      '0309988773', '02839990003', 'order@displayglobal.vn',N'Quận 3, TP.HCM',      45),
    (4, 'SUP-004', N'Công ty CP Phân phối Phụ kiện Tin học Á Châu', '0309988774', '02839990004', 'sales@achau-acc.vn',    N'Tân Bình, TP.HCM',    15),
    (5, 'SUP-005', N'Công ty TNHH Hạ tầng Mạng Cisco VN',           '0109988775', '02439990005', 'partner@net-dist.vn',   N'Hai Bà Trưng, Hà Nội',30);
SET IDENTITY_INSERT md.Suppliers OFF;
GO

--------------------------------------------------------------------------------
-- 7. md.Employees (7 employees mapping all 6 roles)
--------------------------------------------------------------------------------
SET IDENTITY_INSERT md.Employees ON;
INSERT INTO md.Employees (EmployeeID, EmployeeCode, FullName, Department, JobTitle, Email, Phone)
VALUES
    (1, 'EMP-001', N'Nguyễn Văn Quản Trị', N'IT & Admin', N'System Administrator',  'admin@minierp.vn',      '0912000001'),
    (2, 'EMP-002', N'Trần Thị Minh Hằng',  N'Management', N'Operations Manager',    'manager@minierp.vn',    '0912000002'),
    (3, 'EMP-003', N'Lê Hoàng Nam',        N'Purchasing', N'Purchasing Specialist', 'purchasing@minierp.vn', '0912000003'),
    (4, 'EMP-004', N'Phạm Thu Hà',         N'Sales',      N'Senior Sales Executive','sales1@minierp.vn',     '0912000004'),
    (5, 'EMP-005', N'Đỗ Quang Huy',        N'Sales',      N'Sales Executive',       'sales2@minierp.vn',     '0912000005'),
    (6, 'EMP-006', N'Vũ Đức Anh',          N'Warehouse',  N'Warehouse Keeper',      'warehouse@minierp.vn',  '0912000006'),
    (7, 'EMP-007', N'Ngô Thị Lan Hương',   N'Finance',    N'Chief Accountant',      'accountant@minierp.vn', '0912000007');
SET IDENTITY_INSERT md.Employees OFF;
GO

--------------------------------------------------------------------------------
-- 8. security.Roles, security.Users, security.UserRoles
--------------------------------------------------------------------------------
SET IDENTITY_INSERT security.Roles ON;
INSERT INTO security.Roles (RoleID, RoleName, Description)
VALUES
    (1, 'role_Admin',      N'Quản trị danh mục, tài khoản, phân quyền và audit'),
    (2, 'role_Manager',    N'Phê duyệt PO, SO, điều chỉnh kho và xem toàn bộ báo cáo'),
    (3, 'role_Purchasing', N'Tạo, sửa nháp, gửi duyệt và theo dõi đơn mua hàng'),
    (4, 'role_Sales',      N'Tạo, sửa nháp, gửi duyệt đơn bán và tra cứu tồn khả dụng'),
    (5, 'role_Warehouse',  N'Nhập kho, giao hàng, chuyển kho và lập phiếu điều chỉnh'),
    (6, 'role_Accountant', N'Lập/ghi sổ hóa đơn, ghi nhận và phân bổ thu/chi, công nợ');
SET IDENTITY_INSERT security.Roles OFF;
GO

SET IDENTITY_INSERT security.Users ON;
INSERT INTO security.Users (UserID, Username, EmployeeID, PasswordHash)
VALUES
    (1, 'admin',      1, HASHBYTES('SHA2_256', N'DemoOnly_ChangeInProd_01')),
    (2, 'manager',    2, HASHBYTES('SHA2_256', N'DemoOnly_ChangeInProd_02')),
    (3, 'purchasing', 3, HASHBYTES('SHA2_256', N'DemoOnly_ChangeInProd_03')),
    (4, 'sales1',     4, HASHBYTES('SHA2_256', N'DemoOnly_ChangeInProd_04')),
    (5, 'sales2',     5, HASHBYTES('SHA2_256', N'DemoOnly_ChangeInProd_05')),
    (6, 'warehouse',  6, HASHBYTES('SHA2_256', N'DemoOnly_ChangeInProd_06')),
    (7, 'accountant', 7, HASHBYTES('SHA2_256', N'DemoOnly_ChangeInProd_07'));
SET IDENTITY_INSERT security.Users OFF;
GO

INSERT INTO security.UserRoles (UserID, RoleID, AssignedBy)
VALUES
    (1, 1, 1),
    (2, 2, 1),
    (3, 3, 1),
    (4, 4, 1),
    (5, 4, 1),
    (6, 5, 1),
    (7, 6, 1);
GO


