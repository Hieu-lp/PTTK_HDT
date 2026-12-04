namespace Pos;
public record Actor(long Id,string Name,string Role,long Store)
{
    public static Actor Load(Session s,long id)
    {
        var u=s.One("SELECT * FROM NGUOI_DUNG WHERE ma_nguoi_dung=@p0 AND trang_thai='HOAT_DONG'",id);
        return new(id,u.Str("ho_ten"),u.Str("vai_tro"),
            u["ma_cua_hang"] is null ? 0 : Convert.ToInt64(u["ma_cua_hang"]));
    }
    public long Scope(long store)
    {
        if(Role!="QUAN_TRI" && store!=0 && store!=Store) throw new Rule("Không được truy cập cửa hàng này.",403);
        return store==0 ? Store : store;
    }
    public void Manager(){if(Role=="THU_NGAN")throw new Rule("Chức năng dành cho quản lý.",403);}
    public void Admin(){if(Role!="QUAN_TRI")throw new Rule("Chức năng dành cho quản trị.",403);}
    public void Cashier(){if(Role!="THU_NGAN")throw new Rule("Chức năng dành cho thu ngân.",403);}
}
public record Input
{
    public List<StockItem>? Items { get; init; }
    public long Store{get;init;} public long Id{get;init;} public long Shift{get;init;} public long Pos{get;init;}
    public long Product{get;init;} public long Member{get;init;} public long Qty{get;init;}
    public long Money{get;init;} public long Points{get;init;} public long Line{get;init;}
    public string Barcode{get;init;}="" ; public string Name{get;init;}=""; public string Code{get;init;}="";
    public string Address{get;init;}=""; public string Unit{get;init;}=""; public string Status{get;init;}="";
    public string Kind{get;init;}=""; public string Scope{get;init;}=""; public string Start{get;init;}="";
    public string End{get;init;}=""; public string Reason{get;init;}=""; public string Method{get;init;}="";
    public string Outcome{get;init;}="success"; public string Key{get;init;}=""; public string Buyer{get;init;}="";
    public string Phone{get;init;}="";
    public static string Required(string? value)
    {Rule.Check(!string.IsNullOrWhiteSpace(value) && value.Length<=500,"Hãy nhập đủ thông tin (tối đa 500 ký tự).");return value!.Trim();}
}
public record Result(long Id,string Message);
public record StockItem(long Product,long Qty,string Reason="");
public static class Clock
{
    public static string Format(DateTimeOffset time)=>time.UtcDateTime.ToString("yyyy-MM-dd'T'HH:mm:ss.fff'Z'");
    public static string Now=>Format(DateTimeOffset.UtcNow);
}
