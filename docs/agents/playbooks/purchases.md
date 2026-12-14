# Mua trong app và giới hạn bản miễn phí (US-42)

Mô hình giá là câu hỏi mở trong `docs/backlog.md` (mua một lần, freemium hay giới hạn số bài mỗi tháng). Chỉ làm khi chủ dự án đã chốt mô hình và mở phạm vi đó.

1. Xác nhận với chủ dự án: application id, bundle id, mã sản phẩm trên hai store, giá, mô hình bán và thư viện: `in_app_purchase` hay RevenueCat `purchases_flutter`. Không tự tạo tài khoản hay sản phẩm.
2. Làm đúng mô hình đã chốt. Không thêm thuê bao hay dùng thử vì một ví dụ trong skill gợi ý. Mockup và AC quyết định giao diện; không dùng paywall dựng sẵn.
3. Một lớp quyền duy nhất trong `lib/core/purchases/` (provider Riverpod) trả lời "đã mở gói trả phí chưa" và "còn được làm X không". Màn hình không gọi SDK trực tiếp.
4. Giá và đơn vị tiền lấy từ store. Chỉ khoá công khai nằm trong app; khoá bí mật, keystore và tệp ký không vào git.
5. Giới hạn bản miễn phí (theo AC đã chốt, ví dụ số bài nghe, gói giọng Chuẩn, xuất MP3) kiểm tra được mà không cần store. Làm và test phần này trước, tách khỏi phần mua thật.
6. Kiểm: mua thành công, huỷ, lỗi, đang chờ, chạm hai lần, khôi phục trên máy mới cùng tài khoản store, đã mua rồi, mất mạng với quyền đã lưu đệm.
7. Sau khi mua: quay lại đúng thao tác đang dở (tạo âm thanh, xuất file) và hoàn tất nó. Không làm mất bài đang soạn.
8. Nếu chọn RevenueCat: dùng các skill `integrate-revenuecat`, `revenuecat-*` phần Flutter và MCP `revenuecat` (tắt mặc định). Nếu chọn `in_app_purchase`: theo tài liệu package đúng phiên bản qua Context7; xác minh giao dịch trên máy, không cần backend.
9. Chế độ thử chứng minh hành vi giao diện. Chỉ sandbox (iOS) hoặc license tester (Google Play) trên build đủ điều kiện mới chứng minh tích hợp store. Thiếu tài khoản hoặc thiết bị thì ghi là chưa kiểm.
10. Không gửi nội dung bài nghe, transcript hay file âm thanh tới store, RevenueCat hay dịch vụ đo lường nào.
