# Giới hạn và quyết định

- **Mô hình chạy:** nhiều quầy có thể dùng chung host và cùng nguồn tồn; khi hai host có hai DB độc lập, không có điều phối hạn mức hoặc đồng bộ. Xem [sơ đồ dự kiến](../_reference/23-tuan-tu-dong-bo-ngoai-tuyen.puml). Không mở rộng schema hoặc đánh dấu phần này đạt.
- **Đồng và điểm:** VND nguyên, tỷ lệ KM theo basis points. Một payment thành công/đơn, không chia phương thức, không thu đơn 0đ. Một lệnh giữ điểm/đơn theo unique index: sau khi giải phóng, không tái sử dụng lệnh; nếu cần đổi điểm lần nữa lập giỏ mới. Tỷ lệ và cách phân bổ hoàn của demo không phải chính sách kế toán thật.
- **Lịch sử:** không sửa hóa đơn bán hay tồn đã chốt; trả hàng theo dòng nguồn, giữ tiền hoàn trong tổng còn lại. Chưa có quyết định nghiệp vụ thu hồi điểm sau trả hàng. Không thêm cột email/ngày sinh vào bảng thành viên để khớp hình minh họa.
- **Tích hợp và kiểm thử:** file nhận mô phỏng không phải xác nhận của nhà cung cấp hóa đơn, kế toán hoặc ngân hàng. Kiểm thử Edge chặn URL ngoài và dùng nhập liệu bàn phím, không thử thiết bị đọc thẻ/máy quét vật lý. Chi tiết phần [đã kiểm chứng](KIEM_THU.md).
