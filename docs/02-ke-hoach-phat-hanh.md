# Kế hoạch phát hành

MVP gồm 42 story, 142 SP, chia 8 sprint × 2 tuần (khoảng 4 tháng cho 1 dev part-time, velocity 16–20 SP/sprint). Hết Sprint 4 có bản demo đầu tiên chạy trọn: soạn bài → tạo âm thanh → nghe trong app. Phase 2 (AI tạo câu hỏi) chỉ bắt đầu sau khi MVP ổn định trên store.

## Thứ tự và lý do

1. **Gỡ rủi ro kỹ thuật trước** (Sprint 0–1): tốc độ TTS trên máy thật và license espeak-ng quyết định cả kiến trúc lẫn cách bán app.
2. **Luồng soạn nội dung** (Sprint 2–3): đoạn văn, hội thoại, import file.
3. **Tạo âm thanh** (Sprint 4–5): gán giọng, pipeline render, cache, tuỳ chỉnh kiểu đề thi.
4. **Xuất file** (Sprint 6): MP3/M4A/WAV, transcript, chia sẻ.
5. **Hoàn thiện và phát hành** (Sprint 7): máy yếu, hiệu năng, license, beta, store.

## Các mốc

| Sprint | Tuần | Mục tiêu | SP | Demo cuối sprint |
| --- | --- | --- | --- | --- |
| 0 | 1–2 | Spike & nền tảng | 16 | Số liệu benchmark, app shell chạy trên 2 nền tảng |
| 1 | 3–4 | Engine TTS & quản lý model | 18 | Tải model, nghe thử các giọng |
| 2 | 5–6 | Thư viện project & đoạn văn | 19 | Tạo, import, sửa đoạn văn |
| 3 | 7–8 | Hội thoại | 14 | Soạn và import hội thoại 4 nhân vật |
| 4 | 9–10 | Gán giọng & tạo âm thanh | 20 | Bài nghe hoàn chỉnh phát được trong app |
| 5 | 11–12 | Tuỳ chỉnh bài nghe | 17 | Pause, lặp lại, đánh vần, tốc độ |
| 6 | 13–14 | Xuất file & chia sẻ | 16 | File MP3/M4A gửi được qua Zalo |
| 7 | 15–16 | Hoàn thiện & phát hành | 22 | Bản beta trên TestFlight / Internal testing |

## Gate

- **Gate 1 (cuối US-01):** có bảng RTF, RAM, dung lượng của Kokoro int8 và Kitten trên 3 máy; chốt model mặc định và ngưỡng chuyển sang model nhẹ. Các AC về tốc độ (US-22, US-23, US-39) cập nhật theo số liệu này.
- **Gate 2 (cuối US-41):** crash-free ≥ 99,5% trong tuần beta, ≥ 5 giáo viên phản hồi, 10 bài nghe đề thật được đánh giá "đủ dùng" ≥ 4/5, không còn bug P0/P1.

## Tổng hợp story

| ID | Story | Sprint | SP | Ưu tiên | Phụ thuộc | Mockup |
| --- | --- | --- | --- | --- | --- | --- |

| [US-01](stories/US-01.md) | Spike: benchmark Kokoro vs Kitten trên máy thật | 0 | 5 | Must | — | — |
| [US-02](stories/US-02.md) | Spike: license espeak-ng và phương án G2P | 0 | 2 | Must | — | — |
| [US-03](stories/US-03.md) | Khởi tạo project Flutter, kiến trúc, CI | 0 | 3 | Must | — | — |
| [US-04](stories/US-04.md) | App shell: điều hướng, theme, l10n | 0 | 3 | Must | US-03 | DS-01, DS-02, DS-03, L01 |
| [US-05](stories/US-05.md) | Data layer: schema drift và repository | 0 | 3 | Must | US-03 | — |
| [US-06](stories/US-06.md) | Onboarding lần đầu và chọn gói giọng đọc | 1 | 3 | Must | US-04, US-07 | O01, O02, DS-04 |
| [US-07](stories/US-07.md) | Download manager cho model | 1 | 5 | Must | US-01 | L02, DS-04 |
| [US-08](stories/US-08.md) | TTS Engine service (isolate, queue, huỷ) | 1 | 5 | Must | US-01, US-07 | — |
| [US-09](stories/US-09.md) | Màn Giọng đọc: danh sách và nghe thử | 1 | 3 | Must | US-08 | G01 |
| [US-10](stories/US-10.md) | Quản lý model: dung lượng, xoá, đổi mặc định | 1 | 2 | Should | US-07 | T02, DS-04 |
| [US-11](stories/US-11.md) | Màn Thư viện project | 2 | 3 | Must | US-05 | L01, L02, B01 |
| [US-12](stories/US-12.md) | Editor đoạn văn | 2 | 5 | Must | US-11 | E01 |
| [US-13](stories/US-13.md) | Import .txt | 2 | 2 | Must | US-12 | E01, DS-04 |
| [US-14](stories/US-14.md) | Import .docx | 2 | 3 | Must | US-12 | E01, DS-04 |
| [US-15](stories/US-15.md) | Xử lý file không hỗ trợ và file lỗi | 2 | 1 | Must | US-13, US-14 | DS-04 |
| [US-16](stories/US-16.md) | Text normalizer và tách câu | 2 | 5 | Must | US-02 | E01 |
| [US-17](stories/US-17.md) | Quản lý nhân vật hội thoại (2–4) | 3 | 3 | Must | US-11 | E02, DS-04 |
| [US-18](stories/US-18.md) | Editor hội thoại | 3 | 5 | Must | US-17 | E02 |
| [US-19](stories/US-19.md) | Import hội thoại từ .xlsx/.csv | 3 | 5 | Must | US-18 | E03, B01 |
| [US-20](stories/US-20.md) | Tải file Excel mẫu | 3 | 1 | Should | US-19 | E03 |
| [US-21](stories/US-21.md) | Gán giọng cho nhân vật và đoạn văn | 4 | 3 | Must | US-09, US-17 | B02, B03 |
| [US-22](stories/US-22.md) | Nghe thử từng câu / lượt thoại | 4 | 3 | Must | US-08, US-16 | E01, E02 |
| [US-23](stories/US-23.md) | Pipeline tạo bài nghe (render, ghép, tiến trình) | 4 | 8 | Must | US-21, US-22 | R01, DS-04 |
| [US-24](stories/US-24.md) | Cache audio theo câu | 4 | 3 | Must | US-23 | T02 |
| [US-25](stories/US-25.md) | Trình phát bài nghe trong app | 4 | 3 | Must | US-23 | R02 |
| [US-26](stories/US-26.md) | Tuỳ chỉnh tốc độ và khoảng nghỉ | 5 | 3 | Must | US-23 | B04 |
| [US-27](stories/US-27.md) | Tag inline: pause, spell, digits | 5 | 5 | Must | US-16 | E01, DS-02 |
| [US-28](stories/US-28.md) | Lặp lại bài, câu dẫn, beep | 5 | 3 | Should | US-23 | B04, R02 |
| [US-29](stories/US-29.md) | Từ điển phát âm tuỳ chỉnh | 5 | 3 | Should | US-16 | T03, DS-04 |
| [US-30](stories/US-30.md) | Chuẩn hoá âm lượng khi ghép | 5 | 3 | Should | US-23 | — |
| [US-31](stories/US-31.md) | Encoder native M4A và WAV | 6 | 5 | Must | US-23 | — |
| [US-32](stories/US-32.md) | Encoder MP3 (LAME) | 6 | 3 | Must | US-31 | — |
| [US-33](stories/US-33.md) | Màn Xuất file và chia sẻ | 6 | 3 | Must | US-31 | B05, DS-04 |
| [US-34](stories/US-34.md) | Xuất transcript | 6 | 3 | Should | US-33 | B05 |
| [US-35](stories/US-35.md) | Lịch sử file đã xuất | 6 | 2 | Could | US-33 | — |
| [US-36](stories/US-36.md) | Cài đặt chung của app | 7 | 2 | Should | US-04 | T01 |
| [US-37](stories/US-37.md) | Fallback TTS hệ điều hành và phát hiện máy yếu | 7 | 5 | Should | US-08 | O02, T02 |
| [US-38](stories/US-38.md) | Nhân bản, đổi tên, xoá project | 7 | 2 | Should | US-11 | L01, DS-04 |
| [US-39](stories/US-39.md) | Tối ưu hiệu năng và dung lượng | 7 | 3 | Must | tất cả | — |
| [US-40](stories/US-40.md) | Màn Giới thiệu, giấy phép mã nguồn mở, điều khoản | 7 | 2 | Must | US-02 | T04 |
| [US-41](stories/US-41.md) | QA regression và beta test | 7 | 5 | Must | tất cả | — |
| [US-42](stories/US-42.md) | Store listing và phát hành | 7 | 3 | Must | US-41 | — |

## Phase 2 · AI tạo câu hỏi trắc nghiệm

Giáo viên chọn bài nghe, app dùng LLM chạy trên máy để gợi ý câu hỏi trắc nghiệm 4 đáp án, giáo viên duyệt và sửa, rồi xuất sang app 1001 bộ đề để trộn mã đề, in và chấm. Phân tích chi phí, license và chính sách store: mục 6 của `docs/01-ke-hoach-san-pham.md`. Danh sách epic: cuối `docs/backlog.md`.
