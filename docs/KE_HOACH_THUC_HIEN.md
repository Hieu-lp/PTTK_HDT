# Trình tự tiếp nhận và kiểm tra

| Giai đoạn | Điểm kiểm tra |
|---|---|
| Tiếp nhận | Đọc solution, host, service, UI, bộ test, prompt và tài liệu; đối chiếu gói CSDL với ZIP, ghi hash hai DB. Không có Git nên không reset/checkout. |
| Vòng 1 | Build bản đã nhận; chạy lại ca, quét, giữ giá, thu tiền mặt, biên nhận và đối chiếu đóng ca. Thử bằng Edge trên DB mới từ SQL seed. |
| Vòng 2 | Kiểm tra yêu cầu cũ sau tải lại, trạng thái chờ/thất bại, giải phóng điểm, gửi lại hóa đơn. Thêm test ở lớp HTTP và giao diện. |
| Vòng 3 | Kiểm tra hai quầy tranh tồn cuối, hoàn tiền và biến động nguồn, nhập/kiểm nhiều dòng, báo cáo và xuất kế toán. Không giả lập đồng bộ giữa các DB chưa có hạn mức. |
| Bàn giao | Chạy hồi quy trên Release và kiểm lại hai hash. [Kết quả](KIEM_THU.md), [nghiệm thu từng UC](NGHIEM_THU_UC01_UC15.md). |
