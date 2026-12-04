using System.Security.Cryptography;
using System.Text;
namespace Pos;
public static class ReturnService
{
    public static Result Execute(Session s,Actor a,long store,Input i,string action)
    {
        if(action=="return"){
            ShiftService.OwnOpen(s,a,store,i.Shift);
            var sale=SaleService.Find(s,a,store,i.Id,false);
            Rule.Check(sale.Str("trang_thai") is "DA_THANH_TOAN" or "DA_HOAN_TRA","Chỉ trả hàng sau thanh toán.");
            ulong hash=BitConverter.ToUInt64(SHA256.HashData(Encoding.UTF8.GetBytes("return:"+Input.Required(i.Key))),0);
            long id=(long)(hash%4503599627370495UL)+1;
            var old=s.Rows("select r.*,d.* from PHIEU_TRA r join CHI_TIET_TRA d using(ma_phieu_tra) where ma_phieu_tra=@p0",id).FirstOrDefault();
            if(old!=null){
                Rule.Check(old.Num("ma_giao_dich")==i.Id && old.Num("ma_ca")==i.Shift && old.Num("ma_ct_ban")==i.Line && old.Num("so_luong_tra")==i.Qty && old.Str("tinh_trang_hang")==i.Kind,"Mã yêu cầu trả đã dùng.");
                return new(id,"Phiếu trả đã được lập.");
            }
            var line=s.One("select * from CHI_TIET_BAN where ma_giao_dich=@p0 and ma_ct_ban=@p1",i.Id,i.Line);
            long returned=s.Number("select coalesce(sum(d.so_luong_tra),0) from CHI_TIET_TRA d join PHIEU_TRA r using(ma_phieu_tra) where ma_ct_ban=@p0 and trang_thai_phieu<>'TU_CHOI'",i.Line);
            Rule.Check(i.Qty>0 && i.Qty<=line.Num("so_luong")-returned,"Số lượng trả vượt số đã mua.");
            long before=s.Number("select coalesce(sum(thanh_tien),0) from CHI_TIET_BAN where ma_giao_dich=@p0 and ma_ct_ban<@p1",i.Id,i.Line);
            long subtotal=sale.Num("tong_tam_tinh"),due=sale.Num("tong_phai_tra");
            long Allocate(long gross)=>(long)decimal.Floor((decimal)gross*due/subtotal);
            long netLine=Allocate(before+line.Num("thanh_tien"))-Allocate(before);
            // Allocate cumulative VND; existing non-rejected requests consume both money and quantity.
            long claimed=s.Number("select coalesce(sum(d.thanh_tien_hoan),0) from CHI_TIET_TRA d join PHIEU_TRA r using(ma_phieu_tra) where ma_ct_ban=@p0 and trang_thai_phieu<>'TU_CHOI'",i.Line);
            long remainingQty=line.Num("so_luong")-returned;
            long amount=(long)decimal.Floor((decimal)(netLine-claimed)*i.Qty/remainingQty);
            Rule.Check(amount>0,"Chưa có chính sách hoàn cho dòng có giá trị phân bổ bằng 0.");
            s.Exec("insert into PHIEU_TRA(ma_phieu_tra,ma_giao_dich,ma_ca,ly_do_tra,tong_tien_de_nghi) values(@p0,@p1,@p2,@p3,@p4)",id,i.Id,i.Shift,Input.Required(i.Reason),amount);
            s.Exec("insert into CHI_TIET_TRA(ma_phieu_tra,ma_ct_ban,so_luong_tra,tinh_trang_hang,thanh_tien_hoan) values(@p0,@p1,@p2,@p3,@p4)",id,i.Line,i.Qty,i.Kind,amount);
            return new(id,"Đã lập phiếu chờ duyệt.");
        }
        var slip=s.One("""
            select r.*,c.ma_thu_ngan,c.trang_thai ca_state from PHIEU_TRA r join CA_BAN_HANG c using(ma_ca)
            join MAY_POS m using(ma_may_pos) where r.ma_phieu_tra=@p0 and m.ma_cua_hang=@p1
            """,i.Id,store);
        string state=slip.Str("trang_thai_phieu");
        if(action=="reviewReturn"){
            a.Manager();Rule.Check(state=="CHO_DUYET" && i.Status is "approve" or "reject","Phiếu không chờ duyệt hoặc quyết định không hợp lệ.");
            s.Exec("update PHIEU_TRA set ma_nguoi_duyet=@p1,trang_thai_phieu=@p2 where ma_phieu_tra=@p0",i.Id,a.Id,i.Status=="approve"?"DA_DUYET":"TU_CHOI");
            return new(i.Id,"Đã ghi quyết định duyệt phiếu trả.");
        }
        if(a.Role=="THU_NGAN")Rule.Check(slip.Num("ma_thu_ngan")==a.Id,"Phiếu thuộc ca khác.");
        if(state=="DA_HOAN_TIEN")return new(i.Id,"Phiếu đã hoàn tiền, không hoàn thêm.");
        Rule.Check(state=="DA_DUYET" && slip.Str("ca_state")=="DANG_MO","Cần phiếu đã duyệt và ca chưa đóng.");
        string key=Input.Required(i.Key);
        var prior=s.Rows("select * from HOAN_TIEN where ma_yeu_cau=@p0",key).FirstOrDefault();
        if(prior!=null){
            Rule.Check(prior.Num("ma_phieu_tra")==i.Id,"Mã hoàn thuộc phiếu khác.");
            if(prior.Str("trang_thai")=="THAT_BAI")return new(i.Id,"Yêu cầu cũ đã thất bại.");
            if(action!="reconcileRefund")return new(i.Id,"Yêu cầu cũ đang chờ xác minh. Chưa hoàn tiền hoặc nhập kho.");
        }
        Rule.Check(action!="reconcileRefund" || prior!=null,"Không tìm thấy mã hoàn tiền cần đối soát.");
        var method=s.One("select phuong_thuc from THANH_TOAN where ma_giao_dich=@p0 and trang_thai='THANH_CONG'",slip.Num("ma_giao_dich")).Str("phuong_thuc");
        string outcome=Simulator.Status(i.Outcome);
        string? now=outcome=="THANH_CONG"?Clock.Now:null;
        if(prior==null){
            Rule.Check(s.Number("select count(*) from HOAN_TIEN where ma_phieu_tra=@p0 and trang_thai in ('CHO_XU_LY','CHO_XAC_MINH')",i.Id)==0,"Tra mã hoàn cũ trước khi thử lại.");
            s.Exec("""
                insert into HOAN_TIEN(ma_phieu_tra,ma_yeu_cau,ma_tham_chieu_cong,phuong_thuc,so_tien,trang_thai,ngay_hoan_tat)
                values(@p0,@p1,@p2,@p3,@p4,@p5,@p6)
                """,i.Id,key,"HT:"+key,method,slip.Num("tong_tien_de_nghi"),outcome,now);
        }else s.Exec("update HOAN_TIEN set trang_thai=@p1,ngay_hoan_tat=@p2 where ma_yeu_cau=@p0",key,outcome,now);
        if(now==null)return new(i.Id,outcome=="THAT_BAI"?"Hoàn thất bại; chưa nhập lại kho.":"Chờ đối soát hoàn tiền theo mã cũ.");
        s.Exec("update PHIEU_TRA set trang_thai_phieu='DA_HOAN_TIEN' where ma_phieu_tra=@p0",i.Id);
        s.Exec("""
            insert into BIEN_DONG_KHO(ma_cua_hang,ma_san_pham,ma_ct_tra,so_luong_thay_doi)
            select @p1,b.ma_san_pham,d.ma_ct_tra,d.so_luong_tra from CHI_TIET_TRA d join CHI_TIET_BAN b using(ma_ct_ban)
            where d.ma_phieu_tra=@p0 and tinh_trang_hang='BAN_DUOC'
            """,i.Id,store);
        long saleId=slip.Num("ma_giao_dich");
        if(s.Number("select sum(so_luong) from CHI_TIET_BAN where ma_giao_dich=@p0",saleId)==s.Number("select sum(so_luong_tra) from CHI_TIET_TRA join PHIEU_TRA using(ma_phieu_tra) where ma_giao_dich=@p0 and trang_thai_phieu='DA_HOAN_TIEN'",saleId))
            s.Exec("update GIAO_DICH set trang_thai='DA_HOAN_TRA' where ma_giao_dich=@p0",saleId);
        return new(i.Id,"Đã hoàn tiền và ghi nhận hàng đủ điều kiện nhập lại.");
    }
}
