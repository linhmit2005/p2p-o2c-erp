/*==============================================================================
  Schema:      security (3 tables)
  Tables:      Users, Roles, UserRoles
==============================================================================*/

USE MiniERP;
GO

-- 30. security.Users
CREATE TABLE security.Users
(
    UserID       INT IDENTITY(1,1) NOT NULL,
    Username     VARCHAR(50)       NOT NULL,
    EmployeeID   INT               NOT NULL,
    PasswordHash VARBINARY(256)    NOT NULL,
    IsActive     BIT               NOT NULL CONSTRAINT DF_Users_IsActive DEFAULT (1),
    LastLoginAt  DATETIME2(3)      NULL,
    CreatedAt    DATETIME2(3)      NOT NULL CONSTRAINT DF_Users_CreatedAt DEFAULT (SYSDATETIME()),

    CONSTRAINT PK_Users PRIMARY KEY CLUSTERED (UserID),
    CONSTRAINT UQ_Users_Username UNIQUE (Username),
    CONSTRAINT UQ_Users_EmployeeID UNIQUE (EmployeeID)
);
GO

-- 31. security.Roles
CREATE TABLE security.Roles
(
    RoleID      INT IDENTITY(1,1) NOT NULL,
    RoleName    VARCHAR(50)       NOT NULL,
    Description NVARCHAR(300)     NULL,

    CONSTRAINT PK_Roles PRIMARY KEY CLUSTERED (RoleID),
    CONSTRAINT UQ_Roles_RoleName UNIQUE (RoleName)
);
GO

-- 32. security.UserRoles
CREATE TABLE security.UserRoles
(
    UserID     INT          NOT NULL,
    RoleID     INT          NOT NULL,
    AssignedAt DATETIME2(3) NOT NULL CONSTRAINT DF_UserRoles_AssignedAt DEFAULT (SYSDATETIME()),
    AssignedBy INT          NULL,

    CONSTRAINT PK_UserRoles PRIMARY KEY CLUSTERED (UserID, RoleID)
);
GO


