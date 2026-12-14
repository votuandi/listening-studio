# Listening Studio

App di động cho iOS và Android giúp giáo viên tiếng Anh tạo bài nghe: đoạn văn một người đọc hoặc hội thoại 2–4 nhân vật. Âm thanh được sinh bằng model text-to-speech chạy ngay trên máy (offline), có cấu trúc kiểu đề thi (beep, câu dẫn, phát lại, đánh vần, đọc số), rồi xuất ra MP3/M4A/WAV kèm transcript.

Repo hiện chứa kế hoạch, backlog, user story và thiết kế. Mã app Flutter được dựng từ US-03.

## Cấu trúc

| Đường dẫn | Nội dung |
| --- | --- |
| `AGENTS.md`, `CLAUDE.md` | Hợp đồng cho agent: stack, quy tắc, đọc gì khi nào |
| `docs/backlog.md` | Danh sách story theo thứ tự làm, chia theo sprint; Phase 2; câu hỏi mở |
| `docs/stories/US-XX.md` | 42 story MVP, mỗi story một tệp, có mô tả, user journey, AC và mockup |
| `docs/01-ke-hoach-san-pham.md` | Phân tích yêu cầu, chọn model TTS, công nghệ, kiến trúc pipeline, mô hình dữ liệu, Phase 2 AI, rủi ro |
| `docs/02-ke-hoach-phat-hanh.md` | Lộ trình 8 sprint, gate, bảng tổng hợp story, Phase 2 |
| `design/` | 23 mockup HTML (19 màn và bảng trượt, 4 bảng component), ảnh chụp, token, nguồn canvas Claude Design |

## Nguồn gốc

- Backlog: tài liệu [Listening Studio – Product Backlog](https://claude.ai/artifact/U5ziEUz69dF3FuTdXZ7Un5)
- Mockup: canvas [Listening Studio – UI mockups](https://claude.ai/artifact/XxwsZGhqo85wixwPezHtFc)

Từ nay, `docs/` và `design/` trong repo là bản dùng để làm. Khi sửa trên tài liệu hoặc canvas gốc, cập nhật lại repo.
