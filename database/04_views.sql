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
