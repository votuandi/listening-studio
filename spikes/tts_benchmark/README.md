# tts_benchmark

App thử nghiệm của US-01: đo Kokoro và Kitten bằng `sherpa_onnx` trên máy thật. Bỏ đi sau Gate 1, không dùng lại cho app chính.

Cách cài, cách đo và kết quả: [docs/spike-tts.md](../../docs/spike-tts.md).

- `tool/fetch_models.py` tải model vào `assets/models/` (không commit).
- `tool/host_run.dart` chạy trên máy dev Linux để kiểm luồng và sinh file mẫu.
- `tool/report.dart` gộp JSON từ các máy thành bảng.
- Máy ảo: `listening-android fvm flutter test integration_test/benchmark_test.dart -d emulator-5554`

US-02 thêm màn **Thử phát âm** (nút chính tả trên thanh tiêu đề) và G2P không dùng espeak-ng. Kết quả: [docs/spikes/us-02-g2p.md](../../docs/spikes/us-02-g2p.md).

- `tool/fetch_g2p.py` tải CMUdict vào `assets/g2p/` (không commit). Chạy trước khi build.
- `tool/g2p_report.dart` báo cáo 200 từ trên máy dev, mã thoát 1 khi sai quá 2%.
- `tool/holdout_words.py` tạo danh sách từ đo độc lập; `tool/g2p_audio.dart` và `tool/g2p_transcribe.py` kiểm bằng âm thanh.
- `tool/lexicon_origin.py` so từ điển của Kitten với espeak-ng (chỉ chạy trên máy dev).
