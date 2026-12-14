---
trigger: glob
globs: "**/*.dart"
description: "Dart/Flutter conventions that are easy to forget in Listening Studio."
---

# Mã Dart của Listening Studio

- Chuỗi hiển thị lấy từ `AppLocalizations` (`lib/l10n/app_vi.arb`), tiếng Việt có dấu đầy đủ; không viết cứng trong widget.
- Màu, chữ, bo góc, khoảng cách lấy từ `Theme.of(context)` và các `ThemeExtension` sinh từ `design/tokens.json`; không `Color(0x…)` hay `fontSize:` trong `lib/features/`.
- Văn bản đưa vào TTS chỉ đi qua `TextPrep` (`packages/text_prep`); văn bản hiển thị giữ nguyên bản gốc.
- `packages/text_prep` và `packages/audio_mix` không import `package:flutter`.
- TTS (sherpa-onnx), parse .docx/.xlsx, ghép và encode âm thanh chạy ngoài isolate UI (`Isolate.run`, isolate riêng hoặc native).
- Khoá cache audio là `hash(normalizedText + voiceId + speed + modelId + modelVersion)`; không tự đặt khoá khác.
- Riverpod là lớp trạng thái duy nhất; Drift là nơi lưu dữ liệu nghiệp vụ duy nhất.
- Đổi bảng Drift, model sinh mã hay `.arb` thì chạy lại sinh mã và commit kết quả. Chạy `dart format` trước khi commit.
