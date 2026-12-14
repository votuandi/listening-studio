# Hướng dẫn cho agent

**Listening Studio** là app di động (iOS và Android) viết bằng Flutter cho giáo viên tiếng Anh: soạn đoạn văn hoặc hội thoại 2–4 nhân vật, sinh âm thanh bằng TTS chạy trên máy, tuỳ chỉnh theo cấu trúc đề thi, xuất MP3/M4A/WAV và transcript. Kế hoạch, story và mockup đã chốt. Việc của bạn là triển khai đúng thứ tự trong `docs/backlog.md`. Phạm vi hiện tại là **MVP** (Sprint 0 đến Sprint 7); không làm Phase 2 (AI tạo câu hỏi) khi chủ dự án chưa yêu cầu.

Tệp này được nạp vào mọi phiên của Codex, Claude Code (qua `CLAUDE.md`) và Antigravity, nên chỉ chứa những gì luôn cần. Chi tiết nằm ở các tệp được trỏ tới; chỉ mở khi việc đang làm cần đến.

## Đọc gì, khi nào

| Khi | Đọc |
| --- | --- |
| Bắt đầu một việc | `docs/backlog.md`, rồi đúng một tệp `docs/stories/US-XX.md` |
| Quy ước story, Definition of Done | `docs/stories/README.md` |
| Làm giao diện | Tệp `design/mockups/*.html` mà story trỏ tới, `design/tokens.json`, `design/README.md` |
| Model TTS, pipeline, mô hình dữ liệu | Mục tương ứng trong `docs/01-ke-hoach-san-pham.md` |
| Gate, phạm vi sprint | `docs/02-ke-hoach-phat-hanh.md` |

Không đọc cả thư mục `docs/stories/` hay `design/mockups/`. Không đọc `design/canvas-source/` khi code app.

## Công nghệ đã chốt

- Flutter (chốt phiên bản bằng fvm, `.fvmrc`), Dart, Riverpod, go_router. Material 3, giao diện theo `design/tokens.json`; font Baloo 2 (tiêu đề) và Be Vietnam Pro (nội dung) đóng gói trong app.
- TTS: `sherpa_onnx`, model Kokoro-82M int8 (mặc định) và Kitten TTS nano (gói Nhẹ), tải sau khi cài qua `background_downloader` theo `manifest.json`; TTS hệ điều hành làm dự phòng. Inference chạy trong isolate riêng.
- Lưu trữ: Drift (SQLite) trên máy. Không backend, không đăng nhập. Mọi tính năng trừ tải model chạy được khi mất mạng.
- Import: `archive` + `xml` (.docx), `excel` (.xlsx), `csv`. Không hỗ trợ .doc, .xls.
- Âm thanh: `just_audio` để phát; encode AAC qua platform channel (MediaCodec, AVAudioConverter), MP3 qua LAME + `dart:ffi`. Không dùng ffmpeg-kit.
- Logic thuần tách thành package Dart riêng để test không cần máy: `packages/text_prep` (chuẩn hoá, tách câu, tag), `packages/audio_mix` (ghép, khoảng lặng, chuẩn hoá âm lượng).
- Kiểm tra: `flutter analyze`, `dart format`, `flutter test`, `dart test` cho package, `integration_test`. CI GitHub Actions build APK mỗi PR. Build iOS trên Mac.

US-01 và US-02 có thể đổi model mặc định hoặc cách chuyển chữ thành âm vị; khi đó cập nhật mục này theo `docs/spikes/`. Thêm package bằng `fvm flutter pub add`; không đổi stack khi chưa có lý do ghi trong PR.

## Quy tắc không được phá

1. **Không gửi nội dung bài nghe ra ngoài máy**, kể cả trong log báo lỗi hay crash report.
2. **Không chặn main isolate:** TTS, parse file, ghép và encode chạy trong isolate hoặc native.
3. **Cache theo câu** với khoá `hash(normalizedText + voiceId + speed + modelId + modelVersion)`; sửa một câu chỉ tạo lại câu đó.
4. **Văn bản hiển thị giữ nguyên bản gốc;** chỉ bản đưa vào TTS mới qua `TextPrep`.
5. **`timeline.json` là nguồn duy nhất** cho highlight transcript và mốc thời gian khi xuất.
6. **Bản cài không chứa model;** model tải sau, kiểm SHA256, không backup iCloud.
7. **Mọi màu, chữ, khoảng cách, đổ bóng đi qua theme; mọi chuỗi hiển thị là tiếng Việt có dấu trong tệp l10n**, không viết cứng.
8. **License:** mọi thư viện và model mới phải ghi vào `docs/licenses.md` và màn Giấy phép (US-40).

## Cách làm một story

1. Xác định đúng checkbox trong `docs/backlog.md`; đọc story, AC, mockup và phụ thuộc.
2. Xem mã và test hiện có.
3. Lập kế hoạch ngắn: ánh xạ từng AC (`US-XX-ACn`, n là thứ tự checkbox) với một kiểm chứng.
4. Viết test từ AC trước.
5. Triển khai. Giao diện theo mockup và `design/README.md`.
6. Chạy analyze, format, test; ghi kết quả thật và phần chưa kiểm trên thiết bị thật.
7. Review diff; sửa phát hiện có căn cứ.
8. Cập nhật ghi chú trong backlog, commit dạng `US-16: tách câu với viết tắt`, nhánh `us-16-mo-ta-ngan`, mở PR.
9. Đánh dấu `[x]` trong backlog chỉ khi story đạt Definition of Done.

## Khi tài liệu mâu thuẫn

Thứ tự ưu tiên: AC trong story, rồi `docs/01-ke-hoach-san-pham.md`, rồi mockup. Mockup quyết định bố cục và chuỗi, không phải nguồn quy tắc nghiệp vụ. AC tự mâu thuẫn thì dừng và hỏi chủ dự án.

## Câu hỏi mở

Danh sách ở cuối `docs/backlog.md`. Chúng không chặn việc code; dùng phương án đề xuất và ghi chú dưới story khi gặp. Chúng có thể chặn phát hành (license espeak-ng, mô hình giá).

## Hỏi chủ dự án trước khi

Thêm thư viện có phí, có license GPL hoặc gửi dữ liệu ra ngoài; đổi stack hoặc model mặc định; đổi giá; bỏ qua một AC; hạ ngưỡng Gate 1 hoặc Gate 2.
