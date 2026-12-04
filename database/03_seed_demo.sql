-- Chi dung DEMO/TEST. Tai khoan: admin, quanly1, thungan1, quanly2, thungan2
-- Mat khau moi tai khoan: Demo@2026! (ASP.NET Core Identity PasswordHasher V3)
PRAGMA foreign_keys = ON;
BEGIN IMMEDIATE;
INSERT INTO CUA_HANG(ma_cua_hang,ma_cua_hang_code,ten_cua_hang,dia_chi) VALUES
 (1,'CH-001','Cửa hàng demo Quận 1','TP. Hồ Chí Minh'),
 (2,'CH-002','Cửa hàng demo Thủ Đức','TP. Hồ Chí Minh');

INSERT INTO NGUOI_DUNG(ma_nguoi_dung,ten_dang_nhap,mat_khau_bam,ho_ten,vai_tro,ma_cua_hang) VALUES
 (1,'admin','AQAAAAIAAYagAAAAEG/17hdml4y5kn7B8b/YOzOvYSMLH4GieeiiVfNNVBkOBzI0cLfexo/7vxZV1fbXag==','Quản trị demo','QUAN_TRI',NULL),
 (2,'quanly1','AQAAAAIAAYagAAAAEL/rS+ADsaqZXJ44Jgc6LSxcXoZapX44tSKxEDZHX/QTr+9mru3yrxSsVk51EEwRvw==','Quản lý cửa hàng 1','QUAN_LY',1),
 (3,'thungan1','AQAAAAIAAYagAAAAEIBZH+dlEpfMmkw6Bm51Ku4vo2tZcjF2H5OAeb93D464kisyATrz32u8BHYpcxhDBw==','Thu ngân cửa hàng 1','THU_NGAN',1),
 (4,'quanly2','AQAAAAIAAYagAAAAEMqYJekGJMggQ82TR5HiM5TNzEawoLYKMWJVaX8SWD2hYCoHR9VWxTb8w0eE134Xvg==','Quản lý cửa hàng 2','QUAN_LY',2),
 (5,'thungan2','AQAAAAIAAYagAAAAEPYceAO8RXLloQQUwOe4yPSqJIOqwShrr5PFuDJz9U/ZtP2EW/2kqOrubhz0vnVuRw==','Thu ngân cửa hàng 2','THU_NGAN',2);

INSERT INTO MAY_POS(ma_may_pos,ma_cua_hang,ma_may_pos_code) VALUES (1,1,'POS-001'),(2,2,'POS-002');
INSERT INTO THANH_VIEN(ma_thanh_vien,so_dien_thoai,ho_ten) VALUES (1,'0900000001','Thành viên demo');
INSERT INTO GIAO_DICH_DIEM(ma_but_toan_diem,ma_thanh_vien,ma_yeu_cau,loai_but_toan,so_diem,trang_thai)
 VALUES(1,1,'DEMO-DIEM-BAN-DAU','DIEU_CHINH_TANG',100,'HOAN_TAT');
INSERT INTO SAN_PHAM(ma_san_pham,ma_vach,ten_san_pham,don_vi_tinh,gia_ban) VALUES
 (1,'8930000000001','Nước suối 500ml','chai',10000),
 (2,'8930000000002','Bánh mì','cái',15000),
 (3,'8930000000003','Sữa hộp 180ml','hộp',12000);
INSERT INTO KHUYEN_MAI(ma_khuyen_mai,ten_chuong_trinh,loai_giam,muc_giam,ap_dung_toan_bo,ngay_bat_dau,ngay_ket_thuc)
 VALUES(1,'Giảm 10% toàn giỏ','PHAN_TRAM',1000,1,'2020-01-01T00:00:00.000Z','2099-01-01T00:00:00.000Z');
INSERT INTO CA_BAN_HANG(ma_ca,ma_may_pos,ma_thu_ngan,tien_dau_ca,tien_mat_du_kien)
 VALUES(1,1,3,500000,500000),(2,2,5,300000,300000);

-- Nhập hàng qua nguồn BIEN_DONG_KHO để TON_KHO có lịch sử đầy đủ.
INSERT INTO PHIEU_NHAP(ma_phieu_nhap,ma_cua_hang,ma_nguoi_lap,ma_yeu_cau)
 VALUES(1,1,2,'DEMO-NHAP-CH1'),(2,2,4,'DEMO-NHAP-CH2');
INSERT INTO CHI_TIET_NHAP(ma_ct_nhap,ma_phieu_nhap,ma_san_pham,so_luong_thuc_nhan) VALUES
 (1,1,1,50),(2,1,2,30),(3,1,3,20),(4,2,1,15),(5,2,2,10),(6,2,3,25);
INSERT INTO BIEN_DONG_KHO(ma_bien_dong,ma_cua_hang,ma_san_pham,ma_ct_nhap,so_luong_thay_doi)
 VALUES(1,1,1,1,50),(2,1,2,2,30),(3,1,3,3,20),(4,2,1,4,15),(5,2,2,5,10),(6,2,3,6,25);
UPDATE PHIEU_NHAP SET trang_thai='HOAN_TAT' WHERE ma_phieu_nhap IN (1,2);
COMMIT;
