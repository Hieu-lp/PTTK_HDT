# Nhật ký kiểm thử — POS Nhóm 05

Chạy từ thư mục gốc trên Windows 10 x64. Các số liệu bên dưới là kết quả quan sát; kiểm thử SQL và kiểm thử ứng dụng không cộng chung.

## CSDL chốt (Python 3.11.9, SQLite 3.45.1)

| Lệnh đã chạy | Kết quả |
|---|---|
| `python -B database/init_db.py --help` | Lỗi cú pháp f-string tại dòng 31 trên Python 3.11 (không tạo tệp). Không sửa tệp chính thức. |
| `python -B scripts/database.py data/pos.db` | Tạo DB trống mới từ các script 01, 02, 04. |
| `python -B scripts/database.py data/pos_demo.db --seed` | Tạo DB demo mới từ cùng các script và seed 03. Không dùng DB trống để chạy demo. |
| `python -B scripts/database.py data/pos.db --verify` và cùng lệnh cho `data/pos_demo.db` | Thực thi [05_verify.sql](../database/05_verify.sql): mỗi DB có **23 bảng, 45 trigger, 2 view**, `integrity_check=ok`, `foreign_key_check=[]`; tồn âm, thu/hoàn thành công trùng, sai lệch tồn và nhật ký đều bằng 0. |
| `python -B -m unittest discover -s database/tests -v` | Chạy **24** ca, **23 OK, 1 ERROR** (2,882 giây). Trên Windows, ca hai writer hoàn tất phần assertion nhưng khi dọn thư mục tạm gặp `PermissionError [WinError 32]`: connection tạo fixture còn mở. |
| `python -B scripts/test_database_windows.py` | **24/24 OK**, 1,326 giây. [Runner Windows](../scripts/test_database_windows.py) đóng handle sau khi context SQLite đã commit/rollback, không sửa tệp gốc, nghiệp vụ, timeout hay assertion, không bỏ qua lỗi. [Các test gốc](../database/tests/test_database.py). |

## Nghiệm thu ứng dụng

[Kiểm thử HTTP](../tests/test_http.py) khởi động bản build Debug trên loopback, mỗi kịch bản có DB mới từ đúng SQL và seed, cookie riêng cho từng vai trò. Bộ test không gọi dịch vụ thật và không ghi vào hai DB bàn giao. Kết thúc mỗi kịch bản: kiểm tra toàn vẹn, khóa ngoại, đếm cấu trúc và đối chiếu từng dòng tồn với lịch sử.

Kết quả chạy ngày 2026-12-03:

| Lệnh | Kết quả |
|---|---|
| `.\.tools\dotnet\dotnet.exe build .\POS.sln` | Build thành công, 0 cảnh báo, 0 lỗi (SDK 8.0.428). |
| `.\.tools\dotnet\dotnet.exe test .\POS.sln --no-build --no-restore` | **11/11** unit tests PASS. |
| `python -B .\scripts\test_database_windows.py` | **24/24** kiểm thử CSDL PASS. |
| `python -B .\tests\test_http.py` | **10/10** HTTP acceptance tests PASS trên DB tạm; các luồng từ UC01 đến UC15 được kiểm tra qua các kịch bản trong bộ test. |
| Trình duyệt trên localhost | Tải UI, đăng nhập, quét 2 sản phẩm, chốt giỏ và thanh toán tiền mặt thành công trên DB demo tạm; các màn hình thành viên/khuyến mãi, kho/trả hàng và cửa hàng/POS cũng được mở kiểm tra. Không ghi giao dịch vào DB bàn giao. |
| Kiểm tra `data/pos.db`, `data/pos_demo.db` dạng chỉ đọc | Mỗi DB: 23 bảng, 45 trigger, 2 view; `integrity_check=ok`, không có lỗi `foreign_key_check`. |

HTTP test đo POST quét hàng và GET trạng thái: median **39,1 ms**, max **108,5 ms** ở lần chạy ghi nhận; đây là latency backend localhost, không thay phép đo render trình duyệt.

Chạy ứng dụng demo:

```powershell
cd E:\HDT_Project\src\Pos
$env:POS_DB = "E:\HDT_Project\data\pos_demo.db"
& E:\HDT_Project\.tools\dotnet\dotnet.exe run
```

Không xem việc bán được trên DB cục bộ là bằng chứng đồng bộ offline nhiều POS. Không có chứng cứ cho hạn mức độc lập/đồng bộ xuyên cửa hàng nếu không có hệ thống điều phối và phép thử thực.

## Còn lại / chưa nghiệm thu production

- Cổng thẻ/QR, phát hành hóa đơn và xuất kế toán là adapter mô phỏng; chưa nối dịch vụ bên ngoài.
- Đồng bộ ngoại tuyến nhiều POS, chính sách hoàn/thu hồi điểm khi trả hàng, thuế và cấu hình triển khai production chưa được thực hiện hoặc phê duyệt.
- Kiểm thử trình duyệt thủ công bao phủ luồng đăng nhập → quét → chốt → thanh toán và mở các màn hình theo vai trò; không đồng nghĩa mọi tổ hợp nhập liệu của toàn bộ 15 UC đã được kiểm thử thủ công.

## Tái nghiệm thu ngày 04/12/2026 — sau khi tiếp nhận Copilot

**Nguồn gốc:** Codex trước chuẩn bị SDK 8, gói SQL/ERD chốt, DB trống/demo, bộ chạy SQL trên Windows, service và test nền. Theo bàn giao và đối chiếu nội dung, Copilot bổ sung entry point/API, đăng nhập, nối giao diện với backend, sửa ánh xạ và kiểm thử bản chạy được. Không có thư mục Git: không quy kết tác giả từng dòng hoặc khẳng định một commit cụ thể. Không tái tạo solution, không giải nén đè.

**Kiểm chứng trước khi mở rộng:** build Release 0 warning/0 error; 11/11 xUnit; 24/24 SQL; 10/10 HTTP (57,761 giây; POST quét + GET trạng thái median 131,0 ms, max 304,4 ms). Edge thao tác đăng nhập → quét nước và sữa → chốt → thu 19.800đ, tiền thối 0đ; truy vấn DB tạm trả đúng hai dòng. Những số liệu này được chạy độc lập, không lấy lại kết quả Copilot.

**Các lỗi và phần bổ sung trong phiên này:**

- UC02–04: xóa dòng cuối từng làm tổng SUM rỗng; không có thao tác sửa/xóa dòng trong UI. Đã xử lý tổng 0, tính lại KM, tra tên/mã, F2/F9, chống bấm lặp khi request đang chạy. Mã trả tiền mới theo từng lần thử; tra mã đang chờ từ DB cả sau tải lại. Kết quả thất bại trả về nháp, giải phóng tồn và điểm; lớp bán hàng điều phối chốt tồn/điểm khi thành công.
- UC05/10: gửi lại lệnh đang chờ không tự xác nhận. Đối soát riêng theo mã cũ; chỉ hoàn thành công mới nhập lại hàng bán được. Có biên nhận có tiền thối, số/trạng thái hóa đơn và gửi bản sao tới hộp nhận mô phỏng. Sửa chọn giao dịch nguồn trên UI trả hàng.
- UC06/07/09/14: theo dõi gửi kế toán sau đóng ca, giới hạn thử đăng nhập, kiểm soát quyền báo cáo/CSV, tìm thành viên theo tên/SĐT và cập nhật hiển thị sau khi lọc báo cáo.
- UC12/13: nhiều dòng trong một phiếu, so khớp nội dung khi gửi lại, rollback nếu một dòng sai; kiểm đủ danh sách hàng tại mốc trước khi ghi điều chỉnh. Không UPDATE TON_KHO từ app.

| Phép kiểm trên bản bàn giao | Kết quả quan sát |
|---|---|
| `.tools\dotnet\dotnet.exe restore POS.sln`; `build POS.sln -c Release --no-restore` | **PASS** SDK 8.0.428, 0 cảnh báo, 0 lỗi. |
| `.tools\dotnet\dotnet.exe test POS.sln -c Release --no-build --no-restore` | **PASS 11/11**, 0 bỏ qua. |
| `python -B scripts/test_database_windows.py` | **PASS 24/24**, 8,625 giây. Kiểm SQL tách riêng khỏi unit và HTTP. |
| `python -B tests/test_http.py` với POS_TEST_DLL trỏ DLL Release | **PASS 15/15**, 56,985 giây. Hai quầy cùng tranh **đúng một** chai: chỉ một giỏ chốt và trả tiền được, tồn cuối 0, một biến động bán. Test nhiều dòng xác nhận rollback, gửi lặp đảo thứ tự, biến động sau snapshot. |
| `python -B tests/test_browser.py` với DLL Release, Playwright và Edge | **PASS 1/1**, 78,134 giây: ba vai trò; đăng nhập, F2, Enter, sửa giỏ, F9, tiền mặt 28.800đ / thối 1.200đ, hóa đơn, QR 9.000đ sau reload, tìm thành viên, đóng ca, xuất kế toán, lọc báo cáo. Không ghi hai DB bàn giao. |
| NFR01 | HTTP POST + GET (8 mẫu): median **121,8 ms**, max **393,2 ms**. Edge từ Enter đến DOM cập nhật: **309,1 / 169,2 / 125,5 ms**. Đều dưới 2 giây trên máy thử, không suy rộng cho tải sản xuất. |
| Chạy [script demo](../scripts/run-demo.ps1) | Kestrel lắng nghe **http://127.0.0.1:5186**; DB được in ở terminal: `pos05-demo-4de2d401-f91b-42e0-a1ba-8ec02488050c.db` trong thư mục tạm, không phải DB bàn giao. |
| `python -B scripts/database.py data/pos.db --verify` và cùng lệnh cho pos_demo.db | **PASS** từng DB: 23 bảng, 45 trigger, 2 view; integrity ok, 0 lỗi FK, 0 sai lệch tồn/sổ. So với ZIP: chỉ README của gói trên đĩa khác; ERD chốt có 38 cạnh, bản Draw.io rời có 37. |
| NFR04 | **PASS phần tiền mặt cục bộ** trong trình duyệt chỉ được truy cập origin POS. **SKIP / chưa triển khai** đồng bộ nhiều DB độc lập và phân bổ hạn mức. Máy quét vật lý, ngân hàng và thuế thật không nằm trong phép thử. |

**Các lần không đạt trong quá trình chạy:** build Debug ban đầu bị khóa DLL (MSB3027), dùng output Release để không dừng tiến trình khác. Restore sandbox thiếu gói và phiên ASP.NET không giải mã được khóa DPAPI của người dùng; chạy lại bằng SDK .NET 8 với quyền truy cập NuGet/DPAPI. Lần chạy Edge đầu có lỗi bộ chọn do bảng mã PowerShell, rồi một lần hết thời gian chờ giao diện login; đã kiểm tra phản hồi 200, dùng script UTF-8 và chạy lại toàn luồng. Một lần HTTP 14/15 vì request thử mã vạch trùng hết timeout 15 giây; chạy lại nguyên suite với cùng timeout cho kết quả 15/15 ở trên. Không bỏ assertion hay đổi ngưỡng 2 giây. Không còn phép kiểm bắt buộc bị BLOCKED trên cấu hình Release đã chạy.

**SHA-256 trước và sau nghiệm thu** (`Get-FileHash data\*.db`):

- pos.db: `84B267502BFC5B7ABE170981F05FC23AA161AB2EC9EE8140428EC3A5224794B8`
- pos_demo.db: `24C4AA58627904C79692ACC1D16D852471CA9741F7D8BB2E7A4353F480A47E40`

Phạm vi theo từng UC, FR, BR và NFR: [ma trận nghiệm thu](NGHIEM_THU_UC01_UC15.md).
