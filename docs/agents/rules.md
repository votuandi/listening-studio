# Quy tắc kỹ thuật

Áp dụng cho Codex, Claude Code và Antigravity. `AGENTS.md` là hợp đồng sản phẩm; tệp này quy định cách triển khai và kiểm chứng. Skill bên ngoài (kể cả skill chính thức của Flutter và Dart) là tài liệu tham khảo, không phải quyền đổi yêu cầu.

## Thẩm quyền

- Theo yêu cầu hiện tại của chủ dự án, rồi `AGENTS.md`, rồi tệp này.
- AC quyết định hành vi. Mockup và `design/tokens.json` quyết định bố cục, màu, chữ, khoảng cách.
- Làm theo thứ tự backlog. Không thêm đăng nhập, backend, đồng bộ đám mây hay tính năng của phase sau.
- Tự quyết các lựa chọn triển khai thông thường. Chỉ hỏi khi thiếu một quyết định sản phẩm hoặc vượt phạm vi được giao.

## Cấu trúc mã

US-03 dựng khung này; story sau giữ đúng chỗ.

```
lib/main.dart                   khởi tạo ProviderScope, chạy App
lib/app/                        App, go_router, theme từ design/tokens.json
lib/features/<tính-năng>/       một tính năng: màn hình, widget riêng, controller Riverpod
lib/ui/                         widget dùng chung: nút nổi khối, ô nhập, thẻ, bong bóng thoại, trạng thái rỗng/lỗi
lib/data/                       Drift: bảng, DAO, migration, repository
lib/domain/                     model bất biến (Project, Character, Segment), quy tắc không phụ thuộc Flutter
lib/core/tts/                   TtsEngine: TtsBackend sherpa-onnx (Kokoro, Kitten) và TTS hệ điều hành, isolate, hàng đợi, huỷ
lib/core/models/                manifest, tải model, kiểm SHA256, quản lý gói giọng
lib/core/import/                đọc .txt, .docx, .xlsx, .csv
lib/core/render/                pipeline tạo bài: TextPrep → cache → TTS → audio_mix → WAV + timeline.json
lib/core/audio/                 cache audio, encoder (platform channel AAC, LAME qua dart:ffi), trình phát
lib/core/purchases/             lớp quyền duy nhất nếu có mua trong app (US-42)
lib/l10n/                       app_vi.arb, mọi chuỗi hiển thị
packages/text_prep/             chuẩn hoá, tách câu, tag, từ điển phát âm; thuần Dart, không import Flutter
packages/audio_mix/             ghép PCM, khoảng lặng, beep, lặp, cân bằng âm lượng, timeline; thuần Dart
android/, ios/                  foreground service, MediaCodec/AVAudioConverter, MediaStore
test/                           unit và widget test của app
test/fixtures/text_prep/        vectors.json: đầu vào, bản hiển thị, bản đọc, câu tách (US-16)
test/fixtures/import/           tệp .txt/.docx/.xlsx/.csv mẫu (US-13, US-14, US-19)
integration_test/               test chạy trên máy ảo; tests.json ánh xạ test với đường dẫn
```

- Màn hình chỉ ghép widget và đọc controller. Không chuẩn hoá văn bản, gọi TTS hay ghép âm thanh trong widget.
- `packages/text_prep` và `packages/audio_mix` không import `package:flutter`. Test của chúng chạy bằng `dart test` không cần máy.
- Văn bản đưa vào TTS chỉ đi qua `TextPrep`; văn bản hiển thị và transcript giữ bản gốc. Highlight và mốc thời gian chỉ lấy từ `timeline.json`.
- Drift là nguồn dữ liệu duy nhất, có `schemaVersion` và bước migration có test. Không thêm Hive, Isar, shared_preferences cho dữ liệu nghiệp vụ (shared_preferences chỉ cho cờ giao diện).
- Riverpod là lớp trạng thái duy nhất. Không thêm Bloc, GetX, Provider kiểu cũ hay bộ UI kit chỉ vì một skill mặc định dùng.
- TTS chạy trong isolate riêng giữ model trong bộ nhớ; parse file, ghép và encode chạy trong isolate hoặc native. Không gọi sherpa-onnx trên isolate UI.
- Model không nằm trong bản cài; tải sau, kiểm SHA256, lưu ở Application Support (không backup iCloud). Không thêm ffmpeg-kit.

## Chất lượng mã

- `analysis_options.yaml` bật `flutter_lints` (hoặc `very_good_analysis` nếu US-03 chọn) và `strict-casts`, `strict-raw-types`. Không `// ignore:` nếu không kèm lý do.
- `dart format` là chuẩn duy nhất; CI chặn khi chưa format.
- TextPrep: mỗi AC có test qua `test/fixtures/text_prep/vectors.json`, cộng property test (ít nhất 1.000 văn bản có seed): ghép lại các câu ra đúng văn bản, không mất, không lặp, mọi đoạn ngắn hơn ngưỡng token của model.
- Cache và mixer: đổi một thành phần của khoá cache chỉ sinh lại đúng câu đó; thời lượng `timeline.json` khớp file âm thanh đến từng mẫu.
- Không viết test chỉ lặp lại cách cài đặt. Widget test kiểm hành vi người dùng thấy, theo skill `flutter-add-widget-test`.
- Mã sinh (`*.g.dart`, `*.freezed.dart`, l10n) được commit và phải khớp nguồn; CI chạy lại sinh mã rồi so `git diff`.
- Kiểm API theo phiên bản trong `pubspec.lock`, không theo giả định "mới nhất" của skill. Dùng Context7 hoặc pub.dev đúng phiên bản.

## Giao diện

Chi tiết: `playbooks/ui-and-design.md`. Ba điều luôn đúng:

- Mockup là HTML vẽ tay ở khung 390×844. Giữ bố cục, thứ bậc, màu và độ nổi khối; dựng bằng widget Material 3 (`NavigationBar`, `AppBar`, `FilledButton`, `SegmentedButton`, `Slider`, `showModalBottomSheet`, `AlertDialog`) chỉnh theo theme, không vẽ lại control bằng `Container`.
- Màu, cỡ chữ, bo góc, khoảng cách lấy từ `ThemeData` và `ThemeExtension` sinh từ `design/tokens.json`. Không `Color(0x…)` hay `TextStyle(fontSize: …)` trong màn hình.
- Chữ tiếng Việt có dấu đầy đủ, từ `AppLocalizations`, không viết cứng.

## Tiết kiệm ngữ cảnh

- Một story, một phiên. Xong hoặc dừng thì lưu tiến độ (PR, ghi chú backlog) rồi mở phiên mới, không kéo dài phiên cũ.
- Đọc đúng tệp cần: một story, một mockup, một mục của kế hoạch sản phẩm. Tìm bằng `rg` trước khi mở tệp lớn; `.ignore` đã loại lockfile, mã sinh và ảnh.
- Chỉ nạp `SKILL.md` liên quan; chỉ mở tệp tham chiếu của skill khi bước đang làm cần.
- MCP tắt mặc định, trừ Context7 và Dart. Mỗi server bật thêm làm mọi phiên tốn ngữ cảnh; bật khi làm đúng việc cần, xong thì tắt.
- Chạy test theo đường dẫn (`flutter test test/features/dialogue_editor`, `dart test packages/text_prep`) khi đang sửa một phần; chạy toàn bộ trước khi mở PR. Dùng `--reporter=failures-only`.
- Giao review cho subagent `story-reviewer` (có ở cả ba client) hoặc một phiên riêng để diff không chiếm ngữ cảnh của phiên viết mã.
- Báo cáo ngắn: lệnh đã chạy, kết quả, phần còn thiếu. Không dán lại nội dung tệp.

## Kiểm chứng và bàn giao

- Theo `playbooks/story-delivery.md` khi làm story, `playbooks/review-and-debug.md` khi review hoặc gỡ lỗi.
- Báo đúng lệnh, kết quả, nền tảng và loại build. Ảnh chụp không chứng minh hiệu năng. Máy ảo không thay cho thiết bị thật trong Definition of Done; tốc độ TTS, RAM và chạy nền khi tắt màn hình luôn cần máy thật.
- Hai cổng tách biệt theo `playbooks/evidence-contract.md`: merge phát triển và kiểm chứng phát hành. Không bao giờ hoãn một kiểm tra đã thất bại.
- Chỉ tick checkbox backlog khi đủ Definition of Done (`docs/stories/README.md`). Tiến độ dở ghi thành ghi chú dưới task.
- Một người viết trên một nhánh. Phát hiện review phải có tệp, dòng, tình huống kích hoạt và ảnh hưởng.
- Không commit token, keystore, tệp ký, file model hay file âm thanh lớn (dùng tệp mẫu ngắn trong `test/fixtures/`). Không chạy script tải về qua pipe vào shell.

## Nền tảng

Mặc định `flatform=android`. Kiểm tra trên máy chủ (analyze, format, unit), CI và review luôn bắt buộc. Kiểm tra của nền tảng chưa chọn được hoãn có ghi lý do, cách làm, điều kiện hoàn tất và hạn `before_release`. Thiếu Mac cho phép hoãn iOS, không cho phép ghi là đạt. Phát hành vẫn cần đủ AC trên cả hai nền tảng.

## Gate và dữ liệu chưa xác minh

- Gate 1 (US-01) và Gate 2 (US-41) là điều kiện mở bước sau. Không mở story của Sprint 1 khi Gate 1 chưa có số liệu thật; không phát hành khi Gate 2 chưa đạt.
- Ngoại lệ do chủ dự án quyết định ngày 2026-12-24: đo máy thật cho Gate 1 (US-01-AC1, US-01-AC3) làm sau; được merge US-01 và mở Sprint 1 trở đi, phát triển và kiểm trên máy ảo. Ngưỡng Gate 1 không đổi, phần đo là nợ `before_release`: không ghi là đạt, không tick US-01, không phát hành khi chưa đo. Model mặc định và ngưỡng chuyển model là tạm thời, đặt ở một chỗ để đổi được sau khi đo.
- Số liệu RTF, RAM, thời gian tạo bài phải đo trên máy thật do chủ dự án cung cấp; không dùng số của máy ảo hay máy dev để tuyên bố đạt gate hoặc AC hiệu năng.
- License espeak-ng và LAME theo kết luận của US-02. Không phát hành khi còn thành phần chưa có trong `docs/licenses.md`.
- Mô hình giá và mã sản phẩm mua trong app (US-42) là quyết định của chủ dự án; không phát hành khi còn giá trị giữ chỗ.
