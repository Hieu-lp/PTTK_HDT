# Nghiệm thu POS Nhóm 05

Phạm vi: ứng dụng học thuật trên một host SQLite, tiền nguyên VND, mô phỏng dịch vụ ngoài. “Hoàn thành” ở đây là luồng nghiệp vụ demo có giao diện, ràng buộc server và kiểm thử kết quả trong DB; không phải chứng nhận triển khai toàn chuỗi. Kết quả theo lần chạy nằm trong [nhật ký](KIEM_THU.md). Màn hình và tài khoản: [hướng dẫn demo](HUONG_DAN_DEMO.md).

## Ma trận truy vết

Tên test rút gọn trong bảng là phần sau tiền tố `test_` trong [bộ HTTP](../tests/test_http.py); xem thêm [unit Payment](../tests/Pos.Tests/PaymentTests.cs) và [Edge](../tests/test_browser.py).

| UC / màn hình | FR | BR; NFR | Mã thực thi → bảng chính | Chứng cứ và trạng thái |
|---|---|---|---|---|
| 01 Mở ca | 02 | BR01; NFR02,06,07 | ShiftService → CA_BAN_HANG, MAY_POS, NGUOI_DUNG | shift_review_recount_export_and_pos_guard: cùng POS bị chặn, mở lại sau đóng. **Hoàn thành** |
| 02 Bán hàng | 03 | BR01–07,10–13,15; NFR01,03–06 | SaleService, InventoryService → GIAO_DICH, CHI_TIET_BAN, BIEN_DONG_KHO | cart_price_quantities_and_cash_receipt, remove_last_and_cancel_reservation, real_concurrent_terminals_reserve_last_stock. Giá lịch sử, sửa/xóa, hủy và tranh chấp. **Hoàn thành trong mô hình chung DB** |
| 03 Thanh toán / đối soát | 04 | BR10–12,15; NFR03,04,07 | PaymentService, Payment, SaleService → THANH_TOAN | lookup_failure_then_retry_on_same_sale, payment_unknown_points_and_invoice_replay: thanh toán thành công duy nhất, đúng tiền thối. **Hoàn thành** |
| 04 Đổi / tích điểm | 07 | BR07–10,12,15; NFR03 | MemberPointService → THANH_VIEN, GIAO_DICH_DIEM | payment_unknown_points_and_invoice_replay, failed_card_releases_points_and_stock. GIU rồi DOI/TICH hoặc giải phóng. **Hoàn thành theo chính sách demo** |
| 05 Hóa đơn | 12 | BR10,14; NFR03,07 | InvoiceAdapter → HOA_DON_DIEN_TU, hộp nhận file | replayed_pending_refund_and_invoice: không phát hành mới khi chờ, gửi bản sao, một hóa đơn; lỗi không hủy Sale. **Hoàn thành mô phỏng** |
| 06 Ca bán hàng / kế toán | 02,15 | BR10,15; NFR02,03,07 | ShiftService, AccountingAdapter → CA_BAN_HANG, THANH_TOAN, HOAN_TIEN, file nhận | shift_review_recount_export_and_pos_guard: thiếu quỹ, từ chối, đếm lại, duyệt, gửi lặp. **Hoàn thành mô phỏng** |
| 07 Đăng nhập | 01 | BR01; NFR02,06 | API cookie, Identity V3, Actor → NGUOI_DUNG | login_csrf_store_and_permissions, report_access_and_login_throttle. **Hoàn thành** |
| 08 Khuyến mãi | 05 | BR05,06; NFR02,03 | Catalog, PromotionService → KHUYEN_MAI, KM_SAN_PHAM, UU_DAI_AP_DUNG | promos_members_and_scope, cart_price_quantities_and_cash_receipt. Hai strategy, hạn, phạm vi; lịch sử tiền giảm lưu theo giao dịch. **Hoàn thành theo chính sách demo** |
| 09 Thành viên | 06 | BR07–09; NFR02 | Catalog → THANH_VIEN | promos_members_and_scope: tạo, cập nhật, khóa, bảo toàn điểm; tra theo tên/SĐT trong UI. **Hoàn thành** |
| 10 Trả hàng | 08 | BR13; NFR02,03,07 | ReturnService → PHIEU_TRA, CHI_TIET_TRA, HOAN_TIEN, BIEN_DONG_KHO | return_refund_before_stock_and_report, replayed_pending_refund_and_invoice. **Hoàn thành luồng hoàn tiền**, không tự thu hồi điểm. |
| 11 Sản phẩm | 09 | BR02,04; NFR02,05 | Catalog → SAN_PHAM, CHI_TIET_BAN | cart_price_quantities_and_cash_receipt: barcode trùng, ngừng bán, đơn giá cũ. **Hoàn thành** |
| 12 Nhập hàng | 10 | NFR02,03,07 | StockService → PHIEU_NHAP, CHI_TIET_NHAP, BIEN_DONG_KHO | inventory_receipt_snapshot_and_idempotency, multiline_inventory_atomicity: nhiều dòng, rollback, gửi lặp. **Hoàn thành** |
| 13 Kiểm kho | 11 | NFR03,06,07 | StockService → PHIEU_KIEM, CHI_TIET_KIEM, BIEN_DONG_KHO | cùng hai test UC12: biến động sau mốc, lượng đếm/lý do, không điều chỉnh hai lần. **Hoàn thành** |
| 14 Doanh thu | 13 | BR10,12,13,15; NFR02,07 | ReadReport → v_su_kien_doanh_thu | return_refund_before_stock_and_report, report_access_and_login_throttle: lọc, CSV, thu dương/hoàn âm. **Hoàn thành** |
| 15 Cửa hàng / POS | 14 | BR01; NFR02,06 | Catalog → CUA_HANG, MAY_POS, CA_BAN_HANG | shift_review_recount_export_and_pos_guard, real_concurrent_terminals_reserve_last_stock: thêm quầy, không tắt khi có ca; quản trị qua UI. **Hoàn thành phạm vi demo** |

## Đối chiếu kiến trúc và giới hạn

- [Tuần tự UC02](../_reference/07-tuan-tu-uc02.puml): SaleService điều phối chốt bán. PaymentService chuẩn bị yêu cầu và xác minh ngoài transaction ghi; SaleService cập nhật kết quả, trừ tồn qua nhật ký và xử lý điểm trong cùng transaction. Bản ghi yêu cầu được commit trước xác minh nên có thể tra mã cũ sau lỗi.
- GRASP Controller là các endpoint trong [host](../src/Pos/Program.cs). Information Expert/Creator: SaleService giữ quy tắc giỏ, StockService tạo dòng nguồn, ShiftService tính quỹ. [Session/Database](../src/Pos/Data/Database.cs) cô lập kết nối và transaction; service không biết DOM. Khác [sơ đồ lớp](../_reference/15-lop-thiet-ke.puml): không có entity Sale đầy đủ hay repository riêng cho mỗi bảng; dùng DTO và truy vấn SQL tham số hóa.
- Strategy phần trăm / số tiền; factory method Payment.Create chọn các kiểu Cash/Card/QR; InvoiceAdapter và AccountingAdapter mô phỏng phát hành/gửi bằng SQLite và file. Không có gateway ngân hàng thật hoặc một GatewayAdapterFactory riêng như sơ đồ; chưa kiểm chứng tích hợp doanh nghiệp.
- Chính sách **demo** theo ví dụ màn hình: 100đ/điểm đổi, tích một điểm cho mỗi 10.000đ thực trả; chọn *một* KM có mức giảm hợp lệ lớn nhất. Hoàn tiền phân bổ theo giá trị dòng sau giảm, không vượt tiền thực thu. Không tự suy ra thời hạn trả, xử lý thuế hoặc thu hồi điểm sau trả.
- NFR01: đo POST+GET và đo cập nhật DOM riêng; xem số liệu máy thử trong nhật ký. NFR02: cookie, phân quyền cửa hàng, CSRF, giới hạn đăng nhập theo IP. NFR03: ràng buộc unique, transaction ghi tức thời và regression replay. NFR05: F2, F9, Enter trên Edge, chưa thử máy quét vật lý. NFR06: hai quầy cùng cửa hàng dùng chung nguồn tồn. NFR07: liên kết ca/người lập/người duyệt và thời gian theo chứng từ; không có audit toàn bộ lịch sử sửa hồ sơ.
- **NFR04 một phần**: tiền mặt và biên nhận chạy với host cục bộ; chặn URL ngoài không tương đương ngắt kết nối giữa trình duyệt và Kestrel. **Chưa làm** hạn mức từng máy, hàng đợi trao đổi sự kiện, hợp nhất hai DB độc lập, chống vượt tồn xuyên máy offline. Không sửa 23 bảng để giả lập khả năng này.
