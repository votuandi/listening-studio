# Thiết kế

Mockup của app di động "Listening Studio", xuất từ canvas Claude Design [Listening Studio – UI mockups](https://claude.ai/artifact/XxwsZGhqo85wixwPezHtFc). Phong cách: tươi vui, khối nổi nhẹ (nút có gờ đáy 3–5 px cùng tông đậm hơn và bóng mềm), tím cho thao tác chính, cam cho hành động phụ và trạng thái "đang phát / cần tạo lại", xanh lá cho thành công; nền chuyển từ màu chủ đạo nhạt sang trắng.

## Tệp

- `mockups/XX-ten.html`: HTML tĩnh, mở trực tiếp bằng trình duyệt. Màn hình khổ 390 × 844; bảng component (`DS-*`) rộng 1440. Không có logic; liên kết chỉ để minh hoạ.
- `screenshots/XX-ten.png`: ảnh của từng mockup ở độ phân giải gấp đôi.
- `tokens.json`: màu, gradient nền, chữ, bo góc, đổ bóng nổi khối, khoảng cách.
- `canvas-source/`: tệp gốc `.dc.html` và `canvas.json` của canvas Claude Design, để dựng lại hoặc sửa canvas. Không dùng khi code app.

Ảnh chụp dùng font thay thế vì máy dựng ảnh không tải được Baloo 2 và Be Vietnam Pro. Bố cục đúng, nét chữ khác đôi chút. Mở tệp HTML khi có mạng để thấy đúng font.

**Dùng cho agent:** mã HTML là nguồn chính cho bố cục, chuỗi và giá trị style; chỉ đọc tệp của đúng màn đang làm. Ảnh PNG chỉ mở khi bố cục trong HTML khó hình dung, vì mỗi lần xem tốn nhiều token.

## Component và hệ thống thiết kế

| Mã | Nội dung | Tệp | Story |
| --- | --- | --- | --- |
| DS-01 | Màu, chữ, nút | [DS-01-mau-chu-nut.html](mockups/DS-01-mau-chu-nut.html) | [US-04](../docs/stories/US-04.md) |
| DS-02 | Form controls | [DS-02-form-controls.html](mockups/DS-02-form-controls.html) | [US-04](../docs/stories/US-04.md), [US-27](../docs/stories/US-27.md) |
| DS-03 | Hiển thị và điều hướng | [DS-03-hien-thi-dieu-huong.html](mockups/DS-03-hien-thi-dieu-huong.html) | [US-04](../docs/stories/US-04.md) |
| DS-04 | Dialog, snackbar, toast | [DS-04-dialog-thong-bao.html](mockups/DS-04-dialog-thong-bao.html) | [US-06](../docs/stories/US-06.md), [US-07](../docs/stories/US-07.md), [US-10](../docs/stories/US-10.md), [US-13](../docs/stories/US-13.md), [US-14](../docs/stories/US-14.md), [US-15](../docs/stories/US-15.md), [US-17](../docs/stories/US-17.md), [US-23](../docs/stories/US-23.md), [US-29](../docs/stories/US-29.md), [US-33](../docs/stories/US-33.md), [US-38](../docs/stories/US-38.md) |

## Màn hình

Mã màn: `O` giới thiệu và chọn gói giọng, `L` thư viện, `G` giọng đọc, `E` soạn bài và import, `R` tạo và phát âm thanh, `T` cài đặt, `B` bảng trượt (bottom sheet).

| Mã | Màn hình | Tệp | Story |
| --- | --- | --- | --- |
| O01 | Giới thiệu | [O01-gioi-thieu.html](mockups/O01-gioi-thieu.html) | [US-06](../docs/stories/US-06.md) |
| O02 | Chọn gói giọng đọc | [O02-chon-goi-giong.html](mockups/O02-chon-goi-giong.html) | [US-06](../docs/stories/US-06.md), [US-37](../docs/stories/US-37.md) |
| L01 | Thư viện bài nghe | [L01-thu-vien.html](mockups/L01-thu-vien.html) | [US-04](../docs/stories/US-04.md), [US-11](../docs/stories/US-11.md), [US-38](../docs/stories/US-38.md) |
| L02 | Thư viện trống, đang tải giọng | [L02-thu-vien-trong.html](mockups/L02-thu-vien-trong.html) | [US-07](../docs/stories/US-07.md), [US-11](../docs/stories/US-11.md) |
| G01 | Giọng đọc | [G01-giong-doc.html](mockups/G01-giong-doc.html) | [US-09](../docs/stories/US-09.md) |
| E01 | Soạn đoạn văn | [E01-soan-doan-van.html](mockups/E01-soan-doan-van.html) | [US-12](../docs/stories/US-12.md), [US-13](../docs/stories/US-13.md), [US-14](../docs/stories/US-14.md), [US-16](../docs/stories/US-16.md), [US-22](../docs/stories/US-22.md), [US-27](../docs/stories/US-27.md) |
| E02 | Soạn hội thoại | [E02-soan-hoi-thoai.html](mockups/E02-soan-hoi-thoai.html) | [US-17](../docs/stories/US-17.md), [US-18](../docs/stories/US-18.md), [US-22](../docs/stories/US-22.md) |
| E03 | Xem trước import Excel | [E03-xem-truoc-import.html](mockups/E03-xem-truoc-import.html) | [US-19](../docs/stories/US-19.md), [US-20](../docs/stories/US-20.md) |
| R01 | Đang tạo bài nghe | [R01-dang-tao.html](mockups/R01-dang-tao.html) | [US-23](../docs/stories/US-23.md) |
| R02 | Trình phát | [R02-trinh-phat.html](mockups/R02-trinh-phat.html) | [US-25](../docs/stories/US-25.md), [US-28](../docs/stories/US-28.md) |
| T01 | Cài đặt | [T01-cai-dat.html](mockups/T01-cai-dat.html) | [US-36](../docs/stories/US-36.md) |
| T02 | Gói giọng đọc | [T02-goi-giong-doc.html](mockups/T02-goi-giong-doc.html) | [US-10](../docs/stories/US-10.md), [US-24](../docs/stories/US-24.md), [US-37](../docs/stories/US-37.md) |
| T03 | Từ điển phát âm | [T03-tu-dien-phat-am.html](mockups/T03-tu-dien-phat-am.html) | [US-29](../docs/stories/US-29.md) |
| T04 | Về ứng dụng | [T04-ve-ung-dung.html](mockups/T04-ve-ung-dung.html) | [US-40](../docs/stories/US-40.md) |
| B01 | Bảng trượt tạo bài mới | [B01-tao-bai-moi.html](mockups/B01-tao-bai-moi.html) | [US-11](../docs/stories/US-11.md), [US-19](../docs/stories/US-19.md) |
| B02 | Bảng trượt nhân vật và giọng | [B02-nhan-vat-giong.html](mockups/B02-nhan-vat-giong.html) | [US-21](../docs/stories/US-21.md) |
| B03 | Bảng trượt chọn giọng | [B03-chon-giong.html](mockups/B03-chon-giong.html) | [US-21](../docs/stories/US-21.md) |
| B04 | Bảng trượt cài đặt bài nghe | [B04-cai-dat-bai-nghe.html](mockups/B04-cai-dat-bai-nghe.html) | [US-26](../docs/stories/US-26.md), [US-28](../docs/stories/US-28.md) |
| B05 | Bảng trượt xuất file | [B05-xuat-file.html](mockups/B05-xuat-file.html) | [US-33](../docs/stories/US-33.md), [US-34](../docs/stories/US-34.md) |

## Mẫu bố cục

- **Màn gốc của tab** (L01, L02, G01, T01): tiêu đề lớn, không có nút quay lại, thanh điều hướng 3 tab nổi ở dưới (Thư viện, Giọng đọc, Cài đặt).
- **Màn con** (E01–E03, R01, R02, T02–T04, O02): thanh tiêu đề có nút quay lại và phụ đề; nút chính nằm ở đáy màn. Không có thanh điều hướng dưới.
- **Editor** (E01, E02): tự lưu, nút "Tạo âm thanh" luôn thấy được; hội thoại dùng bong bóng trái/phải theo nhân vật, mỗi nhân vật một màu cố định.
- **Bảng trượt** (B01–B05): kéo từ dưới lên, bo góc trên 30 px, nền phía sau tối 48%.
- **Dialog** (DS-04): rộng tối đa 290 px, bo góc 28 px, biểu tượng ở đầu, nút chính đặt trên hoặc bên phải.

## Từ mockup sang app thật

Mockup quyết định bố cục, thứ bậc nội dung, màu và chữ. Khi dựng bằng Flutter, thanh điều hướng, công tắc, bảng trượt và hộp thoại dùng widget Material 3 có sẵn và chỉnh theo `tokens.json`, không vẽ lại từng pixel. Hiệu ứng nổi khối làm bằng `BoxShadow` hai lớp (gờ cứng `offset (0, 4)` không blur + bóng mềm), khi nhấn thì dịch nút xuống 4 px và bỏ gờ. Thanh trạng thái hệ thống không có trong mockup.

## Quy tắc

- Mỗi màn hình chỉ một nút đầy màu tím là hành động chính; nút cam dùng cho hành động phụ nổi bật (Tạo âm thanh trong editor hội thoại, Xuất file, FAB).
- Chữ trên nền cam và xanh lá dùng màu tối (`onOrange`, `onGreen`), không dùng trắng; chữ trên nền tím dùng trắng.
- Trạng thái audio phân biệt bằng cả chữ và màu: Đã tạo (xanh), Cần tạo lại (cam, viền đứt), Chưa tạo (xám), Đang phát (viền cam liền).
- Vùng chạm tối thiểu 44 px; chữ trong ô nhập 15–16 px.
- Màu nhân vật theo thứ tự: tím, cam, xanh lá, mực (`tokens.json` › `characterColors`).
- Không dùng emoji trong giao diện; icon dạng nét 2 px.

## Lưu ý về nội dung mockup

- Tên bài nghe, lời thoại, tên giọng, dung lượng và thời lượng là ví dụ.
- Tên giọng thật lấy theo danh sách giọng của model đã chốt ở US-01.
