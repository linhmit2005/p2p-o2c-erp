/*==============================================================================
  File:        performance/01_Index_And_Partition_Benchmark.sql
  Project:     Mini ERP SQL Server 2022 (Lean Edition)
  Stage:       Stage 6 - Execution Plan, Index & Partition Elimination Benchmark
  Description:
    - Tạo 2 bảng độc lập trong schema dbo (200,000 dòng trải đều 12 tháng năm 2026)
      để benchmark công bằng mà KHÔNG làm bẩn dữ liệu nghiệp vụ của MiniERP:
        1) dbo.Bench_InvTxn_Normal       (Bảng thường)
        2) dbo.Bench_InvTxn_Partitioned  (Bảng Partition theo tháng dùng ps_InventoryTransactions_Date)
    - Hướng dẫn: Bật "Include Actual Execution Plan" (Ctrl + M) trong SSMS trước khi chạy
      và ghi lại Logical Reads, CPU Time, Elapsed Time từ tab Messages.
==============================================================================*/

USE MiniERP;
GO
SET NOCOUNT ON;
GO

--------------------------------------------------------------------------------
-- 1. CHUẨN BỊ 2 BẢNG BENCHMARK (200,000 DÒNG)
--------------------------------------------------------------------------------
DROP TABLE IF EXISTS dbo.Bench_InvTxn_Normal;
DROP TABLE IF EXISTS dbo.Bench_InvTxn_Partitioned;
GO

CREATE TABLE dbo.Bench_InvTxn_Normal
(
    TxnID           BIGINT        NOT NULL,
    TransactionDate DATE          NOT NULL,
    WarehouseID     INT           NOT NULL,
    ProductID       BIGINT        NOT NULL,
    TransactionType VARCHAR(20)   NOT NULL,
    QuantityChange  DECIMAL(18,3) NOT NULL,
    CONSTRAINT PK_Bench_Normal PRIMARY KEY CLUSTERED (TxnID, TransactionDate)
);

CREATE TABLE dbo.Bench_InvTxn_Partitioned
(
    TxnID           BIGINT        NOT NULL,
    TransactionDate DATE          NOT NULL,
    WarehouseID     INT           NOT NULL,
    ProductID       BIGINT        NOT NULL,
    TransactionType VARCHAR(20)   NOT NULL,
    QuantityChange  DECIMAL(18,3) NOT NULL,
    CONSTRAINT PK_Bench_Part PRIMARY KEY CLUSTERED (TxnID, TransactionDate)
) ON ps_InventoryTransactions_Date(TransactionDate);
GO

-- Nạp 200,000 dòng đồng nhất vào cả 2 bảng (dùng GENERATE_SERIES của SQL Server 2022)
;WITH Num AS
(
    SELECT value AS n FROM GENERATE_SERIES(1, 200000)
)
INSERT INTO dbo.Bench_InvTxn_Normal (TxnID, TransactionDate, WarehouseID, ProductID, TransactionType, QuantityChange)
SELECT
    n,
    DATEADD(DAY, n % 365, '2026-01-01'),
    (n % 3) + 1,
    (n % 12) + 1,
    CASE WHEN n % 2 = 0 THEN 'RECEIPT' ELSE 'ISSUE' END,
    CASE WHEN n % 2 = 0 THEN 10.000 ELSE -5.000 END
FROM Num;

INSERT INTO dbo.Bench_InvTxn_Partitioned
SELECT * FROM dbo.Bench_InvTxn_Normal;
GO

-- Kiểm tra phân bố dữ liệu trên các Partition (kỳ vọng ~16,000 - 17,000 dòng/tháng)
SELECT
    p.partition_number,
    prv.value AS BoundaryStartDate,
    p.rows    AS RowsInPartition
FROM sys.partitions p
JOIN sys.indexes i ON p.object_id = i.object_id AND p.index_id = i.index_id
LEFT JOIN sys.partition_schemes ps ON i.data_space_id = ps.data_space_id
LEFT JOIN sys.partition_range_values prv
    ON ps.function_id = prv.function_id AND prv.boundary_id = p.partition_number - 1
WHERE p.object_id = OBJECT_ID(N'dbo.Bench_InvTxn_Partitioned') AND i.index_id IN (0, 1)
ORDER BY p.partition_number;
GO

--------------------------------------------------------------------------------
-- 2. TEST A: PARTITION ELIMINATION (TRƯỚC KHI TẠO NONCLUSTERED INDEX)
--    Truy vấn lọc 1 tháng (Tháng 03/2026) dạng nửa mở (SARGable)
--    Kỳ vọng trong Actual Execution Plan:
--      - Bảng Normal:      Clustered Index Scan toàn bộ 200,000 dòng
--      - Bảng Partitioned: Actual Partition Count = 1 (chỉ đọc ~17,000 dòng!)
--------------------------------------------------------------------------------
SET STATISTICS IO, TIME ON;

PRINT N'--- [TEST A1] NORMAL TABLE (No NCI) - Scan 200k rows ---';
SELECT WarehouseID, ProductID, COUNT(*) AS TxnCount, SUM(QuantityChange) AS NetQty
FROM dbo.Bench_InvTxn_Normal
WHERE TransactionDate >= '2026-03-01' AND TransactionDate < '2026-04-01'
GROUP BY WarehouseID, ProductID;

PRINT N'--- [TEST A2] PARTITIONED TABLE (No NCI) - Partition Elimination (1 partition) ---';
SELECT WarehouseID, ProductID, COUNT(*) AS TxnCount, SUM(QuantityChange) AS NetQty
FROM dbo.Bench_InvTxn_Partitioned
WHERE TransactionDate >= '2026-03-01' AND TransactionDate < '2026-04-01'
GROUP BY WarehouseID, ProductID;

SET STATISTICS IO, TIME OFF;
GO

--------------------------------------------------------------------------------
-- 3. TEST B: SO SÁNH TRƯỚC / SAU COVERING INDEX TRÊN CÙNG TRUY VẤN
--------------------------------------------------------------------------------
CREATE NONCLUSTERED INDEX IX_Bench_Normal_Date
ON dbo.Bench_InvTxn_Normal (TransactionDate, WarehouseID, ProductID)
INCLUDE (QuantityChange);

CREATE NONCLUSTERED INDEX IX_Bench_Part_Date
ON dbo.Bench_InvTxn_Partitioned (TransactionDate, WarehouseID, ProductID)
INCLUDE (QuantityChange)
ON ps_InventoryTransactions_Date(TransactionDate);
GO

SET STATISTICS IO, TIME ON;

PRINT N'--- [TEST B1] NORMAL TABLE (With Covering Index - Index Seek) ---';
SELECT WarehouseID, ProductID, COUNT(*) AS TxnCount, SUM(QuantityChange) AS NetQty
FROM dbo.Bench_InvTxn_Normal
WHERE TransactionDate >= '2026-03-01' AND TransactionDate < '2026-04-01'
GROUP BY WarehouseID, ProductID;

PRINT N'--- [TEST B2] PARTITIONED TABLE (With Aligned Covering Index - Seek + 1 Partition) ---';
SELECT WarehouseID, ProductID, COUNT(*) AS TxnCount, SUM(QuantityChange) AS NetQty
FROM dbo.Bench_InvTxn_Partitioned
WHERE TransactionDate >= '2026-03-01' AND TransactionDate < '2026-04-01'
GROUP BY WarehouseID, ProductID;

SET STATISTICS IO, TIME OFF;
GO

--------------------------------------------------------------------------------
-- 4. DỌN DẸP BẢNG BENCHMARK (Bỏ comment để xóa sau khi đã chụp Execution Plan)
--------------------------------------------------------------------------------
-- DROP TABLE IF EXISTS dbo.Bench_InvTxn_Normal;
-- DROP TABLE IF EXISTS dbo.Bench_InvTxn_Partitioned;
-- GO