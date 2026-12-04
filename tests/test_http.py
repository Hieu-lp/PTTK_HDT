"""Acceptance tests against Kestrel + the frozen schema. No shared/demo DB writes."""
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
from datetime import datetime, timedelta, timezone
from http.cookiejar import CookieJar
import json
import os
from pathlib import Path
import shutil
import socket
import sqlite3
import statistics
import subprocess
import tempfile
import threading
import time
import unittest
from urllib.error import HTTPError, URLError
from urllib.request import build_opener, HTTPCookieProcessor, ProxyHandler, Request
from uuid import uuid4

ROOT = Path(__file__).resolve().parents[1]
DB_SCRIPTS = ROOT / 'database'
DLL = Path(os.environ.get('POS_TEST_DLL', ROOT / 'src' / 'Pos' / 'bin' / 'Debug' / 'net8.0' / 'Pos.dll'))
WATER = '8930000000001'
MILK = '8930000000003'
DEV_PASSWORD = 'Demo@2026!'


class ResponseError(Exception):
    def __init__(self, code, message):
        self.code = code
        super().__init__(f'HTTP {code}: {message[:500]}')


class Browser:
    def __init__(self, origin):
        self.origin = origin
        self.opener = build_opener(ProxyHandler({}), HTTPCookieProcessor(CookieJar()))
        self.token = ''

    def request(self, path, data=None, raw=False):
        req = Request(self.origin + path, headers={'X-CSRF': self.token})
        if data is not None:
            req.data = json.dumps(data).encode()
            req.add_header('Content-Type', 'application/json')
        try:
            with self.opener.open(req, timeout=15) as res:
                body = res.read().decode('utf-8-sig')
        except HTTPError as error:
            with error:
                raise ResponseError(error.code, error.read().decode('utf8', 'replace')) from None
        return body if raw else (json.loads(body) if body else {})

    def session(self):
        state = self.request('/api/session')
        self.token = state['token']
        return state['user']

    def login(self, user):
        self.session()
        self.request('/api/login', {'name': user, 'password': DEV_PASSWORD})
        self.session()
        return self

    def do(self, action, **args):
        return self.request('/api/do/' + action, {'store': 1, **args})


def seed(path):
    with closing(sqlite3.connect(path)) as conn:
        conn.execute('pragma journal_mode=wal')
        conn.execute('pragma foreign_keys=on')
        conn.execute('pragma busy_timeout=5000')
        for script in ('01_schema.sql', '02_triggers.sql', '04_views.sql', '03_seed_demo.sql'):
            conn.executescript((DB_SCRIPTS / script).read_text(encoding='utf8'))


class CounterAcceptance(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory(prefix='nhom05-http-')
        self.addCleanup(work.cleanup)
        path = Path(work.name)
        self.db = path / 'acceptance.db'
        seed(self.db)
        with closing(socket.socket()) as sock:
            sock.bind(('127.0.0.1', 0))
            port = sock.getsockname()[1]
        self.origin = 'http://127.0.0.1:' + str(port)
        dotnet = ROOT / '.tools/dotnet/dotnet.exe'
        dotnet = str(dotnet) if dotnet.is_file() else shutil.which('dotnet')
        if not DLL.is_file():
            self.fail('Build src/Pos for net8.0 before running: ' + str(DLL))
        logpath = path / 'server.log'
        with logpath.open('w', encoding='utf8') as log:
            process = subprocess.Popen(
                [dotnet, str(DLL)], cwd=ROOT / 'src/Pos',
                env={**os.environ, 'POS_DB': str(self.db), 'ASPNETCORE_URLS': self.origin},
                stdout=log, stderr=subprocess.STDOUT)
        def stop():
            if process.poll() is None:
                process.terminate()
                process.wait(timeout=15)
        self.addCleanup(stop)
        for _ in range(160):
            if process.poll() is not None:
                self.fail(logpath.read_text(encoding='utf8', errors='replace')[-1500:])
            try:
                Browser(self.origin).session()
                break
            except (URLError, ConnectionError):
                time.sleep(0.1)
        else:
            self.fail('Kestrel did not become ready')
        self.cash = Browser(self.origin).login('thungan1')
        self.manager = Browser(self.origin).login('quanly1')
        self.admin = Browser(self.origin).login('admin')

    def rows(self, sql, *params):
        with closing(sqlite3.connect(self.db.as_uri() + '?mode=ro', uri=True)) as conn:
            conn.execute('pragma foreign_keys=on')
            conn.execute('pragma busy_timeout=5000')
            return conn.execute(sql, params).fetchall()

    def scalar(self, sql, *params):
        return self.rows(sql, *params)[0][0]

    def stock(self):
        return self.scalar('select so_luong_ton from TON_KHO where ma_cua_hang=1 and ma_san_pham=1')

    def new_sale(self, qty=1, browser=None, shift=1):
        b = browser or self.cash
        sid = b.do('new', shift=shift)['id']
        b.do('scan', id=sid, barcode=WATER, qty=qty)
        return sid

    def pay(self, sid, method='TIEN_MAT', amount=200000, outcome='success', key=None):
        return self.cash.do('pay', id=sid, method=method, money=amount, outcome=outcome, key=key or str(uuid4()))

    def checkout(self, sid, member=0, points=0):
        self.cash.do('checkout', id=sid, member=member, points=points)

    def denied(self, fn):
        with self.assertRaises(ResponseError) as result:
            fn()
        self.assertGreaterEqual(result.exception.code, 400)
        self.assertLess(result.exception.code, 500)

    def retry(self, fn):
        """Either original success or an explicit conflict is valid for a duplicate command."""
        try:
            fn()
        except ResponseError as error:
            self.assertIn(error.code, (400, 409, 422), str(error))

    def tearDown(self):
        self.assertEqual(self.rows('pragma integrity_check'), [('ok',)])
        self.assertEqual(self.rows('pragma foreign_key_check'), [])
        for kind, n in [('table', 23), ('view', 2), ('trigger', 45)]:
            self.assertEqual(self.scalar("select count(*) from sqlite_master where type=? and name not like 'sqlite_%'", kind), n)
        self.assertEqual(self.scalar("""select count(*) from TON_KHO t where so_luong_ton <>
            coalesce((select sum(b.so_luong_thay_doi) from BIEN_DONG_KHO b
            where b.ma_cua_hang=t.ma_cua_hang and b.ma_san_pham=t.ma_san_pham),0)"""), 0)

    def test_login_csrf_store_and_permissions(self):
        guest = Browser(self.origin)
        guest.session()
        self.denied(lambda: guest.request('/api/login', {'name':'thungan1', 'password':'khong-dung'}))
        self.denied(lambda: guest.do('new', shift=1))
        self.denied(lambda: self.cash.do('receive', product=1, qty=1, key=str(uuid4())))
        self.denied(lambda: self.cash.do('new', shift=2))
        self.denied(lambda: self.manager.do('receive', store=2, product=1, qty=1, key=str(uuid4())))
        self.cash.token = ''
        self.denied(lambda: self.cash.do('new', shift=1))
        self.cash.session()
        self.cash.request('/api/logout', {})
        self.assertIsNone(self.cash.session())
        self.assertEqual(self.scalar('select count(*) from GIAO_DICH'), 0)

    def test_cart_price_quantities_and_cash_receipt(self):
        sid = self.new_sale(2)
        product = dict(id=1, name='Nước suối', barcode=WATER, money=20000, unit='chai', status='DANG_BAN')
        self.manager.do('product', **product)
        self.denied(lambda: self.manager.do('product', **{**product, 'id':0}))
        self.denied(lambda: self.cash.do('quantity', id=sid, product=1, qty=-1))
        self.denied(lambda: self.cash.do('quantity', id=sid, product=1, qty=1000))
        self.cash.do('scan', id=sid, barcode=MILK, qty=1)
        self.cash.do('quantity', id=sid, product=3, qty=0)
        self.cash.do('quantity', id=sid, product=1, qty=3)
        self.checkout(sid)
        self.assertEqual(self.rows('select tong_tam_tinh,tong_giam_gia,tong_phai_tra from GIAO_DICH where ma_giao_dich=?',sid),[(30000,3000,27000)])
        self.denied(lambda: self.pay(sid, amount=26000))
        key = str(uuid4())
        self.pay(sid, amount=30000, key=key)
        self.retry(lambda: self.pay(sid, amount=30000, key=key))
        self.assertEqual(self.rows("select tien_khach_dua,tien_thoi from THANH_TOAN where trang_thai='THANH_CONG'"), [(30000,3000)])
        self.assertEqual(self.stock(),47)
        self.manager.do('product', **{**product, 'status':'NGUNG_BAN'})
        sid2 = self.cash.do('new',shift=1)['id']
        self.denied(lambda: self.cash.do('scan',id=sid2,barcode=WATER,qty=1))
        self.cash.do('cancel',id=sid2)
        self.assertEqual(self.scalar("select count(*) from BIEN_DONG_KHO where ma_ct_ban is not null"),1)

    def test_payment_unknown_points_and_invoice_replay(self):
        sid = self.new_sale(3)
        self.checkout(sid, member=1, points=10)
        key = str(uuid4())
        self.pay(sid,'QR',outcome='pending',key=key)
        self.assertEqual(self.rows("select trang_thai from GIAO_DICH_DIEM where loai_but_toan='GIU'"), [('DANG_GIU',)])
        self.assertEqual(self.stock(),50)
        self.assertEqual(self.scalar('select count(*) from v_su_kien_doanh_thu'),0)
        self.denied(lambda: self.pay(sid,'THE'))
        self.denied(lambda: self.cash.do('close', id=1, money=500000, reason=''))
        self.cash.do('reconcile',id=sid,key=key)
        self.retry(lambda: self.cash.do('reconcile',id=sid,key=key))
        self.assertEqual(self.stock(),47)
        self.assertEqual(self.rows("select loai_but_toan,trang_thai,so_diem from GIAO_DICH_DIEM where ma_giao_dich=? order by loai_but_toan",sid),
                         [('DOI','HOAN_TAT',10),('GIU','DA_SU_DUNG',10),('TICH','HOAN_TAT',2)])
        self.assertEqual(self.scalar('select so_du_diem from THANH_VIEN where ma_thanh_vien=1'),92)
        self.retry(lambda: self.cash.do('invoice',id=sid,buyer='Người mua demo',outcome='fail'))
        self.assertEqual(self.scalar('select trang_thai from GIAO_DICH where ma_giao_dich=?',sid),'DA_THANH_TOAN')
        self.assertEqual(self.scalar('select trang_thai from HOA_DON_DIEN_TU'),'THAT_BAI')
        self.cash.do('invoice',id=sid,buyer='Người mua demo',outcome='success')
        self.retry(lambda: self.cash.do('invoice',id=sid,buyer='Người mua demo',outcome='success'))
        self.assertEqual(self.rows("select count(*),count(distinct so_hoa_don) from HOA_DON_DIEN_TU where trang_thai='DA_PHAT_HANH'"),[(1,1)])

    def test_failed_card_releases_points_and_stock(self):
        sid = self.new_sale(3)
        self.checkout(sid, member=1, points=10)
        self.retry(lambda: self.pay(sid, 'THE', outcome='fail'))
        self.assertEqual(self.scalar("select trang_thai from THANH_TOAN where ma_giao_dich=?",sid),'THAT_BAI')
        self.assertEqual(self.scalar("select trang_thai from GIAO_DICH_DIEM where loai_but_toan='GIU'"),'DA_GIAI_PHONG')
        self.assertEqual(self.scalar('select so_du_diem from THANH_VIEN where ma_thanh_vien=1'),100)
        self.assertEqual(self.stock(),50)

    def test_real_concurrent_terminals_reserve_last_stock(self):
        # A third seed user is needed: the other demo cashier belongs to another store.
        with closing(sqlite3.connect(self.db)) as setup:
            setup.execute('pragma foreign_keys=on')
            setup.execute('pragma busy_timeout=5000')
            setup.execute("""insert into NGUOI_DUNG(ten_dang_nhap,mat_khau_bam,ho_ten,vai_tro,ma_cua_hang)
                select 'cungch','' || mat_khau_bam,'Thu ngân cùng cửa hàng',vai_tro,ma_cua_hang
                from NGUOI_DUNG where ten_dang_nhap='thungan1'""")
            setup.commit()
        second = Browser(self.origin).login('cungch')
        terminal = self.admin.do('terminal', id=0, code='POS-RACE', status='HOAT_DONG')['id']
        shift = second.do('open',pos=terminal,money=0)['id']
        snapshot = self.manager.do('snapshot',product=1)['id']
        self.manager.do('count',id=snapshot,qty=1,reason='Fixture: chỉ còn đúng một chai')
        s1 = self.new_sale()
        s2 = self.new_sale(1,second,shift)
        barrier = threading.Barrier(2)
        def compete(client, sale):
            barrier.wait(timeout=8)
            try:
                client.do('checkout',id=sale,member=0,points=0)
                return True
            except ResponseError as error:
                self.assertIn(error.code,(400,409,422))
                return False
        with ThreadPoolExecutor(max_workers=2) as executor:
            results = [executor.submit(compete, b, s) for b,s in [(self.cash,s1),(second,s2)]]
            self.assertCountEqual([f.result() for f in results],[True,False])
        self.assertEqual(self.rows("select trang_thai from GIAO_DICH order by trang_thai"),[('CHO_THANH_TOAN',),('DANG_TAO',)])
        winner=self.scalar("select ma_giao_dich from GIAO_DICH where trang_thai='CHO_THANH_TOAN'")
        client=self.cash if winner==s1 else second
        client.do('pay',id=winner,method='TIEN_MAT',money=10000,key=str(uuid4()))
        self.assertEqual(self.stock(),0)
        self.assertEqual(self.scalar('select count(*) from BIEN_DONG_KHO where ma_ct_ban is not null'),1)

    def test_promos_members_and_scope(self):
        basic = dict(id=0,name='Giảm tiền',kind='SO_TIEN',money=8000,scope='1',status='HOAT_DONG')
        self.manager.do('promo', **basic,start='2000-01-01T00:00:00Z',end='2000-12-31T00:00:00Z')
        pid = self.manager.do('promo',**basic,start='2020-01-01T00:00:00Z',end='2099-12-31T00:00:00Z')['id']
        member = self.cash.do('member',id=0,name='Thành viên mới',phone='0901999888',status='HOAT_DONG')['id']
        sid = self.new_sale(2)
        self.checkout(sid,member=member)
        self.assertEqual(self.rows('select ma_khuyen_mai,so_tien_giam from UU_DAI_AP_DUNG where ma_giao_dich=?',sid),[(pid,8000)])
        self.pay(sid)
        self.manager.do('member',id=member,name='Đã cập nhật',phone='0901999888',status='KHOA')
        self.assertEqual(self.rows('select ho_ten,trang_thai,so_du_diem from THANH_VIEN where ma_thanh_vien=?',member),[('Đã cập nhật','KHOA',1)])

    def test_return_refund_before_stock_and_report(self):
        sid = self.new_sale(2)
        self.checkout(sid)
        self.pay(sid)
        line = self.scalar('select ma_ct_ban from CHI_TIET_BAN where ma_giao_dich=?',sid)
        args = dict(id=sid,shift=1,line=line,qty=1,kind='BAN_DUOC',reason='Hàng còn nguyên')
        rid = self.cash.do('return',**args,key=str(uuid4()))['id']
        self.denied(lambda: self.cash.do('return',**{**args,'qty':2},key=str(uuid4())))
        self.manager.do('reviewReturn',id=rid,status='approve')
        self.retry(lambda: self.manager.do('refund',id=rid,outcome='fail',key=str(uuid4())))
        self.assertEqual(self.stock(),48)
        self.assertEqual(self.scalar('select trang_thai from HOAN_TIEN'),'THAT_BAI')
        key = str(uuid4())
        self.manager.do('refund',id=rid,outcome='success',key=key)
        self.retry(lambda: self.manager.do('refund',id=rid,outcome='success',key=key))
        self.assertEqual(self.stock(),49)
        self.assertIsNotNone(self.scalar("select ngay_hoan_tat from HOAN_TIEN where trang_thai='THANH_CONG'"))
        events = self.rows('select loai_su_kien,chenh_lech_doanh_thu_vnd from v_su_kien_doanh_thu order by chenh_lech_doanh_thu_vnd')
        self.assertEqual(events,[('HOAN_TIEN',-9000),('THANH_TOAN',18000)])
        today = datetime.now(timezone(timedelta(hours=7))).date()
        query = f'?store=1&from={today}&to={today}'
        report = self.manager.request('/api/state'+query+'&method=TIEN_MAT')['report']
        self.assertEqual(sum(r['chenh_lech_doanh_thu_vnd'] for r in report),9000)
        self.assertEqual(self.manager.request('/api/state'+query+'&method=QR')['report'],[])
        csv = self.manager.request('/api/report.csv'+query+'&method=TIEN_MAT',raw=True)
        self.assertIn('-9000',csv)
        self.assertIn('18000',csv)

    def test_inventory_receipt_snapshot_and_idempotency(self):
        self.denied(lambda: self.manager.do('receive',product=1,qty=-1,key=str(uuid4())))
        snap = self.manager.do('snapshot',product=1)['id']
        key = str(uuid4())
        self.manager.do('receive',product=1,qty=4,key=key)
        self.retry(lambda: self.manager.do('receive',product=1,qty=4,key=key))
        self.assertEqual(self.stock(),54)
        self.manager.do('count',id=snap,qty=53,reason='Kiểm đếm lại')
        self.retry(lambda: self.manager.do('count',id=snap,qty=53,reason='Kiểm đếm lại'))
        self.assertEqual(self.stock(),53)
        self.assertEqual(self.rows('select ton_tai_moc,ton_du_kien,chenh_lech from CHI_TIET_KIEM where ma_phieu_kiem=?',snap),[(50,54,-1)])
        self.assertEqual(self.scalar('select count(*) from BIEN_DONG_KHO where ma_ct_kiem is not null'),1)

    def test_shift_review_recount_export_and_pos_guard(self):
        self.denied(lambda: self.cash.do('open',pos=1,money=0))
        self.denied(lambda: self.admin.do('terminal',id=1,code='POS-001',status='NGUNG_HOAT_DONG'))
        self.denied(lambda: self.admin.do('shop',id=1,code='CH-001',name='Cửa hàng',address='TP.HCM',status='NGUNG_HOAT_DONG'))
        self.cash.do('close',id=1,money=499000,reason='Thiếu quỹ')
        self.assertEqual(self.scalar('select trang_thai from CA_BAN_HANG where ma_ca=1'),'CHO_DUYET_CHENH_LECH')
        self.manager.do('reviewShift',id=1,status='reject')
        self.assertEqual(self.scalar('select trang_thai from CA_BAN_HANG where ma_ca=1'),'DANG_MO')
        self.cash.do('close',id=1,money=499900,reason='Kiểm lại, thiếu 100 đồng')
        self.manager.do('reviewShift',id=1,status='approve')
        self.assertEqual(self.rows('select trang_thai,tien_chenh_lech,ma_nguoi_duyet from CA_BAN_HANG where ma_ca=1'),[('DA_DONG',-100,2)])
        self.manager.do('exportShift',id=1)
        self.retry(lambda: self.manager.do('exportShift',id=1))
        self.assertEqual(len(self.manager.request('/api/state?store=1')['exports']),1)
        shift = self.cash.do('open',pos=1,money=300000)['id']
        self.assertGreater(shift,2)

    def test_remove_last_and_cancel_reservation(self):
        sid = self.new_sale()
        self.cash.do('quantity', id=sid, product=1, qty=0)
        self.denied(lambda: self.checkout(sid))
        self.assertEqual(self.scalar('select tong_phai_tra from GIAO_DICH'), 0)
        self.cash.do('scan', id=sid, barcode=WATER, qty=2)
        self.checkout(sid,member=1,points=10)
        self.cash.do('cancel', id=sid)
        self.assertEqual(self.stock(),50)
        self.assertEqual(self.scalar('select count(*) from v_su_kien_doanh_thu'),0)
        self.assertEqual(self.scalar("select trang_thai from GIAO_DICH_DIEM where loai_but_toan='GIU'"),'DA_GIAI_PHONG')

    def test_lookup_failure_then_retry_on_same_sale(self):
        sid=self.new_sale(50)
        self.checkout(sid,member=1,points=10)
        key=str(uuid4())
        self.pay(sid,'THE',outcome='pending',key=key)
        self.pay(sid,'THE',outcome='success',key=key)
        self.cash.do('reconcile',id=sid,key=key,outcome='pending')
        self.assertEqual(self.scalar('select count(*) from v_su_kien_doanh_thu'),0)
        self.cash.do('reconcile',id=sid,key=key,outcome='fail')
        self.assertEqual(self.cash.request('/api/state?store=1')['products'][0]['kha_dung'],50)
        self.assertEqual(self.scalar("select trang_thai from GIAO_DICH"),'DANG_TAO')
        self.checkout(sid,member=1)
        self.pay(sid,'QR',outcome='success')
        self.cash.do('reconcile',id=sid,key=key)
        self.assertEqual(self.stock(),0)
        self.assertEqual(self.scalar('select count(*) from v_su_kien_doanh_thu'),1)

    def test_replayed_pending_refund_and_invoice(self):
        sid=self.new_sale(2)
        self.checkout(sid)
        self.pay(sid,'QR')
        self.cash.do('invoice',id=sid,buyer='Người mua',outcome='pending')
        self.cash.do('invoice',id=sid,buyer='Người mua',outcome='success')
        inv=self.cash.request('/api/state?store=1')['invoices'][0]
        self.assertEqual(inv['trang_thai'],'CHO_XAC_MINH')
        self.cash.do('reconcileInvoice',id=sid,key=inv['ma_yeu_cau'])
        for _ in range(2): self.cash.do('sendInvoice',id=sid)
        inbox=Path(str(self.db)+'.invoices')
        self.assertEqual(len(list(inbox.glob('*.json'))),1)
        self.assertEqual(json.loads((inbox/f'{sid}.json').read_text(encoding='utf8'))['trang_thai'],'DA_PHAT_HANH')
        rid=self.cash.do('return',id=sid,shift=1,line=self.scalar('select ma_ct_ban from CHI_TIET_BAN'),
            qty=1,kind='BAN_DUOC',reason='Nguyên vẹn',key=str(uuid4()))['id']
        self.manager.do('reviewReturn',id=rid,status='approve')
        key=str(uuid4())
        self.manager.do('refund',id=rid,key=key,outcome='pending')
        self.manager.do('refund',id=rid,key=key,outcome='success')
        self.denied(lambda:self.manager.do('reconcileRefund',id=rid,key='wrong'))
        self.assertEqual(self.stock(),48)
        self.assertEqual(self.scalar('select trang_thai from HOAN_TIEN'),'CHO_XAC_MINH')
        self.manager.do('reconcileRefund',id=rid,key=key,outcome='success')
        self.manager.do('reconcileRefund',id=rid,key=key,outcome='success')
        self.assertEqual(self.stock(),49)
        self.assertEqual(self.scalar('select count(*) from HOAN_TIEN'),1)

    def test_report_access_and_login_throttle(self):
        sid=self.new_sale()
        self.checkout(sid)
        self.pay(sid)
        self.assertEqual(self.cash.request('/api/state')['report'],[])
        self.denied(lambda:self.cash.request('/api/report.csv',raw=True))
        guest=Browser(self.origin)
        guest.session()
        codes=[]
        for _ in range(13):
            with self.assertRaises(ResponseError) as err:
                guest.request('/api/login',{'name':'thungan1','password':'sai'})
            codes.append(err.exception.code)
        self.assertIn(401,codes)
        self.assertIn(429,codes)

    def test_multiline_inventory_atomicity(self):
        lines=[dict(product=1,qty=2),dict(product=3,qty=3)]
        snap=self.manager.do('snapshot',items=lines)['id']
        key=str(uuid4())
        self.denied(lambda:self.manager.do('receive',items=[lines[0],dict(product=999,qty=1)],key=key))
        self.assertEqual(self.stock(),50)
        self.assertEqual(self.scalar('select count(*) from PHIEU_NHAP where ma_yeu_cau=?',key),0)
        receipt=self.manager.do('receive',items=lines,key=key)['id']
        self.assertEqual(self.manager.do('receive',items=list(reversed(lines)),key=key)['id'],receipt)
        self.denied(lambda:self.manager.do('receive',items=lines[:1],key=key))
        self.denied(lambda:self.manager.do('count',id=snap,items=[dict(product=1,qty=51,reason='hỏng')]))
        self.assertEqual(self.scalar("select count(*) from CHI_TIET_KIEM where so_luong_thuc_te is not null"),0)
        counts=[dict(product=1,qty=51,reason='hỏng'),dict(product=3,qty=23)]
        self.manager.do('count',id=snap,items=counts)
        self.manager.do('count',id=snap,items=counts)
        self.assertEqual(self.rows('select ton_tai_moc,ton_du_kien,chenh_lech from CHI_TIET_KIEM order by ma_san_pham'),[(50,52,-1),(20,23,0)])
        self.assertEqual(self.stock(),51)

    def test_scanner_roundtrip_latency(self):
        sid = self.cash.do('new',shift=1)['id']
        samples = []
        for _ in range(8):
            start = time.perf_counter()
            self.cash.do('scan',id=sid,barcode=WATER,qty=1)
            state = self.cash.request('/api/state?store=1')
            self.assertTrue(any(r['ma_giao_dich']==sid for r in state['lines']))
            samples.append(1000*(time.perf_counter()-start))
        print(f'NFR01 scan POST + state GET x8: median={statistics.median(samples):.1f} ms, max={max(samples):.1f} ms', flush=True)
        self.assertLess(max(samples),2000)


if __name__ == '__main__':
    unittest.main(verbosity=2)
