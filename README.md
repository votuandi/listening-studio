# Listening Studio

App di động cho iOS và Android giúp giáo viên tiếng Anh tạo bài nghe: đoạn văn một người đọc hoặc hội thoại 2–4 nhân vật. Âm thanh được sinh bằng model text-to-speech chạy ngay trên máy (offline), có cấu trúc kiểu đề thi (beep, câu dẫn, phát lại, đánh vần, đọc số), rồi xuất ra MP3/M4A/WAV kèm transcript.

Repo chứa mã app Flutter, kế hoạch, backlog, user story, thiết kế và bộ công cụ agent cho Codex, Claude Code và Google Antigravity.

## Cấu trúc repo

| Đường dẫn | Nội dung |
| --- | --- |
| `AGENTS.md`, `CLAUDE.md` | Hợp đồng cho agent: stack, quy tắc, đọc gì khi nào |
| `docs/backlog.md` | Danh sách story theo thứ tự làm, chia theo sprint; Phase 2; câu hỏi mở |
| `docs/stories/US-XX.md` | 42 story MVP, mỗi story một tệp, có mô tả, user journey, AC và mockup |
| `docs/01-ke-hoach-san-pham.md` | Phân tích yêu cầu, chọn model TTS, công nghệ, kiến trúc pipeline, mô hình dữ liệu, Phase 2 AI, rủi ro |
| `docs/02-ke-hoach-phat-hanh.md` | Lộ trình 8 sprint, gate, bảng tổng hợp story, Phase 2 |
| `design/` | 23 mockup HTML (19 màn và bảng trượt, 4 bảng component), ảnh chụp, token, nguồn canvas Claude Design |
| `docs/agents/` | Quy tắc kỹ thuật, kiểm chứng, playbook cho từng loại việc, hướng dẫn dùng ba client |
| `.agents/` | Skill (dự án, điều phối, Flutter/Dart chính thức đã ghim), rule và subagent Antigravity, MCP của Antigravity |
| `.claude/`, `.codex/`, `.mcp.json` | Adapter skill, subagent và MCP của Claude Code và Codex (sinh bằng `scripts/agents/setup.py`) |
| `config/agents/` | Nguồn duy nhất của MCP, subagent và chính sách bằng chứng |
| `scripts/agents/` | Runner, cổng bằng chứng, helper Android, kiểm tra bộ công cụ |

## Build và chạy

Cần [fvm](https://fvm.app) và Android SDK. Build iOS cần Mac có Xcode. Phiên bản Flutter ghim trong `.fvmrc`.

```bash
fvm install
fvm flutter pub get
fvm flutter run --flavor dev
```

| Flavor | Tên app | Application id, bundle id |
| --- | --- | --- |
| `dev` (mặc định khi không ghi `--flavor`) | Listening Studio (dev) | `com.listeningstudio.app.dev` |
| `prod` | Listening Studio | `com.listeningstudio.app` |

Hai bản cài song song được trên một máy. Id là giá trị giữ chỗ, phải chốt trước khi lên store. App hỗ trợ Android 7.0 (API 24) và iOS 15 trở lên.

```bash
fvm flutter build apk --debug --flavor dev                  # build/app/outputs/flutter-apk/app-dev-debug.apk
fvm flutter build ios --debug --no-codesign --flavor dev    # trên Mac
```

Trước khi mở PR:

```bash
fvm flutter analyze
fvm dart format lib test integration_test packages
fvm flutter test
fvm dart test packages/text_prep packages/audio_mix
```

CI chạy lại các bước này cho mỗi PR và build APK debug. Khi PR đụng `ios/` hoặc phụ thuộc, CI build thêm iOS không ký.

## Cấu trúc mã

| Đường dẫn | Nội dung |
| --- | --- |
| `lib/app/` | App, router, flavor, theme |
| `lib/features/<tính năng>/` | Màn hình và controller: `library`, `editor`, `voices`, `render`, `export` |
| `lib/ui/` | Widget dùng chung |
| `lib/domain/`, `lib/data/` | Model bất biến; Drift và repository |
| `lib/core/` | TTS, âm thanh và phần nền không thuộc một màn hình |
| `packages/text_prep/`, `packages/audio_mix/` | Logic thuần Dart, không import Flutter |
| `test/`, `integration_test/` | Unit và widget test; test chạy trên máy ảo |
| `spikes/` | Mã thử nghiệm có pubspec riêng, không vào app |

Quy tắc đầy đủ: [`docs/agents/rules.md`](docs/agents/rules.md).

## Quy ước commit

- Một story một nhánh, một PR. Nhánh dạng `us-16-tach-cau`, hoặc `agent/us-16-…` khi runner tạo.
- Tiêu đề commit và PR bắt đầu bằng mã story: `US-16: tách câu với viết tắt`. Thay đổi bộ công cụ dùng `Công cụ: …` và đi PR riêng.
- Mã sinh và `pubspec.lock` được commit cùng thay đổi tạo ra chúng.
- Không commit keystore, khoá ký, `local.properties`, model hay file âm thanh lớn.

## Bắt đầu với agent

```bash
python3 scripts/agents/setup.py
python3 scripts/agents/verify.py
```

Rồi gọi `/setup-repo` (Claude Code), `$setup-repo` (Codex) hoặc "chạy skill setup-repo" (Antigravity). Làm story kế tiếp bằng `run-story-next`. Chi tiết: [`docs/agents/README.md`](docs/agents/README.md).

## Nguồn gốc

- Backlog: tài liệu [Listening Studio – Product Backlog](https://claude.ai/artifact/U5ziEUz69dF3FuTdXZ7Un5)
- Mockup: canvas [Listening Studio – UI mockups](https://claude.ai/artifact/XxwsZGhqo85wixwPezHtFc)

Từ nay, `docs/` và `design/` trong repo là bản dùng để làm. Khi sửa trên tài liệu hoặc canvas gốc, cập nhật lại repo.
