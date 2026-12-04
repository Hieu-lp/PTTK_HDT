-- OFFICIAL POS DATABASE v1.0: 23 TABLES, NO MIGRATION.

-- POS NHOM 05 - CSDL CHINH THUC v1.0 (SQLite 3.37+)
-- Nguon: ERD_HDTT_Da_Sua_23_Thuc_The.drawio; dung dung 23 bang, KHONG MIGRATION.
-- Don vi tien: VND nguyen (INTEGER); thoi gian: UTC ISO-8601 TEXT.
-- Khuyen mai: muc_giam = VND neu SO_TIEN; basis points (10000 = 100%) neu PHAN_TRAM.
-- Bat buoc moi connection: PRAGMA foreign_keys=ON; PRAGMA busy_timeout=5000;
PRAGMA foreign_keys = ON;
BEGIN IMMEDIATE;

CREATE TABLE CUA_HANG (
  ma_cua_hang INTEGER PRIMARY KEY,
  ma_cua_hang_code TEXT NOT NULL UNIQUE,
  ten_cua_hang TEXT NOT NULL,
  dia_chi TEXT NOT NULL,
  trang_thai TEXT NOT NULL DEFAULT 'HOAT_DONG' CHECK (trang_thai IN ('HOAT_DONG','NGUNG_HOAT_DONG'))
) STRICT;

CREATE TABLE NGUOI_DUNG (
  ma_nguoi_dung INTEGER PRIMARY KEY,
  ten_dang_nhap TEXT NOT NULL UNIQUE,
  mat_khau_bam TEXT NOT NULL,
  ho_ten TEXT NOT NULL,
  vai_tro TEXT NOT NULL CHECK (vai_tro IN ('THU_NGAN','QUAN_LY','QUAN_TRI')),
  trang_thai TEXT NOT NULL DEFAULT 'HOAT_DONG' CHECK (trang_thai IN ('HOAT_DONG','KHOA')),
  ma_cua_hang INTEGER REFERENCES CUA_HANG(ma_cua_hang) ON DELETE RESTRICT,
  CHECK (vai_tro = 'QUAN_TRI' OR ma_cua_hang IS NOT NULL)
) STRICT;

CREATE TABLE MAY_POS (
  ma_may_pos INTEGER PRIMARY KEY,
  ma_cua_hang INTEGER NOT NULL REFERENCES CUA_HANG(ma_cua_hang) ON DELETE RESTRICT,
  ma_may_pos_code TEXT NOT NULL UNIQUE,
  trang_thai TEXT NOT NULL DEFAULT 'HOAT_DONG' CHECK (trang_thai IN ('HOAT_DONG','NGUNG_HOAT_DONG'))
) STRICT;

CREATE TABLE THANH_VIEN (
  ma_thanh_vien INTEGER PRIMARY KEY,
  so_dien_thoai TEXT NOT NULL UNIQUE,
  ho_ten TEXT NOT NULL,
  so_du_diem INTEGER NOT NULL DEFAULT 0 CHECK (so_du_diem >= 0),
  trang_thai TEXT NOT NULL DEFAULT 'HOAT_DONG' CHECK (trang_thai IN ('HOAT_DONG','KHOA'))
) STRICT;

CREATE TABLE SAN_PHAM (
  ma_san_pham INTEGER PRIMARY KEY,
  ma_vach TEXT NOT NULL UNIQUE,
  ten_san_pham TEXT NOT NULL,
  don_vi_tinh TEXT NOT NULL,
  gia_ban INTEGER NOT NULL CHECK (gia_ban >= 0),
  trang_thai_ban TEXT NOT NULL DEFAULT 'DANG_BAN' CHECK (trang_thai_ban IN ('DANG_BAN','NGUNG_BAN'))
) STRICT;

CREATE TABLE KHUYEN_MAI (
  ma_khuyen_mai INTEGER PRIMARY KEY,
  ten_chuong_trinh TEXT NOT NULL,
  loai_giam TEXT NOT NULL CHECK (loai_giam IN ('PHAN_TRAM','SO_TIEN')),
  muc_giam INTEGER NOT NULL CHECK (muc_giam > 0),
  ap_dung_toan_bo INTEGER NOT NULL DEFAULT 0 CHECK (ap_dung_toan_bo IN (0,1)),
  ngay_bat_dau TEXT NOT NULL,
  ngay_ket_thuc TEXT NOT NULL,
  trang_thai TEXT NOT NULL DEFAULT 'HOAT_DONG' CHECK (trang_thai IN ('HOAT_DONG','NGUNG')),
  CHECK (ngay_bat_dau < ngay_ket_thuc),
  CHECK (loai_giam <> 'PHAN_TRAM' OR muc_giam <= 10000)
) STRICT;

CREATE TABLE CA_BAN_HANG (
  ma_ca INTEGER PRIMARY KEY,
  ma_may_pos INTEGER NOT NULL REFERENCES MAY_POS(ma_may_pos) ON DELETE RESTRICT,
  ma_thu_ngan INTEGER NOT NULL REFERENCES NGUOI_DUNG(ma_nguoi_dung) ON DELETE RESTRICT,
  ma_nguoi_duyet INTEGER REFERENCES NGUOI_DUNG(ma_nguoi_dung) ON DELETE RESTRICT,
  thoi_gian_mo TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  thoi_gian_dong TEXT,
  tien_dau_ca INTEGER NOT NULL CHECK (tien_dau_ca >= 0),
  tien_mat_du_kien INTEGER NOT NULL DEFAULT 0 CHECK (tien_mat_du_kien >= 0),
  tien_mat_thuc_te INTEGER CHECK (tien_mat_thuc_te IS NULL OR tien_mat_thuc_te >= 0),
  tien_chenh_lech INTEGER,
  ly_do_chenh_lech TEXT,
  trang_thai TEXT NOT NULL DEFAULT 'DANG_MO' CHECK (trang_thai IN ('DANG_MO','CHO_DUYET_CHENH_LECH','DA_DONG')),
  CHECK (thoi_gian_dong IS NULL OR thoi_gian_dong >= thoi_gian_mo),
  CHECK (tien_mat_thuc_te IS NULL OR tien_chenh_lech = tien_mat_thuc_te - tien_mat_du_kien)
) STRICT;

CREATE TABLE GIAO_DICH (
  ma_giao_dich INTEGER PRIMARY KEY,
  ma_ca INTEGER NOT NULL REFERENCES CA_BAN_HANG(ma_ca) ON DELETE RESTRICT,
  ma_thanh_vien INTEGER REFERENCES THANH_VIEN(ma_thanh_vien) ON DELETE RESTRICT,
  tong_tam_tinh INTEGER NOT NULL DEFAULT 0 CHECK (tong_tam_tinh >= 0),
  tong_giam_gia INTEGER NOT NULL DEFAULT 0 CHECK (tong_giam_gia >= 0),
  -- Thuoc tinh vat ly bo sung: gia tri doi diem, tinh rieng voi giam khuyen mai.
  giam_quy_doi_diem INTEGER NOT NULL DEFAULT 0 CHECK (giam_quy_doi_diem >= 0),
  tong_phai_tra INTEGER NOT NULL DEFAULT 0 CHECK (tong_phai_tra >= 0),
  ngay_tao TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  ngay_thanh_toan TEXT,
  trang_thai TEXT NOT NULL DEFAULT 'DANG_TAO' CHECK (trang_thai IN ('DANG_TAO','CHO_THANH_TOAN','CHO_XAC_MINH','DA_THANH_TOAN','DA_HUY','DA_HOAN_TRA')),
  CHECK (tong_phai_tra = tong_tam_tinh - tong_giam_gia - giam_quy_doi_diem),
  CHECK (trang_thai NOT IN ('DA_THANH_TOAN','DA_HOAN_TRA') OR ngay_thanh_toan IS NOT NULL)
) STRICT;

CREATE TABLE CHI_TIET_BAN (
  ma_ct_ban INTEGER PRIMARY KEY,
  ma_giao_dich INTEGER NOT NULL REFERENCES GIAO_DICH(ma_giao_dich) ON DELETE RESTRICT,
  ma_san_pham INTEGER NOT NULL REFERENCES SAN_PHAM(ma_san_pham) ON DELETE RESTRICT,
  so_luong INTEGER NOT NULL CHECK (so_luong > 0),
  don_gia_luc_ban INTEGER NOT NULL CHECK (don_gia_luc_ban >= 0),
  thanh_tien INTEGER NOT NULL CHECK (thanh_tien = so_luong * don_gia_luc_ban),
  UNIQUE (ma_giao_dich,ma_san_pham)
) STRICT;

CREATE TABLE THANH_TOAN (
  ma_thanh_toan INTEGER PRIMARY KEY,
  ma_giao_dich INTEGER NOT NULL REFERENCES GIAO_DICH(ma_giao_dich) ON DELETE RESTRICT,
  ma_yeu_cau TEXT NOT NULL UNIQUE,
  ma_tham_chieu_cong TEXT UNIQUE,
  phuong_thuc TEXT NOT NULL CHECK (phuong_thuc IN ('TIEN_MAT','THE','QR')),
  so_tien INTEGER NOT NULL CHECK (so_tien > 0),
  -- Thuoc tinh vat ly bo sung cho hop dong makePayment tien mat UC03.
  tien_khach_dua INTEGER CHECK (tien_khach_dua IS NULL OR tien_khach_dua >= 0),
  tien_thoi INTEGER CHECK (tien_thoi IS NULL OR tien_thoi >= 0),
  trang_thai TEXT NOT NULL DEFAULT 'CHO_XU_LY' CHECK (trang_thai IN ('CHO_XU_LY','CHO_XAC_MINH','THAT_BAI','THANH_CONG')),
  ngay_tao TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  ngay_xac_nhan TEXT,
  CHECK (trang_thai <> 'THANH_CONG' OR ngay_xac_nhan IS NOT NULL),
  CHECK (trang_thai <> 'THANH_CONG' OR phuong_thuc <> 'TIEN_MAT' OR
        (tien_khach_dua IS NOT NULL AND tien_khach_dua >= so_tien AND tien_thoi = tien_khach_dua - so_tien))
) STRICT;

CREATE TABLE GIAO_DICH_DIEM (
  ma_but_toan_diem INTEGER PRIMARY KEY,
  ma_thanh_vien INTEGER NOT NULL REFERENCES THANH_VIEN(ma_thanh_vien) ON DELETE RESTRICT,
  ma_giao_dich INTEGER REFERENCES GIAO_DICH(ma_giao_dich) ON DELETE RESTRICT,
  ma_yeu_cau TEXT NOT NULL UNIQUE,
  loai_but_toan TEXT NOT NULL CHECK (loai_but_toan IN ('GIU','TICH','DOI','DIEU_CHINH_TANG','DIEU_CHINH_GIAM')),
  so_diem INTEGER NOT NULL CHECK (so_diem > 0),
  -- Thuoc tinh vat ly bo sung de luu so tien giam khi doi diem.
  gia_tri_quy_doi INTEGER NOT NULL DEFAULT 0 CHECK (gia_tri_quy_doi >= 0),
  trang_thai TEXT NOT NULL CHECK (trang_thai IN ('DANG_GIU','DA_GIAI_PHONG','DA_SU_DUNG','CHO_XU_LY','HOAN_TAT','HUY')),
  thoi_diem TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  ngay_cap_nhat TEXT,
  CHECK ((loai_but_toan='GIU' AND trang_thai IN ('DANG_GIU','DA_GIAI_PHONG','DA_SU_DUNG')) OR
         (loai_but_toan<>'GIU' AND trang_thai IN ('CHO_XU_LY','HOAN_TAT','HUY'))),
  CHECK (loai_but_toan NOT IN ('TICH','DOI','GIU') OR ma_giao_dich IS NOT NULL)
) STRICT;

CREATE TABLE UU_DAI_AP_DUNG (
  ma_ap_dung INTEGER PRIMARY KEY,
  ma_giao_dich INTEGER NOT NULL REFERENCES GIAO_DICH(ma_giao_dich) ON DELETE RESTRICT,
  ma_khuyen_mai INTEGER NOT NULL REFERENCES KHUYEN_MAI(ma_khuyen_mai) ON DELETE RESTRICT,
  so_tien_giam INTEGER NOT NULL CHECK (so_tien_giam >= 0),
  UNIQUE (ma_giao_dich,ma_khuyen_mai)
) STRICT;

CREATE TABLE KM_SAN_PHAM (
  ma_khuyen_mai INTEGER NOT NULL REFERENCES KHUYEN_MAI(ma_khuyen_mai) ON DELETE RESTRICT,
  ma_san_pham INTEGER NOT NULL REFERENCES SAN_PHAM(ma_san_pham) ON DELETE RESTRICT,
  PRIMARY KEY (ma_khuyen_mai,ma_san_pham)
) STRICT, WITHOUT ROWID;

CREATE TABLE HOA_DON_DIEN_TU (
  ma_hoa_don INTEGER PRIMARY KEY,
  ma_giao_dich INTEGER NOT NULL UNIQUE REFERENCES GIAO_DICH(ma_giao_dich) ON DELETE RESTRICT,
  ma_yeu_cau TEXT NOT NULL UNIQUE,
  so_hoa_don TEXT UNIQUE,
  thong_tin_nguoi_mua TEXT NOT NULL,
  trang_thai TEXT NOT NULL DEFAULT 'CHO_PHAT_HANH' CHECK (trang_thai IN ('CHO_PHAT_HANH','CHO_XAC_MINH','THAT_BAI','DA_PHAT_HANH')),
  ma_loi TEXT,
  ngay_phat_hanh TEXT,
  CHECK (trang_thai <> 'DA_PHAT_HANH' OR (so_hoa_don IS NOT NULL AND ngay_phat_hanh IS NOT NULL))
) STRICT;

CREATE TABLE PHIEU_TRA (
  ma_phieu_tra INTEGER PRIMARY KEY,
  ma_giao_dich INTEGER NOT NULL REFERENCES GIAO_DICH(ma_giao_dich) ON DELETE RESTRICT,
  ma_ca INTEGER NOT NULL REFERENCES CA_BAN_HANG(ma_ca) ON DELETE RESTRICT,
  ma_nguoi_duyet INTEGER REFERENCES NGUOI_DUNG(ma_nguoi_dung) ON DELETE RESTRICT,
  ly_do_tra TEXT NOT NULL,
  tong_tien_de_nghi INTEGER NOT NULL CHECK (tong_tien_de_nghi >= 0),
  ngay_lap TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  trang_thai_phieu TEXT NOT NULL DEFAULT 'CHO_DUYET' CHECK (trang_thai_phieu IN ('CHO_DUYET','DA_DUYET','TU_CHOI','DA_HOAN_TIEN')),
  CHECK (trang_thai_phieu NOT IN ('DA_DUYET','DA_HOAN_TIEN') OR ma_nguoi_duyet IS NOT NULL)
) STRICT;

CREATE TABLE CHI_TIET_TRA (
  ma_ct_tra INTEGER PRIMARY KEY,
  ma_phieu_tra INTEGER NOT NULL REFERENCES PHIEU_TRA(ma_phieu_tra) ON DELETE RESTRICT,
  ma_ct_ban INTEGER NOT NULL REFERENCES CHI_TIET_BAN(ma_ct_ban) ON DELETE RESTRICT,
  so_luong_tra INTEGER NOT NULL CHECK (so_luong_tra > 0),
  tinh_trang_hang TEXT NOT NULL CHECK (tinh_trang_hang IN ('BAN_DUOC','HONG','KHONG_NHAP_KHO')),
  thanh_tien_hoan INTEGER NOT NULL CHECK (thanh_tien_hoan >= 0),
  UNIQUE (ma_phieu_tra,ma_ct_ban)
) STRICT;

CREATE TABLE HOAN_TIEN (
  ma_hoan_tien INTEGER PRIMARY KEY,
  ma_phieu_tra INTEGER NOT NULL REFERENCES PHIEU_TRA(ma_phieu_tra) ON DELETE RESTRICT,
  ma_yeu_cau TEXT NOT NULL UNIQUE,
  ma_tham_chieu_cong TEXT UNIQUE,
  phuong_thuc TEXT NOT NULL CHECK (phuong_thuc IN ('TIEN_MAT','THE','QR')),
  so_tien INTEGER NOT NULL CHECK (so_tien > 0),
  trang_thai TEXT NOT NULL DEFAULT 'CHO_XU_LY' CHECK (trang_thai IN ('CHO_XU_LY','CHO_XAC_MINH','THAT_BAI','THANH_CONG')),
  ngay_hoan_tat TEXT,
  CHECK (trang_thai <> 'THANH_CONG' OR ngay_hoan_tat IS NOT NULL)
) STRICT;

CREATE TABLE PHIEU_NHAP (
  ma_phieu_nhap INTEGER PRIMARY KEY,
  ma_cua_hang INTEGER NOT NULL REFERENCES CUA_HANG(ma_cua_hang) ON DELETE RESTRICT,
  ma_nguoi_lap INTEGER NOT NULL REFERENCES NGUOI_DUNG(ma_nguoi_dung) ON DELETE RESTRICT,
  ma_yeu_cau TEXT NOT NULL UNIQUE,
  ngay_nhan TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  trang_thai TEXT NOT NULL DEFAULT 'NHAP' CHECK (trang_thai IN ('NHAP','HOAN_TAT','DA_HUY'))
) STRICT;

CREATE TABLE CHI_TIET_NHAP (
  ma_ct_nhap INTEGER PRIMARY KEY,
  ma_phieu_nhap INTEGER NOT NULL REFERENCES PHIEU_NHAP(ma_phieu_nhap) ON DELETE RESTRICT,
  ma_san_pham INTEGER NOT NULL REFERENCES SAN_PHAM(ma_san_pham) ON DELETE RESTRICT,
  so_luong_thuc_nhan INTEGER NOT NULL CHECK (so_luong_thuc_nhan > 0),
  UNIQUE (ma_phieu_nhap,ma_san_pham)
) STRICT;

CREATE TABLE PHIEU_KIEM (
  ma_phieu_kiem INTEGER PRIMARY KEY,
  ma_cua_hang INTEGER NOT NULL REFERENCES CUA_HANG(ma_cua_hang) ON DELETE RESTRICT,
  ma_nguoi_lap INTEGER NOT NULL REFERENCES NGUOI_DUNG(ma_nguoi_dung) ON DELETE RESTRICT,
  thoi_diem_chot TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  ngay_hoan_tat TEXT,
  trang_thai TEXT NOT NULL DEFAULT 'DANG_KIEM' CHECK (trang_thai IN ('DANG_KIEM','HOAN_TAT','DA_HUY')),
  CHECK (trang_thai <> 'HOAN_TAT' OR ngay_hoan_tat IS NOT NULL)
) STRICT;

CREATE TABLE CHI_TIET_KIEM (
  ma_ct_kiem INTEGER PRIMARY KEY,
  ma_phieu_kiem INTEGER NOT NULL REFERENCES PHIEU_KIEM(ma_phieu_kiem) ON DELETE RESTRICT,
  ma_san_pham INTEGER NOT NULL REFERENCES SAN_PHAM(ma_san_pham) ON DELETE RESTRICT,
  ton_tai_moc INTEGER NOT NULL CHECK (ton_tai_moc >= 0),
  ton_du_kien INTEGER NOT NULL CHECK (ton_du_kien >= 0),
  so_luong_thuc_te INTEGER CHECK (so_luong_thuc_te IS NULL OR so_luong_thuc_te >= 0),
  chenh_lech INTEGER,
  ly_do TEXT,
  UNIQUE (ma_phieu_kiem,ma_san_pham),
  CHECK ((so_luong_thuc_te IS NULL AND chenh_lech IS NULL) OR
         (so_luong_thuc_te IS NOT NULL AND chenh_lech = so_luong_thuc_te - ton_du_kien)),
  CHECK (chenh_lech IS NULL OR chenh_lech = 0 OR (ly_do IS NOT NULL AND length(trim(ly_do)) > 0))
) STRICT;

CREATE TABLE TON_KHO (
  ma_cua_hang INTEGER NOT NULL REFERENCES CUA_HANG(ma_cua_hang) ON DELETE RESTRICT,
  ma_san_pham INTEGER NOT NULL REFERENCES SAN_PHAM(ma_san_pham) ON DELETE RESTRICT,
  so_luong_ton INTEGER NOT NULL DEFAULT 0 CHECK (so_luong_ton >= 0),
  ngay_cap_nhat TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  PRIMARY KEY (ma_cua_hang,ma_san_pham)
) STRICT, WITHOUT ROWID;

CREATE TABLE BIEN_DONG_KHO (
  ma_bien_dong INTEGER PRIMARY KEY,
  ma_cua_hang INTEGER NOT NULL,
  ma_san_pham INTEGER NOT NULL,
  ma_ct_ban INTEGER REFERENCES CHI_TIET_BAN(ma_ct_ban) ON DELETE RESTRICT,
  ma_ct_nhap INTEGER REFERENCES CHI_TIET_NHAP(ma_ct_nhap) ON DELETE RESTRICT,
  ma_ct_tra INTEGER REFERENCES CHI_TIET_TRA(ma_ct_tra) ON DELETE RESTRICT,
  ma_ct_kiem INTEGER REFERENCES CHI_TIET_KIEM(ma_ct_kiem) ON DELETE RESTRICT,
  so_luong_thay_doi INTEGER NOT NULL CHECK (so_luong_thay_doi <> 0),
  ngay_phat_sinh TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  FOREIGN KEY (ma_cua_hang,ma_san_pham) REFERENCES TON_KHO(ma_cua_hang,ma_san_pham) ON DELETE RESTRICT,
  CHECK ((ma_ct_ban IS NOT NULL) + (ma_ct_nhap IS NOT NULL) +
         (ma_ct_tra IS NOT NULL) + (ma_ct_kiem IS NOT NULL) = 1)
) STRICT;

-- Indexes for core queries and exact-once protection.
CREATE INDEX idx_may_pos_cua_hang ON MAY_POS(ma_cua_hang);
CREATE INDEX idx_nguoi_dung_cua_hang ON NGUOI_DUNG(ma_cua_hang);
CREATE INDEX idx_ca_may ON CA_BAN_HANG(ma_may_pos);
CREATE UNIQUE INDEX uq_ca_dang_mo_may ON CA_BAN_HANG(ma_may_pos)
  WHERE trang_thai IN ('DANG_MO','CHO_DUYET_CHENH_LECH');
CREATE INDEX idx_giao_dich_ca_ngay ON GIAO_DICH(ma_ca,ngay_tao);
CREATE INDEX idx_giao_dich_thanh_vien ON GIAO_DICH(ma_thanh_vien);
CREATE INDEX idx_chi_tiet_ban_sp ON CHI_TIET_BAN(ma_san_pham);
CREATE INDEX idx_thanh_toan_ngay ON THANH_TOAN(ngay_xac_nhan,phuong_thuc);
CREATE UNIQUE INDEX uq_mot_thanh_toan_thanh_cong ON THANH_TOAN(ma_giao_dich)
  WHERE trang_thai='THANH_CONG';
CREATE UNIQUE INDEX uq_mot_yeu_cau_thanh_toan_dang_cho ON THANH_TOAN(ma_giao_dich)
  WHERE trang_thai IN ('CHO_XU_LY','CHO_XAC_MINH');
CREATE INDEX idx_diem_thanh_vien_ngay ON GIAO_DICH_DIEM(ma_thanh_vien,thoi_diem);
CREATE UNIQUE INDEX uq_diem_moi_loai_mot_lan ON GIAO_DICH_DIEM(ma_giao_dich,loai_but_toan)
  WHERE ma_giao_dich IS NOT NULL AND loai_but_toan IN ('GIU','DOI','TICH');
CREATE INDEX idx_tra_giao_dich ON PHIEU_TRA(ma_giao_dich);
CREATE UNIQUE INDEX uq_mot_hoan_tien_thanh_cong ON HOAN_TIEN(ma_phieu_tra)
  WHERE trang_thai='THANH_CONG';
CREATE UNIQUE INDEX uq_mot_yeu_cau_hoan_dang_cho ON HOAN_TIEN(ma_phieu_tra)
  WHERE trang_thai IN ('CHO_XU_LY','CHO_XAC_MINH');
CREATE INDEX idx_hoan_tien_ngay ON HOAN_TIEN(ngay_hoan_tat,phuong_thuc);
CREATE INDEX idx_nhap_cua_hang ON PHIEU_NHAP(ma_cua_hang,ngay_nhan);
CREATE INDEX idx_kiem_cua_hang ON PHIEU_KIEM(ma_cua_hang,thoi_diem_chot);
CREATE INDEX idx_bien_dong_ton_ngay ON BIEN_DONG_KHO(ma_cua_hang,ma_san_pham,ngay_phat_sinh);
CREATE UNIQUE INDEX uq_bien_dong_ban ON BIEN_DONG_KHO(ma_ct_ban) WHERE ma_ct_ban IS NOT NULL;
CREATE UNIQUE INDEX uq_bien_dong_nhap ON BIEN_DONG_KHO(ma_ct_nhap) WHERE ma_ct_nhap IS NOT NULL;
CREATE UNIQUE INDEX uq_bien_dong_tra ON BIEN_DONG_KHO(ma_ct_tra) WHERE ma_ct_tra IS NOT NULL;
CREATE UNIQUE INDEX uq_bien_dong_kiem ON BIEN_DONG_KHO(ma_ct_kiem) WHERE ma_ct_kiem IS NOT NULL;

COMMIT;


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


-- View phuc vu UC14, khong tao them bang. Doanh thu theo NGAY GHI NHAN tien.
PRAGMA foreign_keys = ON;
BEGIN IMMEDIATE;
CREATE VIEW v_su_kien_doanh_thu AS
SELECT 'THANH_TOAN' AS loai_su_kien,
       t.ma_thanh_toan AS ma_su_kien,
       g.ma_giao_dich AS ma_giao_dich,
       p.ma_cua_hang AS ma_cua_hang,
       t.phuong_thuc AS phuong_thuc,
       t.ngay_xac_nhan AS ngay_ghi_nhan_utc,
       t.so_tien AS chenh_lech_doanh_thu_vnd
FROM THANH_TOAN t
JOIN GIAO_DICH g ON g.ma_giao_dich=t.ma_giao_dich
JOIN CA_BAN_HANG ca ON ca.ma_ca=g.ma_ca
JOIN MAY_POS p ON p.ma_may_pos=ca.ma_may_pos
WHERE t.trang_thai='THANH_CONG'
UNION ALL
SELECT 'HOAN_TIEN' AS loai_su_kien,
       h.ma_hoan_tien AS ma_su_kien,
       g.ma_giao_dich AS ma_giao_dich,
       p.ma_cua_hang AS ma_cua_hang,
       h.phuong_thuc AS phuong_thuc,
       h.ngay_hoan_tat AS ngay_ghi_nhan_utc,
       -h.so_tien AS chenh_lech_doanh_thu_vnd
FROM HOAN_TIEN h
JOIN PHIEU_TRA r ON r.ma_phieu_tra=h.ma_phieu_tra
JOIN GIAO_DICH g ON g.ma_giao_dich=r.ma_giao_dich
JOIN CA_BAN_HANG ca ON ca.ma_ca=g.ma_ca
JOIN MAY_POS p ON p.ma_may_pos=ca.ma_may_pos
WHERE h.trang_thai='THANH_CONG';

CREATE VIEW v_doanh_thu_cua_hang_theo_ngay AS
SELECT ma_cua_hang,
       substr(ngay_ghi_nhan_utc,1,10) AS ngay_utc,
       COUNT(DISTINCT CASE WHEN loai_su_kien='THANH_TOAN' THEN ma_giao_dich END) AS so_giao_dich_da_thanh_toan,
       SUM(CASE WHEN loai_su_kien='THANH_TOAN' THEN chenh_lech_doanh_thu_vnd ELSE 0 END) AS doanh_so_vnd,
       SUM(CASE WHEN loai_su_kien='HOAN_TIEN' THEN -chenh_lech_doanh_thu_vnd ELSE 0 END) AS hoan_tien_vnd,
       SUM(chenh_lech_doanh_thu_vnd) AS doanh_thu_thuan_vnd
FROM v_su_kien_doanh_thu
GROUP BY ma_cua_hang,substr(ngay_ghi_nhan_utc,1,10);
COMMIT;
