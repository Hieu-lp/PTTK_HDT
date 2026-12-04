-- DDL ràng buộc nghiệp vụ POS v1.0. Chạy một lần sau 01_schema.sql.
PRAGMA foreign_keys = ON;
BEGIN IMMEDIATE;

-- Không mở ca tại máy/cửa hàng dừng hoạt động, hoặc thu ngân không hợp lệ.
CREATE TRIGGER trg_ca_mo_hop_le BEFORE INSERT ON CA_BAN_HANG
BEGIN
  SELECT RAISE(ABORT,'UC01: POS/cua hang khong hoat dong') WHERE NOT EXISTS (
    SELECT 1 FROM MAY_POS p JOIN CUA_HANG s ON s.ma_cua_hang=p.ma_cua_hang
    WHERE p.ma_may_pos=NEW.ma_may_pos AND p.trang_thai='HOAT_DONG' AND s.trang_thai='HOAT_DONG');
  SELECT RAISE(ABORT,'UC01: nguoi mo ca khong phai thu ngan cua cua hang') WHERE NOT EXISTS (
    SELECT 1 FROM NGUOI_DUNG u JOIN MAY_POS p ON p.ma_may_pos=NEW.ma_may_pos
    WHERE u.ma_nguoi_dung=NEW.ma_thu_ngan AND u.vai_tro='THU_NGAN'
      AND u.trang_thai='HOAT_DONG' AND u.ma_cua_hang=p.ma_cua_hang);
END;

-- Chỉ người quản lý/quản trị được duyệt chênh lệch; không đóng ca khi thanh toán chưa rõ.
CREATE TRIGGER trg_ca_dong_hop_le BEFORE UPDATE OF trang_thai ON CA_BAN_HANG
WHEN NEW.trang_thai IN ('DA_DONG','CHO_DUYET_CHENH_LECH')
BEGIN
  SELECT RAISE(ABORT,'UC06: thieu so tien mat thuc te') WHERE NEW.tien_mat_thuc_te IS NULL;
  SELECT RAISE(ABORT,'UC06: can ly do khi lech') WHERE COALESCE(NEW.tien_chenh_lech,0)<>0
    AND COALESCE(length(trim(NEW.ly_do_chenh_lech)),0)=0;
  SELECT RAISE(ABORT,'UC06: phai cho duyet neu lech') WHERE NEW.trang_thai='DA_DONG'
    AND COALESCE(NEW.tien_chenh_lech,0)<>0 AND NEW.ma_nguoi_duyet IS NULL;
  SELECT RAISE(ABORT,'UC06: nguoi duyet khong hop le') WHERE NEW.ma_nguoi_duyet IS NOT NULL
    AND NOT EXISTS (
      SELECT 1 FROM NGUOI_DUNG u JOIN MAY_POS p ON p.ma_may_pos=NEW.ma_may_pos
      WHERE u.ma_nguoi_dung=NEW.ma_nguoi_duyet
        AND u.vai_tro IN ('QUAN_LY','QUAN_TRI') AND u.trang_thai='HOAT_DONG'
        AND (u.vai_tro='QUAN_TRI' OR u.ma_cua_hang=p.ma_cua_hang));
  SELECT RAISE(ABORT,'UC06: thanh toan cho xac minh') WHERE EXISTS (
    SELECT 1 FROM GIAO_DICH g WHERE g.ma_ca=NEW.ma_ca
      AND (g.trang_thai='CHO_XAC_MINH' OR EXISTS (
        SELECT 1 FROM THANH_TOAN t WHERE t.ma_giao_dich=g.ma_giao_dich
          AND t.trang_thai IN ('CHO_XU_LY','CHO_XAC_MINH'))));
END;

CREATE TRIGGER trg_pos_khong_tat_khi_mo_ca BEFORE UPDATE OF trang_thai ON MAY_POS
WHEN NEW.trang_thai='NGUNG_HOAT_DONG' AND EXISTS (
  SELECT 1 FROM CA_BAN_HANG c WHERE c.ma_may_pos=NEW.ma_may_pos
    AND c.trang_thai IN ('DANG_MO','CHO_DUYET_CHENH_LECH'))
BEGIN SELECT RAISE(ABORT,'UC15: POS dang co ca mo'); END;

CREATE TRIGGER trg_cua_hang_khong_tat_khi_mo_ca BEFORE UPDATE OF trang_thai ON CUA_HANG
WHEN NEW.trang_thai='NGUNG_HOAT_DONG' AND EXISTS (
  SELECT 1 FROM MAY_POS p JOIN CA_BAN_HANG c ON c.ma_may_pos=p.ma_may_pos
  WHERE p.ma_cua_hang=NEW.ma_cua_hang
    AND c.trang_thai IN ('DANG_MO','CHO_DUYET_CHENH_LECH'))
BEGIN SELECT RAISE(ABORT,'UC15: cua hang dang co ca mo'); END;

-- Trang thai ban dau duoc tao dung luong nghiep vu.
CREATE TRIGGER trg_ca_ban_dau BEFORE INSERT ON CA_BAN_HANG
WHEN NEW.trang_thai<>'DANG_MO'
BEGIN SELECT RAISE(ABORT,'UC01: ca moi phai DANG_MO'); END;

CREATE TRIGGER trg_ca_khoa_dinh_danh BEFORE UPDATE OF ma_may_pos,ma_thu_ngan ON CA_BAN_HANG
WHEN NEW.ma_may_pos<>OLD.ma_may_pos OR NEW.ma_thu_ngan<>OLD.ma_thu_ngan
BEGIN SELECT RAISE(ABORT,'UC01: khong doi POS/thu ngan tren ca da tao'); END;

-- UC02: giao dịch chỉ được tạo trong ca mở, giao dịch đã trả tiền phải có payment success.
CREATE TRIGGER trg_giao_dich_ban_dau BEFORE INSERT ON GIAO_DICH
WHEN NEW.trang_thai<>'DANG_TAO'
BEGIN SELECT RAISE(ABORT,'UC02: giao dich moi phai DANG_TAO'); END;

CREATE TRIGGER trg_giao_dich_khong_huy_da_thanh_toan BEFORE UPDATE OF trang_thai ON GIAO_DICH
WHEN OLD.trang_thai IN ('DA_THANH_TOAN','DA_HOAN_TRA')
  AND NEW.trang_thai NOT IN ('DA_THANH_TOAN','DA_HOAN_TRA')
BEGIN SELECT RAISE(ABORT,'UC02: giao dich da thanh toan khong the huy'); END;

CREATE TRIGGER trg_giao_dich_moi BEFORE INSERT ON GIAO_DICH
WHEN NOT EXISTS (SELECT 1 FROM CA_BAN_HANG c WHERE c.ma_ca=NEW.ma_ca AND c.trang_thai='DANG_MO')
BEGIN SELECT RAISE(ABORT,'UC02: ca ban hang chua mo'); END;

-- UC02: danh dau CHO_THANH_TOAN nghia la giu ton tam thoi qua CHI_TIET_BAN.
-- Moi ca POS dung cung 1 DB + BEGIN IMMEDIATE de cho cap nhat tuan tu, khong ban trung hang cuoi.
CREATE TRIGGER trg_giao_dich_giu_ton BEFORE UPDATE OF trang_thai ON GIAO_DICH
WHEN OLD.trang_thai='DANG_TAO' AND NEW.trang_thai IN ('CHO_THANH_TOAN','CHO_XAC_MINH')
BEGIN
  SELECT RAISE(ABORT,'UC02: gio hang trong') WHERE NOT EXISTS (
    SELECT 1 FROM CHI_TIET_BAN d WHERE d.ma_giao_dich=NEW.ma_giao_dich);
  SELECT RAISE(ABORT,'UC02: san pham ngung ban') WHERE EXISTS (
    SELECT 1 FROM CHI_TIET_BAN d JOIN SAN_PHAM s ON s.ma_san_pham=d.ma_san_pham
    WHERE d.ma_giao_dich=NEW.ma_giao_dich AND s.trang_thai_ban<>'DANG_BAN');
  SELECT RAISE(ABORT,'UC02: khong du ton kha dung de chot gio') WHERE EXISTS (
    SELECT 1 FROM CHI_TIET_BAN d
      JOIN CA_BAN_HANG ca ON ca.ma_ca=NEW.ma_ca
      JOIN MAY_POS pos ON pos.ma_may_pos=ca.ma_may_pos
      LEFT JOIN TON_KHO tk ON tk.ma_cua_hang=pos.ma_cua_hang AND tk.ma_san_pham=d.ma_san_pham
    WHERE d.ma_giao_dich=NEW.ma_giao_dich AND
     d.so_luong > COALESCE(tk.so_luong_ton,0) - COALESCE((
       SELECT SUM(d2.so_luong) FROM CHI_TIET_BAN d2
       JOIN GIAO_DICH g2 ON g2.ma_giao_dich=d2.ma_giao_dich
       JOIN CA_BAN_HANG ca2 ON ca2.ma_ca=g2.ma_ca
       JOIN MAY_POS pos2 ON pos2.ma_may_pos=ca2.ma_may_pos
       WHERE g2.ma_giao_dich<>NEW.ma_giao_dich
         AND g2.trang_thai IN ('CHO_THANH_TOAN','CHO_XAC_MINH')
         AND d2.ma_san_pham=d.ma_san_pham
         AND pos2.ma_cua_hang=pos.ma_cua_hang
     ),0));
END;

CREATE TRIGGER trg_giao_dich_thanh_toan BEFORE UPDATE OF trang_thai ON GIAO_DICH
WHEN NEW.trang_thai IN ('DA_THANH_TOAN','DA_HOAN_TRA') AND OLD.trang_thai NOT IN ('DA_THANH_TOAN','DA_HOAN_TRA')
BEGIN
  SELECT RAISE(ABORT,'UC02: chua co thanh toan thanh cong') WHERE NOT EXISTS (
    SELECT 1 FROM THANH_TOAN t WHERE t.ma_giao_dich=NEW.ma_giao_dich AND t.trang_thai='THANH_CONG');
END;

CREATE TRIGGER trg_ct_ban_chi_sua_nhap BEFORE INSERT ON CHI_TIET_BAN
WHEN NOT EXISTS (SELECT 1 FROM GIAO_DICH g WHERE g.ma_giao_dich=NEW.ma_giao_dich AND g.trang_thai='DANG_TAO')
BEGIN SELECT RAISE(ABORT,'UC02: giao dich khong o trang thai nhap'); END;

CREATE TRIGGER trg_ct_ban_khong_sua_sau_chot BEFORE UPDATE ON CHI_TIET_BAN
WHEN NOT EXISTS (SELECT 1 FROM GIAO_DICH g WHERE g.ma_giao_dich=OLD.ma_giao_dich AND g.trang_thai='DANG_TAO')
BEGIN SELECT RAISE(ABORT,'UC02: da chot gio hang, khong sua chi tiet'); END;
CREATE TRIGGER trg_ct_ban_khong_xoa_sau_chot BEFORE DELETE ON CHI_TIET_BAN
WHEN NOT EXISTS (SELECT 1 FROM GIAO_DICH g WHERE g.ma_giao_dich=OLD.ma_giao_dich AND g.trang_thai='DANG_TAO')
BEGIN SELECT RAISE(ABORT,'UC02: da chot gio hang, khong xoa chi tiet'); END;

-- UC03: chống thanh toán lặp, sai số tiền và xác nhận khi yêu cầu khác chưa rõ.
CREATE TRIGGER trg_thanh_toan_thanh_cong_moi BEFORE INSERT ON THANH_TOAN
WHEN NEW.trang_thai='THANH_CONG'
BEGIN
  SELECT RAISE(ABORT,'UC03: so tien thanh toan sai') WHERE NOT EXISTS (
    SELECT 1 FROM GIAO_DICH g WHERE g.ma_giao_dich=NEW.ma_giao_dich
      AND g.trang_thai IN ('CHO_THANH_TOAN','CHO_XAC_MINH')
      AND g.tong_phai_tra=NEW.so_tien);
  SELECT RAISE(ABORT,'UC03: yeu cau khac chua duoc xac minh') WHERE EXISTS (
    SELECT 1 FROM THANH_TOAN t WHERE t.ma_giao_dich=NEW.ma_giao_dich
      AND t.trang_thai IN ('CHO_XU_LY','CHO_XAC_MINH'));
  SELECT RAISE(ABORT,'UC03: thieu tham chieu cong') WHERE NEW.phuong_thuc IN ('THE','QR')
    AND NEW.ma_tham_chieu_cong IS NULL;
END;

CREATE TRIGGER trg_thanh_toan_thanh_cong_cap_nhat BEFORE UPDATE OF trang_thai ON THANH_TOAN
WHEN NEW.trang_thai='THANH_CONG' AND OLD.trang_thai<>'THANH_CONG'
BEGIN
  SELECT RAISE(ABORT,'UC03: so tien thanh toan sai') WHERE NOT EXISTS (
    SELECT 1 FROM GIAO_DICH g WHERE g.ma_giao_dich=NEW.ma_giao_dich
      AND g.trang_thai IN ('CHO_THANH_TOAN','CHO_XAC_MINH')
      AND g.tong_phai_tra=NEW.so_tien);
  SELECT RAISE(ABORT,'UC03: yeu cau khac chua duoc xac minh') WHERE EXISTS (
    SELECT 1 FROM THANH_TOAN t WHERE t.ma_giao_dich=NEW.ma_giao_dich
      AND t.ma_thanh_toan<>OLD.ma_thanh_toan
      AND t.trang_thai IN ('CHO_XU_LY','CHO_XAC_MINH'));
  SELECT RAISE(ABORT,'UC03: thieu tham chieu cong') WHERE NEW.phuong_thuc IN ('THE','QR')
    AND NEW.ma_tham_chieu_cong IS NULL;
END;

CREATE TRIGGER trg_thanh_toan_khoa_thanh_cong BEFORE UPDATE ON THANH_TOAN
WHEN OLD.trang_thai='THANH_CONG' AND
 (NEW.trang_thai<>'THANH_CONG' OR NEW.so_tien<>OLD.so_tien OR NEW.ma_giao_dich<>OLD.ma_giao_dich
   OR NEW.ma_yeu_cau<>OLD.ma_yeu_cau OR NEW.phuong_thuc<>OLD.phuong_thuc
   OR COALESCE(NEW.ma_tham_chieu_cong,'')<>COALESCE(OLD.ma_tham_chieu_cong,''))
BEGIN SELECT RAISE(ABORT,'UC03: khong sua payment thanh cong'); END;

-- UC04: thành viên và giao dịch phải khớp; giữ điểm không vượt số dư khả dụng.
CREATE TRIGGER trg_diem_kiem_tra_insert BEFORE INSERT ON GIAO_DICH_DIEM
BEGIN
  SELECT RAISE(ABORT,'UC04: diem khong thuoc thanh vien cua giao dich') WHERE
    NEW.ma_giao_dich IS NOT NULL AND NOT EXISTS (
      SELECT 1 FROM GIAO_DICH g WHERE g.ma_giao_dich=NEW.ma_giao_dich
        AND g.ma_thanh_vien=NEW.ma_thanh_vien);
  SELECT RAISE(ABORT,'UC04: khong du diem kha dung') WHERE
    NEW.loai_but_toan='GIU' AND NEW.trang_thai='DANG_GIU' AND
    NEW.so_diem > (SELECT so_du_diem FROM THANH_VIEN WHERE ma_thanh_vien=NEW.ma_thanh_vien) -
      (SELECT COALESCE(SUM(so_diem),0) FROM GIAO_DICH_DIEM
         WHERE ma_thanh_vien=NEW.ma_thanh_vien AND loai_but_toan='GIU' AND trang_thai='DANG_GIU');
  SELECT RAISE(ABORT,'UC04: chi cong/tru diem khi da thanh toan') WHERE
    NEW.trang_thai='HOAN_TAT' AND NEW.loai_but_toan IN ('TICH','DOI') AND NOT EXISTS (
      SELECT 1 FROM THANH_TOAN t WHERE t.ma_giao_dich=NEW.ma_giao_dich AND t.trang_thai='THANH_CONG');
  SELECT RAISE(ABORT,'UC04: tru diem can lenh giu hop le') WHERE
    NEW.trang_thai='HOAN_TAT' AND NEW.loai_but_toan='DOI' AND NOT EXISTS (
      SELECT 1 FROM GIAO_DICH_DIEM d WHERE d.ma_giao_dich=NEW.ma_giao_dich
        AND d.ma_thanh_vien=NEW.ma_thanh_vien AND d.loai_but_toan='GIU'
        AND d.trang_thai='DANG_GIU' AND d.so_diem=NEW.so_diem);
END;

CREATE TRIGGER trg_diem_kiem_tra_update BEFORE UPDATE OF trang_thai ON GIAO_DICH_DIEM
WHEN NEW.trang_thai='HOAN_TAT' AND OLD.trang_thai<>'HOAN_TAT'
BEGIN
  SELECT RAISE(ABORT,'UC04: chi cong/tru diem khi da thanh toan') WHERE
    NEW.loai_but_toan IN ('TICH','DOI') AND NOT EXISTS (
      SELECT 1 FROM THANH_TOAN t WHERE t.ma_giao_dich=NEW.ma_giao_dich AND t.trang_thai='THANH_CONG');
  SELECT RAISE(ABORT,'UC04: tru diem can lenh giu hop le') WHERE
    NEW.loai_but_toan='DOI' AND NOT EXISTS (
      SELECT 1 FROM GIAO_DICH_DIEM d WHERE d.ma_giao_dich=NEW.ma_giao_dich
        AND d.ma_thanh_vien=NEW.ma_thanh_vien AND d.loai_but_toan='GIU'
        AND d.trang_thai='DANG_GIU' AND d.so_diem=NEW.so_diem);
END;

CREATE TRIGGER trg_diem_ap_dung_insert AFTER INSERT ON GIAO_DICH_DIEM
WHEN NEW.trang_thai='HOAN_TAT' AND NEW.loai_but_toan<>'GIU'
BEGIN
 UPDATE THANH_VIEN SET so_du_diem = so_du_diem +
     CASE WHEN NEW.loai_but_toan IN ('TICH','DIEU_CHINH_TANG') THEN NEW.so_diem ELSE -NEW.so_diem END
   WHERE ma_thanh_vien=NEW.ma_thanh_vien;
END;

CREATE TRIGGER trg_diem_ap_dung_update AFTER UPDATE OF trang_thai ON GIAO_DICH_DIEM
WHEN NEW.trang_thai='HOAN_TAT' AND OLD.trang_thai<>'HOAN_TAT' AND NEW.loai_but_toan<>'GIU'
BEGIN
 UPDATE THANH_VIEN SET so_du_diem = so_du_diem +
     CASE WHEN NEW.loai_but_toan IN ('TICH','DIEU_CHINH_TANG') THEN NEW.so_diem ELSE -NEW.so_diem END
   WHERE ma_thanh_vien=NEW.ma_thanh_vien;
END;

CREATE TRIGGER trg_diem_khoa_da_ghi BEFORE UPDATE ON GIAO_DICH_DIEM
WHEN OLD.trang_thai='HOAN_TAT' AND (
 NEW.trang_thai<>'HOAN_TAT' OR NEW.so_diem<>OLD.so_diem OR
 NEW.loai_but_toan<>OLD.loai_but_toan OR NEW.ma_thanh_vien<>OLD.ma_thanh_vien)
BEGIN SELECT RAISE(ABORT,'UC04: but toan diem da hoan tat la bat bien'); END;

CREATE TRIGGER trg_giu_diem_doi_thanh_cong BEFORE UPDATE OF trang_thai ON GIAO_DICH_DIEM
WHEN OLD.loai_but_toan='GIU' AND NEW.trang_thai='DA_SU_DUNG' AND OLD.trang_thai='DANG_GIU'
BEGIN
 SELECT RAISE(ABORT,'UC04: chua co but toan doi diem hoan tat') WHERE NOT EXISTS (
  SELECT 1 FROM GIAO_DICH_DIEM d WHERE d.ma_giao_dich=NEW.ma_giao_dich
   AND d.ma_thanh_vien=NEW.ma_thanh_vien AND d.loai_but_toan='DOI'
   AND d.trang_thai='HOAN_TAT' AND d.so_diem=NEW.so_diem);
END;

CREATE TRIGGER trg_diem_khoa_giu BEFORE UPDATE ON GIAO_DICH_DIEM
WHEN OLD.loai_but_toan='GIU' AND
 ((OLD.trang_thai<>'DANG_GIU' AND NEW.trang_thai<>OLD.trang_thai) OR
  NEW.so_diem<>OLD.so_diem OR NEW.ma_thanh_vien<>OLD.ma_thanh_vien)
BEGIN SELECT RAISE(ABORT,'UC04: khong sua lenh giu diem da xu ly'); END;

-- UC05: chỉ phát hành hóa đơn cho giao dịch đã có payment success.
CREATE TRIGGER trg_hoa_don_sau_thanh_toan BEFORE INSERT ON HOA_DON_DIEN_TU
WHEN NOT EXISTS (
 SELECT 1 FROM THANH_TOAN t WHERE t.ma_giao_dich=NEW.ma_giao_dich AND t.trang_thai='THANH_CONG')
BEGIN SELECT RAISE(ABORT,'UC05: hoa don yeu cau giao dich da thanh toan'); END;

-- UC10: phiếu trả phải có giao dịch đã thanh toán; người duyệt phải là quản lý.
CREATE TRIGGER trg_phieu_tra_ban_dau BEFORE INSERT ON PHIEU_TRA
WHEN NEW.trang_thai_phieu<>'CHO_DUYET'
BEGIN SELECT RAISE(ABORT,'UC10: phieu tra moi phai CHO_DUYET'); END;

CREATE TRIGGER trg_tra_moi_hop_le BEFORE INSERT ON PHIEU_TRA
WHEN NOT EXISTS (
 SELECT 1 FROM GIAO_DICH g WHERE g.ma_giao_dich=NEW.ma_giao_dich
   AND g.trang_thai IN ('DA_THANH_TOAN','DA_HOAN_TRA'))
BEGIN SELECT RAISE(ABORT,'UC10: chi tra giao dich da thanh toan'); END;

CREATE TRIGGER trg_tra_duyet_hop_le BEFORE UPDATE OF trang_thai_phieu ON PHIEU_TRA
WHEN NEW.trang_thai_phieu IN ('DA_DUYET','DA_HOAN_TIEN')
BEGIN
  SELECT RAISE(ABORT,'UC10: nguoi duyet khong hop le') WHERE NOT EXISTS (
    SELECT 1 FROM NGUOI_DUNG u JOIN CA_BAN_HANG c ON c.ma_ca=NEW.ma_ca
      JOIN MAY_POS p ON p.ma_may_pos=c.ma_may_pos
    WHERE u.ma_nguoi_dung=NEW.ma_nguoi_duyet AND u.trang_thai='HOAT_DONG'
      AND u.vai_tro IN ('QUAN_LY','QUAN_TRI')
      AND (u.vai_tro='QUAN_TRI' OR u.ma_cua_hang=p.ma_cua_hang));
  SELECT RAISE(ABORT,'UC10: phieu tra phai co chi tiet') WHERE NOT EXISTS (
    SELECT 1 FROM CHI_TIET_TRA d WHERE d.ma_phieu_tra=NEW.ma_phieu_tra);
  SELECT RAISE(ABORT,'UC10: tong tien tra khong khop') WHERE NEW.tong_tien_de_nghi <> (
    SELECT COALESCE(SUM(thanh_tien_hoan),0) FROM CHI_TIET_TRA d WHERE d.ma_phieu_tra=NEW.ma_phieu_tra);
  SELECT RAISE(ABORT,'UC10: chua co hoan tien thanh cong') WHERE NEW.trang_thai_phieu='DA_HOAN_TIEN'
   AND NOT EXISTS (SELECT 1 FROM HOAN_TIEN h WHERE h.ma_phieu_tra=NEW.ma_phieu_tra AND h.trang_thai='THANH_CONG');
END;

CREATE TRIGGER trg_ct_tra_them BEFORE INSERT ON CHI_TIET_TRA
BEGIN
  SELECT RAISE(ABORT,'UC10: chi tiet tra khong thuoc giao dich goc') WHERE NOT EXISTS (
    SELECT 1 FROM CHI_TIET_BAN b JOIN PHIEU_TRA p ON p.ma_giao_dich=b.ma_giao_dich
    WHERE b.ma_ct_ban=NEW.ma_ct_ban AND p.ma_phieu_tra=NEW.ma_phieu_tra
      AND p.trang_thai_phieu='CHO_DUYET');
  SELECT RAISE(ABORT,'UC10: tra vuot so luong da ban') WHERE
    NEW.so_luong_tra + (
      SELECT COALESCE(SUM(d.so_luong_tra),0) FROM CHI_TIET_TRA d
        JOIN PHIEU_TRA p ON p.ma_phieu_tra=d.ma_phieu_tra
      WHERE d.ma_ct_ban=NEW.ma_ct_ban AND p.trang_thai_phieu<>'TU_CHOI') >
    (SELECT b.so_luong FROM CHI_TIET_BAN b WHERE b.ma_ct_ban=NEW.ma_ct_ban);
END;

CREATE TRIGGER trg_ct_tra_khong_xoa_da_duyet BEFORE DELETE ON CHI_TIET_TRA
WHEN NOT EXISTS (SELECT 1 FROM PHIEU_TRA p WHERE p.ma_phieu_tra=OLD.ma_phieu_tra
 AND p.trang_thai_phieu='CHO_DUYET')
BEGIN SELECT RAISE(ABORT,'UC10: khong xoa chi tiet tra da duyet'); END;

CREATE TRIGGER trg_ct_tra_khong_sua_tien_da_duyet BEFORE UPDATE OF thanh_tien_hoan,tinh_trang_hang,ma_phieu_tra ON CHI_TIET_TRA
WHEN NOT EXISTS (SELECT 1 FROM PHIEU_TRA p WHERE p.ma_phieu_tra=OLD.ma_phieu_tra
 AND p.trang_thai_phieu='CHO_DUYET')
BEGIN SELECT RAISE(ABORT,'UC10: khong sua chi tiet tra da duyet'); END;

CREATE TRIGGER trg_ct_tra_sua BEFORE UPDATE OF so_luong_tra,ma_ct_ban ON CHI_TIET_TRA
BEGIN
  SELECT RAISE(ABORT,'UC10: chi tiet tra da duyet khong duoc sua') WHERE NOT EXISTS (
    SELECT 1 FROM PHIEU_TRA p WHERE p.ma_phieu_tra=NEW.ma_phieu_tra AND p.trang_thai_phieu='CHO_DUYET');
  SELECT RAISE(ABORT,'UC10: tra vuot so luong da ban') WHERE
    NEW.so_luong_tra + (
      SELECT COALESCE(SUM(d.so_luong_tra),0) FROM CHI_TIET_TRA d
        JOIN PHIEU_TRA p ON p.ma_phieu_tra=d.ma_phieu_tra
      WHERE d.ma_ct_ban=NEW.ma_ct_ban AND d.ma_ct_tra<>OLD.ma_ct_tra
        AND p.trang_thai_phieu<>'TU_CHOI') >
    (SELECT b.so_luong FROM CHI_TIET_BAN b WHERE b.ma_ct_ban=NEW.ma_ct_ban);
END;

CREATE TRIGGER trg_hoan_tien_thanh_cong_moi BEFORE INSERT ON HOAN_TIEN
WHEN NEW.trang_thai='THANH_CONG'
BEGIN
  SELECT RAISE(ABORT,'UC10: chua duyet hoac so tien hoan sai') WHERE NOT EXISTS (
    SELECT 1 FROM PHIEU_TRA p WHERE p.ma_phieu_tra=NEW.ma_phieu_tra
      AND p.trang_thai_phieu='DA_DUYET' AND p.tong_tien_de_nghi=NEW.so_tien);
  SELECT RAISE(ABORT,'UC10: hoan tien cho xac minh') WHERE EXISTS (
    SELECT 1 FROM HOAN_TIEN h WHERE h.ma_phieu_tra=NEW.ma_phieu_tra AND h.trang_thai IN ('CHO_XU_LY','CHO_XAC_MINH'));
END;

CREATE TRIGGER trg_hoan_tien_thanh_cong_cap_nhat BEFORE UPDATE OF trang_thai ON HOAN_TIEN
WHEN NEW.trang_thai='THANH_CONG' AND OLD.trang_thai<>'THANH_CONG'
BEGIN
  SELECT RAISE(ABORT,'UC10: chua duyet hoac so tien hoan sai') WHERE NOT EXISTS (
    SELECT 1 FROM PHIEU_TRA p WHERE p.ma_phieu_tra=NEW.ma_phieu_tra
      AND p.trang_thai_phieu='DA_DUYET' AND p.tong_tien_de_nghi=NEW.so_tien);
  SELECT RAISE(ABORT,'UC10: hoan tien cho xac minh') WHERE EXISTS (
    SELECT 1 FROM HOAN_TIEN h WHERE h.ma_phieu_tra=NEW.ma_phieu_tra
      AND h.ma_hoan_tien<>OLD.ma_hoan_tien AND h.trang_thai IN ('CHO_XU_LY','CHO_XAC_MINH'));
END;

CREATE TRIGGER trg_hoan_tien_khoa_thanh_cong BEFORE UPDATE ON HOAN_TIEN
WHEN OLD.trang_thai='THANH_CONG' AND
 (NEW.trang_thai<>'THANH_CONG' OR NEW.so_tien<>OLD.so_tien OR NEW.ma_phieu_tra<>OLD.ma_phieu_tra
   OR NEW.ma_yeu_cau<>OLD.ma_yeu_cau OR NEW.phuong_thuc<>OLD.phuong_thuc
   OR COALESCE(NEW.ma_tham_chieu_cong,'')<>COALESCE(OLD.ma_tham_chieu_cong,''))
BEGIN SELECT RAISE(ABORT,'UC10: khong sua hoan tien thanh cong'); END;

CREATE TRIGGER trg_phieu_nhap_ban_dau BEFORE INSERT ON PHIEU_NHAP
WHEN NEW.trang_thai<>'NHAP'
BEGIN SELECT RAISE(ABORT,'UC12: phieu nhap moi phai NHAP'); END;

CREATE TRIGGER trg_chi_tiet_nhap_khong_sua_da_hoan_tat BEFORE UPDATE ON CHI_TIET_NHAP
WHEN NOT EXISTS(SELECT 1 FROM PHIEU_NHAP n WHERE n.ma_phieu_nhap=OLD.ma_phieu_nhap AND n.trang_thai='NHAP')
BEGIN SELECT RAISE(ABORT,'UC12: phieu nhap da ket thuc'); END;

-- UC12: chỉ hoàn tất phiếu nhập khi mọi dòng có biến động kho tương ứng.
CREATE TRIGGER trg_nhap_hoan_tat BEFORE UPDATE OF trang_thai ON PHIEU_NHAP
WHEN NEW.trang_thai='HOAN_TAT' AND OLD.trang_thai<>'HOAN_TAT'
BEGIN
  SELECT RAISE(ABORT,'UC12: phieu nhap khong co hang') WHERE NOT EXISTS (
    SELECT 1 FROM CHI_TIET_NHAP d WHERE d.ma_phieu_nhap=NEW.ma_phieu_nhap);
  SELECT RAISE(ABORT,'UC12: chua ghi du bien dong kho') WHERE EXISTS (
    SELECT 1 FROM CHI_TIET_NHAP d WHERE d.ma_phieu_nhap=NEW.ma_phieu_nhap
      AND NOT EXISTS (SELECT 1 FROM BIEN_DONG_KHO m WHERE m.ma_ct_nhap=d.ma_ct_nhap));
END;

CREATE TRIGGER trg_phieu_kiem_ban_dau BEFORE INSERT ON PHIEU_KIEM
WHEN NEW.trang_thai<>'DANG_KIEM'
BEGIN SELECT RAISE(ABORT,'UC13: phieu kiem moi phai DANG_KIEM'); END;

CREATE TRIGGER trg_chi_tiet_kiem_khong_sua_sau_chot BEFORE UPDATE ON CHI_TIET_KIEM
WHEN NOT EXISTS(SELECT 1 FROM PHIEU_KIEM k WHERE k.ma_phieu_kiem=OLD.ma_phieu_kiem AND k.trang_thai='DANG_KIEM')
BEGIN SELECT RAISE(ABORT,'UC13: khong sua chi tiet kiem da hoan tat'); END;

-- UC13: phải có kiểm đếm đầy đủ mới được hoàn tất.
CREATE TRIGGER trg_kiem_hoan_tat BEFORE UPDATE OF trang_thai ON PHIEU_KIEM
WHEN NEW.trang_thai='HOAN_TAT' AND OLD.trang_thai<>'HOAN_TAT'
BEGIN
  SELECT RAISE(ABORT,'UC13: chua co chi tiet kiem') WHERE NOT EXISTS (
    SELECT 1 FROM CHI_TIET_KIEM d WHERE d.ma_phieu_kiem=NEW.ma_phieu_kiem);
  SELECT RAISE(ABORT,'UC13: chua kiem dem du') WHERE EXISTS (
    SELECT 1 FROM CHI_TIET_KIEM d WHERE d.ma_phieu_kiem=NEW.ma_phieu_kiem
      AND d.so_luong_thuc_te IS NULL);
END;

-- UC02/10/12/13: mọi biến động kho thuộc ĐÚNG một loại chứng từ, hàng, cửa hàng, số lượng.
CREATE TRIGGER trg_bien_dong_kiem_tra BEFORE INSERT ON BIEN_DONG_KHO
BEGIN
  SELECT RAISE(ABORT,'TON_KHO: khong du ton') WHERE
    COALESCE((SELECT so_luong_ton FROM TON_KHO
       WHERE ma_cua_hang=NEW.ma_cua_hang AND ma_san_pham=NEW.ma_san_pham),0) + NEW.so_luong_thay_doi < 0;

  SELECT RAISE(ABORT,'TON_KHO: nguon ban khong khop') WHERE NEW.ma_ct_ban IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM CHI_TIET_BAN b JOIN GIAO_DICH g ON g.ma_giao_dich=b.ma_giao_dich
      JOIN CA_BAN_HANG c ON c.ma_ca=g.ma_ca JOIN MAY_POS p ON p.ma_may_pos=c.ma_may_pos
    WHERE b.ma_ct_ban=NEW.ma_ct_ban AND b.ma_san_pham=NEW.ma_san_pham
      AND p.ma_cua_hang=NEW.ma_cua_hang AND NEW.so_luong_thay_doi=-b.so_luong
      AND g.trang_thai IN ('DA_THANH_TOAN','DA_HOAN_TRA'));
  SELECT RAISE(ABORT,'TON_KHO: nguon nhap khong khop') WHERE NEW.ma_ct_nhap IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM CHI_TIET_NHAP d JOIN PHIEU_NHAP n ON n.ma_phieu_nhap=d.ma_phieu_nhap
    WHERE d.ma_ct_nhap=NEW.ma_ct_nhap AND d.ma_san_pham=NEW.ma_san_pham
      AND n.ma_cua_hang=NEW.ma_cua_hang AND NEW.so_luong_thay_doi=d.so_luong_thuc_nhan
      AND n.trang_thai='NHAP');
  SELECT RAISE(ABORT,'TON_KHO: nguon tra khong khop hoac chua hoan tien') WHERE NEW.ma_ct_tra IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM CHI_TIET_TRA d JOIN PHIEU_TRA r ON r.ma_phieu_tra=d.ma_phieu_tra
      JOIN CHI_TIET_BAN b ON b.ma_ct_ban=d.ma_ct_ban
      JOIN CA_BAN_HANG c ON c.ma_ca=r.ma_ca JOIN MAY_POS p ON p.ma_may_pos=c.ma_may_pos
    WHERE d.ma_ct_tra=NEW.ma_ct_tra AND b.ma_san_pham=NEW.ma_san_pham
      AND p.ma_cua_hang=NEW.ma_cua_hang AND NEW.so_luong_thay_doi=d.so_luong_tra
      AND d.tinh_trang_hang='BAN_DUOC' AND r.trang_thai_phieu='DA_HOAN_TIEN');
  SELECT RAISE(ABORT,'TON_KHO: nguon kiem khong khop') WHERE NEW.ma_ct_kiem IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM CHI_TIET_KIEM d JOIN PHIEU_KIEM k ON k.ma_phieu_kiem=d.ma_phieu_kiem
    WHERE d.ma_ct_kiem=NEW.ma_ct_kiem AND d.ma_san_pham=NEW.ma_san_pham
      AND k.ma_cua_hang=NEW.ma_cua_hang AND d.chenh_lech=NEW.so_luong_thay_doi
      AND k.trang_thai='HOAN_TAT');
END;

-- BIEN_DONG_KHO nguồn sự thật; TON_KHO chỉ là cache số lượng, cập nhật atomically.
CREATE TRIGGER trg_bien_dong_cap_nhat_ton AFTER INSERT ON BIEN_DONG_KHO
BEGIN
 -- Tao dong ton 0 truoc; viec chen delta am truc tiep vao bang ton co CHECK >=0 se that bai.
 INSERT INTO TON_KHO(ma_cua_hang,ma_san_pham,so_luong_ton,ngay_cap_nhat)
 VALUES(NEW.ma_cua_hang,NEW.ma_san_pham,0,NEW.ngay_phat_sinh)
 ON CONFLICT(ma_cua_hang,ma_san_pham) DO NOTHING;
 UPDATE TON_KHO SET so_luong_ton=so_luong_ton+NEW.so_luong_thay_doi,
                     ngay_cap_nhat=NEW.ngay_phat_sinh
 WHERE ma_cua_hang=NEW.ma_cua_hang AND ma_san_pham=NEW.ma_san_pham;
END;

CREATE TRIGGER trg_bien_dong_bat_bien_sua BEFORE UPDATE ON BIEN_DONG_KHO
BEGIN SELECT RAISE(ABORT,'TON_KHO: bien dong kho bat bien'); END;
CREATE TRIGGER trg_bien_dong_bat_bien_xoa BEFORE DELETE ON BIEN_DONG_KHO
BEGIN SELECT RAISE(ABORT,'TON_KHO: khong xoa lich su bien dong'); END;

COMMIT;
