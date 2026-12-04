"""Real Edge, real UI and a fresh Kestrel/SQLite fixture. Requires Python Playwright."""
import time
import unittest
from urllib.parse import urlsplit
from playwright.sync_api import expect, sync_playwright
import test_http as api


class BrowserAcceptance(unittest.TestCase):
    def test_cashier_manager_and_offline_cash(self):
        expect.set_options(timeout=15000)
        fixture=api.CounterAcceptance()
        self.addCleanup(fixture.doCleanups)
        fixture.setUp()
        with sync_playwright() as pw:
            browser=pw.chromium.launch(channel="msedge")
            context=browser.new_context(locale="vi-VN")
            # Keep the local POS available while denying every remote HTTP request.
            context.route("**/*", lambda route: route.continue_() if
                          urlsplit(route.request.url).netloc==urlsplit(fixture.origin).netloc else route.abort())
            page=context.new_page()
            page.on("dialog",lambda dialog:dialog.accept())
            errors=[]
            page.on("pageerror",lambda error:errors.append(str(error)))
            page.goto(fixture.origin)
            def form(name):
                return page.locator(f'[data-form="{name}"]').first
            def submit(name):
                form(name).locator('button[type=submit]').click()
            def login(name):
                form("login").locator('[name=name]').fill(name)
                form("login").locator('[name=password]').fill(api.DEV_PASSWORD)
                submit("login")
                expect(page.locator(".user-chip")).to_be_visible()
            def start_sale():
                page.locator('[data-action=new]').click()
                expect(form("scan")).to_be_visible()
            def scan(code):
                page.keyboard.press("F2")
                barcode=form("scan").locator('[name=barcode]')
                expect(barcode).to_be_focused()
                barcode.fill(code)
                begin=time.perf_counter()
                barcode.press("Enter")
                expect(barcode).to_have_value("")
                return 1000*(time.perf_counter()-begin)
            def settle(method,scenario):
                submit("checkout")
                expect(form("pay")).to_be_visible()
                page.keyboard.press("F9")
                expect(form("pay").locator('[name=method]')).to_be_focused()
                form("pay").locator('[name=method]').select_option(method)
                form("pay").locator('[name=outcome]').select_option(scenario)
                if method=="TIEN_MAT":
                    form("pay").locator('[name=money]').fill("30000")
                submit("pay")
            login("thungan1")
            start_sale()
            samples=[scan(api.WATER),scan(api.MILK)]
            form("quantity").locator('[name=qty]').fill("2")
            submit("quantity")
            expect(page.locator(".totals")).to_contain_text("28.800")
            settle("TIEN_MAT","success")
            receipt=page.locator(".receipt").first
            receipt.locator("summary").click()
            expect(receipt).to_contain_text("Tiền thối: 1.200")
            form("invoice").locator('[name=buyer]').fill("Khách thử nghiệm")
            submit("invoice")
            expect(receipt.locator('[data-action=sendInvoice]')).to_have_count(1)
            start_sale()
            samples.append(scan(api.WATER))
            settle("QR","pending")
            expect(form("reconcile")).to_be_visible()
            old_key=form("reconcile").locator('[name=key]').input_value()
            page.reload()
            expect(form("reconcile").locator('[name=key]')).to_have_value(old_key)
            submit("reconcile")
            expect(page.locator(".receipt")).to_have_count(2)
            self.assertEqual(fixture.rows("select so_tien from THANH_TOAN order by ma_thanh_toan"),[(28800,),(9000,)])
            page.locator('[data-tab=members]').click()
            page.locator("#member-search").fill("0900000001")
            expect(page.locator(".member-row:visible")).to_have_count(1)
            page.locator('[data-tab=shifts]').click()
            form("close").locator('[name=money]').fill("528800")
            submit("close")
            expect(page.get_by_text("Chưa gửi",exact=False).first).to_be_visible()
            page.locator('[data-action=exportShift]').last.click()
            expect(page.get_by_text("Kế toán đã nhận",exact=False).first).to_be_visible()
            page.locator('[data-action=logout]').click()
            login("quanly1")
            page.locator('[data-tab=reports]').click()
            form("report").locator('[name=method]').select_option("QR")
            submit("report")
            expect(page.locator(".metric strong")).to_contain_text("9.000")
            page.locator('[data-tab=stock]').click()
            expect(form("snapshot")).to_be_visible()
            page.locator('[data-tab=returns]').click()
            expect(page.get_by_text("Phiếu trả hiện có")).to_be_visible()
            page.locator('[data-action=logout]').click()
            login("admin")
            page.locator('[data-tab=admin]').click()
            expect(form("terminal")).to_be_visible()
            self.assertEqual(errors,[])
            print("Edge: scan-to-updated-DOM (ms)",[round(v,1) for v in samples],flush=True)
            self.assertLess(max(samples),2000)
            browser.close()
        fixture.tearDown()


if __name__=="__main__":
    unittest.main(verbosity=2)
