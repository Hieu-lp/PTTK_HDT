# Quy tắc nghiệp vụ và cấu trúc CSDL POS v1.0

## Quy ước kỹ thuật

- Mã khóa và số lượng: INTEGER, ID sinh bởi SQLite; mọi số tiền: INTEGER **VND** (ví dụ 15.000đ lưu `15000`). Cột tiền từ Draw.io `decimal(18,2)` ánh xạ sang `INTEGER` để tránh sai số nhị phân và vì giao dịch tại quầy tính theo VND nguyên. Nếu thanh toán ngoại tệ/lẻ xu, cần thay chính sách.
- Giờ: `TEXT` dạng UTC ISO 8601 `yyyy-MM-ddTHH:mm:ss.fffZ`; lọc ngày trong giao diện Việt Nam phải quy đổi khoảng ngày địa phương sang UTC trước khi query. Tương quan mốc thời gian dùng thứ tự từ vựng chỉ khi mọi giá trị cùng định dạng UTC.
- `KHUYEN_MAI.muc_giam`: nếu `PHAN_TRAM`, dùng **basis points** (`1000` = 10%, `10000` = 100%); nếu `SO_TIEN`, dùng VND. Tính tiền bằng `decimal` trong C# và làm tròn theo chính sách nhóm.
- 23 bảng nhưng thêm 7 cột và 1 FK phân quyền theo cửa hàng (xem README); ERD chính thức được cập nhật tương ứng, không còn khoảng lệch này.

## Luồng ghi dữ liệu chuẩn

1. **UC01 mở ca**: chỉ Thu ngân cùng cửa hàng với máy POS, ca mới là `DANG_MO`; unique index cấm mở trùng ca trên một POS.
2. **UC02 bán hàng**: bắt đầu `DANG_TAO`, `CHI_TIET_BAN` lấy đơn giá lúc bán. `endSale()` tính đủ các khoản giảm và chuyển `CHO_THANH_TOAN`; trigger giữ tồn ngầm qua số lượng ở các giỏ `CHO_THANH_TOAN`/`CHO_XAC_MINH`. Phải kết thúc giỏ trong `BEGIN IMMEDIATE` để các POS không tranh hàng cuối.
3. **UC03 thanh toán**: chỉ thanh toán tiền **phải trả > 0**. Mỗi `ma_yeu_cau` duy nhất; một payment `THANH_CONG`/giao dịch; khi `CHO_XAC_MINH` không tạo yêu cầu mới. Với tiền mặt lưu `tien_khach_dua` và `tien_thoi`; với thẻ/QR chỉ tin kết quả đã xác minh và tham chiếu cổng. Khi callback thành công, `UPDATE GIAO_DICH=DA_THANH_TOAN` rồi INSERT `BIEN_DONG_KHO` giảm cho từng `CHI_TIET_BAN` **trong cùng transaction DB**. Gateway bên ngoài có thể đã thu tiền trước transaction; lúc lỗi phải đối soát, không thu lại.
4. **UC04 điểm**: `GIU/DANG_GIU` trước thanh toán để dành điểm; `DOI/HOAN_TAT`, `TICH/HOAN_TAT` chỉ sau xác nhận payment. Trigger tăng/giảm `THANH_VIEN.so_du_diem` đúng một lần; sau DOI ghi `GIU/DA_SU_DUNG`, thất bại/hủy hợp lệ ghi `GIU/DA_GIAI_PHONG`. Điểm được giữ không được dùng cho giao dịch khác. Điều chỉnh điểm thủ công phải có `ma_yeu_cau` mới duy nhất.
5. **UC05 hóa đơn**: một `HOA_DON_DIEN_TU`/giao dịch, chỉ lập sau thanh toán thành công. Yêu cầu có mã duy nhất, trạng thái `CHO_PHAT_HANH/CHO_XAC_MINH/THAT_BAI/DA_PHAT_HANH`; không phát hành trùng.
6. **UC06 đóng ca**: `DANG_MO -> CHO_DUYET_CHENH_LECH -> DA_DONG` khi lệch; ca không lệch có thể `DANG_MO -> DA_DONG`. Tính `tien_mat_du_kien` bằng tiền đầu ca + thanh toán tiền mặt đã xác nhận - hoàn tiền mặt đã hoàn tất theo ca, rồi so với tiền thực tế. Không đóng nếu còn thanh toán chờ xác minh. `ma_nguoi_duyet` FK `NGUOI_DUNG` có vai trò `QUAN_LY/QUAN_TRI`.
7. **UC08 khuyến mãi**: `KHUYEN_MAI`, `KM_SAN_PHAM`, `UU_DAI_AP_DUNG` cho phép nhiều ưu đãi/giỏ. Lớp `PromotionService` kiểm tra ngày, trạng thái, phạm vi và cách cộng dồn giảm theo BR; không tính lại giao dịch lịch sử.
8. **UC10 trả hàng**: `PHIEU_TRA` thuộc một sale đã thanh toán. `CHI_TIET_TRA` không được vượt số lượng gốc (kể cả nhiều phiếu chưa bị từ chối). Sau quản lý duyệt, hoàn tiền một lần; chỉ hàng `BAN_DUOC` và phiếu `DA_HOAN_TIEN` mới phát sinh biến động tăng tồn. Không tự động hoàn tiền hay tăng tồn khi cổng chưa xác nhận.
9. **UC11 sản phẩm**: mã vạch duy nhất, ngừng bán thay vì xóa; dòng bán lưu giá tại thời điểm bán và bất biến khi đã chốt.
10. **UC12 nhập hàng**: `PHIEU_NHAP` tạo với `NHAP`, có `CHI_TIET_NHAP > 0`, trong cùng transaction tạo từng `BIEN_DONG_KHO` (tăng tồn), cuối cùng chuyển phiếu `HOAN_TAT`; trigger cấm hoàn tất nếu thiếu biến động.
11. **UC13 kiểm kho**: `PHIEU_KIEM` lưu `thoi_diem_chot`; với mỗi sản phẩm `ton_du_kien=ton_tai_moc + tổng biến động kể từ mốc chốt đến lúc xác nhận`, `chenh_lech = so_luong_thuc_te - ton_du_kien`. Trong cùng `BEGIN IMMEDIATE`, tính lại tồn dự kiến, lưu chi tiết, hoàn tất phiếu và tạo biến động chênh lệch khác 0; không điều chỉnh hai lần.
12. **UC14 doanh thu**: sử dụng `v_su_kien_doanh_thu`: payment thành công (+), refund thành công (-); trường ngày là ngày xác nhận thực tế; filter theo `ma_cua_hang`, UTC range và phương thức. Không lấy tổng GIAO_DICH cộng lại để tránh thu trùng.
13. **UC15 cửa hàng/POS**: không tắt cửa hàng hoặc máy POS nếu còn ca mở/chờ duyệt; mã cửa hàng và mã POS duy nhất.

## Giao dịch nguyên tử và tranh chấp tồn

- **Bắt buộc** `BEGIN IMMEDIATE` cho chốt giỏ, xác nhận thanh toán/ghi tồn, nhập hàng, trả hàng và kiểm kho. `COMMIT` khi mọi bước thành công, ngược lại `ROLLBACK`.
- Ghi `BIEN_DONG_KHO` là thao tác phát sinh tồn kho duy nhất ở tầng nghiệp vụ; trigger tự sửa `TON_KHO` và từ chối số lượng âm. Bốn FK nguồn cho phép **đúng một nguồn**; unique index cho phép mỗi dòng nguồn tạo tối đa một biến động.
- `BIEN_DONG_KHO` là nhật ký **append-only**, không sửa/xóa. Khác biệt giữa `TON_KHO` và tổng biến động được kiểm tra bởi `05_verify.sql`.
- CSDL không thể bảo đảm giao dịch với cổng ngoài đồng bộ nguyên tử với DB; dịch vụ xử lý thanh toán cần idempotency + đối soát.

## Phân quyền

- `NGUOI_DUNG.ma_cua_hang` giới hạn Thu ngân/Quản lý vào một cửa hàng; `QUAN_TRI` có thể NULL. Trigger kiểm tra tại các thao tác mở ca và phê duyệt. **Mọi truy vấn CSDL của API** còn phải lọc `ma_cua_hang` theo phiên đăng nhập; tuyệt đối không tin mã cửa hàng người dùng nhập vào là đã được phân quyền.
- Không có bảng kiểm duyệt riêng; kiểm duyệt là **vai trò** trên `NGUOI_DUNG`.

## Quy tắc còn thuộc tầng nghiệp vụ (không giả là đã hoàn tất)

- Phân bổ tồn cục bộ khi nhiều máy chạy offline độc lập và đồng bộ sự kiện khi có mạng; không có bảng đồng bộ trong 23 bảng nên chưa thể dùng một file DB này để bảo đảm đồng bộ đa máy ngoại tuyến.
- Quản lý hoàn/thu hồi điểm sau trả hàng phải có quyết định chính sách chi tiết trước khi triển khai; `GIAO_DICH_DIEM` hỗ trợ bút toán điều chỉnh.
- Hạn mức đổi điểm, điều kiện kết hợp khuyến mãi, chính sách thuế và đơn vị kế toán, đóng ca với tiền mặt do ứng dụng tính theo BR đã duyệt.
- Không cho phép `GIAO_DICH` tổng phải trả bằng 0 đi qua UC03 hiện tại (UC03 yêu cầu số tiền >0). Nếu cần giỏ hàng 100% miễn phí, phải duyệt luồng riêng.
