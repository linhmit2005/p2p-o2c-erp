/*==============================================================================
  Description: Monthly RANGE RIGHT partition function & scheme on TransactionDate
               for inventory.InventoryTransactions.
  Notes:
    - RANGE RIGHT places each boundary value ('YYYY-MM-01') as the FIRST day
      of the new partition (clean monthly buckets).
    - Mapped ALL TO ([PRIMARY]) for portability and simple backup/restore in a
      personal project while preserving Partition Elimination & Partition Switching.
==============================================================================*/

USE MiniERP;
GO

IF NOT EXISTS (SELECT 1 FROM sys.partition_functions WHERE name = N'pf_InventoryTransactions_Date')
BEGIN
    CREATE PARTITION FUNCTION pf_InventoryTransactions_Date (DATE)
    AS RANGE RIGHT FOR VALUES
    (
        '2026-01-01',
        '2026-02-01',
        '2026-03-01',
        '2026-04-01',
        '2026-05-01',
        '2026-06-01',
        '2026-07-01',
        '2026-08-01',
        '2026-09-01',
        '2026-10-01',
        '2026-11-01',
        '2026-12-01',
        '2027-01-01'
    );
    PRINT N'[OK] Created partition function pf_InventoryTransactions_Date.';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.partition_schemes WHERE name = N'ps_InventoryTransactions_Date')
BEGIN
    CREATE PARTITION SCHEME ps_InventoryTransactions_Date
    AS PARTITION pf_InventoryTransactions_Date
    ALL TO ([PRIMARY]);
    PRINT N'[OK] Created partition scheme ps_InventoryTransactions_Date.';
END
GO
