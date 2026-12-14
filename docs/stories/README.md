# User story

Mỗi story có mã `US-xx`, nằm trong tệp `US-xx.md`. Chỉ đọc story đang làm; thứ tự làm nằm ở `docs/backlog.md`.

Mỗi story có một khối thông tin (mốc · loại · ưu tiên · ước lượng · phụ thuộc · mockup), rồi đến mô tả, user journey và AC.

- **Loại:** Spike (thử nghiệm kỹ thuật, có thể bỏ code), Tech (hạ tầng, không có màn hình), Feature (tính năng người dùng thấy), Release (QA, beta, phát hành).
- **Ưu tiên:** Must (thiếu thì không ra MVP), Should (nên có, có thể dời nếu trễ), Could (làm nếu còn thời gian).
- **Ước lượng:** story point Fibonacci. 1 ≈ nửa ngày · 2 ≈ 1 ngày · 3 ≈ 1–2 ngày · 5 ≈ 3 ngày · 8 ≈ 1 tuần làm part-time. Sau Sprint 1, so thời gian thật với ước lượng để chỉnh velocity.
- **User journey:** từng bước **Mở** gì → **Click** gì → **Expect** gì. Với Spike/Tech, journey là các bước dev hoặc tester làm để kiểm chứng.
- **Người dùng chính:** giáo viên tiếng Anh THCS/THPT và trung tâm, dùng điện thoại Android tầm trung (RAM 3–6 GB) hoặc iPhone.

**Definition of Done (áp dụng cho mọi story)**

- [ ] Đạt hết AC trên 1 máy Android tầm trung (RAM 4 GB) và 1 iPhone thật
- [ ] Logic nghiệp vụ có unit test; màn hình chính có widget test
- [ ] Không crash, không chặn main isolate quá 100 ms (TTS, parse file, encode đều chạy trong isolate hoặc native)
- [ ] Không còn lỗi analyzer/lint; đã merge vào `main` qua PR, CI xanh
- [ ] Mọi chữ trên giao diện là tiếng Việt có dấu đầy đủ, lấy từ file l10n, không viết cứng
- [ ] Màn hình mới có trạng thái rỗng, đang tải và lỗi
- [ ] Dữ liệu người dùng không mất khi tắt app giữa chừng
