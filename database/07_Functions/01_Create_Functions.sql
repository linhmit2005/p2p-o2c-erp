/*==============================================================================
  File:        database/07_Functions/01_Create_Functions.sql
  Project:     Mini ERP SQL Server 2022 (Lean Edition)
  Stage:       Stage 5 - User-Defined Functions (2 Parameterized Inline TVFs)
  Design Note:
    - Dropped Scalar UDFs & redundant stock wrappers to keep codebase minimal.
    - Kept ONLY 2 Inline TVFs requiring @AsOfDate parameter (which Views cannot
      accept) to compute dynamic Overdue Days and Aging Buckets for AR & AP.
==============================================================================*/

USE MiniERP;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- Clean up dropped functions if previously created
DROP FUNCTION IF EXISTS finance.fn_CalculateInvoiceOutstanding;
DROP FUNCTION IF EXISTS finance.fn_GetPaymentStatus;
DROP FUNCTION IF EXISTS inventory.fn_GetInventoryByWarehouse;
DROP FUNCTION IF EXISTS inventory.fn_GetProductInventory;
GO

--------------------------------------------------------------------------------
-- 1. finance.fn_GetCustomerOutstanding (Inline TVF — Parameterized AR Aging)
--------------------------------------------------------------------------------
CREATE OR ALTER FUNCTION finance.fn_GetCustomerOutstanding
(
    @CustomerID BIGINT = NULL,
    @AsOfDate   DATE   = NULL
)
RETURNS TABLE
AS
RETURN
(
    SELECT
        c.CustomerID,
        c.CustomerCode,
        c.CustomerName,
        si.SalesInvoiceID,
        si.InvoiceNumber,
        si.InvoiceDate,
        si.DueDate,
        si.TotalAmount,
        si.PaidAmount,
        (si.TotalAmount - si.PaidAmount) AS OutstandingAmount,
        si.PaymentStatus,
        CASE
            WHEN ISNULL(@AsOfDate, CAST(SYSDATETIME() AS DATE)) <= si.DueDate THEN 0
            ELSE DATEDIFF(DAY, si.DueDate, ISNULL(@AsOfDate, CAST(SYSDATETIME() AS DATE)))
        END AS DaysOverdue,
        CASE
            WHEN ISNULL(@AsOfDate, CAST(SYSDATETIME() AS DATE)) <= si.DueDate THEN 'Current'
            WHEN DATEDIFF(DAY, si.DueDate, ISNULL(@AsOfDate, CAST(SYSDATETIME() AS DATE))) BETWEEN 1  AND 30 THEN '1-30 Days'
            WHEN DATEDIFF(DAY, si.DueDate, ISNULL(@AsOfDate, CAST(SYSDATETIME() AS DATE))) BETWEEN 31 AND 60 THEN '31-60 Days'
            WHEN DATEDIFF(DAY, si.DueDate, ISNULL(@AsOfDate, CAST(SYSDATETIME() AS DATE))) BETWEEN 61 AND 90 THEN '61-90 Days'
            ELSE '>90 Days'
        END AS AgingBucket
    FROM sales.SalesInvoices si
    JOIN md.Customers c ON c.CustomerID = si.CustomerID
    WHERE si.DocumentStatus = 'Posted'
      AND (si.TotalAmount - si.PaidAmount) > 0.00
      AND (@CustomerID IS NULL OR si.CustomerID = @CustomerID)
);
GO

--------------------------------------------------------------------------------
-- 2. finance.fn_GetSupplierOutstanding (Inline TVF — Parameterized AP Aging)
--------------------------------------------------------------------------------
CREATE OR ALTER FUNCTION finance.fn_GetSupplierOutstanding
(
    @SupplierID BIGINT = NULL,
    @AsOfDate   DATE   = NULL
)
RETURNS TABLE
AS
RETURN
(
    SELECT
        s.SupplierID,
        s.SupplierCode,
        s.SupplierName,
        si.SupplierInvoiceID,
        si.InvoiceNumber,
        si.InvoiceDate,
        si.DueDate,
        si.TotalAmount,
        si.PaidAmount,
        (si.TotalAmount - si.PaidAmount) AS OutstandingPayable,
        si.PaymentStatus,
        CASE
            WHEN ISNULL(@AsOfDate, CAST(SYSDATETIME() AS DATE)) <= si.DueDate THEN 0
            ELSE DATEDIFF(DAY, si.DueDate, ISNULL(@AsOfDate, CAST(SYSDATETIME() AS DATE)))
        END AS DaysOverdue,
        CASE
            WHEN ISNULL(@AsOfDate, CAST(SYSDATETIME() AS DATE)) <= si.DueDate THEN 'Current'
            WHEN DATEDIFF(DAY, si.DueDate, ISNULL(@AsOfDate, CAST(SYSDATETIME() AS DATE))) BETWEEN 1  AND 30 THEN '1-30 Days'
            WHEN DATEDIFF(DAY, si.DueDate, ISNULL(@AsOfDate, CAST(SYSDATETIME() AS DATE))) BETWEEN 31 AND 60 THEN '31-60 Days'
            WHEN DATEDIFF(DAY, si.DueDate, ISNULL(@AsOfDate, CAST(SYSDATETIME() AS DATE))) BETWEEN 61 AND 90 THEN '61-90 Days'
            ELSE '>90 Days'
        END AS AgingBucket
    FROM purchasing.SupplierInvoices si
    JOIN md.Suppliers s ON s.SupplierID = si.SupplierID
    WHERE si.DocumentStatus = 'Posted'
      AND (si.TotalAmount - si.PaidAmount) > 0.00
      AND (@SupplierID IS NULL OR si.SupplierID = @SupplierID)
);
GO


