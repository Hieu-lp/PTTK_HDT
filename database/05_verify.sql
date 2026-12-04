-- Chay SELECT de kiem tra nguon CSDL, khong thay doi du lieu.
PRAGMA foreign_keys = ON;
PRAGMA integrity_check;
PRAGMA foreign_key_check;
SELECT 'so_bang' AS chi_so, COUNT(*) AS gia_tri
 FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%';
SELECT 'so_trigger' AS chi_so, COUNT(*) AS gia_tri FROM sqlite_master WHERE type='trigger';
SELECT 'so_view' AS chi_so, COUNT(*) AS gia_tri FROM sqlite_master WHERE type='view';
SELECT 'ton_am' AS chi_so, COUNT(*) AS gia_tri FROM TON_KHO WHERE so_luong_ton<0;
SELECT 'thanh_toan_success_trung' AS chi_so, COUNT(*) AS gia_tri FROM (
 SELECT ma_giao_dich FROM THANH_TOAN WHERE trang_thai='THANH_CONG'
 GROUP BY ma_giao_dich HAVING COUNT(*)>1);
SELECT 'hoan_tien_success_trung' AS chi_so, COUNT(*) AS gia_tri FROM (
 SELECT ma_phieu_tra FROM HOAN_TIEN WHERE trang_thai='THANH_CONG'
 GROUP BY ma_phieu_tra HAVING COUNT(*)>1);
SELECT 'ton_vs_lich_su_sai' AS chi_so,COUNT(*) AS gia_tri FROM (
 SELECT tk.ma_cua_hang,tk.ma_san_pham,tk.so_luong_ton,
 COALESCE((SELECT SUM(bd.so_luong_thay_doi) FROM BIEN_DONG_KHO bd
 WHERE bd.ma_cua_hang=tk.ma_cua_hang AND bd.ma_san_pham=tk.ma_san_pham),0) AS tu_lich_su
 FROM TON_KHO tk) t WHERE t.so_luong_ton<>t.tu_lich_su;
SELECT * FROM v_doanh_thu_cua_hang_theo_ngay ORDER BY ma_cua_hang,ngay_utc;
