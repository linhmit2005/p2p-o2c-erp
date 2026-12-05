/* 
  Schema:      md (7 tables)
  Tables:      Categories, Units, Products, Customers, Suppliers, Warehouses, Employees
*/

USE MiniERP;
GO

-- 1. md.Categories
CREATE TABLE md.Categories
(
    CategoryID       INT IDENTITY(1,1) NOT NULL,
    CategoryCode     VARCHAR(30)       NOT NULL,
    CategoryName     NVARCHAR(150)     NOT NULL,
    ParentCategoryID INT               NULL,
    Description      NVARCHAR(500)     NULL,
    IsActive         BIT               NOT NULL CONSTRAINT DF_Categories_IsActive DEFAULT (1),
    CreatedAt        DATETIME2(3)      NOT NULL CONSTRAINT DF_Categories_CreatedAt DEFAULT (SYSDATETIME()),
    UpdatedAt        DATETIME2(3)      NULL,

    CONSTRAINT PK_Categories PRIMARY KEY CLUSTERED (CategoryID),
    CONSTRAINT UQ_Categories_CategoryCode UNIQUE (CategoryCode)
);
GO

-- 2. md.Units
CREATE TABLE md.Units
(
    UnitID    INT IDENTITY(1,1) NOT NULL,
    UnitCode  VARCHAR(20)       NOT NULL,
    UnitName  NVARCHAR(50)      NOT NULL,
    IsActive  BIT               NOT NULL CONSTRAINT DF_Units_IsActive DEFAULT (1),
    CreatedAt DATETIME2(3)      NOT NULL CONSTRAINT DF_Units_CreatedAt DEFAULT (SYSDATETIME()),

    CONSTRAINT PK_Units PRIMARY KEY CLUSTERED (UnitID),
    CONSTRAINT UQ_Units_UnitCode UNIQUE (UnitCode)
);
GO

-- 3. md.Products
CREATE TABLE md.Products
(
    ProductID    BIGINT IDENTITY(1,1) NOT NULL,
    ProductCode  VARCHAR(30)          NOT NULL,
    ProductName  NVARCHAR(200)        NOT NULL,
    CategoryID   INT                  NOT NULL,
    UnitID       INT                  NOT NULL,
    StandardCost DECIMAL(18,2)        NOT NULL CONSTRAINT DF_Products_StandardCost DEFAULT (0),
    ListPrice    DECIMAL(18,2)        NOT NULL CONSTRAINT DF_Products_ListPrice DEFAULT (0),
    ReorderLevel DECIMAL(18,3)        NOT NULL CONSTRAINT DF_Products_ReorderLevel DEFAULT (0),
    IsActive     BIT                  NOT NULL CONSTRAINT DF_Products_IsActive DEFAULT (1),
    CreatedAt    DATETIME2(3)         NOT NULL CONSTRAINT DF_Products_CreatedAt DEFAULT (SYSDATETIME()),
    UpdatedAt    DATETIME2(3)         NULL,

    CONSTRAINT PK_Products PRIMARY KEY CLUSTERED (ProductID),
    CONSTRAINT UQ_Products_ProductCode UNIQUE (ProductCode),
    CONSTRAINT CK_Products_StandardCost CHECK (StandardCost >= 0),
    CONSTRAINT CK_Products_ListPrice CHECK (ListPrice >= 0),
    CONSTRAINT CK_Products_ReorderLevel CHECK (ReorderLevel >= 0)
);
GO

-- 4. md.Customers
CREATE TABLE md.Customers
(
    CustomerID      BIGINT IDENTITY(1,1) NOT NULL,
    CustomerCode    VARCHAR(30)          NOT NULL,
    CustomerName    NVARCHAR(200)        NOT NULL,
    TaxCode         VARCHAR(30)          NULL,
    Phone           VARCHAR(20)          NULL,
    Email           VARCHAR(100)         NULL,
    Address         NVARCHAR(300)        NULL,
    PaymentTermDays INT                  NOT NULL CONSTRAINT DF_Customers_PaymentTermDays DEFAULT (30),
    CreditLimit     DECIMAL(18,2)        NULL,
    IsActive        BIT                  NOT NULL CONSTRAINT DF_Customers_IsActive DEFAULT (1),
    CreatedAt       DATETIME2(3)         NOT NULL CONSTRAINT DF_Customers_CreatedAt DEFAULT (SYSDATETIME()),
    UpdatedAt       DATETIME2(3)         NULL,

    CONSTRAINT PK_Customers PRIMARY KEY CLUSTERED (CustomerID),
    CONSTRAINT UQ_Customers_CustomerCode UNIQUE (CustomerCode),
    CONSTRAINT CK_Customers_PaymentTermDays CHECK (PaymentTermDays >= 0),
    CONSTRAINT CK_Customers_CreditLimit CHECK (CreditLimit IS NULL OR CreditLimit >= 0)
);
GO

-- 5. md.Suppliers
CREATE TABLE md.Suppliers
(
    SupplierID      BIGINT IDENTITY(1,1) NOT NULL,
    SupplierCode    VARCHAR(30)          NOT NULL,
    SupplierName    NVARCHAR(200)        NOT NULL,
    TaxCode         VARCHAR(30)          NULL,
    Phone           VARCHAR(20)          NULL,
    Email           VARCHAR(100)         NULL,
    Address         NVARCHAR(300)        NULL,
    PaymentTermDays INT                  NOT NULL CONSTRAINT DF_Suppliers_PaymentTermDays DEFAULT (30),
    IsActive        BIT                  NOT NULL CONSTRAINT DF_Suppliers_IsActive DEFAULT (1),
    CreatedAt       DATETIME2(3)         NOT NULL CONSTRAINT DF_Suppliers_CreatedAt DEFAULT (SYSDATETIME()),
    UpdatedAt       DATETIME2(3)         NULL,

    CONSTRAINT PK_Suppliers PRIMARY KEY CLUSTERED (SupplierID),
    CONSTRAINT UQ_Suppliers_SupplierCode UNIQUE (SupplierCode),
    CONSTRAINT CK_Suppliers_PaymentTermDays CHECK (PaymentTermDays >= 0)
);
GO

-- 6. md.Warehouses
CREATE TABLE md.Warehouses
(
    WarehouseID   INT IDENTITY(1,1) NOT NULL,
    WarehouseCode VARCHAR(30)       NOT NULL,
    WarehouseName NVARCHAR(150)     NOT NULL,
    Address       NVARCHAR(300)     NULL,
    IsActive      BIT               NOT NULL CONSTRAINT DF_Warehouses_IsActive DEFAULT (1),
    CreatedAt     DATETIME2(3)      NOT NULL CONSTRAINT DF_Warehouses_CreatedAt DEFAULT (SYSDATETIME()),

    CONSTRAINT PK_Warehouses PRIMARY KEY CLUSTERED (WarehouseID),
    CONSTRAINT UQ_Warehouses_WarehouseCode UNIQUE (WarehouseCode)
);
GO

-- 7. md.Employees
CREATE TABLE md.Employees
(
    EmployeeID   INT IDENTITY(1,1) NOT NULL,
    EmployeeCode VARCHAR(30)       NOT NULL,
    FullName     NVARCHAR(150)     NOT NULL,
    Department   NVARCHAR(100)     NOT NULL,
    JobTitle     NVARCHAR(100)     NULL,
    Email        VARCHAR(100)      NOT NULL,
    Phone        VARCHAR(20)       NULL,
    IsActive     BIT               NOT NULL CONSTRAINT DF_Employees_IsActive DEFAULT (1),
    CreatedAt    DATETIME2(3)      NOT NULL CONSTRAINT DF_Employees_CreatedAt DEFAULT (SYSDATETIME()),

    CONSTRAINT PK_Employees PRIMARY KEY CLUSTERED (EmployeeID),
    CONSTRAINT UQ_Employees_EmployeeCode UNIQUE (EmployeeCode),
    CONSTRAINT UQ_Employees_Email UNIQUE (Email)
);
GO

