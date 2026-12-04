# CSDL POS Nhóm 05 – bản chốt chính thức (v1.0)

**Nguồn thiết kế:** `ERD_HDTT_Da_Sua_23_Thuc_The.drawio` (bản ERD mới nhất đã thống nhất). File `ERD_POS_CHOT_CHINH_THUC_23.drawio` trong bộ này là phiên bản **đồng bộ với CSDL thực thi**.

**Công nghệ được chốt cho project:** SQLite 3.37+ (dùng với C# .NET 8 / ASP.NET Core, không dùng migration). Đây là cơ sở dữ liệu cho **ứng dụng POS và 15 UC cốt lõi**. Cổng thanh toán, hóa đơn, kế toán được **mô phỏng** ở tầng tích hợp. Chạy ngoại tuyến nhiều máy cần phương án đồng bộ riêng, được ghi rõ trong phần giới hạn.

## 1. Khẳng định phạm vi chốt

- **23 bảng nghiệp vụ**, giữ nguyên 23 thực thể của ERD mới nhất. Không có bảng `NGUOI_KIEM_DUYET`: `CA_BAN_HANG.ma_nguoi_duyet` và `PHIEU_TRA.ma_nguoi_duyet` đều FK về `NGUOI_DUNG`.
- **38 quan hệ trong ERD chốt:** 37 quan hệ từ ERD mới nhất + 1 quan hệ phân công `CUA_HANG` → `NGUOI_DUNG` để kiểm soát quyền nhân viên theo cửa hàng.
- Bổ sung 7 cột kỹ thuật ngay trên các bảng đã có, **không tạo bảng thứ 24**: `NGUOI_DUNG.ma_cua_hang`; `GIAO_DICH.giam_quy_doi_diem`; `GIAO_DICH_DIEM.gia_tri_quy_doi`, `ngay_cap_nhat`; `THANH_TOAN.tien_khach_dua`, `tien_thoi`, `ngay_tao`.
- 0 EF migrations: Không chạy `dotnet ef migrations ...`, không gọi `Database.Migrate()` và không dựa vào `EnsureCreated()` để sinh schema.
- Script SQL có `PK`, `FK`, `UNIQUE`, `CHECK`, partial unique indexes, triggers và view báo cáo. Tất cả số tiền VND dùng INTEGER, không dùng số thực để lưu tiền.

## 2. Cấu trúc các tệp

```text
CSDL_POS_Chinh_Thuc/
  ERD_POS_CHOT_CHINH_THUC_23.drawio  # ERD chính thức (23 bảng)
  00_CSDL_CHINH_THUC.sql             # Một script tổng hợp (schema+trigger+views)
  01_schema.sql                      # Cấu trúc 23 bảng và index
  02_triggers.sql                    # Quy tắc nghiệp vụ và bảo vệ dữ liệu
  03_seed_demo.sql                   # Dữ liệu mẫu DEV/TEST, KHÔNG dùng production
  04_views.sql                       # View doanh thu UC14
  05_verify.sql                      # Kiểm tra SQL không làm thay đổi dữ liệu
  init_db.py                          # Khởi tạo file .db mới, không ghi đè
  POS_Nhom05_Demo.db                 # SQLite mẫu đã có dữ liệu
  TU_DIEN_DU_LIEU.md                 # Từ điển thuộc tính, khóa
  QUY_TAC_NGHIEP_VU.md               # Transaction, trạng thái, bội số, giới hạn
  HUONG_DAN_AGENT.md                 # Chỉ đạo agent dùng đúng schema chốt
  tests/test_database.py             # Kiểm thử nghiệp vụ và ràng buộc
```

## 3. Khởi tạo CSDL trực tiếp tại E:\\HDT_Project

Sao chép thư mục này vào `E:\HDT_Project\database` rồi chạy trong PowerShell:

```powershell
cd E:\HDT_Project\database
py .\init_db.py --output "E:\HDT_Project\data\pos.db"
```

Muốn có **dữ liệu demo** để chạy giao diện:

```powershell
py .\init_db.py --output "E:\HDT_Project\data\pos_demo.db" --seed
```

Script **từ chối ghi đè** nếu file DB đích đã tồn tại. Không dùng `--seed` cho production. Có thể thực thi trực tiếp `00_CSDL_CHINH_THUC.sql` trên một file SQLite **trống** nếu không chạy Python; seed là file riêng.

Kiểm thử:

```powershell
py -m unittest discover -s tests -v
```

Ứng dụng C# .NET 8 trong `..\src\Pos` truy cập CSDL hiện hữu bằng `Microsoft.Data.Sqlite`, không dùng EF Core, migrations, `EnsureCreated()` hay tự khởi tạo schema. Chạy ứng dụng với dữ liệu demo:

```powershell
cd E:\HDT_Project\src\Pos
$env:POS_DB = "E:\HDT_Project\data\pos_demo.db"
& E:\HDT_Project\.tools\dotnet\dotnet.exe run
```

Ứng dụng từ chối khởi động nếu `POS_DB` không tồn tại; không tự tạo hoặc sửa schema. Chỉ đổi sang `pos.db` sau khi đã chọn đúng môi trường dữ liệu và sao lưu theo quy trình. Mỗi kết nối bật `PRAGMA foreign_keys=ON`, `busy_timeout=5000`; thao tác ghi cạnh tranh dùng `BEGIN IMMEDIATE`. Nghiệp vụ tồn kho chỉ ghi `BIEN_DONG_KHO`, trigger cập nhật `TON_KHO`.

## 4. Tài khoản demo

Chỉ tồn tại trong DB có `--seed`. Mật khẩu chung **`Demo@2026!`**, đã được băm theo định dạng **ASP.NET Core Identity PasswordHasher V3** (không lưu mật khẩu gốc trong DB):

- `admin` – Quản trị
- `quanly1` / `thungan1` – Cửa hàng `CH-001`
- `quanly2` / `thungan2` – Cửa hàng `CH-002`

Dữ liệu mẫu có 3 sản phẩm, 1 thành viên, 1 chương trình khuyến mãi, ca mở cho hai cửa hàng, số lượng tồn được tạo **qua phiếu nhập + biến động kho**. Thay mật khẩu và bỏ seed trước khi triển khai ngoài môi trường học tập.

## 5. Kiểm soát thay đổi và bàn giao

- **Schema v1.0 được đóng băng:** Dùng `00_CSDL_CHINH_THUC.sql` làm đầu vào duy nhất để khởi tạo DB mới, các file chia nhỏ chỉ phục vụ đọc/kiểm thử. Sau khi phát triển, nếu yêu cầu phát sinh khác tài liệu, phải ghi quyết định thay đổi và cập nhật đồng thời ERD + SQL + test; **không âm thầm tạo migration**.
- **Không xóa/ghi đè DB đang chứa dữ liệu.** Khởi tạo mới, sao lưu rồi thực hiện quy trình nhập/xuất dữ liệu được kiểm thử nếu cần nâng phiên bản.
- Mã nguồn `..\src\Pos` hiện có ứng dụng web UI/API cho các luồng cốt lõi UC01–UC15; adapter thanh toán, hóa đơn và kế toán vẫn mô phỏng. Xem kết quả build/kiểm thử và phạm vi đã kiểm tra tại `..\docs\KIEM_THU.md`. Đây là bản demo học thuật, chưa phải triển khai production.

## 6. Giới hạn được công khai

1. Mỗi nhân viên thường được phân công **một cửa hàng** qua `NGUOI_DUNG.ma_cua_hang`; quản trị viên có thể không gắn cửa hàng. Nếu nhân viên làm nhiều chi nhánh, cần duyệt thay đổi mô hình phân quyền trước khi mở rộng.
2. Một giao dịch chỉ có **một khoản thanh toán thành công**; cho phép nhiều lần thử thất bại, tiền mặt, thẻ hoặc QR; chưa hỗ trợ chia tiền cho nhiều phương thức trong cùng giao dịch. Đây là phạm vi UC03 đã chốt.
3. Tồn khả dụng đã trừ **giỏ chờ thanh toán của các POS cùng dùng chung DB**. Nhiều POS hoạt động ngoại tuyến độc lập đòi hỏi hạn mức tồn cục bộ/sự kiện đồng bộ nằm ngoài 23 bảng nghiệp vụ và phải thiết kế thành thành phần riêng trước khi triển khai offline thật. Không được giả định một SQLite file cục bộ sẽ tự đồng bộ.
4. Chính sách tính điểm, phương pháp hoàn điểm khi trả hàng, thuế/chiết khấu sâu và kế toán chi tiết cần được chốt tại lớp nghiệp vụ khi triển khai; CSDL bảo vệ lịch sử và chống ghi trùng nhưng không tự định nghĩa các chính sách ấy.
5. Tính đúng đắn liên hệ thanh toán qua mạng và lưu CSDL cần cơ chế **đối soát**: nếu cổng đã xác nhận thu tiền mà bước ghi CSDL lỗi, tuyệt đối không tự gửi yêu cầu thu tiền mới.

Xem thêm `QUY_TAC_NGHIEP_VU.md`, `HUONG_DAN_AGENT.md` và `TU_DIEN_DU_LIEU.md`.
