const app = document.querySelector("#app");
const notice = document.querySelector("#notice");
let csrf = "";
let user = null;
let state = null;
let tab = "sales";
let store = 1;
let fromDate = "";
let toDate = "";
let method = "";
let selectedShift = 0;
let selectedSale = 0;
let busy = false;

const labels = {
  sales: "Bán hàng",
  shifts: "Ca bán hàng",
  members: "Thành viên & khuyến mãi",
  returns: "Trả hàng",
  stock: "Sản phẩm & kho",
  reports: "Doanh thu",
  admin: "Cửa hàng & POS"
};
const today = () => new Date(Date.now() + 7 * 60 * 60 * 1000).toISOString().slice(0, 10);
const esc = value => String(value ?? "").replace(/[&<>"']/g, char => ({
  "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;"
}[char]));
const money = value => new Intl.NumberFormat("vi-VN").format(Number(value || 0)) + " đ";
const field = (name, title, type = "text", value = "", required = false, extra = "") =>
  `<label>${title}<input name="${name}" type="${type}" value="${esc(value)}" ${required ? "required" : ""} ${extra}></label>`;
const select = (name, title, options, value = "") =>
  `<label>${title}<select name="${name}">${options.map(([key, text]) =>
    `<option value="${esc(key)}" ${String(key) === String(value) ? "selected" : ""}>${esc(text)}</option>`).join("")}</select></label>`;
const form = (action, body, text = "Lưu") =>
  `<form data-form="${action}"><div class="fields">${body}</div><button class="primary" type="submit">${text}</button></form>`;
const button = (action, text, data = "") =>
  `<button type="button" class="secondary" data-action="${action}" ${data}>${text}</button>`;

async function request(path, data) {
  const response = await fetch(path, {
    method: data === undefined ? "GET" : "POST",
    headers: data === undefined ? {} : { "Content-Type": "application/json", "X-CSRF": csrf },
    body: data === undefined ? undefined : JSON.stringify(data),
    credentials: "same-origin"
  });
  const text = await response.text();
  const result = text ? (response.headers.get("content-type")?.includes("json") ? JSON.parse(text) : text) : {};
  if (!response.ok) throw new Error(result.error || `Yêu cầu thất bại (${response.status}).`);
  return result;
}

function show(message, failed = false) {
  notice.textContent = message;
  notice.classList.toggle("error", failed);
  notice.classList.add("visible");
  window.setTimeout(() => notice.classList.remove("visible"), 3500);
}

async function loadSession() {
  const session = await request("/api/session");
  csrf = session.token;
  user = session.user;
  if (user) {
    store = user.store || store;
    await loadState();
  }
  render();
}

async function loadState() {
  if (!user) return;
  const params = new URLSearchParams({ store: String(store) });
  if (fromDate) params.set("from", fromDate);
  if (toDate) params.set("to", toDate);
  if (method) params.set("method", method);
  state = await request(`/api/state?${params}`);
}

function openShifts() {
  return (state?.shifts || []).filter(item =>
    item.trang_thai === "DANG_MO" &&
    (user.role !== "THU_NGAN" || Number(item.ma_thu_ngan) === user.id));
}

function currentShift() {
  const shifts = openShifts();
  return shifts.find(item => Number(item.ma_ca) === Number(selectedShift)) || shifts[0];
}

function currentSale() {
  const shift = currentShift();
  if (!shift) return null;
  const sales = (state?.sales || []).filter(item =>
    Number(item.ma_ca) === Number(shift.ma_ca) &&
    ["DANG_TAO", "CHO_THANH_TOAN", "CHO_XAC_MINH"].includes(item.trang_thai));
  return sales.find(item => Number(item.ma_giao_dich) === Number(selectedSale)) || sales[0] || null;
}

function renderLogin() {
  app.innerHTML = `<main class="login-shell"><section class="login-card">
    <div class="brand-mark">05</div><p class="eyebrow">POS NHÓM 05</p><h1>Đăng nhập quầy</h1>
    <p class="muted">Dùng tài khoản demo hoặc tài khoản được quản trị viên cấp.</p>
    ${form("login", `${field("name", "Tên đăng nhập", "text", "", true, 'autocomplete="username"')}
      ${field("password", "Mật khẩu", "password", "", true, 'autocomplete="current-password"')}`, "Đăng nhập")}
    <p class="hint">Demo: <code>thungan1</code> / <code>Demo@2026!</code></p>
  </section></main>`;
}

function nav() {
  const available = ["sales", "shifts", "members", "returns", "stock"];
  if (user.role !== "THU_NGAN") available.push("reports");
  if (user.role === "QUAN_TRI") available.push("admin");
  return available.map(key => `<button class="nav-item ${tab === key ? "active" : ""}" data-tab="${key}">
    <span>${esc(labels[key])}</span><small>${key === "sales" ? "UC02–05" :
      key === "shifts" ? "UC01 · UC06" : key === "members" ? "UC08 · UC09" :
      key === "returns" ? "UC10" : key === "stock" ? "UC11–13" :
      key === "reports" ? "UC14" : "UC15"}</small></button>`).join("");
}

function renderShell(content) {
  app.innerHTML = `<div class="layout"><aside class="sidebar">
    <a class="brand" href="#"><span class="brand-mark">05</span><span>Quầy POS<small>NHÓM 05</small></span></a>
    <nav>${nav()}</nav><div class="side-foot"><span class="status-dot"></span> CSDL SQLite · trực tiếp</div>
  </aside><main class="main">
    <header class="topbar"><div><p class="eyebrow">HỆ THỐNG BÁN HÀNG</p><h1>${esc(labels[tab])}</h1></div>
      <div class="user-tools">${user.role === "QUAN_TRI" ? `<label class="store-picker">Cửa hàng
        <select id="store-picker">${(state.stores || []).map(item =>
          `<option value="${item.ma_cua_hang}" ${Number(item.ma_cua_hang) === store ? "selected" : ""}>${esc(item.ma_cua_hang_code)}</option>`).join("")}</select></label>` : ""}
        <span class="user-chip"><b>${esc(user.name)}</b><small>${esc(user.role)}</small></span>
        <button class="logout" data-action="logout" aria-label="Đăng xuất">↗</button></div>
    </header><section class="content">${content}</section>
  </main></div>`;
}

function renderSales() {
  const shifts = openShifts();
  const shift = currentShift();
  const sale = currentSale();
  const lines = sale ? state.lines.filter(line => Number(line.ma_giao_dich) === Number(sale.ma_giao_dich)) : [];
  const shiftOptions = shifts.map(item => [item.ma_ca, `Ca #${item.ma_ca} · POS ${item.ma_may_pos}`]);
  const draft = sale?.trang_thai === "DANG_TAO";
  const pending = state.payments.find(p => p.ma_giao_dich === sale?.ma_giao_dich && ["CHO_XAC_MINH","CHO_XU_LY"].includes(p.trang_thai));
  const productName = id => state.products.find(p => p.ma_san_pham === id)?.ten_san_pham || "#" + id;
  const productRows = lines.map(line => `<tr><td>${esc(productName(line.ma_san_pham))}</td><td>${draft ?
    form("quantity", `<input type="hidden" name="product" value="${line.ma_san_pham}">${field("qty", "Số lượng (0 để xóa)", "number", line.so_luong, true, 'min="0"')}`, "Cập nhật") : esc(line.so_luong)}</td>
    <td>${money(line.don_gia_luc_ban)}</td><td>${money(line.thanh_tien)}</td></tr>`).join("");
  const completedSales = state.sales.filter(item =>
    ["DA_THANH_TOAN", "DA_HOAN_TRA"].includes(item.trang_thai) && (user.role!=="THU_NGAN" ||
      state.shifts.some(c => c.ma_ca===item.ma_ca && c.ma_thu_ngan===user.id)));
  const customers = (state.members || []).filter(item => item.trang_thai === "HOAT_DONG")
    .map(item => [item.ma_thanh_vien, `${item.ho_ten} · ${item.so_dien_thoai} · ${item.so_du_diem} điểm`]);
  const products = (state.products || []).map(item => [item.ma_san_pham, `${item.ten_san_pham} · còn ${item.kha_dung}`]);
  return `<div class="welcome-row"><div><p class="eyebrow">QUẦY THU NGÂN</p>
    <h2>${sale ? `Giao dịch #${sale.ma_giao_dich}` : "Bắt đầu một giao dịch"}</h2>
    <p class="muted">${shift ? `Ca #${shift.ma_ca} đang mở` : "Cần mở ca trước khi bán hàng."}</p></div>
    ${shiftOptions.length ? select("shift", "Ca hiện tại", shiftOptions, shift?.ma_ca) : ""}
    ${shift ? button("new", "＋ Giao dịch mới") : `<button class="primary" data-tab="shifts">Mở ca bán hàng</button>`}</div>
    ${sale ? `<div class="sales-grid"><section class="panel cart-panel">
      <div class="panel-head"><div><p class="eyebrow">GIỎ HÀNG</p><h3>Mã giao dịch ${sale.ma_giao_dich}</h3></div><span class="badge">${esc(sale.trang_thai)}</span></div>
      ${draft ? form("scan", `${field("barcode", "Mã vạch · F2", "text", "", true, 'autofocus list="barcodes" autocomplete="off"')}
        <datalist id="barcodes">${state.products.filter(p=>p.trang_thai_ban==="DANG_BAN").map(p=>`<option value="${esc(p.ma_vach)}">${esc(p.ten_san_pham)}</option>`).join("")}</datalist>
        ${field("qty", "Số lượng", "number", "1", true, 'min="1"')}`, "Quét sản phẩm") : ""}
      <div class="table-wrap"><table><thead><tr><th>Sản phẩm</th><th>SL</th><th>Đơn giá</th><th>Thành tiền</th></tr></thead>
      <tbody>${productRows || `<tr><td colspan="4" class="empty">Chưa có sản phẩm trong giỏ.</td></tr>`}</tbody></table></div>
      <div class="totals"><span>Tạm tính</span><b>${money(sale.tong_tam_tinh)}</b>
        <span>Giảm giá</span><b>− ${money(Number(sale.tong_giam_gia) + Number(sale.giam_quy_doi_diem))}</b>
        <strong>Phải trả</strong><strong>${money(sale.tong_phai_tra)}</strong></div>
      <div class="button-row">${sale.trang_thai === "DANG_TAO" ? button("checkout", "Chốt giỏ") : ""}
        ${["DANG_TAO", "CHO_THANH_TOAN"].includes(sale.trang_thai) ? button("cancel", "Hủy giao dịch") : ""}</div>
    </section><div class="stack">
      <section class="panel"><div class="panel-head"><div><p class="eyebrow">THÀNH VIÊN & ĐIỂM · UC04</p><h3>Ưu đãi được tính tự động</h3></div></div>
        ${sale.trang_thai === "DANG_TAO" ? form("checkout", `${select("member", "Thành viên", [["0", "Không chọn"], ...customers])}
          ${field("points", "Điểm muốn đổi", "number", "0", false, 'min="0"')}`, "Chốt giỏ & giữ điểm") : `<p class="muted">Giỏ đã chốt. Tiếp tục thanh toán hoặc đối soát giao dịch.</p>`}
      </section>
      <section class="panel"><div class="panel-head"><div><p class="eyebrow">THANH TOÁN · UC03</p><h3>${money(sale.tong_phai_tra)}</h3></div></div>
        ${sale.trang_thai==="CHO_THANH_TOAN" ? form("pay", `${select("method", "Phương thức · F9", [["TIEN_MAT", "Tiền mặt"], ["THE", "Thẻ"], ["QR", "QR"]])}
          ${field("money", "Khách đưa (tiền mặt)", "number", sale.tong_phai_tra, false, 'min="0"')}
          ${select("outcome", "Kết quả mô phỏng", [["success", "Thành công"], ["pending", "Chờ xác minh"], ["fail", "Thất bại"]])}
          ${field("key", "Mã yêu cầu", "text", crypto.randomUUID(), true, 'readonly')}`, "Gửi thanh toán") : ""}
        ${pending ? form("reconcile", `${field("key", "Mã yêu cầu cũ", "text", pending.ma_yeu_cau, true,'readonly')}${scenarioField()}`, "Đối soát mã cũ") : ""}
      </section></div></div>` : `<section class="panel empty-state"><div class="brand-mark">POS</div>
      <h3>Chưa có giao dịch đang mở</h3><p class="muted">Chọn ca đang mở rồi tạo giao dịch mới để bắt đầu quét hàng.</p></section>`}
    <section class="panel"><div class="panel-head"><div><p class="eyebrow">TRA CỨU NHANH</p><h3>Sản phẩm tại cửa hàng</h3></div></div>
      <div class="product-list">${products.map(([id, name]) => `<span><b>#${id}</b> ${esc(name)}</span>`).join("")}</div></section>
    <section class="panel"><div class="panel-head"><div><p class="eyebrow">GIAO DỊCH ĐÃ THANH TOÁN</p><h3>Hóa đơn điện tử · UC05</h3></div></div>
      ${completedSales.length ? completedSales.map(item => {
        const id=item.ma_giao_dich;
        const paid=state.payments.find(t=>t.ma_giao_dich===id && t.trang_thai==="THANH_CONG");
        const invoice=state.invoices.find(h=>h.ma_giao_dich===id);
        const slip=state.lines.filter(l=>l.ma_giao_dich===id).map(l=>esc(productName(l.ma_san_pham))+" × "+l.so_luong+" · "+money(l.thanh_tien)).join("<br>");
        return `<details class="receipt"><summary>Biên nhận #${id} · ${money(item.tong_phai_tra)}</summary><p>${slip}</p>
          <p>Giảm giá: ${money(item.tong_giam_gia)} · Đổi điểm: ${money(item.giam_quy_doi_diem)}</p>
          <p>Đã thu: ${money(paid?.so_tien)}${paid?.phuong_thuc==="TIEN_MAT" ? " · Khách đưa: "+money(paid.tien_khach_dua)+" · Tiền thối: "+money(paid.tien_thoi) : " · "+esc(paid?.phuong_thuc)}</p>
          ${invoice ? `<p>Hóa đơn: ${esc(invoice.so_hoa_don||invoice.ma_yeu_cau)} · ${esc(invoice.trang_thai)} · ${esc(invoice.thong_tin_nguoi_mua)}</p>` : ""}
          ${invoice?.trang_thai==="DA_PHAT_HANH" ? button("sendInvoice","Gửi bản sao mô phỏng",`data-id="${id}"`) :
            invoice?.trang_thai==="CHO_XAC_MINH" ? button("reconcileInvoice","Tra cứu mã hóa đơn",`data-id="${id}"`) :
            form("invoice",`<input type="hidden" name="id" value="${id}">${field("buyer","Thông tin người mua","text",invoice?.thong_tin_nguoi_mua||"",true)}${scenarioField()}`,"Xuất hóa đơn")}
          </details>`;}).join("") :
        `<p class="empty">Chưa có giao dịch hoàn tất.</p>`}</section>`;
}

function renderShifts() {
  const terminals = (state.terminals || []).filter(item => item.trang_thai === "HOAT_DONG");
  const active = openShifts();
  const pending = state.shifts.filter(item => item.trang_thai === "CHO_DUYET_CHENH_LECH");
  return `<div class="cards">
    <section class="panel"><p class="eyebrow">UC01 · MỞ CA</p><h3>Bắt đầu làm việc</h3>
      ${form("open", `${select("pos", "Máy POS", terminals.map(item => [item.ma_may_pos, item.ma_may_pos_code]))}
        ${field("money", "Tiền đầu ca", "number", "0", true, 'min="0"')}`, "Mở ca")}</section>
    <section class="panel"><p class="eyebrow">UC06 · ĐÓNG CA</p><h3>Đếm quỹ và đối soát</h3>
      ${form("close", `${select("id", "Ca đang mở", active.map(item => [item.ma_ca, `Ca #${item.ma_ca} · POS ${item.ma_may_pos}`]))}
        ${field("money", "Tiền mặt thực tế", "number", "0", true, 'min="0"')}
        ${field("reason", "Lý do chênh lệch")}
        `, "Đóng / gửi duyệt")}</section></div>
    ${user.role === "THU_NGAN" ? "" : `<section class="panel"><p class="eyebrow">QUẢN LÝ DUYỆT</p><h3>Ca chờ duyệt chênh lệch</h3>
      ${pending.length ? pending.map(item => `<div class="list-row"><span>Ca #${item.ma_ca} · lệch ${money(item.tien_chenh_lech)}</span>
        ${button("reviewShift", "Duyệt", `data-id="${item.ma_ca}" data-status="approve"`)}
        ${button("reviewShift", "Đếm lại", `data-id="${item.ma_ca}" data-status="reject"`)}</div>`).join("") : `<p class="empty">Không có ca chờ duyệt.</p>`}
      <h3>Ca đã đóng</h3>${state.shifts.filter(item => item.trang_thai === "DA_DONG").map(item =>
        `<div class="list-row"><span>Ca #${item.ma_ca} · ${money(item.tien_mat_du_kien)} dự kiến</span>
        ${button("exportShift", "Xuất kế toán", `data-id="${item.ma_ca}"`)}</div>`).join("")}</section>`}
    <section class="panel"><h3>Gửi tổng hợp cuối ca</h3>${state.shifts.filter(c=>c.trang_thai==="DA_DONG" && (user.role!=="THU_NGAN" || c.ma_thu_ngan===user.id)).map(c=>
      `<div class="list-row">Ca #${c.ma_ca} · ${state.exports.some(e=>e.ma_ca===c.ma_ca)?"Kế toán đã nhận":"Chưa gửi"} ${button("exportShift","Gửi tổng hợp",`data-id="${c.ma_ca}"`)}</div>`).join("") || "Chưa có ca đã đóng."}</section>
    <section class="panel"><p class="eyebrow">TRẠNG THÁI CA</p><div class="list-row"><b>Mã ca</b><b>Thu ngân</b><b>Trạng thái</b><b>Tiền đầu ca</b></div>
      ${state.shifts.map(item => `<div class="list-row"><span>#${item.ma_ca}</span><span>${item.ma_thu_ngan}</span>
        <span class="badge">${esc(item.trang_thai)}</span><span>${money(item.tien_dau_ca)}</span></div>`).join("")}</section>`;
}

function renderMembers() {
  const members = state.members || [];
  const promotions = state.promotions || [];
  return `<div class="cards">
    <section class="panel"><p class="eyebrow">UC09 · THÀNH VIÊN</p><h3>Đăng ký thành viên</h3>
      ${form("member", `${field("name", "Họ tên", "text", "", true)}${field("phone", "Số điện thoại", "tel", "", true)}
        ${select("status", "Trạng thái", [["HOAT_DONG", "Hoạt động"], ["KHOA", "Khóa"]])}`, "Tạo thành viên")}</section>
    ${user.role === "THU_NGAN" ? "" : `<section class="panel"><p class="eyebrow">UC08 · KHUYẾN MÃI</p><h3>Tạo chương trình</h3>
      ${form("promo", `${field("name", "Tên chương trình", "text", "", true)}
        ${select("kind", "Loại giảm", [["PHAN_TRAM", "Phần trăm"], ["SO_TIEN", "Số tiền"]])}
        ${field("money", "Mức giảm (basis points hoặc VND)", "number", "1000", true, 'min="1"')}
        ${field("scope", "Mã sản phẩm (để trống = toàn bộ)", "text")}
        ${field("start", "Bắt đầu (UTC)", "datetime-local", "", true)}
        ${field("end", "Kết thúc (UTC)", "datetime-local", "", true)}
        ${select("status", "Trạng thái", [["HOAT_DONG", "Hoạt động"], ["NGUNG", "Ngừng"]])}`, "Lưu khuyến mãi")}
      <hr><h3>Cập nhật chương trình</h3>
      ${form("promoUpdate", `${select("id", "Chương trình", promotions.map(item => [item.ma_khuyen_mai, item.ten_chuong_trinh]))}
        ${field("name", "Tên chương trình", "text", "", true)}
        ${select("kind", "Loại giảm", [["PHAN_TRAM", "Phần trăm"], ["SO_TIEN", "Số tiền"]])}
        ${field("money", "Mức giảm (basis points hoặc VND)", "number", "1000", true, 'min="1"')}
        ${field("scope", "Mã sản phẩm (để trống = toàn bộ)", "text")}
        ${field("start", "Bắt đầu (UTC)", "datetime-local", "", true)}
        ${field("end", "Kết thúc (UTC)", "datetime-local", "", true)}
        ${select("status", "Trạng thái", [["HOAT_DONG", "Hoạt động"], ["NGUNG", "Ngừng"]])}`, "Cập nhật")}
      </section>`}
    </div><section class="panel"><p class="eyebrow">TRA CỨU THÀNH VIÊN</p><h3>Danh sách thành viên</h3>
      <label>Tìm theo tên hoặc số điện thoại<input type="search" id="member-search"></label>
      ${members.map(item => `<div class="list-row member-row"><span>#${item.ma_thanh_vien}</span><b>${esc(item.ho_ten)}</b>
        <span>${esc(item.so_dien_thoai)}</span><span>${item.so_du_diem} điểm</span><span class="badge">${esc(item.trang_thai)}</span></div>`).join("")}</section>
      ${user.role === "THU_NGAN" ? "" : `<section class="panel"><p class="eyebrow">CẬP NHẬT THÀNH VIÊN</p><h3>Thông tin và trạng thái hội viên</h3>
        ${form("memberUpdate", `${select("id", "Thành viên", members.map(item => [item.ma_thanh_vien, `${item.ho_ten} · ${item.so_dien_thoai}`]))}
          ${field("name", "Họ tên", "text", "", true)}${field("phone", "Số điện thoại", "tel", "", true)}
          ${select("status", "Trạng thái", [["HOAT_DONG", "Hoạt động"], ["KHOA", "Khóa"]])}`, "Cập nhật")}</section>`}
    <section class="panel"><p class="eyebrow">CHƯƠNG TRÌNH ĐANG CÓ</p><h3>Khuyến mãi</h3>
      ${promotions.map(item => `<div class="list-row"><span>#${item.ma_khuyen_mai}</span><b>${esc(item.ten_chuong_trinh)}</b>
        <span>${esc(item.loai_giam)} · ${item.muc_giam}</span><span>${esc(item.trang_thai)}</span></div>`).join("")}</section>`;
}

function scenarioField() {
  return select("outcome","Kết quả mô phỏng",[["success","Thành công"],["pending","Chờ xác minh"],["fail","Thất bại"]]);
}
function refundForm(slip) {
  const old=state.refunds.find(r=>r.ma_phieu_tra===slip.ma_phieu_tra && ["CHO_XU_LY","CHO_XAC_MINH"].includes(r.trang_thai));
  return form(old?"reconcileRefund":"refund", `<input type="hidden" name="id" value="${slip.ma_phieu_tra}">
    ${field("key","Mã hoàn tiền","text",old?.ma_yeu_cau || crypto.randomUUID(),true,"readonly")}
    ${scenarioField()}`, old?"Đối soát hoàn theo mã cũ":"Hoàn tiền");
}

function renderReturns() {
  const paid = state.sales.filter(item => ["DA_THANH_TOAN", "DA_HOAN_TRA"].includes(item.trang_thai));
  const chosen = paid.find(item => Number(item.ma_giao_dich) === Number(selectedSale)) || paid[0];
  const lines = chosen ? state.lines.filter(item => Number(item.ma_giao_dich) === Number(chosen.ma_giao_dich)) : [];
  const shifts = openShifts();
  const returns = state.returns || [];
  return `<section class="panel"><p class="eyebrow">UC10 · TRẢ HÀNG</p><h3>Lập phiếu trả cho giao dịch đã thanh toán</h3>
    ${form("return", `${select("id", "Giao dịch", paid.map(item => [item.ma_giao_dich, `#${item.ma_giao_dich} · ${item.trang_thai}`]),chosen?.ma_giao_dich)}
      ${select("shift", "Ca tiếp nhận", shifts.map(item => [item.ma_ca, `Ca #${item.ma_ca}`]))}
      ${select("line", "Dòng hàng", lines.map(item => [item.ma_ct_ban, `Sản phẩm #${item.ma_san_pham} · đã mua ${item.so_luong}`]))}
      ${field("qty", "Số lượng trả", "number", "1", true, 'min="1"')}
      ${select("kind", "Tình trạng", [["BAN_DUOC", "Bán lại được"], ["HONG", "Hỏng"], ["KHONG_NHAP_KHO", "Không nhập kho"]])}
      ${field("reason", "Lý do trả", "text", "", true)}
      ${field("key", "Mã yêu cầu", "text", crypto.randomUUID(), true)}`, "Lập phiếu chờ duyệt")}
  </section><section class="panel"><p class="eyebrow">DUYỆT & HOÀN TIỀN</p><h3>Phiếu trả hiện có</h3>
    ${returns.length ? returns.map(item => `<div class="list-row"><span>Phiếu #${item.ma_phieu_tra}</span><span>Giao dịch #${item.ma_giao_dich}</span>
      <span>${money(item.tong_tien_de_nghi)}</span><span class="badge">${esc(item.trang_thai_phieu)}</span>
      ${item.trang_thai_phieu === "CHO_DUYET" && user.role !== "THU_NGAN" ? button("reviewReturn", "Duyệt", `data-id="${item.ma_phieu_tra}" data-status="approve"`) : ""}
      ${item.trang_thai_phieu === "CHO_DUYET" && user.role !== "THU_NGAN" ? button("reviewReturn","Từ chối",`data-id="${item.ma_phieu_tra}" data-status="reject"`) : ""}
      ${item.trang_thai_phieu === "DA_DUYET" ? refundForm(item) : ""}
    </div>`).join("") : `<p class="empty">Chưa có phiếu trả.</p>`}</section>`;
}

function renderStock() {
  const products = state.products || [];
  const manager = user.role !== "THU_NGAN";
  const openCounts=Map.groupBy ? Map.groupBy(state.stocktakes.filter(r=>r.trang_thai==="DANG_KIEM"),r=>r.ma_phieu_kiem) :
    state.stocktakes.filter(r=>r.trang_thai==="DANG_KIEM").reduce((groups,r)=>groups.set(r.ma_phieu_kiem,[...(groups.get(r.ma_phieu_kiem)||[]),r]),new Map());
  return `${manager ? `<div class="cards"><section class="panel"><p class="eyebrow">UC11 · SẢN PHẨM</p><h3>Thêm sản phẩm</h3>
      ${form("product", `${field("name", "Tên sản phẩm", "text", "", true)}${field("barcode", "Mã vạch", "text", "", true)}
        ${field("unit", "Đơn vị tính", "text", "cái", true)}${field("money", "Giá bán (VND)", "number", "0", true, 'min="0"')}
        ${select("status", "Trạng thái", [["DANG_BAN", "Đang bán"], ["NGUNG_BAN", "Ngừng bán"]])}`, "Lưu sản phẩm")}
      <hr><h3>Cập nhật sản phẩm</h3>
      ${form("productUpdate", `${select("id", "Sản phẩm", products.map(item => [item.ma_san_pham, item.ten_san_pham]))}
        ${field("name", "Tên sản phẩm", "text", "", true)}${field("barcode", "Mã vạch", "text", "", true)}
        ${field("unit", "Đơn vị tính", "text", "", true)}${field("money", "Giá bán (VND)", "number", "0", true, 'min="0"')}
        ${select("status", "Trạng thái", [["DANG_BAN", "Đang bán"], ["NGUNG_BAN", "Ngừng bán"]])}`, "Cập nhật")}
    </section><section class="panel"><p class="eyebrow">UC12 · NHẬP HÀNG</p><h3>Nhận hàng vào kho</h3>
      ${form("receive", `${products.map(p=>field("qty_"+p.ma_san_pham,esc(p.ten_san_pham)+" · SL nhận","number","",false,'min="1" placeholder="Không nhập"')).join("")}
        ${field("key", "Mã yêu cầu", "text", crypto.randomUUID(), true)}`, "Xác nhận nhập hàng")}
    </section><section class="panel"><p class="eyebrow">UC13 · KIỂM KHO</p><h3>Chốt mốc và hoàn tất kiểm</h3>
      ${form("snapshot", products.map(p=>`<label><input name="pick_${p.ma_san_pham}" type="checkbox">${esc(p.ten_san_pham)}</label>`).join(""), "Tạo phiếu kiểm")}
      ${Array.from(openCounts,([id,rows])=>`<h3>Phiếu kiểm #${id}</h3>`+form("count",
        `<input type="hidden" name="id" value="${id}">`+rows.map(r=>field("qty_"+r.ma_san_pham,esc(r.ten_san_pham)+" · thực đếm (tại mốc "+r.ton_tai_moc+")","number","",true,'min="0"')+
        field("reason_"+r.ma_san_pham,"Lý do nếu lệch")).join(""),"Hoàn tất kiểm kho")).join("")}
    </section></div>` : `<section class="panel"><p class="muted">Quản lý sản phẩm và tồn chỉ dành cho quản lý.</p></section>`}
    <section class="panel"><p class="eyebrow">TỒN KHO</p><h3>Tồn thực tế và khả dụng</h3>
    <div class="table-wrap"><table><thead><tr><th>Sản phẩm</th><th>Mã vạch</th><th>Giá</th><th>Tồn</th><th>Khả dụng</th><th>Trạng thái</th></tr></thead>
    <tbody>${products.map(item => `<tr><td>${esc(item.ten_san_pham)}</td><td>${esc(item.ma_vach)}</td><td>${money(item.gia_ban)}</td>
      <td>${item.so_luong_ton}</td><td>${item.kha_dung}</td><td>${esc(item.trang_thai_ban)}</td></tr>`).join("")}</tbody></table></div></section>`;
}

function renderReports() {
  const reports = state.report || [];
  const total = reports.reduce((sum, item) => sum + Number(item.chenh_lech_doanh_thu_vnd), 0);
  const params = new URLSearchParams({ store: String(store), from: fromDate || today(), to: toDate || today() });
  if (method) params.set("method", method);
  return `<div class="report-filter panel"><p class="eyebrow">UC14 · BÁO CÁO DOANH THU</p><h3>Lọc theo ngày, cửa hàng và phương thức</h3>
    ${form("report", `${field("from", "Từ ngày", "date", fromDate || today(), true)}
      ${field("to", "Đến ngày", "date", toDate || today(), true)}
      ${select("method", "Phương thức", [["", "Tất cả"], ["TIEN_MAT", "Tiền mặt"], ["THE", "Thẻ"], ["QR", "QR"]], method)}`, "Lọc báo cáo")}
    <a class="button-link" href="/api/report.csv?${params}">Tải CSV</a></div>
    <section class="metric"><span>Doanh thu thuần trong kỳ</span><strong>${money(total)}</strong><small>${reports.length} sự kiện thanh toán / hoàn tiền</small></section>
    <section class="panel"><div class="table-wrap"><table><thead><tr><th>Ngày ghi nhận UTC</th><th>Loại sự kiện</th><th>Mã giao dịch</th><th>Phương thức</th><th>Chênh lệch</th></tr></thead>
      <tbody>${reports.map(item => `<tr><td>${esc(item.ngay_ghi_nhan_utc)}</td><td>${esc(item.loai_su_kien)}</td>
        <td>#${item.ma_giao_dich}</td><td>${esc(item.phuong_thuc)}</td><td>${money(item.chenh_lech_doanh_thu_vnd)}</td></tr>`).join("")}
        ${reports.length ? "" : `<tr><td colspan="5" class="empty">Không có sự kiện doanh thu trong khoảng này.</td></tr>`}</tbody></table></div></section>`;
}

function renderAdmin() {
  const terminals = state.terminals || [];
  const stores = state.stores || [];
  return `<div class="cards"><section class="panel"><p class="eyebrow">UC15 · CỬA HÀNG</p><h3>Thêm cửa hàng</h3>
    ${form("shop", `${field("code", "Mã cửa hàng", "text", "", true)}${field("name", "Tên cửa hàng", "text", "", true)}
      ${field("address", "Địa chỉ", "text", "", true)}${select("status", "Trạng thái", [["HOAT_DONG", "Hoạt động"], ["NGUNG_HOAT_DONG", "Ngừng"]])}`, "Tạo cửa hàng")}
    <hr><h3>Cập nhật cửa hàng</h3>
    ${form("shopUpdate", `${select("id", "Cửa hàng", stores.map(item => [item.ma_cua_hang, item.ma_cua_hang_code]))}
      ${field("code", "Mã cửa hàng", "text", "", true)}${field("name", "Tên cửa hàng", "text", "", true)}
      ${field("address", "Địa chỉ", "text", "", true)}
      ${select("status", "Trạng thái", [["HOAT_DONG", "Hoạt động"], ["NGUNG_HOAT_DONG", "Ngừng"]])}`, "Cập nhật")}
    </section><section class="panel"><p class="eyebrow">MÁY POS</p><h3>Đăng ký máy tại cửa hàng hiện tại</h3>
      ${form("terminal", `${field("code", "Mã máy POS", "text", "", true)}
        ${select("status", "Trạng thái", [["HOAT_DONG", "Hoạt động"], ["NGUNG_HOAT_DONG", "Ngừng"]])}`, "Tạo máy POS")}
      ${terminals.map(item => `<div class="list-row"><b>${esc(item.ma_may_pos_code)}</b><span>${esc(item.trang_thai)}</span></div>`).join("")}
      <hr><h3>Cập nhật máy POS</h3>
      ${form("terminalUpdate", `${select("id", "Máy POS", terminals.map(item => [item.ma_may_pos, item.ma_may_pos_code]))}
        ${field("code", "Mã máy POS", "text", "", true)}
        ${select("status", "Trạng thái", [["HOAT_DONG", "Hoạt động"], ["NGUNG_HOAT_DONG", "Ngừng"]])}`, "Cập nhật")}
    </section></div>`;
}

function render() {
  if (!user) return renderLogin();
  const content = {
    sales: renderSales,
    shifts: renderShifts,
    members: renderMembers,
    returns: renderReturns,
    stock: renderStock,
    reports: renderReports,
    admin: renderAdmin
  }[tab]?.() || renderSales();
  renderShell(content);
}

function values(formElement) {
  return Object.fromEntries(new FormData(formElement).entries());
}

function numeric(data, ...fields) {
  for (const name of fields) if (name in data) data[name] = Number(data[name] || 0);
  return data;
}

async function submitForm(formElement) {
  const kind = formElement.dataset.form;
  const data = values(formElement);
  if (kind === "login") {
    const result = await request("/api/login", data);
    user = result.user;
    store = user.store || store;
    await loadState();
    return;
  }
  if (kind === "report") {
    fromDate = data.from;
    toDate = data.to;
    method = data.method;
    await loadState();
    return;
  }
  const actions = {
    scan: ["scan", () => numeric({ ...data, id: currentSale()?.ma_giao_dich }, "id", "qty")],
    quantity: ["quantity", () => numeric({...data,id:currentSale()?.ma_giao_dich},"id","qty","product")],
    invoice: ["invoice", () => numeric(data,"id")],
    refund: ["refund", () => numeric(data,"id")],
    reconcileRefund: ["reconcileRefund", () => numeric(data,"id")],
    open: ["open", () => numeric(data, "pos", "money")],
    close: ["close", () => numeric(data, "id", "money")],
    member: ["member", () => numeric(data, "id")],
    memberUpdate: ["member", () => numeric(data, "id")],
    promo: ["promo", () => data],
    promoUpdate: ["promo", () => numeric(data, "id", "money")],
    product: ["product", () => numeric(data, "id", "money")],
    productUpdate: ["product", () => numeric(data, "id", "money")],
    receive: ["receive", () => ({key:data.key,items:stockItems(data)})],
    snapshot: ["snapshot", () => ({items:Object.keys(data).filter(k=>k.startsWith("pick_")).map(k=>({product:Number(k.slice(5)),qty:0}))})],
    count: ["count", () => ({id:Number(data.id),items:stockItems(data)})],
    shop: ["shop", () => numeric(data, "id")],
    shopUpdate: ["shop", () => numeric(data, "id")],
    terminal: ["terminal", () => numeric(data, "id")],
    terminalUpdate: ["terminal", () => numeric(data, "id")],
    return: ["return", () => numeric({ ...data, id: Number(data.id), shift: Number(data.shift),
      line: Number(data.line), key: data.key }, "id", "shift", "line", "qty")],
    pay: ["pay", () => numeric({ ...data, id: currentSale()?.ma_giao_dich }, "id", "money")],
    reconcile: ["reconcile", () => numeric({ ...data, id: currentSale()?.ma_giao_dich }, "id")]
  };
  if (kind === "checkout") {
    await perform("checkout", numeric({ ...data, id: currentSale()?.ma_giao_dich }, "id", "member", "points"));
  } else {
    const [action, payload] = actions[kind] || [];
    if (!action) throw new Error("Biểu mẫu không được hỗ trợ.");
    await perform(action, payload());
  }
}

async function perform(action, data) {
  if (action === "reconcileInvoice")
    data = {id:Number(data.id),key:state.invoices.find(h=>h.ma_giao_dich===Number(data.id))?.ma_yeu_cau,outcome:"success"};
  if (action === "sendInvoice") data = {id:Number(data.id)};
  if (["cancel","close","refund","reviewReturn","reviewShift","count","receive"].includes(action)
      && !window.confirm("Xác nhận thực hiện thao tác này?")) return;
  if (action === "new") data = { shift: Number(currentShift()?.ma_ca) };
  if (action === "cancel") data = { id: Number(currentSale()?.ma_giao_dich) };
  if (action === "reviewShift" || action === "reviewReturn")
    data = { id: Number(data.id), status: data.status };
  if (action === "exportShift") data = { id: Number(data.id) };
  if (action === "checkout" || action === "scan" || action === "pay" ||
      action === "reconcile" || action === "cancel" || action === "invoice")
    data.id = Number(data.id || currentSale()?.ma_giao_dich);
  if (action === "checkout" && data.member === undefined) data = { ...data, member: 0, points: 0 };
  const result = await request(`/api/do/${action}`, { store, ...data });
  if (result.message) show(result.message);
  if (action === "new") selectedSale = result.id;
  if (action === "open") selectedShift = result.id;
  await loadState();
  render();
}

function stockItems(data) {
  return Object.entries(data).filter(([key,value])=>key.startsWith("qty_") && value!=="").map(([key,value])=>{
    const product=Number(key.slice(4));
    return {product,qty:Number(value),reason:data["reason_"+product]||""};
  });
}

app.addEventListener("submit", async event => {
  const target = event.target.closest("form[data-form]");
  if (!target) return;
  event.preventDefault();
  if (busy) return;
  busy = true;
  app.setAttribute("aria-busy","true");
  try {
    await submitForm(target);
    render();
    if(target.dataset.form==="scan") app.querySelector('[data-form="scan"] [name="barcode"]')?.focus();
  } catch (error) {
    show(error.message, true);
  } finally {
    busy = false;
    app.removeAttribute("aria-busy");
  }
});

app.addEventListener("click", async event => {
  if (busy) return;
  const tabButton = event.target.closest("[data-tab]");
  if (tabButton) {
    tab = tabButton.dataset.tab;
    render();
    return;
  }
  const actionButton = event.target.closest("[data-action]");
  if (!actionButton) return;
  busy = true;
  app.setAttribute("aria-busy","true");
  try {
    const action = actionButton.dataset.action;
    if (action === "logout") {
      await request("/api/logout", {});
      user = null;
      state = null;
      tab = "sales";
      fromDate = toDate = method = "";
      selectedSale = selectedShift = 0;
      render();
      return;
    }
    await perform(action, {
      id: actionButton.dataset.id,
      status: actionButton.dataset.status
    });
  } catch (error) {
    show(error.message, true);
  } finally {
    busy = false;
    app.removeAttribute("aria-busy");
  }
});

app.addEventListener("change", async event => {
  if (event.target.id === "store-picker") {
    store = Number(event.target.value);
    try { await loadState(); render(); } catch (error) { show(error.message, true); }
  }
  if (event.target.name === "shift" && !event.target.closest("form")) {
    selectedShift = Number(event.target.value);
    render();
  }
  if (event.target.closest('form[data-form="return"]') && event.target.name === "id") {
    selectedSale = Number(event.target.value);
    render();
  }
});

app.addEventListener("input", event => {
  if(event.target.id!=="member-search")return;
  const query=event.target.value.trim().toLocaleLowerCase("vi");
  app.querySelectorAll(".member-row").forEach(row => {row.hidden=!row.textContent.toLocaleLowerCase("vi").includes(query);});
});
document.addEventListener("keydown", event => {
  if(tab!=="sales" || !user || busy)return;
  if(event.key==="F2"){
    event.preventDefault(); app.querySelector('[data-form="scan"] [name="barcode"]')?.focus();
  }
  if(event.key==="F9"){
    event.preventDefault();
    const pay=app.querySelector('[data-form="pay"] [name="method"]');
    if(pay)pay.focus();
    else app.querySelector('[data-form="checkout"] button')?.focus();
  }
});

loadSession().catch(error => {
  app.innerHTML = `<main class="login-shell"><section class="login-card"><h1>Không thể kết nối POS</h1><p class="error">${esc(error.message)}</p></section></main>`;
});
