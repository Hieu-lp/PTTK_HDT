# Giao việc cho coding agent – CSDL đã chốt, không migration

**Thư mục đích trên máy Windows:** `E:\HDT_Project`.

## Yêu cầu bắt buộc

Bạn phải dùng **duy nhất** cơ sở dữ liệu SQLite được định nghĩa trong `E:\HDT_Project\database\00_CSDL_CHINH_THUC.sql`, khởi tạo qua `init_db.py`. File `ERD_POS_CHOT_CHINH_THUC_23.drawio` là ERD chính thức. Không thay thế, không tạo ERD mới, không tự sinh migration hoặc `EnsureCreated()`.

1. Đọc kỹ `README.md`, `TU_DIEN_DU_LIEU.md`, `QUY_TAC_NGHIEP_VU.md`; giữ **23 bảng** và tên cột đúng như schema. Đọc lại ZIP `Nhom05_POS_Ban_nop.zip` và PDF hướng dẫn đồ án để triển khai đủ UC01–UC15.
2. Tạo các lớp Entity/DTO/Repository/Service/Controller theo sơ đồ lớp thiết kế nhóm; bảng vật lý dùng tên tiếng Việt không dấu (ví dụ `GIAO_DICH`, `CHI_TIET_BAN`, `THANH_TOAN`) hoặc ánh xạ từ lớp tiếng Anh của mô hình. Tránh tạo các bảng khác hoặc tái tạo DB tự động.
3. Cấu hình SQLite EF Core: `UseSqlite("Data Source=...;Foreign Keys=True")`. Sử dụng `PRAGMA foreign_keys=ON`, `busy_timeout=5000`; tất cả các workflow ghi nhiều bảng dùng giao dịch `BEGIN IMMEDIATE`, không gọi API ngoài khi đang giữ transaction dài.
4. Không cập nhật trực tiếp `TON_KHO`; insert đúng nguồn vào `BIEN_DONG_KHO` (append-only). Đảm bảo chống oversell, replay thanh toán, replay điểm, replay hoàn tiền; đối soát payment QR/thẻ chưa rõ kết quả.
5. Đối chiếu từ UI đến CSDL cho đủ 15 UC. Các nút thao tác phải gọi API/service thật, có validate, thông báo lỗi, không chỉ dùng mock/localStorage. Dùng seed demo để chạy trình diễn, dữ liệu production tách riêng.
6. Viết automated tests (unit/integration), chạy build/test thực tế. Nếu cần thay schema, **dừng thay đổi schema**, ghi rõ mâu thuẫn và đề xuất quyết định phê duyệt; không âm thầm thêm migrations hay bảng.

## Lệnh thực hiện

```powershell
cd E:\HDT_Project\database
py .\init_db.py --output "E:\HDT_Project\data\pos.db"
py .\init_db.py --output "E:\HDT_Project\data\pos_demo.db" --seed
py -m unittest discover -s tests -v
```

Ứng dụng trỏ tới `pos_demo.db` khi DEMO, tới `pos.db` khi triển khai trên dữ liệu thật.

**Tiêu chí chấp nhận:** khởi tạo mới được 23 bảng, `PRAGMA integrity_check = ok`, `PRAGMA foreign_key_check = 0 lỗi`, kiểm thử CSDL PASS; UC02–UC03 đúng tiền/tồn/điểm và không trùng; UC06 đóng ca đúng; UC10 hoàn tiền rồi mới nhập kho; UC12–UC13 đúng biến động; UC14 tổng hợp đúng ngày, cửa hàng và phương thức. Báo riêng phần chưa làm như offline nhiều POS, không báo hoàn thành nếu chưa thực thi kiểm thử.
