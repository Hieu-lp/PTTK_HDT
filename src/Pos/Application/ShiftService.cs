namespace Pos;
public static class ShiftService
{
    public static Row Get(Session s,long store,long id)=>s.One("select c.* from CA_BAN_HANG c join MAY_POS m using(ma_may_pos) where m.ma_cua_hang=@p0 and c.ma_ca=@p1",store,id);
    public static void OwnOpen(Session s,Actor a,long store,long shift)
    {
        a.Cashier();
        var r=Get(s,store,shift);
        Rule.Check(r.Num("ma_thu_ngan")==a.Id && r.Str("trang_thai")=="DANG_MO","Cần ca đang mở của thu ngân.");
    }
    public static long Expected(Session s,long shift)=>s.Number("""
        select tien_dau_ca + coalesce((select sum(t.so_tien) from THANH_TOAN t join GIAO_DICH g using(ma_giao_dich)
          where g.ma_ca=c.ma_ca and t.trang_thai='THANH_CONG' and t.phuong_thuc='TIEN_MAT'),0)
        - coalesce((select sum(h.so_tien) from HOAN_TIEN h join PHIEU_TRA r using(ma_phieu_tra)
          where r.ma_ca=c.ma_ca and h.trang_thai='THANH_CONG' and h.phuong_thuc='TIEN_MAT'),0)
        from CA_BAN_HANG c where ma_ca=@p0
        """,shift);
    public static Result Change(Session s,Actor a,long store,Input i,string action)
    {
        if(action=="open"){
            a.Cashier();
            s.One("select 1 from MAY_POS where ma_may_pos=@p0 and ma_cua_hang=@p1",i.Pos,store);
            return new(s.Insert("insert into CA_BAN_HANG(ma_may_pos,ma_thu_ngan,tien_dau_ca,tien_mat_du_kien) values(@p0,@p1,@p2,@p2)",i.Pos,a.Id,i.Money),"Đã mở ca.");
        }
        var ca=Get(s,store,i.Id);
        if(action=="reviewShift"){
            a.Manager(); Rule.Check(ca.Str("trang_thai")=="CHO_DUYET_CHENH_LECH","Ca không chờ duyệt.");
            Rule.Check(i.Status is "approve" or "reject","Chọn duyệt hoặc kiểm đếm lại.");
            if(i.Status=="reject")
                s.Exec("update CA_BAN_HANG set trang_thai='DANG_MO',ma_nguoi_duyet=@p1,thoi_gian_dong=null where ma_ca=@p0",i.Id,a.Id);
            else s.Exec("update CA_BAN_HANG set trang_thai='DA_DONG',ma_nguoi_duyet=@p1,thoi_gian_dong=@p2 where ma_ca=@p0",i.Id,a.Id,Clock.Now);
            return new(i.Id,i.Status=="approve"?"Đã duyệt và đóng ca.":"Đã trả lại ca để đếm lại.");
        }
        OwnOpen(s,a,store,i.Id);
        Rule.Check(s.Number("select count(*) from GIAO_DICH where ma_ca=@p0 and trang_thai in ('DANG_TAO','CHO_THANH_TOAN','CHO_XAC_MINH')",i.Id)==0,"Hãy xử lý hoặc hủy giỏ đang mở và đối soát thanh toán trước khi đóng ca.");
        Rule.Check(s.Number("select count(*) from PHIEU_TRA where ma_ca=@p0 and trang_thai_phieu in ('CHO_DUYET','DA_DUYET')",i.Id)==0,"Còn phiếu trả chưa xử lý.");
        long expected=Expected(s,i.Id),diff=i.Money-expected;
        Rule.Check(diff==0 || !string.IsNullOrWhiteSpace(i.Reason),"Cần lý do chênh lệch.");
        s.Exec("""
            update CA_BAN_HANG set tien_mat_du_kien=@p1,tien_mat_thuc_te=@p2,tien_chenh_lech=@p3,ly_do_chenh_lech=@p4,
            trang_thai=@p5,thoi_gian_dong=@p6,ma_nguoi_duyet=null where ma_ca=@p0
            """,i.Id,expected,i.Money,diff,i.Reason,diff==0?"DA_DONG":"CHO_DUYET_CHENH_LECH",diff==0?Clock.Now:null);
        return new(i.Id,diff==0?"Đã đóng ca.":"Đã gửi chênh lệch cho quản lý duyệt.");
    }
}
