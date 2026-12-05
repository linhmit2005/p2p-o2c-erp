# Kết quả benchmark partition

## Môi trường

- SQL Server: SQL Server 2025 Enterprise Developer Edition
- He dieu hanh: Ubuntu 24.04.3 LTS
- Database: `MiniERP`
- Recovery model: `FULL`
- Partition function: `pf_InventoryTransactions_Date`
- Partition scheme: `ps_InventoryTransactions_Date`
- Bảng benchmark: 200,000 dòng cho mỗi bảng

Hai bảng được nạp cùng dữ liệu:

- `dbo.Bench_InvTxn_Normal`
- `dbo.Bench_InvTxn_Partitioned`

## Phân bố dữ liệu tháng 2026

| Partition | Boundary | Số dòng |
|---:|---|---:|
| 1 | before first boundary | 0 |
| 2 | 2026-01-01 | 16,987 |
| 3 | 2026-02-01 | 15,344 |
| 4 | 2026-03-01 | 16,988 |
| 5 | 2026-04-01 | 16,440 |
| 6 | 2026-05-01 | 16,988 |
| 7 | 2026-06-01 | 16,440 |
| 8 | 2026-07-01 | 16,988 |
| 9 | 2026-08-01 | 16,988 |
| 10 | 2026-09-01 | 16,440 |
| 11 | 2026-10-01 | 16,988 |
| 12 | 2026-11-01 | 16,440 |
| 13 | 2026-12-01 | 16,969 |
| 14 | 2027-01-01 | 0 |

## Test A - Partition elimination khi chưa có nonclustered index

Truy vấn lọc:

```sql
WHERE TransactionDate >= '2026-03-01'
  AND TransactionDate < '2026-04-01'
```

Kết quả truy vấn tháng 3: 16,988 dòng trên cả hai bảng.

| Bảng | Logical reads | CPU time | Elapsed time |
|---|---:|---:|---:|
| `dbo.Bench_InvTxn_Normal` | 1,274 | 18 ms | 17 ms |
| `dbo.Bench_InvTxn_Partitioned` | 110 | 6 ms | 6 ms |

Bảng partitioned giảm:

- Logical reads: 1,164 trang, tương đương giảm khoảng 91.4%
- CPU time: giảm 12 ms
- Elapsed time: giảm 11 ms

## Test B - Sau khi có covering index

Đã tạo index:

- `IX_Bench_Normal_Date` trên bảng thường
- `IX_Bench_Part_Date` trên bảng partitioned

| Bảng | Logical reads | CPU time | Elapsed time |
|---|---:|---:|---:|
| `dbo.Bench_InvTxn_Normal` | 86 | 5 ms | 5 ms |
| `dbo.Bench_InvTxn_Partitioned` | 82 | 5 ms | 5 ms |

Khi cả hai bảng đều có covering index tối ưu, chênh lệch logical reads chỉ còn 4 trang.

## Kết luận

- Partitioning mang lại lợi ích rõ rệt khi truy vấn đọc clustered index mà chưa có index phù hợp:
  bảng thường đọc 1,274 trang, bảng partitioned đọc 110 trang.
- Sau khi tạo covering index aligned cho cả hai bảng, kết quả gần tương đương.
- Điều này minh họa rằng partition không thay thế index; partition hữu ích nhất khi kết hợp filter partition key và workload/index phù hợp.
- Các giá trị thời gian trong báo cáo là kết quả một lần chạy trên môi trường hiện tại. Để minh chứng nhất quán, nên chạy lặp ít nhất 5 lần và lấy median.
