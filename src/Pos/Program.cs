using System.Globalization;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Identity;
using Microsoft.Data.Sqlite;
using Microsoft.AspNetCore.RateLimiting;
using System.Threading.RateLimiting;

namespace Pos;

public static class Program
{
    public static void Main(string[] args)
    {
        var builder = WebApplication.CreateBuilder(args);
        var configuredPath = Environment.GetEnvironmentVariable("POS_DB");
        var databasePath = Path.GetFullPath(string.IsNullOrWhiteSpace(configuredPath)
            ? Path.Combine(builder.Environment.ContentRootPath, "..", "..", "data", "pos_demo.db")
            : configuredPath);
        if (!File.Exists(databasePath))
            throw new FileNotFoundException($"POS_DB does not exist; refusing to create or initialize a database: {databasePath}");

        builder.Services.AddSingleton(new Database(databasePath));
        builder.Services.AddAuthentication(CookieAuthenticationDefaults.AuthenticationScheme)
            .AddCookie(options =>
            {
                options.Cookie.Name = "pos.auth";
                options.Cookie.HttpOnly = true;
                options.Cookie.SameSite = SameSiteMode.Strict;
                options.Cookie.SecurePolicy = CookieSecurePolicy.SameAsRequest;
                options.ExpireTimeSpan = TimeSpan.FromHours(8);
                options.SlidingExpiration = true;
                options.Events.OnRedirectToLogin = context =>
                {
                    context.Response.StatusCode = StatusCodes.Status401Unauthorized;
                    return Task.CompletedTask;
                };
                options.Events.OnRedirectToAccessDenied = context =>
                {
                    context.Response.StatusCode = StatusCodes.Status403Forbidden;
                    return Task.CompletedTask;
                };
            });
        builder.Services.AddAuthorization();
        builder.Services.AddRateLimiter(options =>
        {
            options.RejectionStatusCode = 429;
            options.AddPolicy("login", context => RateLimitPartition.GetFixedWindowLimiter(
                context.Connection.RemoteIpAddress?.ToString() ?? "local",
                _ => new FixedWindowRateLimiterOptions { PermitLimit = 12, Window = TimeSpan.FromMinutes(1) }));
            options.OnRejected = async (rejection, cancellation) =>
                await rejection.HttpContext.Response.WriteAsJsonAsync(new { error = "Thử đăng nhập quá nhiều lần. Vui lòng chờ một phút." }, cancellation);
        });

        var app = builder.Build();
        app.Use(async (context, next) =>
        {
            try
            {
                await next();
            }
            catch (Rule ex)
            {
                if (!context.Response.HasStarted)
                {
                    context.Response.StatusCode = ex.Status;
                    await context.Response.WriteAsJsonAsync(new { error = ex.Message });
                }
            }
            catch (SqliteException ex)
            {
                app.Logger.LogWarning(ex, "SQLite rejected a POS operation.");
                if (!context.Response.HasStarted)
                {
                context.Response.StatusCode = ex.SqliteErrorCode == 19
                    ? StatusCodes.Status409Conflict
                    : ex.SqliteErrorCode is 5 or 6
                        ? StatusCodes.Status503ServiceUnavailable
                        : StatusCodes.Status500InternalServerError;
                await context.Response.WriteAsJsonAsync(new
                {
                    error = ex.SqliteErrorCode == 19
                        ? "Dữ liệu vi phạm ràng buộc nghiệp vụ."
                        : "Không thể hoàn tất thao tác với CSDL."
                });
                }
            }
            catch (Exception ex)
            {
                app.Logger.LogError(ex, "Unexpected POS request failure.");
                if (!context.Response.HasStarted)
                {
                    context.Response.StatusCode = StatusCodes.Status500InternalServerError;
                    await context.Response.WriteAsJsonAsync(new { error = "Đã xảy ra lỗi hệ thống." });
                }
            }
        });

        app.Use(async (context, next) =>
        {
            if (context.Request.Path.StartsWithSegments("/api")
                && HttpMethods.IsPost(context.Request.Method))
            {
                var cookie = context.Request.Cookies["pos.csrf"];
                var header = context.Request.Headers["X-CSRF"].ToString();
                if (string.IsNullOrEmpty(cookie)
                    || string.IsNullOrEmpty(header)
                    || !CryptographicOperations.FixedTimeEquals(
                        Encoding.UTF8.GetBytes(cookie), Encoding.UTF8.GetBytes(header)))
                {
                    context.Response.StatusCode = StatusCodes.Status403Forbidden;
                    await context.Response.WriteAsJsonAsync(new { error = "CSRF token không hợp lệ." });
                    return;
                }
            }
            await next();
        });
        app.UseAuthentication();
        app.UseAuthorization();
        app.UseRateLimiter();
        app.UseDefaultFiles();
        app.UseStaticFiles();

        app.MapGet("/api/session", (HttpContext context, Database db) =>
        {
            var token = context.Request.Cookies["pos.csrf"];
            if (string.IsNullOrEmpty(token))
            {
                token = Convert.ToBase64String(RandomNumberGenerator.GetBytes(32));
                context.Response.Cookies.Append("pos.csrf", token, new CookieOptions
                {
                    HttpOnly = true,
                    SameSite = SameSiteMode.Strict,
                    Secure = context.Request.IsHttps,
                    MaxAge = TimeSpan.FromHours(8),
                    IsEssential = true
                });
            }

            var user = context.User.Identity?.IsAuthenticated == true ? ActorFor(context, db) : null;
            return Results.Ok(new { user, token });
        });

        app.MapPost("/api/login", async (LoginRequest request, HttpContext context, Database db) =>
        {
            var user = db.Run(s => s.Rows("""
                select ma_nguoi_dung,mat_khau_bam,trang_thai
                from NGUOI_DUNG where ten_dang_nhap=@p0
                """, Input.Required(request.Name)).FirstOrDefault());
            if (user is null || user.Str("trang_thai") != "HOAT_DONG")
                return Results.Unauthorized();

            var verification = new PasswordHasher<object>().VerifyHashedPassword(
                new object(), user.Str("mat_khau_bam"), request.Password ?? "");
            if (verification == PasswordVerificationResult.Failed)
                return Results.Unauthorized();

            var actor = db.Run(s => Actor.Load(s, user.Num("ma_nguoi_dung")));
            var claims = new[]
            {
                new Claim(ClaimTypes.NameIdentifier, actor.Id.ToString(CultureInfo.InvariantCulture)),
                new Claim(ClaimTypes.Name, actor.Name),
                new Claim(ClaimTypes.Role, actor.Role)
            };
            await context.SignInAsync(CookieAuthenticationDefaults.AuthenticationScheme,
                new ClaimsPrincipal(new ClaimsIdentity(claims, CookieAuthenticationDefaults.AuthenticationScheme)));
            return Results.Ok(new { user = actor });
        }).RequireRateLimiting("login");

        app.MapPost("/api/logout", async (HttpContext context) =>
        {
            await context.SignOutAsync(CookieAuthenticationDefaults.AuthenticationScheme);
            return Results.Ok(new { ok = true });
        });

        app.MapGet("/api/state", (HttpContext context, Database db) =>
        {
            var actor = ActorFor(context, db);
            var store = ResolveStore(actor, db, QueryLong(context, "store"));
            var period = ReportPeriod.From(context.Request.Query["from"], context.Request.Query["to"]);
            var method = ValidateMethod(context.Request.Query["method"]);
            var state = db.Run(s => ReadState(s, actor, store, period, method));
            var stores = actor.Role == "QUAN_TRI"
                ? db.Run(s => s.Rows("select * from CUA_HANG order by ma_cua_hang"))
                : state.Stores;
            var exportDirectory = db.PathName + ".accounting";
            var exports = Directory.Exists(exportDirectory)
                ? Directory.GetFiles(exportDirectory, store + "-*.json")
                    .OrderBy(x => x, StringComparer.Ordinal)
                    .Select(x => File.ReadAllText(x))
                    .Select(x => System.Text.Json.JsonDocument.Parse(x).RootElement.Clone())
                    .ToArray()
                : Array.Empty<System.Text.Json.JsonElement>();
            return Results.Ok(new
            {
                user = actor,
                store,
                stores,
                state.Terminals,
                state.Shifts,
                state.Stocktakes,
                state.Products,
                state.Members,
                state.Promotions,
                state.Sales,
                state.Lines,
                state.Payments,
                state.Returns,
                state.Invoices,
                state.Refunds,
                state.Report,
                exports
            });
        });

        app.MapGet("/api/report.csv", (HttpContext context, Database db) =>
        {
            var actor = ActorFor(context, db);
            actor.Manager();
            var store = ResolveStore(actor, db, QueryLong(context, "store"));
            var period = ReportPeriod.From(context.Request.Query["from"], context.Request.Query["to"]);
            var method = ValidateMethod(context.Request.Query["method"]);
            var rows = db.Run(s => ReadReport(s, store, period, method));
            var output = new StringBuilder("loai_su_kien,ma_su_kien,ma_giao_dich,ma_cua_hang,phuong_thuc,ngay_ghi_nhan_utc,chenh_lech_doanh_thu_vnd\r\n");
            foreach (var row in rows)
                output.AppendLine(string.Join(",", new[]
                {
                    Csv(row.Str("loai_su_kien")), Csv(row.Num("ma_su_kien").ToString(CultureInfo.InvariantCulture)),
                    Csv(row.Num("ma_giao_dich").ToString(CultureInfo.InvariantCulture)),
                    Csv(row.Num("ma_cua_hang").ToString(CultureInfo.InvariantCulture)),
                    Csv(row.Str("phuong_thuc")), Csv(row.Str("ngay_ghi_nhan_utc")),
                    Csv(row.Num("chenh_lech_doanh_thu_vnd").ToString(CultureInfo.InvariantCulture))
                }));
            return Results.Content(output.ToString(), "text/csv; charset=utf-8");
        });

        app.MapPost("/api/do/{action}", (string action, Input input, HttpContext context, Database db) =>
        {
            var actor = ActorFor(context, db);
            var store = ResolveStore(actor, db, input.Store);
            Result result = action switch
            {
                "pay" or "reconcile" => SaleService.MakePayment(db, actor, store, input, action=="reconcile"),
                "exportShift" => new AccountingAdapter(db).Send(actor, store, input.Id),
                "sendInvoice" => InvoiceAdapter.Deliver(db, actor, store, input.Id),
                "invoice" or "reconcileInvoice" => db.Run(s => InvoiceAdapter.Issue(s, actor, store, input, action=="reconcileInvoice"), true),
                "return" or "reviewReturn" or "refund" or "reconcileRefund"
                    => db.Run(s => ReturnService.Execute(s, actor, store, input, action), true),
                "member" or "product" or "promo" or "shop" or "terminal"
                    => db.Run(s => Catalog.Save(s, actor, store, input, action), true),
                "receive" or "snapshot" or "count"
                    => db.Run(s => StockService.Run(s, actor, store, input, action), true),
                "open" or "close" or "reviewShift"
                    => db.Run(s => ShiftService.Change(s, actor, store, input, action), true),
                "new" => db.Run(s => SaleService.MakeNewSale(s, actor, store, input.Shift), true),
                "scan" or "quantity" or "checkout" or "cancel"
                    => db.Run(s => SaleService.Edit(s, actor, store, input, action), true),
                _ => throw new Rule("Thao tác không được hỗ trợ.", StatusCodes.Status404NotFound)
            };
            return Results.Ok(result);
        });

        app.MapFallbackToFile("index.html");
        app.Run();
    }

    private static Actor ActorFor(HttpContext context, Database db)
    {
        if (context.User.Identity?.IsAuthenticated != true
            || !long.TryParse(context.User.FindFirstValue(ClaimTypes.NameIdentifier), out var id))
            throw new Rule("Vui lòng đăng nhập.", StatusCodes.Status401Unauthorized);
        return db.Run(s => Actor.Load(s, id));
    }

    private static long ResolveStore(Actor actor, Database db, long requested)
    {
        var store = requested == 0 && actor.Store == 0
            ? db.Run(s => s.Number("select min(ma_cua_hang) from CUA_HANG where trang_thai='HOAT_DONG'"))
            : actor.Scope(requested);
        Rule.Check(store > 0, "Cần chọn cửa hàng.", StatusCodes.Status400BadRequest);
        Rule.Check(db.Run(s => s.Number("select count(*) from CUA_HANG where ma_cua_hang=@p0", store)) == 1,
            "Không tìm thấy cửa hàng.", StatusCodes.Status404NotFound);
        return store;
    }

    private static long QueryLong(HttpContext context, string name)
        => long.TryParse(context.Request.Query[name], NumberStyles.None, CultureInfo.InvariantCulture, out var value)
            ? value
            : 0;

    private static string ValidateMethod(string? method)
    {
        var value = method?.ToString() ?? "";
        Rule.Check(value is "" or "TIEN_MAT" or "THE" or "QR", "Phương thức thanh toán không hợp lệ.", 400);
        return value;
    }

    private static StateData ReadState(Session s, Actor actor, long store, ReportPeriod period, string method)
    {
        var report = actor.Role=="THU_NGAN" ? new List<Row>() : ReadReport(s, store, period, method);
        return new StateData(
            s.Rows("select * from CUA_HANG where ma_cua_hang=@p0", store),
            s.Rows("select * from MAY_POS where ma_cua_hang=@p0 order by ma_may_pos", store),
            s.Rows("select * from CA_BAN_HANG where ma_may_pos in (select ma_may_pos from MAY_POS where ma_cua_hang=@p0) order by ma_ca desc", store),
            s.Rows("""
                select k.*,d.ma_ct_kiem,d.ma_san_pham,d.ton_tai_moc,d.ton_du_kien,d.so_luong_thuc_te,
                  p.ten_san_pham
                from PHIEU_KIEM k join CHI_TIET_KIEM d using(ma_phieu_kiem)
                join SAN_PHAM p using(ma_san_pham)
                where k.ma_cua_hang=@p0 order by k.ma_phieu_kiem desc
                """, store),
            s.Rows("""
                select p.*,
                  coalesce((select t.so_luong_ton from TON_KHO t where t.ma_cua_hang=@p0 and t.ma_san_pham=p.ma_san_pham),0) so_luong_ton,
                """ + InventoryService.Available + """
                  as kha_dung
                from SAN_PHAM p order by p.ma_san_pham
                """, store),
            s.Rows("select * from THANH_VIEN order by ma_thanh_vien desc"),
            s.Rows("select k.*, (select group_concat(ma_san_pham) from KM_SAN_PHAM m where m.ma_khuyen_mai=k.ma_khuyen_mai) scope from KHUYEN_MAI k order by ma_khuyen_mai desc"),
            s.Rows("""
                select g.* from GIAO_DICH g join CA_BAN_HANG c using(ma_ca)
                join MAY_POS m using(ma_may_pos) where m.ma_cua_hang=@p0 order by g.ma_giao_dich desc
                """, store),
            s.Rows("""
                select b.*,g.ma_ca,g.trang_thai giao_dich_trang_thai from CHI_TIET_BAN b
                join GIAO_DICH g using(ma_giao_dich) join CA_BAN_HANG c using(ma_ca)
                join MAY_POS m using(ma_may_pos) where m.ma_cua_hang=@p0 order by b.ma_ct_ban
                """, store),
            s.Rows("""
                select t.* from THANH_TOAN t join GIAO_DICH g using(ma_giao_dich)
                join CA_BAN_HANG c using(ma_ca) join MAY_POS m using(ma_may_pos)
                where m.ma_cua_hang=@p0 order by t.ma_thanh_toan desc
                """, store),
            s.Rows("""
                select r.*,d.ma_ct_ban,d.so_luong_tra,d.tinh_trang_hang,d.thanh_tien_hoan
                from PHIEU_TRA r join CA_BAN_HANG c using(ma_ca) join MAY_POS m using(ma_may_pos)
                left join CHI_TIET_TRA d using(ma_phieu_tra)
                where m.ma_cua_hang=@p0 order by r.ma_phieu_tra desc
                """, store),
            s.Rows("""
                select h.* from HOA_DON_DIEN_TU h join GIAO_DICH g using(ma_giao_dich)
                join CA_BAN_HANG c using(ma_ca) join MAY_POS m using(ma_may_pos)
                where m.ma_cua_hang=@p0 and (@p1<>'THU_NGAN' or c.ma_thu_ngan=@p2)
                """,store,actor.Role,actor.Id),
            s.Rows("""
                select h.* from HOAN_TIEN h join PHIEU_TRA r using(ma_phieu_tra)
                join CA_BAN_HANG c using(ma_ca) join MAY_POS m using(ma_may_pos)
                where m.ma_cua_hang=@p0
                """,store),
            report);
    }

    private static List<Row> ReadReport(Session s, long store, ReportPeriod period, string method)
        => s.Rows("""
            select * from v_su_kien_doanh_thu
            where ma_cua_hang=@p0 and ngay_ghi_nhan_utc>=@p1 and ngay_ghi_nhan_utc<@p2
              and (@p3='' or phuong_thuc=@p3)
            order by ngay_ghi_nhan_utc,ma_su_kien
            """, store, period.StartUtc, period.EndUtc, method);

    private static string Csv(string value) => "\"" + value.Replace("\"", "\"\"") + "\"";

    private sealed record LoginRequest(string Name, string? Password);

    private sealed record StateData(
        List<Row> Stores,
        List<Row> Terminals,
        List<Row> Shifts,
        List<Row> Stocktakes,
        List<Row> Products,
        List<Row> Members,
        List<Row> Promotions,
        List<Row> Sales,
        List<Row> Lines,
        List<Row> Payments,
        List<Row> Returns,
        List<Row> Invoices,
        List<Row> Refunds,
        List<Row> Report);

    private sealed record ReportPeriod(string StartUtc, string EndUtc)
    {
        public static ReportPeriod From(string? fromValue, string? toValue)
        {
            var localToday = DateOnly.FromDateTime(DateTime.UtcNow.AddHours(7));
            var from = ParseDate(fromValue, localToday);
            var to = ParseDate(toValue, from);
            Rule.Check(to >= from, "Ngày kết thúc phải bằng hoặc sau ngày bắt đầu.", 400);
            var offset = TimeSpan.FromHours(7);
            var start = new DateTimeOffset(from.ToDateTime(TimeOnly.MinValue), offset).UtcDateTime;
            var end = new DateTimeOffset(to.AddDays(1).ToDateTime(TimeOnly.MinValue), offset).UtcDateTime;
            return new ReportPeriod(Clock.Format(start), Clock.Format(end));
        }

        private static DateOnly ParseDate(string? value, DateOnly fallback)
            => string.IsNullOrWhiteSpace(value)
                ? fallback
                : DateOnly.TryParseExact(value, "yyyy-MM-dd", CultureInfo.InvariantCulture,
                    DateTimeStyles.None, out var parsed)
                    ? parsed
                    : throw new Rule("Ngày báo cáo phải theo định dạng yyyy-MM-dd.", 400);
    }
}
