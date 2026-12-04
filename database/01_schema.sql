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
