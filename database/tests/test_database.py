"""Tests all run on fresh in-memory database; no migration and no user data is modified."""
import sqlite3
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE_FILES = ('01_schema.sql','02_triggers.sql','04_views.sql','03_seed_demo.sql')


def fresh_db():
    c = sqlite3.connect(':memory:')
    c.execute('PRAGMA foreign_keys = ON')
    c.execute('PRAGMA busy_timeout = 5000')
    for name in SOURCE_FILES:
        c.executescript((ROOT/name).read_text(encoding='utf-8'))
    return c


def new_sale(c, sid, qty=1, store_shift=1, member=None, product=1, price=10000, discount=0, points_discount=0):
    total = qty*price
    c.execute('INSERT INTO GIAO_DICH(ma_giao_dich,ma_ca,ma_thanh_vien) VALUES(?,?,?)', (sid,store_shift,member))
    c.execute('INSERT INTO CHI_TIET_BAN(ma_ct_ban,ma_giao_dich,ma_san_pham,so_luong,don_gia_luc_ban,thanh_tien) VALUES(?,?,?,?,?,?)',
              (sid,sid,product,qty,price,total))
    c.execute('UPDATE GIAO_DICH SET tong_tam_tinh=?,tong_giam_gia=?,giam_quy_doi_diem=?,tong_phai_tra=?,trang_thai=? WHERE ma_giao_dich=?',
              (total,discount,points_discount,total-discount-points_discount,'CHO_THANH_TOAN',sid))


def pay_sale(c, sid, request=None, payment_id=None, received=None, method='TIEN_MAT', completed=True):
    amt = c.execute('SELECT tong_phai_tra FROM GIAO_DICH WHERE ma_giao_dich=?', (sid,)).fetchone()[0]
    request = request or f'TEST-PAY-{sid}'
    payment_id = payment_id or sid
    if received is None and method=='TIEN_MAT':
        received = amt+5000
    change = received-amt if method=='TIEN_MAT' and received is not None else None
    c.execute('''INSERT INTO THANH_TOAN(ma_thanh_toan,ma_giao_dich,ma_yeu_cau,ma_tham_chieu_cong,phuong_thuc,so_tien,
                  tien_khach_dua,tien_thoi,trang_thai,ngay_xac_nhan)
                  VALUES(?,?,?,?,?,?,?,?,?,?)''', (payment_id,sid,request,
                  f'GATEWAY-{payment_id}' if method!='TIEN_MAT' else None,
                  method,amt,received,change,'THANH_CONG' if completed else 'CHO_XAC_MINH',
                  '2026-12-03T01:00:00.000Z' if completed else None))
    if completed:
        c.execute("UPDATE GIAO_DICH SET trang_thai='DA_THANH_TOAN',ngay_thanh_toan='2026-12-03T01:00:00.000Z' WHERE ma_giao_dich=?",(sid,))


def move_sale(c,sid,store=1):
    c.execute('INSERT INTO BIEN_DONG_KHO(ma_cua_hang,ma_san_pham,ma_ct_ban,so_luong_thay_doi) VALUES(?,?,?,?)',
              (store,1,sid,-c.execute('SELECT so_luong FROM CHI_TIET_BAN WHERE ma_ct_ban=?',(sid,)).fetchone()[0]))


class PosDatabaseTests(unittest.TestCase):
    def setUp(self):
        self.c=fresh_db()

    def tearDown(self):
        self.c.close()

    def test_schema_count_and_fk_integrity(self):
        count=self.c.execute("SELECT COUNT(*) FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'").fetchone()[0]
        self.assertEqual(count,23)
        self.assertEqual(self.c.execute('PRAGMA foreign_key_check').fetchall(),[])

    def test_demo_stocks_created_via_stock_movement(self):
        self.assertEqual(self.c.execute('SELECT so_luong_ton FROM TON_KHO WHERE ma_cua_hang=1 AND ma_san_pham=1').fetchone()[0],50)
        self.assertEqual(self.c.execute('SELECT COUNT(*) FROM BIEN_DONG_KHO').fetchone()[0],6)

    def test_sold_payment_updates_stock_and_history(self):
        new_sale(self.c,101,qty=2)
        pay_sale(self.c,101)
        move_sale(self.c,101)
        self.assertEqual(self.c.execute('SELECT so_luong_ton FROM TON_KHO WHERE ma_cua_hang=1 AND ma_san_pham=1').fetchone()[0],48)
        self.assertEqual(self.c.execute("SELECT COUNT(*) FROM THANH_TOAN WHERE ma_giao_dich=101 AND trang_thai='THANH_CONG'").fetchone()[0],1)

    def test_double_successful_payment_rejected(self):
        new_sale(self.c,102)
        pay_sale(self.c,102)
        with self.assertRaises(sqlite3.IntegrityError):
            self.c.execute("INSERT INTO THANH_TOAN(ma_giao_dich,ma_yeu_cau,phuong_thuc,so_tien,tien_khach_dua,tien_thoi,trang_thai,ngay_xac_nhan) VALUES(102,'REPLAY','TIEN_MAT',10000,10000,0,'THANH_CONG','2026-12-03T02:00:00Z')")

    def test_pending_payment_prevents_second_attempt(self):
        new_sale(self.c,103)
        pay_sale(self.c,103,completed=False)
        with self.assertRaises(sqlite3.IntegrityError):
            self.c.execute("INSERT INTO THANH_TOAN(ma_giao_dich,ma_yeu_cau,phuong_thuc,so_tien,trang_thai) VALUES(103,'SECOND-UNKNOWN','QR',10000,'CHO_XAC_MINH')")

    def test_second_sale_cannot_reserve_last_stock(self):
        # two POS in same store; reserved cart must be subtracted from available stock.
        self.c.execute("INSERT INTO MAY_POS(ma_may_pos,ma_cua_hang,ma_may_pos_code) VALUES(3,1,'POS-003')")
        self.c.execute("INSERT INTO CA_BAN_HANG(ma_ca,ma_may_pos,ma_thu_ngan,tien_dau_ca,tien_mat_du_kien) VALUES(3,3,3,0,0)")
        new_sale(self.c,200,qty=49)
        with self.assertRaises(sqlite3.IntegrityError):
            new_sale(self.c,201,qty=2,store_shift=3)
        self.c.execute("UPDATE GIAO_DICH SET trang_thai='DA_HUY' WHERE ma_giao_dich=200")
        # Failed endSale leaves sale 201 as draft; retry now succeeds.
        self.c.execute("UPDATE GIAO_DICH SET trang_thai='CHO_THANH_TOAN' WHERE ma_giao_dich=201")

    def test_not_paid_cannot_deduct_stock(self):
        new_sale(self.c,104)
        with self.assertRaises(sqlite3.IntegrityError):
            move_sale(self.c,104)

    def test_cannot_sell_over_stock(self):
        with self.assertRaises(sqlite3.IntegrityError):
            new_sale(self.c,105,qty=51)
        self.assertEqual(self.c.execute('SELECT so_luong_ton FROM TON_KHO WHERE ma_cua_hang=1 AND ma_san_pham=1').fetchone()[0],50)

    def test_single_stock_movement_per_source(self):
        new_sale(self.c,106)
        pay_sale(self.c,106)
        move_sale(self.c,106)
        with self.assertRaises(sqlite3.IntegrityError):
            move_sale(self.c,106)

    def test_stock_source_product_store_must_match(self):
        new_sale(self.c,107)
        pay_sale(self.c,107)
        with self.assertRaises(sqlite3.IntegrityError):
            move_sale(self.c,107,store=2)

    def test_member_points_hold_redeem_earn_once(self):
        new_sale(self.c,108,member=1,points_discount=3000)
        self.c.execute("INSERT INTO GIAO_DICH_DIEM(ma_thanh_vien,ma_giao_dich,ma_yeu_cau,loai_but_toan,so_diem,gia_tri_quy_doi,trang_thai) VALUES(1,108,'HOLD108','GIU',30,3000,'DANG_GIU')")
        pay_sale(self.c,108)
        self.c.execute("INSERT INTO GIAO_DICH_DIEM(ma_thanh_vien,ma_giao_dich,ma_yeu_cau,loai_but_toan,so_diem,gia_tri_quy_doi,trang_thai) VALUES(1,108,'REDEEM108','DOI',30,3000,'HOAN_TAT')")
        self.c.execute("UPDATE GIAO_DICH_DIEM SET trang_thai='DA_SU_DUNG' WHERE ma_yeu_cau='HOLD108'")
        self.c.execute("INSERT INTO GIAO_DICH_DIEM(ma_thanh_vien,ma_giao_dich,ma_yeu_cau,loai_but_toan,so_diem,trang_thai) VALUES(1,108,'EARN108','TICH',5,'HOAN_TAT')")
        self.assertEqual(self.c.execute('SELECT so_du_diem FROM THANH_VIEN WHERE ma_thanh_vien=1').fetchone()[0],75)
        with self.assertRaises(sqlite3.IntegrityError):
            self.c.execute("INSERT INTO GIAO_DICH_DIEM(ma_thanh_vien,ma_giao_dich,ma_yeu_cau,loai_but_toan,so_diem,trang_thai) VALUES(1,108,'EARN-AGAIN','TICH',5,'HOAN_TAT')")

    def test_hold_points_cannot_exceed_available_balance(self):
        new_sale(self.c,109,member=1)
        with self.assertRaises(sqlite3.IntegrityError):
            self.c.execute("INSERT INTO GIAO_DICH_DIEM(ma_thanh_vien,ma_giao_dich,ma_yeu_cau,loai_but_toan,so_diem,trang_thai) VALUES(1,109,'TOO-MANY','GIU',101,'DANG_GIU')")

    def test_return_and_refund_then_restock(self):
        new_sale(self.c,110,qty=2)
        pay_sale(self.c,110)
        move_sale(self.c,110)
        self.c.execute("INSERT INTO PHIEU_TRA(ma_phieu_tra,ma_giao_dich,ma_ca,ly_do_tra,tong_tien_de_nghi) VALUES(10,110,1,'Sai san pham',10000)")
        self.c.execute("INSERT INTO CHI_TIET_TRA(ma_ct_tra,ma_phieu_tra,ma_ct_ban,so_luong_tra,tinh_trang_hang,thanh_tien_hoan) VALUES(10,10,110,1,'BAN_DUOC',10000)")
        self.c.execute("UPDATE PHIEU_TRA SET ma_nguoi_duyet=2,trang_thai_phieu='DA_DUYET' WHERE ma_phieu_tra=10")
        self.c.execute("INSERT INTO HOAN_TIEN(ma_phieu_tra,ma_yeu_cau,phuong_thuc,so_tien,trang_thai,ngay_hoan_tat) VALUES(10,'RF110','TIEN_MAT',10000,'THANH_CONG','2026-12-03T03:00:00Z')")
        self.c.execute("UPDATE PHIEU_TRA SET trang_thai_phieu='DA_HOAN_TIEN' WHERE ma_phieu_tra=10")
        self.c.execute('INSERT INTO BIEN_DONG_KHO(ma_cua_hang,ma_san_pham,ma_ct_tra,so_luong_thay_doi) VALUES(1,1,10,1)')
        self.assertEqual(self.c.execute('SELECT so_luong_ton FROM TON_KHO WHERE ma_cua_hang=1 AND ma_san_pham=1').fetchone()[0],49)
        with self.assertRaises(sqlite3.IntegrityError):
            self.c.execute("INSERT INTO HOAN_TIEN(ma_phieu_tra,ma_yeu_cau,phuong_thuc,so_tien,trang_thai,ngay_hoan_tat) VALUES(10,'RF110-AGAIN','TIEN_MAT',10000,'THANH_CONG','2026-12-03T03:01:00Z')")

    def test_cannot_return_more_than_sold(self):
        new_sale(self.c,111)
        pay_sale(self.c,111)
        self.c.execute("INSERT INTO PHIEU_TRA(ma_phieu_tra,ma_giao_dich,ma_ca,ly_do_tra,tong_tien_de_nghi) VALUES(11,111,1,'Khong can nua',20000)")
        with self.assertRaises(sqlite3.IntegrityError):
            self.c.execute("INSERT INTO CHI_TIET_TRA(ma_phieu_tra,ma_ct_ban,so_luong_tra,tinh_trang_hang,thanh_tien_hoan) VALUES(11,111,2,'BAN_DUOC',20000)")

    def test_stock_receipt_must_have_movements_before_finalizing(self):
        self.c.execute("INSERT INTO PHIEU_NHAP(ma_phieu_nhap,ma_cua_hang,ma_nguoi_lap,ma_yeu_cau) VALUES(12,1,2,'NEW-RCPT')")
        self.c.execute("INSERT INTO CHI_TIET_NHAP(ma_ct_nhap,ma_phieu_nhap,ma_san_pham,so_luong_thuc_nhan) VALUES(12,12,1,3)")
        with self.assertRaises(sqlite3.IntegrityError):
            self.c.execute("UPDATE PHIEU_NHAP SET trang_thai='HOAN_TAT' WHERE ma_phieu_nhap=12")
        self.c.execute("INSERT INTO BIEN_DONG_KHO(ma_cua_hang,ma_san_pham,ma_ct_nhap,so_luong_thay_doi) VALUES(1,1,12,3)")
        self.c.execute("UPDATE PHIEU_NHAP SET trang_thai='HOAN_TAT' WHERE ma_phieu_nhap=12")
        self.assertEqual(self.c.execute('SELECT so_luong_ton FROM TON_KHO WHERE ma_cua_hang=1 AND ma_san_pham=1').fetchone()[0],53)

    def test_stocktake_has_single_adjustment(self):
        self.c.execute("INSERT INTO PHIEU_KIEM(ma_phieu_kiem,ma_cua_hang,ma_nguoi_lap) VALUES(13,1,2)")
        self.c.execute("INSERT INTO CHI_TIET_KIEM(ma_ct_kiem,ma_phieu_kiem,ma_san_pham,ton_tai_moc,ton_du_kien,so_luong_thuc_te,chenh_lech,ly_do) VALUES(13,13,1,50,50,49,-1,'Thieu 1 chai')")
        self.c.execute("UPDATE PHIEU_KIEM SET trang_thai='HOAN_TAT',ngay_hoan_tat='2026-12-03T04:00:00Z' WHERE ma_phieu_kiem=13")
        self.c.execute('INSERT INTO BIEN_DONG_KHO(ma_cua_hang,ma_san_pham,ma_ct_kiem,so_luong_thay_doi) VALUES(1,1,13,-1)')
        self.assertEqual(self.c.execute('SELECT so_luong_ton FROM TON_KHO WHERE ma_cua_hang=1 AND ma_san_pham=1').fetchone()[0],49)
        with self.assertRaises(sqlite3.IntegrityError):
            self.c.execute('INSERT INTO BIEN_DONG_KHO(ma_cua_hang,ma_san_pham,ma_ct_kiem,so_luong_thay_doi) VALUES(1,1,13,-1)')

    def test_shift_approval_and_store_not_disabled_while_shift_open(self):
        with self.assertRaises(sqlite3.IntegrityError):
            self.c.execute("UPDATE MAY_POS SET trang_thai='NGUNG_HOAT_DONG' WHERE ma_may_pos=1")
        self.c.execute("UPDATE CA_BAN_HANG SET tien_mat_thuc_te=499000,tien_mat_du_kien=500000,tien_chenh_lech=-1000,ly_do_chenh_lech='Thieu tien thoi' WHERE ma_ca=1")
        with self.assertRaises(sqlite3.IntegrityError):
            self.c.execute("UPDATE CA_BAN_HANG SET trang_thai='DA_DONG',thoi_gian_dong='2099-01-01T05:00:00Z' WHERE ma_ca=1")
        self.c.execute("UPDATE CA_BAN_HANG SET trang_thai='CHO_DUYET_CHENH_LECH' WHERE ma_ca=1")
        self.c.execute("UPDATE CA_BAN_HANG SET ma_nguoi_duyet=2,trang_thai='DA_DONG',thoi_gian_dong='2099-01-01T05:00:00Z' WHERE ma_ca=1")
        self.c.execute("UPDATE MAY_POS SET trang_thai='NGUNG_HOAT_DONG' WHERE ma_may_pos=1")
        self.assertEqual(self.c.execute('SELECT trang_thai FROM MAY_POS WHERE ma_may_pos=1').fetchone()[0],'NGUNG_HOAT_DONG')

    def test_invoice_requires_paid_and_unique_per_sale(self):
        new_sale(self.c,116)
        with self.assertRaises(sqlite3.IntegrityError):
            self.c.execute("INSERT INTO HOA_DON_DIEN_TU(ma_giao_dich,ma_yeu_cau,thong_tin_nguoi_mua) VALUES(116,'INV-EARLY','Khach mua')")
        pay_sale(self.c,116)
        self.c.execute("INSERT INTO HOA_DON_DIEN_TU(ma_giao_dich,ma_yeu_cau,thong_tin_nguoi_mua) VALUES(116,'INV116','Khach mua')")
        with self.assertRaises(sqlite3.IntegrityError):
            self.c.execute("INSERT INTO HOA_DON_DIEN_TU(ma_giao_dich,ma_yeu_cau,thong_tin_nguoi_mua) VALUES(116,'INV116-2','Khach mua')")

    def test_a_stock_movement_cannot_have_two_sources(self):
        with self.assertRaises(sqlite3.IntegrityError):
            self.c.execute("INSERT INTO BIEN_DONG_KHO(ma_cua_hang,ma_san_pham,ma_ct_nhap,ma_ct_kiem,so_luong_thay_doi) VALUES(1,1,1,1,5)")

    def test_inventory_history_is_append_only(self):
        with self.assertRaises(sqlite3.IntegrityError):
            self.c.execute('DELETE FROM BIEN_DONG_KHO WHERE ma_bien_dong=1')
        with self.assertRaises(sqlite3.IntegrityError):
            self.c.execute('UPDATE BIEN_DONG_KHO SET so_luong_thay_doi=999 WHERE ma_bien_dong=1')

    def test_revenue_view_paid_less_refund(self):
        new_sale(self.c,117,qty=2)
        pay_sale(self.c,117)
        move_sale(self.c,117)
        self.c.execute("INSERT INTO PHIEU_TRA(ma_phieu_tra,ma_giao_dich,ma_ca,ly_do_tra,tong_tien_de_nghi) VALUES(17,117,1,'Doi y',10000)")
        self.c.execute("INSERT INTO CHI_TIET_TRA(ma_ct_tra,ma_phieu_tra,ma_ct_ban,so_luong_tra,tinh_trang_hang,thanh_tien_hoan) VALUES(17,17,117,1,'HONG',10000)")
        self.c.execute("UPDATE PHIEU_TRA SET ma_nguoi_duyet=2,trang_thai_phieu='DA_DUYET' WHERE ma_phieu_tra=17")
        self.c.execute("INSERT INTO HOAN_TIEN(ma_phieu_tra,ma_yeu_cau,phuong_thuc,so_tien,trang_thai,ngay_hoan_tat) VALUES(17,'RV-17','TIEN_MAT',10000,'THANH_CONG','2026-12-03T03:00:00Z')")
        row=self.c.execute("SELECT SUM(chenh_lech_doanh_thu_vnd) FROM v_su_kien_doanh_thu WHERE ma_giao_dich=117").fetchone()
        self.assertEqual(row[0],10000)
        self.assertEqual(self.c.execute("SELECT count(*) FROM v_su_kien_doanh_thu WHERE ma_giao_dich=117").fetchone()[0],2)

    def test_two_writers_must_serialize(self):
        import tempfile
        with tempfile.TemporaryDirectory() as td:
            path=Path(td)/'real.db'
            with sqlite3.connect(path) as f:
                f.execute('PRAGMA foreign_keys=ON')
                for n in SOURCE_FILES: f.executescript((ROOT/n).read_text(encoding='utf8'))
            c1=sqlite3.connect(path,timeout=0.01,isolation_level=None)
            c2=sqlite3.connect(path,timeout=0.01,isolation_level=None)
            try:
                c1.execute('BEGIN IMMEDIATE')
                with self.assertRaises(sqlite3.OperationalError):
                    c2.execute('BEGIN IMMEDIATE')
                c1.execute('ROLLBACK')
                c2.execute('BEGIN IMMEDIATE')
                c2.execute('ROLLBACK')
            finally:
                c1.close();c2.close()

    def test_demo_password_is_identity_v3_format(self):
        import base64,hashlib,struct
        hash_value=self.c.execute("SELECT mat_khau_bam FROM NGUOI_DUNG WHERE ten_dang_nhap='admin'").fetchone()[0]
        blob=base64.b64decode(hash_value)
        self.assertEqual(blob[0],1)
        prf,iterations,saltlen=struct.unpack('>III',blob[1:13])
        self.assertEqual((prf,iterations,saltlen),(2,100000,16))
        self.assertEqual(hashlib.pbkdf2_hmac('sha512',b'Demo@2026!',blob[13:29],100000,32),blob[29:])

    def test_integer_money_and_new_fields(self):
        fields=[x[1] for x in self.c.execute('PRAGMA table_info(THANH_TOAN)')]
        self.assertIn('tien_khach_dua',fields)
        self.assertIn('tien_thoi',fields)
        self.assertIn('ngay_tao',fields)

if __name__=='__main__': unittest.main(verbosity=2)
