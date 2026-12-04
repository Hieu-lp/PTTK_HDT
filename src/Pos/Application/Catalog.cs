using System.Globalization;
using System.Text.RegularExpressions;
namespace Pos;
public static class Catalog
{
    public static Result Save(Session s,Actor a,long store,Input i,string action)
    {
        long id=i.Id;
        string status=i.Status;
        if(action=="member"){
            if(id!=0)a.Manager();
            string name=Input.Required(i.Name),phone=Input.Required(i.Phone);
            Rule.Check(Regex.IsMatch(phone,@"^\+?[0-9]{9,15}$"),"Số điện thoại không hợp lệ.");
            if(id==0) id=s.Insert("insert into THANH_VIEN(ho_ten,so_dien_thoai,trang_thai) values(@p0,@p1,@p2)",name,phone,status==""?"HOAT_DONG":status);
            else Found(s.Exec("update THANH_VIEN set ho_ten=@p1,so_dien_thoai=@p2,trang_thai=@p3 where ma_thanh_vien=@p0",id,name,phone,status));
        } else if(action=="product"){
            a.Manager();
            string name=Input.Required(i.Name),barcode=Input.Required(i.Barcode),unit=Input.Required(i.Unit);
            if(id==0)id=s.Insert("insert into SAN_PHAM(ten_san_pham,ma_vach,don_vi_tinh,gia_ban,trang_thai_ban) values(@p0,@p1,@p2,@p3,@p4)",name,barcode,unit,i.Money,status==""?"DANG_BAN":status);
            else Found(s.Exec("update SAN_PHAM set ten_san_pham=@p1,ma_vach=@p2,don_vi_tinh=@p3,gia_ban=@p4,trang_thai_ban=@p5 where ma_san_pham=@p0",id,name,barcode,unit,i.Money,status));
        } else if(action=="promo"){
            a.Manager();
            var start=Time(i.Start); var end=Time(i.End);
            var products=(i.Scope??"").Split(',',StringSplitOptions.RemoveEmptyEntries|StringSplitOptions.TrimEntries)
                .Select(x=>long.TryParse(x,out long n)&&n>0?n:throw new Rule("Mã sản phẩm không hợp lệ.")).Distinct().ToList();
            string name=Input.Required(i.Name);
            int all=products.Count==0?1:0;
            if(id==0)id=s.Insert("""
                insert into KHUYEN_MAI(ten_chuong_trinh,loai_giam,muc_giam,ap_dung_toan_bo,ngay_bat_dau,ngay_ket_thuc,trang_thai)
                values(@p0,@p1,@p2,@p3,@p4,@p5,@p6)
                """,name,i.Kind,i.Money,all,start,end,status==""?"HOAT_DONG":status);
            else{
                Found(s.Exec("update KHUYEN_MAI set ten_chuong_trinh=@p1,loai_giam=@p2,muc_giam=@p3,ap_dung_toan_bo=@p4,ngay_bat_dau=@p5,ngay_ket_thuc=@p6,trang_thai=@p7 where ma_khuyen_mai=@p0",id,name,i.Kind,i.Money,all,start,end,status));
                s.Exec("delete from KM_SAN_PHAM where ma_khuyen_mai=@p0",id);
            }
            foreach(long pid in products)s.Exec("insert into KM_SAN_PHAM values(@p0,@p1)",id,pid);
        } else {
            a.Admin();
            string code=Input.Required(i.Code);
            status=string.IsNullOrEmpty(status)?"HOAT_DONG":status;
            if(action=="shop"){
                string name=Input.Required(i.Name),address=Input.Required(i.Address);
                if(id==0)id=s.Insert("insert into CUA_HANG(ma_cua_hang_code,ten_cua_hang,dia_chi,trang_thai) values(@p0,@p1,@p2,@p3)",code,name,address,status);
                else Found(s.Exec("update CUA_HANG set ma_cua_hang_code=@p1,ten_cua_hang=@p2,dia_chi=@p3,trang_thai=@p4 where ma_cua_hang=@p0",id,code,name,address,status));
            }else{
                if(id==0)id=s.Insert("insert into MAY_POS(ma_cua_hang,ma_may_pos_code,trang_thai) values(@p0,@p1,@p2)",store,code,status);
                else Found(s.Exec("update MAY_POS set ma_may_pos_code=@p2,trang_thai=@p3 where ma_may_pos=@p0 and ma_cua_hang=@p1",id,store,code,status));
            }
        }
        return new(id,"Đã lưu thông tin.");
    }
    private static void Found(int n)=>Rule.Check(n==1,"Không tìm thấy bản ghi cần sửa.");
    private static string Time(string text)
    {
        Rule.Check(DateTimeOffset.TryParse(text,CultureInfo.InvariantCulture,DateTimeStyles.AssumeUniversal,out var time),"Ngày giờ không hợp lệ.");
        return Clock.Format(time);
    }
}

public static class StockService
{
    public static Result Run(Session s,Actor a,long store,Input i,string action)
    {
        a.Manager();
        var items=i.Items ?? [new StockItem(i.Product,i.Qty,i.Reason)];
        Rule.Check(items.Count>0 && items.All(x=>x!=null) && items.Select(x=>x.Product).Distinct().Count()==items.Count,"Danh sách hàng trống hoặc có dòng trùng.");
        if(action=="receive"){
            string key=Input.Required(i.Key);
            var prev=s.Rows("select n.*,d.ma_san_pham,d.so_luong_thuc_nhan from PHIEU_NHAP n join CHI_TIET_NHAP d using(ma_phieu_nhap) where ma_yeu_cau=@p0 order by d.ma_san_pham",key);
            if(prev.Count>0){
                Rule.Check(prev[0].Num("ma_cua_hang")==store && prev[0].Str("trang_thai")=="HOAN_TAT" &&
                    prev.Select(r=>(r.Num("ma_san_pham"),r.Num("so_luong_thuc_nhan"))).SequenceEqual(items.OrderBy(x=>x.Product).Select(x=>(x.Product,x.Qty))),
                    "Mã nhập đã dùng cho phiếu khác hoặc phiếu chưa hoàn tất.");
                return new(prev[0].Num("ma_phieu_nhap"),"Phiếu đã ghi nhận trước đó.");
            }
            long id=s.Insert("insert into PHIEU_NHAP(ma_cua_hang,ma_nguoi_lap,ma_yeu_cau) values(@p0,@p1,@p2)",store,a.Id,key);
            foreach(var item in items){
                Rule.Check(item.Qty>0,"Số lượng thực nhận phải dương.");
                long line=s.Insert("insert into CHI_TIET_NHAP(ma_phieu_nhap,ma_san_pham,so_luong_thuc_nhan) values(@p0,@p1,@p2)",id,item.Product,item.Qty);
                s.Exec("insert into BIEN_DONG_KHO(ma_cua_hang,ma_san_pham,ma_ct_nhap,so_luong_thay_doi) values(@p0,@p1,@p2,@p3)",store,item.Product,line,item.Qty);
            }
            s.Exec("update PHIEU_NHAP set trang_thai='HOAN_TAT' where ma_phieu_nhap=@p0",id);
            return new(id,"Đã xác nhận phiếu nhập và tăng tồn.");
        }
        if(action=="snapshot"){
            long id=s.Insert("insert into PHIEU_KIEM(ma_cua_hang,ma_nguoi_lap) values(@p0,@p1)",store,a.Id);
            foreach(var item in items){
                long level=s.Number("select so_luong_ton from TON_KHO where ma_cua_hang=@p0 and ma_san_pham=@p1",store,item.Product);
                s.Exec("insert into CHI_TIET_KIEM(ma_phieu_kiem,ma_san_pham,ton_tai_moc,ton_du_kien) values(@p0,@p1,@p2,@p2)",id,item.Product,level);
            }
            return new(id,"Đã chốt mốc kiểm kho.");
        }
        var count=s.One("select * from PHIEU_KIEM where ma_phieu_kiem=@p0 and ma_cua_hang=@p1",i.Id,store);
        if(count.Str("trang_thai")=="HOAN_TAT")return new(i.Id,"Phiếu đã hoàn tất trước đó.");
        Rule.Check(count.Str("trang_thai")=="DANG_KIEM","Phiếu không còn mở.");
        var lines=s.Rows("select * from CHI_TIET_KIEM where ma_phieu_kiem=@p0",i.Id);
        if(i.Items==null && i.Product==0 && lines.Count==1)items=[new StockItem(lines[0].Num("ma_san_pham"),i.Qty,i.Reason)];
        var actual=items.ToDictionary(x=>x.Product);
        Rule.Check(actual.Count==lines.Count && lines.All(r=>actual.ContainsKey(r.Num("ma_san_pham"))),"Cần đếm đủ đúng các sản phẩm đã chốt mốc.");
        foreach(var line in lines) CountLine(s,store,line,actual[line.Num("ma_san_pham")]);
        s.Exec("update PHIEU_KIEM set trang_thai='HOAN_TAT',ngay_hoan_tat=@p1 where ma_phieu_kiem=@p0",i.Id,Clock.Now);
        s.Exec("""
            insert into BIEN_DONG_KHO(ma_cua_hang,ma_san_pham,ma_ct_kiem,so_luong_thay_doi)
            select @p1,ma_san_pham,ma_ct_kiem,chenh_lech from CHI_TIET_KIEM where ma_phieu_kiem=@p0 and chenh_lech<>0
            """,i.Id,store);
        return new(i.Id,"Đã hoàn tất kiểm kho.");
    }
    private static void CountLine(Session s,long store,Row line,StockItem item)
    {
        long pid=item.Product,lineId=line.Num("ma_ct_kiem");
        // Current ledger-backed balance includes *all* movements after the snapshot,
        // even movements sharing its millisecond timestamp.
        long expected=s.Number("select so_luong_ton from TON_KHO where ma_cua_hang=@p0 and ma_san_pham=@p1",store,pid);
        long available=s.Number("select "+InventoryService.Available+" from SAN_PHAM p where ma_san_pham=@p1",store,pid);
        Rule.Check(item.Qty>=0,"Số lượng thực đếm không thể âm.");
        long delta=item.Qty-expected;
        Rule.Check(available+delta>=0,"Không thể giảm dưới lượng đang giữ để thanh toán.");
        s.Exec("update CHI_TIET_KIEM set ton_du_kien=@p1,so_luong_thuc_te=@p2,chenh_lech=@p3,ly_do=@p4 where ma_ct_kiem=@p0",lineId,expected,item.Qty,delta,item.Reason);
    }
}
