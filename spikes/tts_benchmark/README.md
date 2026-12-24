# tts_benchmark

App thử nghiệm của US-01: đo Kokoro và Kitten bằng `sherpa_onnx` trên máy thật. Bỏ đi sau Gate 1, không dùng lại cho app chính.

Cách cài, cách đo và kết quả: [docs/spike-tts.md](../../docs/spike-tts.md).

- `tool/fetch_models.py` tải model vào `assets/models/` (không commit).
- `tool/host_run.dart` chạy trên máy dev Linux để kiểm luồng và sinh file mẫu.
- `tool/report.dart` gộp JSON từ các máy thành bảng.
- Máy ảo: `listening-android fvm flutter test integration_test/benchmark_test.dart -d emulator-5554`
