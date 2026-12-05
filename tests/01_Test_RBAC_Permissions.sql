/*==============================================================================
  File:        database/11_Security/02_Test_RBAC_Permissions.sql
  Project:     Mini ERP SQL Server 2022 (Lean Edition)
  Description: Verifies RBAC least-privilege isolation & Multi-row Audit Trigger.
==============================================================================*/

USE MiniERP;
GO
SET NOCOUNT ON;
GO

-- RBAC-01: usr_sales CAN read vw_InventorySummary
EXECUTE AS USER = 'usr_sales';
BEGIN TRY
    DECLARE @Cnt INT = (SELECT COUNT(*) FROM inventory.vw_InventorySummary);
    PRINT CONCAT(N'[PASS] RBAC-01: usr_sales read vw_InventorySummary (rows=', @Cnt, N').');
END TRY
BEGIN CATCH
    PRINT CONCAT(N'[FAIL] RBAC-01: ', ERROR_MESSAGE());
END CATCH;
REVERT;

-- RBAC-02: usr_sales CANNOT approve Purchase Orders
EXECUTE AS USER = 'usr_sales';
BEGIN TRY
    EXEC purchasing.usp_ApprovePurchaseOrder @PurchaseOrderID = 1, @ApprovedBy = 4;
    PRINT N'[FAIL] RBAC-02: usr_sales should NOT approve PO!';
END TRY
BEGIN CATCH
    PRINT CONCAT(N'[PASS] RBAC-02: usr_sales blocked from usp_ApprovePurchaseOrder (Error ', ERROR_NUMBER(), N').');
END CATCH;
REVERT;

-- RBAC-03: usr_sales CANNOT direct DELETE on sales.SalesOrders
EXECUTE AS USER = 'usr_sales';
BEGIN TRY
    DELETE FROM sales.SalesOrders WHERE SalesOrderID = 999999;
    PRINT N'[FAIL] RBAC-03: usr_sales should NOT direct DELETE!';
END TRY
BEGIN CATCH
    PRINT CONCAT(N'[PASS] RBAC-03: usr_sales blocked from direct DELETE on sales.SalesOrders (Error ', ERROR_NUMBER(), N').');
END CATCH;
REVERT;

-- RBAC-04: usr_accountant CAN query AR Aging iTVF, CANNOT approve SO
EXECUTE AS USER = 'usr_accountant';
BEGIN TRY
    DECLARE @AR INT = (SELECT COUNT(*) FROM finance.fn_GetCustomerOutstanding(NULL, '2026-12-04'));
    PRINT CONCAT(N'[PASS] RBAC-04a: usr_accountant queried fn_GetCustomerOutstanding (open=', @AR, N').');
END TRY
BEGIN CATCH
    PRINT CONCAT(N'[FAIL] RBAC-04a: ', ERROR_MESSAGE());
END CATCH;
BEGIN TRY
    EXEC sales.usp_ApproveSalesOrder @SalesOrderID = 1, @ApprovedBy = 7;
    PRINT N'[FAIL] RBAC-04b: usr_accountant should NOT approve SO!';
END TRY
BEGIN CATCH
    PRINT CONCAT(N'[PASS] RBAC-04b: usr_accountant blocked from usp_ApproveSalesOrder (Error ', ERROR_NUMBER(), N').');
END CATCH;
REVERT;

-- TRIGGER-01: Multi-row UPDATE on 2 products logs exactly 2 JSON audit rows (rolled back cleanly)
DECLARE @Before INT = (SELECT COUNT(*) FROM audit.AuditLogs WHERE TableName = 'Products');
BEGIN TRANSACTION;
    UPDATE md.Products SET ReorderLevel = ReorderLevel + 1 WHERE ProductID IN (10, 11);
    DECLARE @After INT = (SELECT COUNT(*) FROM audit.AuditLogs WHERE TableName = 'Products');
    IF (@After - @Before) = 2
        PRINT N'[PASS] TRIGGER-01: Multi-row UPDATE logged 2 JSON rows in audit.AuditLogs.';
    ELSE
        PRINT CONCAT(N'[FAIL] TRIGGER-01: Expected 2 rows, got ', (@After - @Before));

    SELECT TOP (2) AuditLogID, TableName, ActionType, RecordKey, OldValues, NewValues
    FROM audit.AuditLogs WHERE TableName = 'Products' ORDER BY AuditLogID DESC;
ROLLBACK TRANSACTION;
GO
