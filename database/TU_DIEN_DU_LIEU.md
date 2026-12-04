# Từ điển dữ liệu SQLite – POS Nhóm 05 (bản chốt v1.0)

**Tổng số bảng:** 23. **Nguồn:** ERD POS 23 thực thể được chốt.

Các tên cột dưới đây được lấy trực tiếp từ lệnh `PRAGMA table_info` của CSDL đã chạy thử, không phải danh sách phỏng đoán. SQLite lưu tiền VND bằng `INTEGER`, thời gian UTC bằng `TEXT`.

## 1. Cửa hàng (`CUA_HANG`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_cua_hang` | `INTEGER` | PK |
| `ma_cua_hang_code` | `TEXT` | UNIQUE*, NOT NULL |
| `ten_cua_hang` | `TEXT` | NOT NULL |
| `dia_chi` | `TEXT` | NOT NULL |
| `trang_thai` | `TEXT` | NOT NULL, DEFAULT 'HOAT_DONG' |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 2. Người dùng (`NGUOI_DUNG`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_nguoi_dung` | `INTEGER` | PK |
| `ten_dang_nhap` | `TEXT` | UNIQUE*, NOT NULL |
| `mat_khau_bam` | `TEXT` | NOT NULL |
| `ho_ten` | `TEXT` | NOT NULL |
| `vai_tro` | `TEXT` | NOT NULL |
| `trang_thai` | `TEXT` | NOT NULL, DEFAULT 'HOAT_DONG' |
| `ma_cua_hang` | `INTEGER` | FK → `CUA_HANG.ma_cua_hang` |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 3. Máy POS (`MAY_POS`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_may_pos` | `INTEGER` | PK |
| `ma_cua_hang` | `INTEGER` | FK → `CUA_HANG.ma_cua_hang`, NOT NULL |
| `ma_may_pos_code` | `TEXT` | UNIQUE*, NOT NULL |
| `trang_thai` | `TEXT` | NOT NULL, DEFAULT 'HOAT_DONG' |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 4. Thành viên (`THANH_VIEN`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_thanh_vien` | `INTEGER` | PK |
| `so_dien_thoai` | `TEXT` | UNIQUE*, NOT NULL |
| `ho_ten` | `TEXT` | NOT NULL |
| `so_du_diem` | `INTEGER` | NOT NULL, DEFAULT 0 |
| `trang_thai` | `TEXT` | NOT NULL, DEFAULT 'HOAT_DONG' |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 5. Sản phẩm (`SAN_PHAM`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_san_pham` | `INTEGER` | PK |
| `ma_vach` | `TEXT` | UNIQUE*, NOT NULL |
| `ten_san_pham` | `TEXT` | NOT NULL |
| `don_vi_tinh` | `TEXT` | NOT NULL |
| `gia_ban` | `INTEGER` | NOT NULL |
| `trang_thai_ban` | `TEXT` | NOT NULL, DEFAULT 'DANG_BAN' |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 6. Khuyến mãi (`KHUYEN_MAI`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_khuyen_mai` | `INTEGER` | PK |
| `ten_chuong_trinh` | `TEXT` | NOT NULL |
| `loai_giam` | `TEXT` | NOT NULL |
| `muc_giam` | `INTEGER` | NOT NULL |
| `ap_dung_toan_bo` | `INTEGER` | NOT NULL, DEFAULT 0 |
| `ngay_bat_dau` | `TEXT` | NOT NULL |
| `ngay_ket_thuc` | `TEXT` | NOT NULL |
| `trang_thai` | `TEXT` | NOT NULL, DEFAULT 'HOAT_DONG' |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 7. Ca bán hàng (`CA_BAN_HANG`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_ca` | `INTEGER` | PK |
| `ma_may_pos` | `INTEGER` | FK → `MAY_POS.ma_may_pos`, UNIQUE*, NOT NULL |
| `ma_thu_ngan` | `INTEGER` | FK → `NGUOI_DUNG.ma_nguoi_dung`, NOT NULL |
| `ma_nguoi_duyet` | `INTEGER` | FK → `NGUOI_DUNG.ma_nguoi_dung` |
| `thoi_gian_mo` | `TEXT` | NOT NULL, DEFAULT strftime('%Y-%m-%dT%H:%M:%fZ','now') |
| `thoi_gian_dong` | `TEXT` |  |
| `tien_dau_ca` | `INTEGER` | NOT NULL |
| `tien_mat_du_kien` | `INTEGER` | NOT NULL, DEFAULT 0 |
| `tien_mat_thuc_te` | `INTEGER` |  |
| `tien_chenh_lech` | `INTEGER` |  |
| `ly_do_chenh_lech` | `TEXT` |  |
| `trang_thai` | `TEXT` | NOT NULL, DEFAULT 'DANG_MO' |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 8. Giao dịch bán (`GIAO_DICH`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_giao_dich` | `INTEGER` | PK |
| `ma_ca` | `INTEGER` | FK → `CA_BAN_HANG.ma_ca`, NOT NULL |
| `ma_thanh_vien` | `INTEGER` | FK → `THANH_VIEN.ma_thanh_vien` |
| `tong_tam_tinh` | `INTEGER` | NOT NULL, DEFAULT 0 |
| `tong_giam_gia` | `INTEGER` | NOT NULL, DEFAULT 0 |
| `giam_quy_doi_diem` | `INTEGER` | NOT NULL, DEFAULT 0 |
| `tong_phai_tra` | `INTEGER` | NOT NULL, DEFAULT 0 |
| `ngay_tao` | `TEXT` | NOT NULL, DEFAULT strftime('%Y-%m-%dT%H:%M:%fZ','now') |
| `ngay_thanh_toan` | `TEXT` |  |
| `trang_thai` | `TEXT` | NOT NULL, DEFAULT 'DANG_TAO' |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 9. Chi tiết bán (`CHI_TIET_BAN`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_ct_ban` | `INTEGER` | PK |
| `ma_giao_dich` | `INTEGER` | FK → `GIAO_DICH.ma_giao_dich`, UNIQUE*, NOT NULL |
| `ma_san_pham` | `INTEGER` | FK → `SAN_PHAM.ma_san_pham`, UNIQUE*, NOT NULL |
| `so_luong` | `INTEGER` | NOT NULL |
| `don_gia_luc_ban` | `INTEGER` | NOT NULL |
| `thanh_tien` | `INTEGER` | NOT NULL |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 10. Thanh toán (`THANH_TOAN`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_thanh_toan` | `INTEGER` | PK |
| `ma_giao_dich` | `INTEGER` | FK → `GIAO_DICH.ma_giao_dich`, UNIQUE*, NOT NULL |
| `ma_yeu_cau` | `TEXT` | UNIQUE*, NOT NULL |
| `ma_tham_chieu_cong` | `TEXT` | UNIQUE* |
| `phuong_thuc` | `TEXT` | NOT NULL |
| `so_tien` | `INTEGER` | NOT NULL |
| `tien_khach_dua` | `INTEGER` |  |
| `tien_thoi` | `INTEGER` |  |
| `trang_thai` | `TEXT` | NOT NULL, DEFAULT 'CHO_XU_LY' |
| `ngay_tao` | `TEXT` | NOT NULL, DEFAULT strftime('%Y-%m-%dT%H:%M:%fZ','now') |
| `ngay_xac_nhan` | `TEXT` |  |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 11. Giao dịch điểm (`GIAO_DICH_DIEM`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_but_toan_diem` | `INTEGER` | PK |
| `ma_thanh_vien` | `INTEGER` | FK → `THANH_VIEN.ma_thanh_vien`, NOT NULL |
| `ma_giao_dich` | `INTEGER` | FK → `GIAO_DICH.ma_giao_dich`, UNIQUE* |
| `ma_yeu_cau` | `TEXT` | UNIQUE*, NOT NULL |
| `loai_but_toan` | `TEXT` | UNIQUE*, NOT NULL |
| `so_diem` | `INTEGER` | NOT NULL |
| `gia_tri_quy_doi` | `INTEGER` | NOT NULL, DEFAULT 0 |
| `trang_thai` | `TEXT` | NOT NULL |
| `thoi_diem` | `TEXT` | NOT NULL, DEFAULT strftime('%Y-%m-%dT%H:%M:%fZ','now') |
| `ngay_cap_nhat` | `TEXT` |  |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 12. Ưu đãi áp dụng (`UU_DAI_AP_DUNG`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_ap_dung` | `INTEGER` | PK |
| `ma_giao_dich` | `INTEGER` | FK → `GIAO_DICH.ma_giao_dich`, UNIQUE*, NOT NULL |
| `ma_khuyen_mai` | `INTEGER` | FK → `KHUYEN_MAI.ma_khuyen_mai`, UNIQUE*, NOT NULL |
| `so_tien_giam` | `INTEGER` | NOT NULL |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 13. Khuyến mãi – Sản phẩm (`KM_SAN_PHAM`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_khuyen_mai` | `INTEGER` | PK(1), FK → `KHUYEN_MAI.ma_khuyen_mai`, NOT NULL |
| `ma_san_pham` | `INTEGER` | PK(2), FK → `SAN_PHAM.ma_san_pham`, NOT NULL |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 14. Hóa đơn điện tử (`HOA_DON_DIEN_TU`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_hoa_don` | `INTEGER` | PK |
| `ma_giao_dich` | `INTEGER` | FK → `GIAO_DICH.ma_giao_dich`, UNIQUE*, NOT NULL |
| `ma_yeu_cau` | `TEXT` | UNIQUE*, NOT NULL |
| `so_hoa_don` | `TEXT` | UNIQUE* |
| `thong_tin_nguoi_mua` | `TEXT` | NOT NULL |
| `trang_thai` | `TEXT` | NOT NULL, DEFAULT 'CHO_PHAT_HANH' |
| `ma_loi` | `TEXT` |  |
| `ngay_phat_hanh` | `TEXT` |  |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 15. Phiếu trả hàng (`PHIEU_TRA`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_phieu_tra` | `INTEGER` | PK |
| `ma_giao_dich` | `INTEGER` | FK → `GIAO_DICH.ma_giao_dich`, NOT NULL |
| `ma_ca` | `INTEGER` | FK → `CA_BAN_HANG.ma_ca`, NOT NULL |
| `ma_nguoi_duyet` | `INTEGER` | FK → `NGUOI_DUNG.ma_nguoi_dung` |
| `ly_do_tra` | `TEXT` | NOT NULL |
| `tong_tien_de_nghi` | `INTEGER` | NOT NULL |
| `ngay_lap` | `TEXT` | NOT NULL, DEFAULT strftime('%Y-%m-%dT%H:%M:%fZ','now') |
| `trang_thai_phieu` | `TEXT` | NOT NULL, DEFAULT 'CHO_DUYET' |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 16. Chi tiết trả (`CHI_TIET_TRA`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_ct_tra` | `INTEGER` | PK |
| `ma_phieu_tra` | `INTEGER` | FK → `PHIEU_TRA.ma_phieu_tra`, UNIQUE*, NOT NULL |
| `ma_ct_ban` | `INTEGER` | FK → `CHI_TIET_BAN.ma_ct_ban`, UNIQUE*, NOT NULL |
| `so_luong_tra` | `INTEGER` | NOT NULL |
| `tinh_trang_hang` | `TEXT` | NOT NULL |
| `thanh_tien_hoan` | `INTEGER` | NOT NULL |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 17. Hoàn tiền (`HOAN_TIEN`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_hoan_tien` | `INTEGER` | PK |
| `ma_phieu_tra` | `INTEGER` | FK → `PHIEU_TRA.ma_phieu_tra`, UNIQUE*, NOT NULL |
| `ma_yeu_cau` | `TEXT` | UNIQUE*, NOT NULL |
| `ma_tham_chieu_cong` | `TEXT` | UNIQUE* |
| `phuong_thuc` | `TEXT` | NOT NULL |
| `so_tien` | `INTEGER` | NOT NULL |
| `trang_thai` | `TEXT` | NOT NULL, DEFAULT 'CHO_XU_LY' |
| `ngay_hoan_tat` | `TEXT` |  |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 18. Phiếu nhập (`PHIEU_NHAP`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_phieu_nhap` | `INTEGER` | PK |
| `ma_cua_hang` | `INTEGER` | FK → `CUA_HANG.ma_cua_hang`, NOT NULL |
| `ma_nguoi_lap` | `INTEGER` | FK → `NGUOI_DUNG.ma_nguoi_dung`, NOT NULL |
| `ma_yeu_cau` | `TEXT` | UNIQUE*, NOT NULL |
| `ngay_nhan` | `TEXT` | NOT NULL, DEFAULT strftime('%Y-%m-%dT%H:%M:%fZ','now') |
| `trang_thai` | `TEXT` | NOT NULL, DEFAULT 'NHAP' |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 19. Chi tiết nhập (`CHI_TIET_NHAP`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_ct_nhap` | `INTEGER` | PK |
| `ma_phieu_nhap` | `INTEGER` | FK → `PHIEU_NHAP.ma_phieu_nhap`, UNIQUE*, NOT NULL |
| `ma_san_pham` | `INTEGER` | FK → `SAN_PHAM.ma_san_pham`, UNIQUE*, NOT NULL |
| `so_luong_thuc_nhan` | `INTEGER` | NOT NULL |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 20. Phiếu kiểm kho (`PHIEU_KIEM`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_phieu_kiem` | `INTEGER` | PK |
| `ma_cua_hang` | `INTEGER` | FK → `CUA_HANG.ma_cua_hang`, NOT NULL |
| `ma_nguoi_lap` | `INTEGER` | FK → `NGUOI_DUNG.ma_nguoi_dung`, NOT NULL |
| `thoi_diem_chot` | `TEXT` | NOT NULL, DEFAULT strftime('%Y-%m-%dT%H:%M:%fZ','now') |
| `ngay_hoan_tat` | `TEXT` |  |
| `trang_thai` | `TEXT` | NOT NULL, DEFAULT 'DANG_KIEM' |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 21. Chi tiết kiểm (`CHI_TIET_KIEM`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_ct_kiem` | `INTEGER` | PK |
| `ma_phieu_kiem` | `INTEGER` | FK → `PHIEU_KIEM.ma_phieu_kiem`, UNIQUE*, NOT NULL |
| `ma_san_pham` | `INTEGER` | FK → `SAN_PHAM.ma_san_pham`, UNIQUE*, NOT NULL |
| `ton_tai_moc` | `INTEGER` | NOT NULL |
| `ton_du_kien` | `INTEGER` | NOT NULL |
| `so_luong_thuc_te` | `INTEGER` |  |
| `chenh_lech` | `INTEGER` |  |
| `ly_do` | `TEXT` |  |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 22. Tồn kho (`TON_KHO`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_cua_hang` | `INTEGER` | PK(1), FK → `CUA_HANG.ma_cua_hang`, NOT NULL |
| `ma_san_pham` | `INTEGER` | PK(2), FK → `SAN_PHAM.ma_san_pham`, NOT NULL |
| `so_luong_ton` | `INTEGER` | NOT NULL, DEFAULT 0 |
| `ngay_cap_nhat` | `TEXT` | NOT NULL, DEFAULT strftime('%Y-%m-%dT%H:%M:%fZ','now') |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## 23. Biến động kho (`BIEN_DONG_KHO`)

| Cột | Kiểu SQLite | Khóa / Ràng buộc |
|---|---|---|
| `ma_bien_dong` | `INTEGER` | PK |
| `ma_cua_hang` | `INTEGER` | FK → `TON_KHO.ma_cua_hang`, NOT NULL |
| `ma_san_pham` | `INTEGER` | FK → `TON_KHO.ma_san_pham`, NOT NULL |
| `ma_ct_ban` | `INTEGER` | FK → `CHI_TIET_BAN.ma_ct_ban`, UNIQUE* |
| `ma_ct_nhap` | `INTEGER` | FK → `CHI_TIET_NHAP.ma_ct_nhap`, UNIQUE* |
| `ma_ct_tra` | `INTEGER` | FK → `CHI_TIET_TRA.ma_ct_tra`, UNIQUE* |
| `ma_ct_kiem` | `INTEGER` | FK → `CHI_TIET_KIEM.ma_ct_kiem`, UNIQUE* |
| `so_luong_thay_doi` | `INTEGER` | NOT NULL |
| `ngay_phat_sinh` | `TEXT` | NOT NULL, DEFAULT strftime('%Y-%m-%dT%H:%M:%fZ','now') |

*`UNIQUE*` đánh dấu cột có mặt trong ít nhất một chỉ mục duy nhất; có thể là chỉ mục ghép hoặc chỉ áp dụng cho một trạng thái. Xem `01_schema.sql` để biết điều kiện chính xác.*

## Ghi chú về toàn vẹn

- Các `CHECK`, partial `UNIQUE`, trigger xác thực dữ liệu, trạng thái và đồng thời được định nghĩa trong `01_schema.sql` và `02_triggers.sql`.
- Trong `BIEN_DONG_KHO`, chỉ một trong bốn cột `ma_ct_ban`, `ma_ct_nhap`, `ma_ct_tra`, `ma_ct_kiem` được khác NULL.
- `NGUOI_DUNG.ma_cua_hang` là FK bổ sung để xác định nhân viên thuộc cửa hàng nào; không tạo bảng Người kiểm duyệt riêng.
