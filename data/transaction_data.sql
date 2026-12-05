/*==============================================================================
  Description: Mathematically reconciled multi-month historical seed data
               (Jan 2026 - Nov 2026) covering Purchasing, Sales, Inventory
               (including StockTransfer & StockAdjustment), Finance (AR/AP
               with partial & multi-invoice allocations) and Status History.
  Important:
    - Product 1 (LAP-DELL-XPS15) at Warehouse 1 (WH-HN) is intentionally left
      at 0 stock so the End-to-End Business Demo starts cleanly from 0.
    - May 2026 intentionally has 0 sales to test calendar/LAG edge cases.
    - Product 12 is stocked but never sold (tests B03).
    - Customer 8 has no orders (tests B04).
    - SO-2026-000011 is Approved with no Delivery (tests B02 & QuantityReserved).
    - Sequences are advanced at the end so new SP-created docs never collide.
==============================================================================*/

USE MiniERP;
GO
SET NOCOUNT ON;
GO

-- 1. Purchase Orders & Details
SET IDENTITY_INSERT purchasing.PurchaseOrders ON;
INSERT INTO purchasing.PurchaseOrders (PurchaseOrderID, PONumber, SupplierID, WarehouseID, OrderDate, ExpectedDate, Status, TotalAmount, CreatedBy, ApprovedBy, ApprovedAt)
VALUES
    (1, 'PO-2026-000001', 2, 1, '2026-01-05', '2026-01-12', 'Completed', 1286300000.00, 3, 2, '2026-01-05 10:00:00'),
    (2, 'PO-2026-000002', 3, 1, '2026-01-10', '2026-01-18', 'Completed', 545900000.00, 3, 2, '2026-01-10 10:00:00'),
    (3, 'PO-2026-000003', 4, 2, '2026-02-03', '2026-02-10', 'Completed', 292600000.00, 3, 2, '2026-02-03 10:00:00'),
    (4, 'PO-2026-000004', 5, 1, '2026-03-04', '2026-03-12', 'Completed', 221600000.00, 3, 2, '2026-03-04 10:00:00'),
    (5, 'PO-2026-000005', 2, 2, '2026-06-05', '2026-06-15', 'PartiallyReceived', 675000000.00, 3, 2, '2026-06-05 10:00:00'),
    (6, 'PO-2026-000006', 5, 1, '2026-08-10', '2026-08-20', 'Completed', 66000000.00, 3, 2, '2026-08-10 10:00:00'),
    (7, 'PO-2026-000007', 3, 1, '2026-10-01', '2026-10-15', 'Approved', 188000000.00, 3, 2, '2026-10-01 10:00:00');
SET IDENTITY_INSERT purchasing.PurchaseOrders OFF;
GO

SET IDENTITY_INSERT purchasing.PurchaseOrderDetails ON;
INSERT INTO purchasing.PurchaseOrderDetails (PurchaseOrderDetailID, PurchaseOrderID, ProductID, QuantityOrdered, QuantityReceived, UnitPrice, DiscountPercent)
VALUES
    (1, 1, 2, 20.000, 20.000, 26000000.00, 0.00),
    (2, 1, 3, 30.000, 30.000, 14500000.00, 2.00),
    (3, 1, 4, 10.000, 10.000, 34000000.00, 0.00),
    (4, 2, 5, 35.000, 35.000, 9500000.00, 0.00),
    (5, 2, 6, 40.000, 40.000, 5500000.00, 3.00),
    (6, 3, 7, 60.000, 60.000, 1800000.00, 5.00),
    (7, 3, 8, 50.000, 50.000, 1900000.00, 0.00),
    (8, 3, 9, 25.000, 25.000, 3800000.00, 0.00),
    (9, 4, 10, 20.000, 20.000, 5200000.00, 0.00),
    (10, 4, 11, 25.000, 25.000, 4800000.00, 2.00),
    (11, 5, 2, 15.000, 10.000, 25800000.00, 0.00),
    (12, 5, 3, 20.000, 12.000, 14400000.00, 0.00),
    (13, 6, 12, 6.000, 6.000, 11000000.00, 0.00),
    (14, 7, 5, 20.000, 0.000, 9400000.00, 0.00);
SET IDENTITY_INSERT purchasing.PurchaseOrderDetails OFF;
GO

-- 2. Goods Receipts & Details
SET IDENTITY_INSERT purchasing.GoodsReceipts ON;
INSERT INTO purchasing.GoodsReceipts (GoodsReceiptID, GRNumber, PurchaseOrderID, WarehouseID, ReceiptDate, Status, ReceivedBy, ConfirmedBy, ConfirmedAt)
VALUES
    (1, 'GR-2026-000001', 1, 1, '2026-01-10', 'Confirmed', 6, 6, '2026-01-10 14:00:00'),
    (2, 'GR-2026-000002', 2, 1, '2026-01-15', 'Confirmed', 6, 6, '2026-01-15 14:00:00'),
    (3, 'GR-2026-000003', 3, 2, '2026-02-08', 'Confirmed', 6, 6, '2026-02-08 14:00:00'),
    (4, 'GR-2026-000004', 4, 1, '2026-03-10', 'Confirmed', 6, 6, '2026-03-10 14:00:00'),
    (5, 'GR-2026-000005', 5, 2, '2026-06-12', 'Confirmed', 6, 6, '2026-06-12 14:00:00'),
    (6, 'GR-2026-000006', 6, 1, '2026-08-15', 'Confirmed', 6, 6, '2026-08-15 14:00:00');
SET IDENTITY_INSERT purchasing.GoodsReceipts OFF;
GO

SET IDENTITY_INSERT purchasing.GoodsReceiptDetails ON;
INSERT INTO purchasing.GoodsReceiptDetails (GoodsReceiptDetailID, GoodsReceiptID, PurchaseOrderDetailID, ProductID, QuantityReceived)
VALUES
    (1, 1, 1, 2, 20.000),
    (2, 1, 2, 3, 30.000),
    (3, 1, 3, 4, 10.000),
    (4, 2, 4, 5, 35.000),
    (5, 2, 5, 6, 40.000),
    (6, 3, 6, 7, 60.000),
    (7, 3, 7, 8, 50.000),
    (8, 3, 8, 9, 25.000),
    (9, 4, 9, 10, 20.000),
    (10, 4, 10, 11, 25.000),
    (11, 5, 11, 2, 10.000),
    (12, 5, 12, 3, 12.000),
    (13, 6, 13, 12, 6.000);
SET IDENTITY_INSERT purchasing.GoodsReceiptDetails OFF;
GO

-- 3. Supplier Invoices & Details
SET IDENTITY_INSERT purchasing.SupplierInvoices ON;
INSERT INTO purchasing.SupplierInvoices (SupplierInvoiceID, InvoiceNumber, SupplierID, GoodsReceiptID, InvoiceDate, DueDate, DocumentStatus, PaymentStatus, TotalAmount, PaidAmount, CreatedBy, PostedBy, PostedAt)
VALUES
    (1, 'SINV-2026-000001', 2, 1, '2026-01-12', '2026-02-11', 'Posted', 'Paid', 1286300000.00, 1286300000.00, 7, 7, '2026-01-12 16:00:00'),
    (2, 'SINV-2026-000002', 3, 2, '2026-01-18', '2026-03-04', 'Posted', 'Paid', 545900000.00, 545900000.00, 7, 7, '2026-01-18 16:00:00'),
    (3, 'SINV-2026-000003', 4, 3, '2026-02-10', '2026-02-25', 'Posted', 'PartiallyPaid', 292600000.00, 200000000.00, 7, 7, '2026-02-10 16:00:00'),
    (4, 'SINV-2026-000004', 5, 4, '2026-03-12', '2026-04-11', 'Posted', 'Unpaid', 221600000.00, 0.00, 7, 7, '2026-03-12 16:00:00'),
    (5, 'SINV-2026-000005', 2, 5, '2026-06-15', '2026-07-15', 'Posted', 'PartiallyPaid', 430800000.00, 150000000.00, 7, 7, '2026-06-15 16:00:00');
SET IDENTITY_INSERT purchasing.SupplierInvoices OFF;
GO

SET IDENTITY_INSERT purchasing.SupplierInvoiceDetails ON;
INSERT INTO purchasing.SupplierInvoiceDetails (SupplierInvoiceDetailID, SupplierInvoiceID, GoodsReceiptDetailID, ProductID, Quantity, UnitPrice, DiscountPercent)
VALUES
    (1, 1, 1, 2, 20.000, 26000000.00, 0.00),
    (2, 1, 2, 3, 30.000, 14500000.00, 2.00),
    (3, 1, 3, 4, 10.000, 34000000.00, 0.00),
    (4, 2, 4, 5, 35.000, 9500000.00, 0.00),
    (5, 2, 5, 6, 40.000, 5500000.00, 3.00),
    (6, 3, 6, 7, 60.000, 1800000.00, 5.00),
    (7, 3, 7, 8, 50.000, 1900000.00, 0.00),
    (8, 3, 8, 9, 25.000, 3800000.00, 0.00),
    (9, 4, 9, 10, 20.000, 5200000.00, 0.00),
    (10, 4, 10, 11, 25.000, 4800000.00, 2.00),
    (11, 5, 11, 2, 10.000, 25800000.00, 0.00),
    (12, 5, 12, 3, 12.000, 14400000.00, 0.00);
SET IDENTITY_INSERT purchasing.SupplierInvoiceDetails OFF;
GO

-- 4. Stock Transfers & Stock Adjustments
SET IDENTITY_INSERT inventory.StockTransfers ON;
INSERT INTO inventory.StockTransfers (StockTransferID, TransferNumber, FromWarehouseID, ToWarehouseID, TransferDate, Status, Notes, CreatedBy, ConfirmedBy, ConfirmedAt)
VALUES (1, 'TRF-2026-000001', 1, 3, '2026-04-02', 'Confirmed', N'Điều chuyển hàng sang Kho Đà Nẵng phục vụ đơn miền Trung', 6, 6, '2026-04-02 11:00:00');
SET IDENTITY_INSERT inventory.StockTransfers OFF;

SET IDENTITY_INSERT inventory.StockTransferDetails ON;
INSERT INTO inventory.StockTransferDetails (StockTransferDetailID, StockTransferID, ProductID, Quantity)
VALUES
    (1, 1, 5, 5.000),
    (2, 1, 3, 5.000);
SET IDENTITY_INSERT inventory.StockTransferDetails OFF;

SET IDENTITY_INSERT inventory.StockAdjustments ON;
INSERT INTO inventory.StockAdjustments (StockAdjustmentID, AdjustmentNumber, WarehouseID, AdjustmentDate, Reason, Status, CreatedBy, ApprovedBy, ApprovedAt, ConfirmedAt)
VALUES (1, 'ADJ-2026-000001', 2, '2026-07-05', N'Hư hỏng 2 chuột Logitech trong quá trình bốc xếp', 'Confirmed', 6, 2, '2026-07-05 10:00:00', '2026-07-05 10:30:00');
SET IDENTITY_INSERT inventory.StockAdjustments OFF;

SET IDENTITY_INSERT inventory.StockAdjustmentDetails ON;
INSERT INTO inventory.StockAdjustmentDetails (StockAdjustmentDetailID, StockAdjustmentID, ProductID, QuantityDelta, Notes)
VALUES (1, 1, 7, -2.000, N'Xuất hủy hàng vỡ vỏ');
SET IDENTITY_INSERT inventory.StockAdjustmentDetails OFF;
GO

-- 5. Sales Orders & Details
SET IDENTITY_INSERT sales.SalesOrders ON;
INSERT INTO sales.SalesOrders (SalesOrderID, SONumber, CustomerID, WarehouseID, OrderDate, RequestedDate, Status, TotalAmount, CreatedBy, ApprovedBy, ApprovedAt)
VALUES
    (1, 'SO-2026-000001', 1, 1, '2026-01-20', '2026-01-25', 'Completed', 274000000.00, 4, 2, '2026-01-20 11:00:00'),
    (2, 'SO-2026-000002', 2, 1, '2026-02-12', '2026-02-18', 'Completed', 283000000.00, 4, 2, '2026-02-12 11:00:00'),
    (3, 'SO-2026-000003', 3, 2, '2026-02-20', '2026-02-25', 'Completed', 107000000.00, 5, 2, '2026-02-20 11:00:00'),
    (4, 'SO-2026-000004', 4, 1, '2026-03-15', '2026-03-22', 'Completed', 365200000.00, 4, 2, '2026-03-15 11:00:00'),
    (5, 'SO-2026-000005', 5, 3, '2026-04-10', '2026-04-15', 'Completed', 118000000.00, 5, 2, '2026-04-10 11:00:00'),
    (6, 'SO-2026-000006', 1, 1, '2026-06-18', '2026-06-25', 'Completed', 396200000.00, 4, 2, '2026-06-18 11:00:00'),
    (7, 'SO-2026-000007', 6, 2, '2026-07-14', '2026-07-20', 'Completed', 261825000.00, 5, 2, '2026-07-14 11:00:00'),
    (8, 'SO-2026-000008', 7, 1, '2026-08-22', '2026-08-28', 'Completed', 282440000.00, 4, 2, '2026-08-22 11:00:00'),
    (9, 'SO-2026-000009', 4, 2, '2026-09-18', '2026-09-25', 'PartiallyDelivered', 223000000.00, 5, 2, '2026-09-18 11:00:00'),
    (10, 'SO-2026-000010', 2, 1, '2026-10-12', '2026-10-20', 'Completed', 99700000.00, 4, 2, '2026-10-12 11:00:00'),
    (11, 'SO-2026-000011', 6, 1, '2026-11-20', '2026-11-30', 'Approved', 144000000.00, 4, 2, '2026-11-20 11:00:00'),
    (12, 'SO-2026-000012', 3, 2, '2026-03-25', '2026-03-30', 'Cancelled', 25000000.00, 5, NULL, NULL),
    (13, 'SO-2026-000013', 7, 1, '2026-12-01', '2026-12-10', 'Draft', 80000000.00, 4, NULL, NULL);
SET IDENTITY_INSERT sales.SalesOrders OFF;
GO

SET IDENTITY_INSERT sales.SalesOrderDetails ON;
INSERT INTO sales.SalesOrderDetails (SalesOrderDetailID, SalesOrderID, ProductID, QuantityOrdered, QuantityDelivered, UnitPrice, DiscountPercent)
VALUES
    (1, 1, 2, 5.000, 5.000, 32000000.00, 0.00),
    (2, 1, 5, 10.000, 10.000, 12000000.00, 5.00),
    (3, 2, 3, 10.000, 10.000, 17500000.00, 0.00),
    (4, 2, 6, 15.000, 15.000, 7200000.00, 0.00),
    (5, 3, 7, 25.000, 25.000, 2400000.00, 5.00),
    (6, 3, 8, 20.000, 20.000, 2500000.00, 0.00),
    (7, 4, 4, 6.000, 6.000, 40000000.00, 2.00),
    (8, 4, 10, 10.000, 10.000, 6800000.00, 0.00),
    (9, 4, 11, 10.000, 10.000, 6200000.00, 0.00),
    (10, 5, 3, 4.000, 4.000, 17500000.00, 0.00),
    (11, 5, 5, 4.000, 4.000, 12000000.00, 0.00),
    (12, 6, 2, 8.000, 8.000, 32500000.00, 3.00),
    (13, 6, 5, 12.000, 12.000, 12000000.00, 0.00),
    (14, 7, 2, 6.000, 6.000, 32000000.00, 0.00),
    (15, 7, 9, 15.000, 15.000, 4900000.00, 5.00),
    (16, 8, 3, 10.000, 10.000, 17800000.00, 2.00),
    (17, 8, 6, 15.000, 15.000, 7200000.00, 0.00),
    (18, 9, 3, 10.000, 6.000, 17500000.00, 0.00),
    (19, 9, 7, 20.000, 12.000, 2400000.00, 0.00),
    (20, 10, 10, 6.000, 6.000, 6800000.00, 0.00),
    (21, 10, 11, 10.000, 10.000, 6200000.00, 5.00),
    (22, 11, 2, 3.000, 0.000, 32000000.00, 0.00),
    (23, 11, 5, 4.000, 0.000, 12000000.00, 0.00),
    (24, 12, 8, 10.000, 0.000, 2500000.00, 0.00),
    (25, 13, 4, 2.000, 0.000, 40000000.00, 0.00);
SET IDENTITY_INSERT sales.SalesOrderDetails OFF;
GO

-- 6. Deliveries & Details
SET IDENTITY_INSERT sales.Deliveries ON;
INSERT INTO sales.Deliveries (DeliveryID, DeliveryNumber, SalesOrderID, WarehouseID, DeliveryDate, Status, DeliveredBy, ConfirmedBy, ConfirmedAt)
VALUES
    (1, 'DEL-2026-000001', 1, 1, '2026-01-22', 'Confirmed', 6, 6, '2026-01-22 15:00:00'),
    (2, 'DEL-2026-000002', 2, 1, '2026-02-15', 'Confirmed', 6, 6, '2026-02-15 15:00:00'),
    (3, 'DEL-2026-000003', 3, 2, '2026-02-23', 'Confirmed', 6, 6, '2026-02-23 15:00:00'),
    (4, 'DEL-2026-000004', 4, 1, '2026-03-18', 'Confirmed', 6, 6, '2026-03-18 15:00:00'),
    (5, 'DEL-2026-000005', 5, 3, '2026-04-12', 'Confirmed', 6, 6, '2026-04-12 15:00:00'),
    (6, 'DEL-2026-000006', 6, 1, '2026-06-20', 'Confirmed', 6, 6, '2026-06-20 15:00:00'),
    (7, 'DEL-2026-000007', 7, 2, '2026-07-16', 'Confirmed', 6, 6, '2026-07-16 15:00:00'),
    (8, 'DEL-2026-000008', 8, 1, '2026-08-25', 'Confirmed', 6, 6, '2026-08-25 15:00:00'),
    (9, 'DEL-2026-000009', 9, 2, '2026-09-20', 'Confirmed', 6, 6, '2026-09-20 15:00:00'),
    (10, 'DEL-2026-000010', 10, 1, '2026-10-15', 'Confirmed', 6, 6, '2026-10-15 15:00:00');
SET IDENTITY_INSERT sales.Deliveries OFF;
GO

SET IDENTITY_INSERT sales.DeliveryDetails ON;
INSERT INTO sales.DeliveryDetails (DeliveryDetailID, DeliveryID, SalesOrderDetailID, ProductID, QuantityDelivered)
VALUES
    (1, 1, 1, 2, 5.000),
    (2, 1, 2, 5, 10.000),
    (3, 2, 3, 3, 10.000),
    (4, 2, 4, 6, 15.000),
    (5, 3, 5, 7, 25.000),
    (6, 3, 6, 8, 20.000),
    (7, 4, 7, 4, 6.000),
    (8, 4, 8, 10, 10.000),
    (9, 4, 9, 11, 10.000),
    (10, 5, 10, 3, 4.000),
    (11, 5, 11, 5, 4.000),
    (12, 6, 12, 2, 8.000),
    (13, 6, 13, 5, 12.000),
    (14, 7, 14, 2, 6.000),
    (15, 7, 15, 9, 15.000),
    (16, 8, 16, 3, 10.000),
    (17, 8, 17, 6, 15.000),
    (18, 9, 18, 3, 6.000),
    (19, 9, 19, 7, 12.000),
    (20, 10, 20, 10, 6.000),
    (21, 10, 21, 11, 10.000);
SET IDENTITY_INSERT sales.DeliveryDetails OFF;
GO

-- 7. Sales Invoices & Details
SET IDENTITY_INSERT sales.SalesInvoices ON;
INSERT INTO sales.SalesInvoices (SalesInvoiceID, InvoiceNumber, CustomerID, DeliveryID, InvoiceDate, DueDate, DocumentStatus, PaymentStatus, TotalAmount, PaidAmount, CreatedBy, PostedBy, PostedAt)
VALUES
    (1, 'INV-2026-000001', 1, 1, '2026-01-23', '2026-02-22', 'Posted', 'Paid', 274000000.00, 274000000.00, 7, 7, '2026-01-23 16:30:00'),
    (2, 'INV-2026-000002', 2, 2, '2026-02-16', '2026-03-18', 'Posted', 'Paid', 283000000.00, 283000000.00, 7, 7, '2026-02-16 16:30:00'),
    (3, 'INV-2026-000003', 3, 3, '2026-02-24', '2026-03-11', 'Posted', 'Paid', 107000000.00, 107000000.00, 7, 7, '2026-02-24 16:30:00'),
    (4, 'INV-2026-000004', 4, 4, '2026-03-19', '2026-05-03', 'Posted', 'Paid', 365200000.00, 365200000.00, 7, 7, '2026-03-19 16:30:00'),
    (5, 'INV-2026-000005', 5, 5, '2026-04-13', '2026-05-13', 'Posted', 'Unpaid', 118000000.00, 0.00, 7, 7, '2026-04-13 16:30:00'),
    (6, 'INV-2026-000006', 1, 6, '2026-06-22', '2026-07-22', 'Posted', 'PartiallyPaid', 396200000.00, 200000000.00, 7, 7, '2026-06-22 16:30:00'),
    (7, 'INV-2026-000007', 6, 7, '2026-07-18', '2026-08-17', 'Posted', 'Paid', 261825000.00, 261825000.00, 7, 7, '2026-07-18 16:30:00'),
    (8, 'INV-2026-000008', 7, 8, '2026-08-26', '2026-10-25', 'Posted', 'PartiallyPaid', 282440000.00, 150000000.00, 7, 7, '2026-08-26 16:30:00'),
    (9, 'INV-2026-000009', 4, 9, '2026-09-21', '2026-11-05', 'Posted', 'Unpaid', 133800000.00, 0.00, 7, 7, '2026-09-21 16:30:00'),
    (10, 'INV-2026-000010', 2, 10, '2026-10-17', '2026-11-16', 'Posted', 'PartiallyPaid', 99700000.00, 50000000.00, 7, 7, '2026-10-17 16:30:00');
SET IDENTITY_INSERT sales.SalesInvoices OFF;
GO

SET IDENTITY_INSERT sales.SalesInvoiceDetails ON;
INSERT INTO sales.SalesInvoiceDetails (SalesInvoiceDetailID, SalesInvoiceID, DeliveryDetailID, ProductID, Quantity, UnitPrice, DiscountPercent)
VALUES
    (1, 1, 1, 2, 5.000, 32000000.00, 0.00),
    (2, 1, 2, 5, 10.000, 12000000.00, 5.00),
    (3, 2, 3, 3, 10.000, 17500000.00, 0.00),
    (4, 2, 4, 6, 15.000, 7200000.00, 0.00),
    (5, 3, 5, 7, 25.000, 2400000.00, 5.00),
    (6, 3, 6, 8, 20.000, 2500000.00, 0.00),
    (7, 4, 7, 4, 6.000, 40000000.00, 2.00),
    (8, 4, 8, 10, 10.000, 6800000.00, 0.00),
    (9, 4, 9, 11, 10.000, 6200000.00, 0.00),
    (10, 5, 10, 3, 4.000, 17500000.00, 0.00),
    (11, 5, 11, 5, 4.000, 12000000.00, 0.00),
    (12, 6, 12, 2, 8.000, 32500000.00, 3.00),
    (13, 6, 13, 5, 12.000, 12000000.00, 0.00),
    (14, 7, 14, 2, 6.000, 32000000.00, 0.00),
    (15, 7, 15, 9, 15.000, 4900000.00, 5.00),
    (16, 8, 16, 3, 10.000, 17800000.00, 2.00),
    (17, 8, 17, 6, 15.000, 7200000.00, 0.00),
    (18, 9, 18, 3, 6.000, 17500000.00, 0.00),
    (19, 9, 19, 7, 12.000, 2400000.00, 0.00),
    (20, 10, 20, 10, 6.000, 6800000.00, 0.00),
    (21, 10, 21, 11, 10.000, 6200000.00, 5.00);
SET IDENTITY_INSERT sales.SalesInvoiceDetails OFF;
GO

-- 8. Inventory Transactions (Partitioned Ledger) & Inventory Balances
INSERT INTO inventory.InventoryTransactions (TransactionDate, TransactionTimestamp, WarehouseID, ProductID, TransactionType, QuantityChange, BalanceAfter, ReferenceType, ReferenceID, ReferenceNumber, CreatedBy, Notes)
VALUES
    ('2026-01-10', '2026-01-10 15:00:00', 1, 2, 'RECEIPT', 20.000, 20.000, 'GOODS_RECEIPT', 1, 'GR-2026-000001', 6, N'Nhập kho từ GR-2026-000001'),
    ('2026-01-10', '2026-01-10 15:00:00', 1, 3, 'RECEIPT', 30.000, 30.000, 'GOODS_RECEIPT', 1, 'GR-2026-000001', 6, N'Nhập kho từ GR-2026-000001'),
    ('2026-01-10', '2026-01-10 15:00:00', 1, 4, 'RECEIPT', 10.000, 10.000, 'GOODS_RECEIPT', 1, 'GR-2026-000001', 6, N'Nhập kho từ GR-2026-000001'),
    ('2026-01-15', '2026-01-15 15:00:00', 1, 5, 'RECEIPT', 35.000, 35.000, 'GOODS_RECEIPT', 2, 'GR-2026-000002', 6, N'Nhập kho từ GR-2026-000002'),
    ('2026-01-15', '2026-01-15 15:00:00', 1, 6, 'RECEIPT', 40.000, 40.000, 'GOODS_RECEIPT', 2, 'GR-2026-000002', 6, N'Nhập kho từ GR-2026-000002'),
    ('2026-02-08', '2026-02-08 15:00:00', 2, 7, 'RECEIPT', 60.000, 60.000, 'GOODS_RECEIPT', 3, 'GR-2026-000003', 6, N'Nhập kho từ GR-2026-000003'),
    ('2026-02-08', '2026-02-08 15:00:00', 2, 8, 'RECEIPT', 50.000, 50.000, 'GOODS_RECEIPT', 3, 'GR-2026-000003', 6, N'Nhập kho từ GR-2026-000003'),
    ('2026-02-08', '2026-02-08 15:00:00', 2, 9, 'RECEIPT', 25.000, 25.000, 'GOODS_RECEIPT', 3, 'GR-2026-000003', 6, N'Nhập kho từ GR-2026-000003'),
    ('2026-03-10', '2026-03-10 15:00:00', 1, 10, 'RECEIPT', 20.000, 20.000, 'GOODS_RECEIPT', 4, 'GR-2026-000004', 6, N'Nhập kho từ GR-2026-000004'),
    ('2026-03-10', '2026-03-10 15:00:00', 1, 11, 'RECEIPT', 25.000, 25.000, 'GOODS_RECEIPT', 4, 'GR-2026-000004', 6, N'Nhập kho từ GR-2026-000004'),
    ('2026-06-12', '2026-06-12 15:00:00', 2, 2, 'RECEIPT', 10.000, 10.000, 'GOODS_RECEIPT', 5, 'GR-2026-000005', 6, N'Nhập kho từ GR-2026-000005'),
    ('2026-06-12', '2026-06-12 15:00:00', 2, 3, 'RECEIPT', 12.000, 12.000, 'GOODS_RECEIPT', 5, 'GR-2026-000005', 6, N'Nhập kho từ GR-2026-000005'),
    ('2026-08-15', '2026-08-15 15:00:00', 1, 12, 'RECEIPT', 6.000, 6.000, 'GOODS_RECEIPT', 6, 'GR-2026-000006', 6, N'Nhập kho từ GR-2026-000006'),
    ('2026-04-02', '2026-04-02 15:00:00', 1, 5, 'TRANSFER_OUT', -5.000, 30.000, 'STOCK_TRANSFER', 1, 'TRF-2026-000001', 6, N'Chuyển kho từ WH-HN sang WH-DN'),
    ('2026-04-02', '2026-04-02 15:00:00', 3, 5, 'TRANSFER_IN', 5.000, 5.000, 'STOCK_TRANSFER', 1, 'TRF-2026-000001', 6, N'Nhận chuyển kho từ WH-HN'),
    ('2026-04-02', '2026-04-02 15:00:00', 1, 3, 'TRANSFER_OUT', -5.000, 25.000, 'STOCK_TRANSFER', 1, 'TRF-2026-000001', 6, N'Chuyển kho từ WH-HN sang WH-DN'),
    ('2026-04-02', '2026-04-02 15:00:00', 3, 3, 'TRANSFER_IN', 5.000, 5.000, 'STOCK_TRANSFER', 1, 'TRF-2026-000001', 6, N'Nhận chuyển kho từ WH-HN'),
    ('2026-07-05', '2026-07-05 15:00:00', 2, 7, 'ADJUSTMENT_OUT', -2.000, 58.000, 'STOCK_ADJUSTMENT', 1, 'ADJ-2026-000001', 6, N'Hỏng hóc khi vận chuyển nội bộ'),
    ('2026-01-22', '2026-01-22 15:00:00', 1, 2, 'ISSUE', -5.000, 15.000, 'DELIVERY', 1, 'DEL-2026-000001', 6, N'Xuất giao hàng DEL-2026-000001'),
    ('2026-01-22', '2026-01-22 15:00:00', 1, 5, 'ISSUE', -10.000, 20.000, 'DELIVERY', 1, 'DEL-2026-000001', 6, N'Xuất giao hàng DEL-2026-000001'),
    ('2026-02-15', '2026-02-15 15:00:00', 1, 3, 'ISSUE', -10.000, 15.000, 'DELIVERY', 2, 'DEL-2026-000002', 6, N'Xuất giao hàng DEL-2026-000002'),
    ('2026-02-15', '2026-02-15 15:00:00', 1, 6, 'ISSUE', -15.000, 25.000, 'DELIVERY', 2, 'DEL-2026-000002', 6, N'Xuất giao hàng DEL-2026-000002'),
    ('2026-02-23', '2026-02-23 15:00:00', 2, 7, 'ISSUE', -25.000, 33.000, 'DELIVERY', 3, 'DEL-2026-000003', 6, N'Xuất giao hàng DEL-2026-000003'),
    ('2026-02-23', '2026-02-23 15:00:00', 2, 8, 'ISSUE', -20.000, 30.000, 'DELIVERY', 3, 'DEL-2026-000003', 6, N'Xuất giao hàng DEL-2026-000003'),
    ('2026-03-18', '2026-03-18 15:00:00', 1, 4, 'ISSUE', -6.000, 4.000, 'DELIVERY', 4, 'DEL-2026-000004', 6, N'Xuất giao hàng DEL-2026-000004'),
    ('2026-03-18', '2026-03-18 15:00:00', 1, 10, 'ISSUE', -10.000, 10.000, 'DELIVERY', 4, 'DEL-2026-000004', 6, N'Xuất giao hàng DEL-2026-000004'),
    ('2026-03-18', '2026-03-18 15:00:00', 1, 11, 'ISSUE', -10.000, 15.000, 'DELIVERY', 4, 'DEL-2026-000004', 6, N'Xuất giao hàng DEL-2026-000004'),
    ('2026-04-12', '2026-04-12 15:00:00', 3, 3, 'ISSUE', -4.000, 1.000, 'DELIVERY', 5, 'DEL-2026-000005', 6, N'Xuất giao hàng DEL-2026-000005'),
    ('2026-04-12', '2026-04-12 15:00:00', 3, 5, 'ISSUE', -4.000, 1.000, 'DELIVERY', 5, 'DEL-2026-000005', 6, N'Xuất giao hàng DEL-2026-000005'),
    ('2026-06-20', '2026-06-20 15:00:00', 1, 2, 'ISSUE', -8.000, 7.000, 'DELIVERY', 6, 'DEL-2026-000006', 6, N'Xuất giao hàng DEL-2026-000006'),
    ('2026-06-20', '2026-06-20 15:00:00', 1, 5, 'ISSUE', -12.000, 8.000, 'DELIVERY', 6, 'DEL-2026-000006', 6, N'Xuất giao hàng DEL-2026-000006'),
    ('2026-07-16', '2026-07-16 15:00:00', 2, 2, 'ISSUE', -6.000, 4.000, 'DELIVERY', 7, 'DEL-2026-000007', 6, N'Xuất giao hàng DEL-2026-000007'),
    ('2026-07-16', '2026-07-16 15:00:00', 2, 9, 'ISSUE', -15.000, 10.000, 'DELIVERY', 7, 'DEL-2026-000007', 6, N'Xuất giao hàng DEL-2026-000007'),
    ('2026-08-25', '2026-08-25 15:00:00', 1, 3, 'ISSUE', -10.000, 5.000, 'DELIVERY', 8, 'DEL-2026-000008', 6, N'Xuất giao hàng DEL-2026-000008'),
    ('2026-08-25', '2026-08-25 15:00:00', 1, 6, 'ISSUE', -15.000, 10.000, 'DELIVERY', 8, 'DEL-2026-000008', 6, N'Xuất giao hàng DEL-2026-000008'),
    ('2026-09-20', '2026-09-20 15:00:00', 2, 3, 'ISSUE', -6.000, 6.000, 'DELIVERY', 9, 'DEL-2026-000009', 6, N'Xuất giao hàng DEL-2026-000009'),
    ('2026-09-20', '2026-09-20 15:00:00', 2, 7, 'ISSUE', -12.000, 21.000, 'DELIVERY', 9, 'DEL-2026-000009', 6, N'Xuất giao hàng DEL-2026-000009'),
    ('2026-10-15', '2026-10-15 15:00:00', 1, 10, 'ISSUE', -6.000, 4.000, 'DELIVERY', 10, 'DEL-2026-000010', 6, N'Xuất giao hàng DEL-2026-000010'),
    ('2026-10-15', '2026-10-15 15:00:00', 1, 11, 'ISSUE', -10.000, 5.000, 'DELIVERY', 10, 'DEL-2026-000010', 6, N'Xuất giao hàng DEL-2026-000010');
GO

INSERT INTO inventory.InventoryBalances (WarehouseID, ProductID, QuantityOnHand, QuantityReserved)
VALUES
    (1, 1, 0.000, 0.000),
    (1, 2, 7.000, 3.000),
    (1, 3, 5.000, 0.000),
    (1, 4, 4.000, 0.000),
    (1, 5, 8.000, 4.000),
    (1, 6, 10.000, 0.000),
    (1, 10, 4.000, 0.000),
    (1, 11, 5.000, 0.000),
    (1, 12, 6.000, 0.000),
    (2, 2, 4.000, 0.000),
    (2, 3, 6.000, 4.000),
    (2, 7, 21.000, 8.000),
    (2, 8, 30.000, 0.000),
    (2, 9, 10.000, 0.000),
    (3, 3, 1.000, 0.000),
    (3, 5, 1.000, 0.000);
GO

-- 9. Finance: Customer Receipts & Allocations (AR)
SET IDENTITY_INSERT finance.CustomerReceipts ON;
INSERT INTO finance.CustomerReceipts (CustomerReceiptID, ReceiptNumber, CustomerID, ReceiptDate, PaymentMethod, Amount, AllocatedAmount, Status, ReferenceNo, CreatedBy)
VALUES
    (1, 'CR-2026-000001', 1, '2026-02-18', 'BankTransfer', 274000000.00, 274000000.00, 'Posted', 'FT-CR-2026-000001', 7),
    (2, 'CR-2026-000002', 3, '2026-03-08', 'BankTransfer', 107000000.00, 107000000.00, 'Posted', 'FT-CR-2026-000002', 7),
    (3, 'CR-2026-000003', 4, '2026-04-28', 'BankTransfer', 365200000.00, 365200000.00, 'Posted', 'FT-CR-2026-000003', 7),
    (4, 'CR-2026-000004', 1, '2026-07-15', 'BankTransfer', 200000000.00, 200000000.00, 'Posted', 'FT-CR-2026-000004', 7),
    (5, 'CR-2026-000005', 6, '2026-08-10', 'BankTransfer', 261825000.00, 261825000.00, 'Posted', 'FT-CR-2026-000005', 7),
    (6, 'CR-2026-000006', 7, '2026-10-10', 'BankTransfer', 150000000.00, 150000000.00, 'Posted', 'FT-CR-2026-000006', 7),
    (7, 'CR-2026-000007', 2, '2026-10-25', 'BankTransfer', 333000000.00, 333000000.00, 'Posted', 'FT-CR-2026-000007', 7);
SET IDENTITY_INSERT finance.CustomerReceipts OFF;
GO

INSERT INTO finance.CustomerReceiptAllocations (CustomerReceiptID, SalesInvoiceID, AllocatedAmount, AllocatedAt, AllocatedBy)
VALUES
    (1, 1, 274000000.00, '2026-02-18 17:00:00', 7),
    (2, 3, 107000000.00, '2026-03-08 17:00:00', 7),
    (3, 4, 365200000.00, '2026-04-28 17:00:00', 7),
    (4, 6, 200000000.00, '2026-07-15 17:00:00', 7),
    (5, 7, 261825000.00, '2026-08-10 17:00:00', 7),
    (6, 8, 150000000.00, '2026-10-10 17:00:00', 7),
    (7, 2, 283000000.00, '2026-10-25 17:00:00', 7),
    (7, 10, 50000000.00, '2026-10-25 17:00:00', 7);
GO

-- 10. Finance: Supplier Payments & Allocations (AP)
SET IDENTITY_INSERT finance.SupplierPayments ON;
INSERT INTO finance.SupplierPayments (SupplierPaymentID, PaymentNumber, SupplierID, PaymentDate, PaymentMethod, Amount, AllocatedAmount, Status, ReferenceNo, CreatedBy)
VALUES
    (1, 'SP-2026-000001', 2, '2026-02-05', 'BankTransfer', 1286300000.00, 1286300000.00, 'Posted', 'UNC-SP-2026-000001', 7),
    (2, 'SP-2026-000002', 3, '2026-02-28', 'BankTransfer', 545900000.00, 545900000.00, 'Posted', 'UNC-SP-2026-000002', 7),
    (3, 'SP-2026-000003', 4, '2026-02-20', 'BankTransfer', 200000000.00, 200000000.00, 'Posted', 'UNC-SP-2026-000003', 7),
    (4, 'SP-2026-000004', 2, '2026-07-01', 'BankTransfer', 150000000.00, 150000000.00, 'Posted', 'UNC-SP-2026-000004', 7);
SET IDENTITY_INSERT finance.SupplierPayments OFF;
GO

INSERT INTO finance.SupplierPaymentAllocations (SupplierPaymentID, SupplierInvoiceID, AllocatedAmount, AllocatedAt, AllocatedBy)
VALUES
    (1, 1, 1286300000.00, '2026-02-05 17:00:00', 7),
    (2, 2, 545900000.00, '2026-02-28 17:00:00', 7),
    (3, 3, 200000000.00, '2026-02-20 17:00:00', 7),
    (4, 5, 150000000.00, '2026-07-01 17:00:00', 7);
GO

-- 11. Sample DocumentStatusHistory entries
INSERT INTO audit.DocumentStatusHistory (DocumentType, DocumentID, DocumentNumber, OldStatus, NewStatus, ChangedBy, ChangedAt, Reason)
VALUES
    ('PO', 1, 'PO-2026-000001', NULL, 'Draft', 3, '2026-01-05 09:00:00', N'Tạo đơn mua'),
    ('PO', 1, 'PO-2026-000001', 'Draft', 'Submitted', 3, '2026-01-05 09:30:00', N'Gửi duyệt'),
    ('PO', 1, 'PO-2026-000001', 'Submitted', 'Approved', 2, '2026-01-05 10:00:00', N'Đã phê duyệt'),
    ('PO', 1, 'PO-2026-000001', 'Approved', 'Completed', 6, '2026-01-10 14:00:00', N'Đã nhận đủ hàng theo GR-2026-000001'),
    ('SO', 12, 'SO-2026-000012', 'Draft', 'Cancelled', 5, '2026-03-26 11:00:00', N'Khách hàng đổi kế hoạch mua sắm');
GO

-- 12. Advance all 10 SEQUENCES past seeded document numbers
ALTER SEQUENCE purchasing.seq_PONumber              RESTART WITH 100;
ALTER SEQUENCE purchasing.seq_GRNumber              RESTART WITH 100;
ALTER SEQUENCE purchasing.seq_SupplierInvoiceNumber RESTART WITH 100;
ALTER SEQUENCE sales.seq_SONumber                   RESTART WITH 100;
ALTER SEQUENCE sales.seq_DeliveryNumber             RESTART WITH 100;
ALTER SEQUENCE sales.seq_SalesInvoiceNumber         RESTART WITH 100;
ALTER SEQUENCE inventory.seq_TransferNumber         RESTART WITH 100;
ALTER SEQUENCE inventory.seq_AdjustmentNumber       RESTART WITH 100;
ALTER SEQUENCE finance.seq_CustomerReceiptNumber    RESTART WITH 100;
ALTER SEQUENCE finance.seq_SupplierPaymentNumber    RESTART WITH 100;
GO


