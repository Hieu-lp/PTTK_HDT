# Quầy POS · Nhóm 05

Ứng dụng ASP.NET Core 8 dùng SQLite, giao diện tiếng Việt chạy trên máy quầy. Cổng thẻ/QR, hóa đơn điện tử và kế toán **mô phỏng cục bộ**. Không cần Internet khi đã cài các phụ thuộc và dùng chung một máy chủ POS tại cửa hàng.

## Chạy trên Windows

Cần SDK .NET 8 x64 và Python 3.11 trở lên với SQLite hỗ trợ STRICT. Máy dự án có SDK riêng trong `.tools/dotnet`. Không cần Node hoặc máy chủ SQL.

```powershell
cd E:\HDT_Project
powershell -ExecutionPolicy Bypass -File scripts/setup.ps1
powershell -ExecutionPolicy Bypass -File scripts/run-demo.ps1
```

Mở **http://127.0.0.1:5186**. Script in đường dẫn DB riêng của phiên demo, tạo từ SQL chốt và seed, không ghi vào hai DB bàn giao. Dừng bằng Ctrl+C. Để mở lại cùng phiên đã chạy, đặt `POS_DB` thành đường dẫn đã in, đặt `ASPNETCORE_URLS=http://127.0.0.1:5186`, vào [src/Pos](src/Pos) rồi chạy `..\..\.tools\dotnet\dotnet.exe bin/Release/net8.0/Pos.dll`. Host không tạo DB khi đường dẫn không tồn tại.

Tài khoản seed: **thungan1**, **quanly1** tại CH-001; **thungan2**, **quanly2** tại CH-002; **admin** quản trị chuỗi. Mật khẩu chỉ dành cho demo: `Demo@2026!`. Hai quầy seed đã có ca mở. Mã quét nhanh: `8930000000001` nước, `8930000000002` bánh mì, `8930000000003` sữa.

## Kiểm thử và cấu trúc

```powershell
python -m pip install --target .tools/browser-python playwright
powershell -ExecutionPolicy Bypass -File scripts/test.ps1 -Browser
```

Edge cần được cài trên máy cho bước trình duyệt. Nếu chỉ chạy unit, SQL và HTTP, bỏ `-Browser`. Test ghi dữ liệu luôn khởi động host riêng trên DB tạm. [Solution](POS.sln) có project web và xUnit; [UI](src/Pos/wwwroot) gọi API cookie/CSRF trong [Program.cs](src/Pos/Program.cs), chuyển lệnh đến [tầng nghiệp vụ](src/Pos/Application); [lớp truy cập SQLite](src/Pos/Data/Database.cs) quản lý transaction. SQL, trigger và ERD nằm trong [gói chính thức](database). Không dùng EF/migration.

- [Hướng dẫn demo UC01–UC15](docs/HUONG_DAN_DEMO.md)
- [Nghiệm thu, ma trận và giới hạn](docs/NGHIEM_THU_UC01_UC15.md)
- [Lệnh, kết quả kiểm thử và nguồn gốc thay đổi](docs/KIEM_THU.md)
