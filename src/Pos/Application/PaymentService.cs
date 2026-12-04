namespace Pos;

// The local gateway is deterministic: the persisted simulation ticket holds its scenario.
// A lookup can be repeated after process restart; no bank/network call occurs.
public abstract record Payment
{
    public abstract string Authorize(long due,long received,string outcome);
    protected static string Scenario(string outcome)=>outcome switch{
        "success"=>"THANH_CONG","pending"=>"CHO_XAC_MINH","fail"=>"THAT_BAI",_=>throw new Rule("Kịch bản mô phỏng không hợp lệ.")};
    public static Payment Create(string method)=>method switch{
        "TIEN_MAT"=>new Cash(),"THE"=>new Card(),"QR"=>new Qr(),_=>throw new Rule("Phương thức không hợp lệ.")};
    sealed record Cash:Payment{
        public override string Authorize(long due,long received,string outcome){
            Rule.Check(received>=due,"Tiền khách đưa chưa đủ.");return "THANH_CONG";
        }
    }
    sealed record Card:Payment{public override string Authorize(long due,long received,string outcome)=>Scenario(outcome);}
    sealed record Qr:Payment{public override string Authorize(long due,long received,string outcome)=>Scenario(outcome);}
}
public sealed class PaymentService(Database db)
{
    public Row Ticket(Actor a,long store,Input i,bool lookup)
    {
        var key=Input.Required(i.Key);
        return db.Run(s=>{
            var sale=SaleService.Find(s,a,store,i.Id);
            var prior=s.Rows("select * from THANH_TOAN where ma_yeu_cau=@p0",key).SingleOrDefault();
            if(prior!=null){
                Rule.Check(prior.Num("ma_giao_dich")==i.Id,"Mã yêu cầu thuộc giao dịch khác.");
                if(!lookup)Rule.Check(prior.Str("phuong_thuc")==i.Method,"Mã yêu cầu đã dùng với phương thức khác.");
                if(!lookup && i.Method=="TIEN_MAT")Rule.Check(prior.Num("tien_khach_dua")==i.Money,"Mã yêu cầu cũ có số tiền khách đưa khác.");
                return prior;
            }
            Rule.Check(!lookup,"Không tìm thấy mã thanh toán để đối soát.");
            Rule.Check(sale.Str("trang_thai")=="CHO_THANH_TOAN" && sale.Str("ca_state")=="DANG_MO","Không thể tạo yêu cầu thanh toán mới.");
            long due=sale.Num("tong_phai_tra");
            Rule.Check(due>0,"Không thanh toán đơn 0 đồng.");
            bool cash=i.Method=="TIEN_MAT";
            if(cash)Rule.Check(i.Money>=due,"Tiền khách đưa chưa đủ.");
            Rule.Check(i.Outcome is "success" or "fail" or "pending","Kịch bản không hợp lệ.");
            s.Exec("""
                insert into THANH_TOAN(ma_giao_dich,ma_yeu_cau,ma_tham_chieu_cong,phuong_thuc,so_tien,tien_khach_dua,tien_thoi,trang_thai)
                values(@p0,@p1,@p2,@p3,@p4,@p5,@p6,'CHO_XU_LY')
                """,i.Id,key,cash?null:"SIM:"+i.Outcome+":"+key,i.Method,due,cash?i.Money:null,cash?i.Money-due:null);
            s.Exec("update GIAO_DICH set trang_thai='CHO_XAC_MINH' where ma_giao_dich=@p0",i.Id);
            return s.One("select * from THANH_TOAN where ma_yeu_cau=@p0",key);
        },true);
    }

    public static string Verify(Row ticket,bool lookup,string lookupScenario)
    {
        string scenario=ticket.Str("ma_tham_chieu_cong").Split(':').ElementAtOrDefault(1)??"success";
        return Payment.Create(ticket.Str("phuong_thuc")).Authorize(ticket.Num("so_tien"),ticket.Num("tien_khach_dua"),lookup && scenario=="pending"?lookupScenario:scenario);
    }
    public static Result Response(long id,string status)=>new(id,status switch{
        "THANH_CONG"=>"Đã thanh toán. Biên nhận sẵn sàng.",
        "THAT_BAI"=>"Thanh toán thất bại. Đã nhả tồn và điểm giữ; hãy kiểm tra và chốt lại giỏ trước khi thử lại.",
        _=>"Chưa rõ kết quả. Tra cứu mã cũ, không thu lại tiền."});
}
