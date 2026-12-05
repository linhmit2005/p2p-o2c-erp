/*==============================================================================
  File:        database/10_Triggers/01_Create_Triggers.sql
  Project:     Mini ERP SQL Server 2022 (Lean Edition)
  Stage:       Stage 5 - Multi-row Triggers (3 Focused Triggers, Zero Boilerplate)
    1. md.trg_Products_Audit                  (Master Data JSON before/after audit)
    2. security.trg_UserRoles_Audit           (Security privilege change audit)
    3. sales.trg_DeliveryDetails_CheckIntegrity (Cross-table integrity guard)
  Note: All triggers are set-based and multi-row safe (@@ROWCOUNT = 0 guard).
==============================================================================*/

USE MiniERP;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- Clean up dropped boilerplate triggers if previously created
DROP TRIGGER IF EXISTS md.trg_Customers_Audit;
DROP TRIGGER IF EXISTS md.trg_Suppliers_Audit;
DROP TRIGGER IF EXISTS purchasing.trg_GoodsReceiptDetails_CheckIntegrity;
GO

-- 1. md.trg_Products_Audit (Tracks price, cost, reorder & active changes in JSON)
CREATE OR ALTER TRIGGER md.trg_Products_Audit
ON md.Products
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;
    SET NOCOUNT ON;

    INSERT INTO audit.AuditLogs (SchemaName, TableName, ActionType, RecordKey, OldValues, NewValues)
    SELECT
        'md', 'Products',
        CASE
            WHEN i.ProductID IS NOT NULL AND d.ProductID IS NULL     THEN 'INSERT'
            WHEN i.ProductID IS NULL     AND d.ProductID IS NOT NULL THEN 'DELETE'
            ELSE 'UPDATE'
        END,
        CAST(COALESCE(i.ProductID, d.ProductID) AS VARCHAR(100)),
        CASE WHEN d.ProductID IS NOT NULL THEN
            (SELECT d.ProductCode, d.StandardCost, d.ListPrice, d.ReorderLevel, d.IsActive FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
        END,
        CASE WHEN i.ProductID IS NOT NULL THEN
            (SELECT i.ProductCode, i.StandardCost, i.ListPrice, i.ReorderLevel, i.IsActive FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
        END
    FROM inserted i
    FULL OUTER JOIN deleted d ON d.ProductID = i.ProductID;
END;
GO

-- 2. security.trg_UserRoles_Audit (Tracks role grants & revocations)
CREATE OR ALTER TRIGGER security.trg_UserRoles_Audit
ON security.UserRoles
AFTER INSERT, DELETE
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;
    SET NOCOUNT ON;

    INSERT INTO audit.AuditLogs (SchemaName, TableName, ActionType, RecordKey, OldValues, NewValues)
    SELECT
        'security', 'UserRoles',
        CASE WHEN i.UserID IS NOT NULL THEN 'INSERT' ELSE 'DELETE' END,
        CONCAT('UserID=', COALESCE(i.UserID, d.UserID), ';RoleID=', COALESCE(i.RoleID, d.RoleID)),
        CASE WHEN d.UserID IS NOT NULL THEN (SELECT d.UserID, d.RoleID, d.AssignedBy FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) END,
        CASE WHEN i.UserID IS NOT NULL THEN (SELECT i.UserID, i.RoleID, i.AssignedBy FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) END
    FROM inserted i
    FULL OUTER JOIN deleted d ON d.UserID = i.UserID AND d.RoleID = i.RoleID;
END;
GO

-- 3. sales.trg_DeliveryDetails_CheckIntegrity (Cross-table guard CHECK cannot express)
CREATE OR ALTER TRIGGER sales.trg_DeliveryDetails_CheckIntegrity
ON sales.DeliveryDetails
AFTER INSERT, UPDATE
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN sales.Deliveries d          ON d.DeliveryID           = i.DeliveryID
        JOIN sales.SalesOrderDetails sod ON sod.SalesOrderDetailID = i.SalesOrderDetailID
        WHERE d.SalesOrderID <> sod.SalesOrderID
           OR i.ProductID    <> sod.ProductID
    )
        THROW 55002, N'Trigger Integrity Violation: DeliveryDetail does not match parent SalesOrderDetail.', 1;
END;
GO

PRINT N'[OK] Created 3 focused Multi-row Triggers.';
GO
