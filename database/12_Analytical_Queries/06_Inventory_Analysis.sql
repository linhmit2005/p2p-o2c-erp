/*==============================================================================
  File:        database/12_Analytical_Queries/06_Inventory_Analysis.sql
  Group E-2:   Inventory Control — Reorder Alert, Monthly Movement & Slow-Moving (3 Queries)
==============================================================================*/

USE MiniERP;
GO

-- I01: Cảnh báo sản phẩm dưới ngưỡng ReorderLevel (đọc trực tiếp vw_InventorySummary)
SELECT WarehouseCode, ProductCode, ProductName,
       QuantityOnHand, QuantityReserved, QuantityAvailable, ReorderLevel,
       (ReorderLevel - QuantityAvailable) AS SuggestedMinRestock
FROM inventory.vw_InventorySummary
WHERE QuantityAvailable < ReorderLevel
ORDER BY SuggestedMinRestock DESC, WarehouseCode;
GO

-- I02: Lưu chuyển Nhập / Xuất / Chuyển / Điều chỉnh kho theo tháng (lọc nửa mở hỗ trợ Partition Elimination)
SELECT
    YEAR(TransactionDate)  AS TxnYear,
    MONTH(TransactionDate) AS TxnMonth,
    SUM(CASE WHEN TransactionType = 'RECEIPT'        THEN QuantityChange      ELSE 0 END) AS Receipts,
    SUM(CASE WHEN TransactionType = 'ISSUE'          THEN ABS(QuantityChange) ELSE 0 END) AS Issues,
    SUM(CASE WHEN TransactionType = 'TRANSFER_OUT'   THEN ABS(QuantityChange) ELSE 0 END) AS Transfers,
    SUM(CASE WHEN TransactionType LIKE 'ADJUSTMENT%' THEN QuantityChange      ELSE 0 END) AS NetAdjustments,
    SUM(QuantityChange)                                                                   AS NetMovement
FROM inventory.InventoryTransactions
WHERE TransactionDate >= '2026-01-01' AND TransactionDate < '2027-01-01'
GROUP BY YEAR(TransactionDate), MONTH(TransactionDate)
ORDER BY TxnYear, TxnMonth;
GO

-- I03: Hàng chậm luân chuyển (có tồn kho > 0 nhưng không xuất bán trong 90 ngày gần nhất)
DECLARE @AsOfDate DATE = '2026-12-04';

WITH Stocked AS (
    SELECT ProductID, SUM(QuantityOnHand) AS TotalOnHand
    FROM inventory.InventoryBalances GROUP BY ProductID HAVING SUM(QuantityOnHand) > 0
)
SELECT p.ProductCode, p.ProductName, s.TotalOnHand,
       CAST(s.TotalOnHand * p.StandardCost AS DECIMAL(18,2)) AS TiedUpCapital_StdCost
FROM Stocked s
JOIN md.Products p ON p.ProductID = s.ProductID
WHERE NOT EXISTS (
    SELECT 1 FROM inventory.InventoryTransactions t
    WHERE t.ProductID = s.ProductID
      AND t.TransactionType = 'ISSUE'
      AND t.TransactionDate >= DATEADD(DAY, -90, @AsOfDate)
      AND t.TransactionDate <= @AsOfDate
)
ORDER BY TiedUpCapital_StdCost DESC;
GO
