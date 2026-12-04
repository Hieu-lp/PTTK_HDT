using System.Text.Json;
namespace Pos;

public static class Simulator
{
    public static string Status(string value)=>value switch{"success"=>"THANH_CONG","fail"=>"THAT_BAI","pending"=>"CHO_XAC_MINH",_=>throw new Rule("Kịch bản không hợp lệ.")};
}
public static class InvoiceAdapter
{
    // The local inbox represents the recipient; retries deliver the same document, not a new issue.
    public static Result Deliver(Database db, Actor actor, long store, long saleId)
    {
        var invoice=db.Run(s=>{
            SaleService.Find(s,actor,store,saleId,actor.Role=="THU_NGAN");
            return s.One("select * from HOA_DON_DIEN_TU where ma_giao_dich=@p0 and trang_thai='DA_PHAT_HANH'",saleId);
        });
        var folder=db.PathName+".invoices";
        Directory.CreateDirectory(folder);
        string filename=Path.Combine(folder,saleId+".json");
        string temp=filename+"."+Guid.NewGuid().ToString("N");
        try {
            File.WriteAllText(temp,JsonSerializer.Serialize(invoice));
            File.Move(temp,filename,true);
        } finally {File.Delete(temp);}
        return new(invoice.Num("ma_hoa_don"),"Hộp nhận mô phỏng đã nhận bản sao "+invoice.Str("so_hoa_don")+".");
    }
    public static Result Issue(Session s,Actor a,long store,Input i,bool lookup=false)
    {
        var sale=SaleService.Find(s,a,store,i.Id,a.Role=="THU_NGAN");
        Rule.Check(sale.Str("trang_thai") is "DA_THANH_TOAN" or "DA_HOAN_TRA","Chưa thanh toán thành công.");
        var old=s.Rows("select * from HOA_DON_DIEN_TU where ma_giao_dich=@p0",i.Id).FirstOrDefault();
        if(old?.Str("trang_thai")=="DA_PHAT_HANH")
            return new(old.Num("ma_hoa_don"),"Hóa đơn "+old.Str("so_hoa_don")+" đã phát hành, không lập lại.");
        if(lookup)Rule.Check(old?.Str("trang_thai")=="CHO_XAC_MINH" && old.Str("ma_yeu_cau")==i.Key,"Không tìm thấy yêu cầu hóa đơn đang chờ theo mã này.");
        if(!lookup && old?.Str("trang_thai")=="CHO_XAC_MINH")
            return new(old.Num("ma_hoa_don"),"Yêu cầu đang chờ xác minh. Hãy tra cứu theo mã cũ.");
        string state=Simulator.Status(i.Outcome);
        if(state=="THANH_CONG")state="DA_PHAT_HANH";
        long id=old?.Num("ma_hoa_don")??s.Insert("""
            insert into HOA_DON_DIEN_TU(ma_giao_dich,ma_yeu_cau,thong_tin_nguoi_mua) values(@p0,@p1,@p2)
            """,i.Id,"hd:"+i.Id,Input.Required(i.Buyer));
        s.Exec("update HOA_DON_DIEN_TU set trang_thai=@p1,so_hoa_don=@p2,ngay_phat_hanh=@p3,ma_loi=@p4 where ma_hoa_don=@p0",id,state,state=="DA_PHAT_HANH"?"HD-DEMO-"+id:null,state=="DA_PHAT_HANH"?Clock.Now:null,state=="THAT_BAI"?"MO_PHONG_TU_CHOI":null);
        return new(id,state=="DA_PHAT_HANH"?"Đã phát hành hóa đơn mô phỏng.":state=="THAT_BAI"?"Phát hành thất bại; giao dịch bán vẫn giữ nguyên.":"Hóa đơn đang chờ xác minh.");
    }
}
public sealed class AccountingAdapter(Database db)
{
    private string FileName(long store,long shift)=>Path.Combine(db.PathName+".accounting",$"{store}-{shift}.json");
    public bool Sent(long store,long shift)=>File.Exists(FileName(store,shift));
    public Result Send(Actor a,long store,long id)
    {
        var payload=db.Run(s=>{
            var shift=ShiftService.Get(s,store,id);
            Rule.Check(a.Role!="THU_NGAN" || shift.Num("ma_thu_ngan")==a.Id,"Ca thuộc thu ngân khác.");
            Rule.Check(shift.Str("trang_thai")=="DA_DONG","Chỉ xuất ca đã đóng.");
            return new {ma_cua_hang=store, ma_ca=id,thoi_diem=Clock.Now, trang_thai="DA_GUI", doanh_thu=s.Rows("""
                select phuong_thuc,sum(so_tien) doanh_so from THANH_TOAN join GIAO_DICH using(ma_giao_dich)
                where ma_ca=@p0 and THANH_TOAN.trang_thai='THANH_CONG' group by phuong_thuc
                """,id), tong_hoan=s.Number("""
                select coalesce(sum(so_tien),0) from HOAN_TIEN join PHIEU_TRA using(ma_phieu_tra)
                where ma_ca=@p0 and HOAN_TIEN.trang_thai='THANH_CONG'
                """,id)};
        });
        string file=FileName(store,id);
        if(!File.Exists(file)){
            Directory.CreateDirectory(Path.GetDirectoryName(file)!);
            string temp=file+"."+Guid.NewGuid().ToString("N");
            try{File.WriteAllText(temp,JsonSerializer.Serialize(payload));File.Move(temp,file);}
            catch(IOException) when(File.Exists(file)){}
            finally{File.Delete(temp);}
        }
        return new(id,"Kế toán mô phỏng đã nhận tổng hợp ca.");
    }
}
