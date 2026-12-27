# Nguyên tắc dự án iPhone DeX

## Nguyên tắc cốt lõi

### I. Mỗi thay đổi một commit (bắt buộc, từ AGENTS.md)
Mỗi thay đổi có đúng một commit git tương ứng, để theo dõi và khôi phục được.

### II. Test đi cùng thay đổi (bắt buộc, từ AGENTS.md)
Mỗi thay đổi phải viết hoặc cập nhật test liên quan. Chỉ giao cho người dùng khi mọi test đều đạt.
Phần chỉ kiểm tra được trên thiết bị thật phải nằm trong danh sách kiểm tra tay và báo rõ là chưa test tự động.

### III. Giải pháp nhỏ nhất mà đủ (Ponytail)
Ưu tiên API có sẵn của iOS. Không thêm thư viện ngoài, lớp trừu tượng, tùy chọn hay code "để dành" khi chưa có yêu cầu.
Không cắt: kiểm tra dữ liệu từ trang web, xử lý lỗi chống mất dữ liệu, bảo mật, trợ năng.

### IV. Chứng minh rủi ro trước
Giai đoạn 0 phải đạt trên iPhone 15 thật trước khi làm các giai đoạn sau.

### V. Riêng tư
Không thu thập dữ liệu, không ghi log phím gõ hay địa chỉ trang.
Repo là public: không commit Apple ID, chứng chỉ, file ký hay dữ liệu cá nhân.

## Ràng buộc kỹ thuật

- iPhone, iOS 27 trở lên, Swift, chỉ dùng API công khai.
- Người phát triển không có Mac: mọi build và test iOS chạy trên GitHub Actions.

## Quy trình

- Đồ thị `graphify-out/` được hỏi trước khi tìm file, và cập nhật sau mỗi đợt ghép code.
- Mỗi agent chỉ sửa file thuộc phần của mình. Sửa giao diện chung phải qua agent điều phối.
- Đẩy lên GitHub chỉ khi người dùng đồng ý.

## Quản trị

`AGENTS.md` là nguồn gốc của nguyên tắc I và II; nếu mâu thuẫn thì `AGENTS.md` thắng.
Sửa tài liệu này cần người dùng đồng ý và tăng số phiên bản.

**Version**: 1.0.0 | **Ratified**: 2026-12-27 | **Last Amended**: 2026-12-27
