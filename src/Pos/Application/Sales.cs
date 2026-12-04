namespace Pos;
public static class InventoryService
{
    public const string Available = """
        coalesce((select so_luong_ton from TON_KHO where ma_san_pham=p.ma_san_pham and ma_cua_hang=@p0),0)-
        coalesce((select sum(b.so_luong) from CHI_TIET_BAN b join GIAO_DICH g using(ma_giao_dich)
          join CA_BAN_HANG c using(ma_ca) join MAY_POS m using(ma_may_pos)
          where m.ma_cua_hang=@p0 and b.ma_san_pham=p.ma_san_pham and g.trang_thai in ('CHO_THANH_TOAN','CHO_XAC_MINH')),0)
        """;
    public static void Sell(Session s,long sale,long store)=>s.Exec("""
        insert into BIEN_DONG_KHO(ma_cua_hang,ma_san_pham,ma_ct_ban,so_luong_thay_doi)
        select @p0,ma_san_pham,ma_ct_ban,-so_luong from CHI_TIET_BAN where ma_giao_dich=@p1
        """,store,sale);
}
interface IDiscount { long Apply(long amount,long rate); }
sealed class Percentage:IDiscount {public long Apply(long amount,long rate)=>(long)decimal.Floor((decimal)amount*rate/10000);}
sealed class FixedAmount:IDiscount {public long Apply(long amount,long rate)=>Math.Min(amount,rate);}
public static class PromotionService
{
    public static void Price(Session s,long sale)
    {
        long subtotal=s.Number("select coalesce(sum(thanh_tien),0) from CHI_TIET_BAN where ma_giao_dich=@p0",sale);
        var offers=s.Rows("""
            select k.*,sum(b.thanh_tien) eligible from KHUYEN_MAI k join CHI_TIET_BAN b on b.ma_giao_dich=@p0
            where k.trang_thai='HOAT_DONG' and @p1 >= k.ngay_bat_dau and @p1 < k.ngay_ket_thuc
            and (k.ap_dung_toan_bo=1 or exists(select 1 from KM_SAN_PHAM m where m.ma_khuyen_mai=k.ma_khuyen_mai and m.ma_san_pham=b.ma_san_pham))
            group by k.ma_khuyen_mai order by k.ma_khuyen_mai
            """,sale,Clock.Now);
        long best=0,winner=0;
        foreach(var offer in offers)
        {
            IDiscount strategy=offer.Str("loai_giam")=="PHAN_TRAM"?new Percentage():new FixedAmount();
            long value=strategy.Apply(offer.Num("eligible"),offer.Num("muc_giam"));
            if(value>best){best=value;winner=offer.Num("ma_khuyen_mai");}
        }
        s.Exec("delete from UU_DAI_AP_DUNG where ma_giao_dich=@p0",sale);
        if(best>0)s.Exec("insert into UU_DAI_AP_DUNG(ma_giao_dich,ma_khuyen_mai,so_tien_giam) values(@p0,@p1,@p2)",sale,winner,best);
        s.Exec("update GIAO_DICH set tong_tam_tinh=@p1,tong_giam_gia=@p2,giam_quy_doi_diem=0,tong_phai_tra=@p1-@p2 where ma_giao_dich=@p0",sale,subtotal,best);
    }
}
public static class MemberPointService
{
    public static void Reserve(Session s,Input i)
    {
        Rule.Check(i.Points>=0 && (i.Points==0 || i.Member>0),"Chọn thành viên và nhập số điểm hợp lệ.");
        if(i.Points>0) Rule.Check(s.Number("select count(*) from GIAO_DICH_DIEM where ma_giao_dich=@p0 and loai_but_toan='GIU'",i.Id)==0,
            "Lệnh giữ điểm cũ đã giải phóng. Chốt lại không dùng điểm hoặc hủy và lập giao dịch mới để đổi điểm.");
        if(i.Member>0)s.One("select 1 from THANH_VIEN where ma_thanh_vien=@p0 and trang_thai='HOAT_DONG'",i.Member);
        long value=checked(i.Points*100);
        Rule.Check(s.Number("select tong_phai_tra from GIAO_DICH where ma_giao_dich=@p0",i.Id)>value,"Tổng phải trả sau giảm phải lớn hơn 0 đồng.");
        s.Exec("update GIAO_DICH set ma_thanh_vien=nullif(@p1,0),giam_quy_doi_diem=@p2,tong_phai_tra=tong_phai_tra-@p2 where ma_giao_dich=@p0",i.Id,i.Member,value);
        if(i.Points>0)s.Exec("""
            insert into GIAO_DICH_DIEM(ma_thanh_vien,ma_giao_dich,ma_yeu_cau,loai_but_toan,so_diem,gia_tri_quy_doi,trang_thai)
            values(@p0,@p1,@p2,'GIU',@p3,@p4,'DANG_GIU')
            """,i.Member,i.Id,"giu:"+i.Id,i.Points,value);
    }
    public static void Release(Session s,long id)
    {
        s.Exec("update GIAO_DICH_DIEM set trang_thai='DA_GIAI_PHONG',ngay_cap_nhat=@p1 where ma_giao_dich=@p0 and trang_thai='DANG_GIU'",id,Clock.Now);
        s.Exec("update GIAO_DICH set tong_phai_tra=tong_phai_tra+giam_quy_doi_diem,giam_quy_doi_diem=0 where ma_giao_dich=@p0",id);
    }
    public static void Complete(Session s,Row sale)
    {
        var id=sale.Num("ma_giao_dich");
        s.Exec("""
            insert into GIAO_DICH_DIEM(ma_thanh_vien,ma_giao_dich,ma_yeu_cau,loai_but_toan,so_diem,gia_tri_quy_doi,trang_thai)
            select ma_thanh_vien,ma_giao_dich,'doi:'||ma_giao_dich,'DOI',so_diem,gia_tri_quy_doi,'HOAN_TAT'
            from GIAO_DICH_DIEM where ma_giao_dich=@p0 and trang_thai='DANG_GIU'
            """,id);
        s.Exec("update GIAO_DICH_DIEM set trang_thai='DA_SU_DUNG',ngay_cap_nhat=@p1 where ma_giao_dich=@p0 and trang_thai='DANG_GIU'",id,Clock.Now);
        long earned=sale.Num("tong_phai_tra")/10000;
        if(earned>0 && sale.Num("ma_thanh_vien")>0)s.Exec("""
            insert into GIAO_DICH_DIEM(ma_thanh_vien,ma_giao_dich,ma_yeu_cau,loai_but_toan,so_diem,trang_thai)
            values(@p0,@p1,@p2,'TICH',@p3,'HOAN_TAT')
            """,sale.Num("ma_thanh_vien"),id,"tich:"+id,earned);
    }
}

public static class SaleService
{
    public static Row Find(Session s,Actor a,long store,long id,bool own=true)
    {
        var sale=s.One("""
            select g.*,c.ma_thu_ngan,c.trang_thai ca_state from GIAO_DICH g join CA_BAN_HANG c using(ma_ca)
            join MAY_POS m using(ma_may_pos) where g.ma_giao_dich=@p0 and m.ma_cua_hang=@p1
            """,id,store);
        if(own){a.Cashier(); Rule.Check(sale.Num("ma_thu_ngan")==a.Id,"Giao dịch thuộc thu ngân khác.");}
        return sale;
    }
    public static Result MakeNewSale(Session s,Actor a,long store,long shift)
    {
        ShiftService.OwnOpen(s,a,store,shift);
        long existing=s.Number("select ma_giao_dich from GIAO_DICH where ma_ca=@p0 and trang_thai in ('DANG_TAO','CHO_THANH_TOAN','CHO_XAC_MINH') order by ma_giao_dich desc limit 1",shift);
        if(existing!=0)return new(existing,"Đã mở lại giỏ đang xử lý.");
        return new(s.Insert("insert into GIAO_DICH(ma_ca) values(@p0)",shift),"Đã mở giỏ hàng.");
    }
    public static Result Edit(Session s,Actor a,long store,Input i,string action)
    {
        var sale=Find(s,a,store,i.Id);
        string state=sale.Str("trang_thai");
        Rule.Check(sale.Str("ca_state")=="DANG_MO","Ca không còn mở.");
        if(action=="cancel"){
            Rule.Check(state is "DANG_TAO" or "CHO_THANH_TOAN","Không thể hủy giao dịch đã thu tiền hoặc đang xác minh.");
            MemberPointService.Release(s,i.Id);
            s.Exec("update GIAO_DICH set trang_thai='DA_HUY' where ma_giao_dich=@p0",i.Id);
            return new(i.Id,"Đã hủy giao dịch.");
        }
        Rule.Check(state=="DANG_TAO","Giỏ đã chốt, không thể sửa.");
        if(action=="checkout"){
            PromotionService.Price(s,i.Id);
            MemberPointService.Reserve(s,i);
            s.Exec("update GIAO_DICH set trang_thai='CHO_THANH_TOAN' where ma_giao_dich=@p0",i.Id);
            return new(i.Id,"Đã giữ tồn, sẵn sàng thanh toán.");
        }
        var product=s.One("select p.*,"+InventoryService.Available+" kha_dung from SAN_PHAM p where "+(action=="scan"?"ma_vach=@p1":"ma_san_pham=@p1"),store,action=="scan"?(object)i.Barcode:i.Product);
        long pid=product.Num("ma_san_pham");
        long qty=action=="scan"?checked(i.Qty+s.Number("select so_luong from CHI_TIET_BAN where ma_giao_dich=@p0 and ma_san_pham=@p1",i.Id,pid)):i.Qty;
        Rule.Check(i.Qty>=0 && (action!="scan" || i.Qty>0),"Số lượng không hợp lệ.");
        if(qty==0)s.Exec("delete from CHI_TIET_BAN where ma_giao_dich=@p0 and ma_san_pham=@p1",i.Id,pid);
        else {
            Rule.Check(product.Str("trang_thai_ban")=="DANG_BAN" && qty<=product.Num("kha_dung"),"Hàng ngừng bán hoặc không đủ tồn khả dụng.");
            s.Exec("""
                insert into CHI_TIET_BAN(ma_giao_dich,ma_san_pham,so_luong,don_gia_luc_ban,thanh_tien)
                values(@p0,@p1,@p2,@p3,@p2*@p3) on conflict(ma_giao_dich,ma_san_pham)
                do update set so_luong=@p2,thanh_tien=@p2*don_gia_luc_ban
                """,i.Id,pid,qty,product.Num("gia_ban"));
        }
        PromotionService.Price(s,i.Id);
        return new(i.Id,"Đã cập nhật giỏ hàng.");
    }
    public static void FinalizePayment(Session s,Row sale,long store)
    {
        long id=sale.Num("ma_giao_dich");
        s.Exec("update GIAO_DICH set trang_thai='DA_THANH_TOAN',ngay_thanh_toan=@p1 where ma_giao_dich=@p0",id,Clock.Now);
        InventoryService.Sell(s,id,store);
        MemberPointService.Complete(s,sale);
    }
    public static Result MakePayment(Database db,Actor actor,long store,Input input,bool lookup)
    {
        Row ticket=new PaymentService(db).Ticket(actor,store,input,lookup);
        string prior=ticket.Str("trang_thai");
        if(prior is "THANH_CONG" or "THAT_BAI" || (!lookup && prior=="CHO_XAC_MINH"))
            return PaymentService.Response(input.Id,prior);
        string outcome=PaymentService.Verify(ticket,lookup,input.Outcome);
        return db.Run(s=>{
            Row sale=Find(s,actor,store,input.Id);
            long payment=ticket.Num("ma_thanh_toan");
            string current=s.One("select trang_thai from THANH_TOAN where ma_thanh_toan=@p0",payment).Str("trang_thai");
            if(current is "THANH_CONG" or "THAT_BAI")return PaymentService.Response(input.Id,current);
            s.Exec("update THANH_TOAN set trang_thai=@p1,ngay_xac_nhan=@p2 where ma_thanh_toan=@p0",payment,outcome,outcome=="CHO_XAC_MINH"?null:Clock.Now);
            if(outcome=="THANH_CONG") FinalizePayment(s,sale,store);
            if(outcome=="THAT_BAI"){
                MemberPointService.Release(s,input.Id);
                s.Exec("update GIAO_DICH set trang_thai='DANG_TAO' where ma_giao_dich=@p0",input.Id);
            }
            return PaymentService.Response(input.Id,outcome);
        },true);
    }
}
