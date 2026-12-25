# Manifest và gói model

App đọc danh sách model từ `manifest.json` (US-07). Địa chỉ nằm ở một chỗ: `lib/core/models/model_config.dart`, đổi khi build bằng `--dart-define=MODEL_MANIFEST_URL=https://…/manifest.json`. Bản release và profile chỉ nhận https; bản debug nhận thêm http để dùng máy chủ thử. Giá trị hiện tại là giữ chỗ (tên miền `.invalid`), app báo "Bản app này chưa có nơi tải giọng đọc" cho đến khi đổi; nơi host thật chờ chủ dự án chốt (câu hỏi mở 4 trong `backlog.md`).

## manifest.json

```json
{
  "models": [
    {
      "id": "kokoro-82m-int8",
      "version": "1",
      "url": "packs/kokoro-82m-int8-1.zip",
      "sha256": "<64 ký tự hex của tệp zip>",
      "size": 109000000,
      "unpacked_size": 130000000,
      "voices": [{ "id": "bf_emma" }]
    }
  ]
}
```

| Trường | Ý nghĩa |
| --- | --- |
| `id` | Khớp `VoicePack.modelId`: `kokoro-82m-int8` (Chuẩn), `kitten-nano-int8` (Nhẹ). Chỉ dùng chữ, số, `.`, `_`, `-` |
| `version` | Chuỗi, phải tăng mỗi khi nội dung gói đổi: app so từng phần theo số (1.10 mới hơn 1.9, 1 bằng 1.0) và chỉ mời cập nhật khi mới hơn bản đang cài. Cùng quy tắc ký tự với `id` |
| `url` | Tuyệt đối, hoặc tương đối so với manifest. Bắt buộc https khi manifest là https |
| `sha256`, `size` | Của tệp zip; `size` tính bằng byte và là số app hiển thị |
| `unpacked_size` | Không bắt buộc. Tổng byte sau giải nén, dùng để kiểm chỗ trống; thiếu thì app lấy gấp đôi `size` |
| `voices` | Mỗi giọng một đối tượng có `id`. App báo "Đã sẵn sàng N giọng đọc" theo số mục này. US-09 thêm tên và accent |

Số trong ví dụ chỉ để minh hoạ. Một mục sai định dạng làm cả manifest bị từ chối.

## Tệp zip

- Chỉ gồm `model*.onnx`, `voices.bin`, `tokens.txt` và `LICENSE`. **Không có `espeak-ng-data`** hay các từ điển bị loại trong `licenses.md`.
- Đường dẫn trong zip là tương đối, không có liên kết.

## Máy chủ

- Hỗ trợ `Range` (trả `206` và `Content-Range`) và `Accept-Ranges: bytes`; thiếu thì mất mạng là phải tải lại từ đầu.
- `ETag` phải là loại mạnh và không đổi giữa các máy chủ phụ. ETag yếu (`W/"…"`) làm Android bỏ phần đã tải.
- Có `Content-Length` để hiện được tiến trình.

## Đóng gói và thử trên máy dev

`tool/pack_models.dart` tạo hai tệp zip và `manifest.json` trong `build/model_packs/` từ model tải ở US-01. Đây cũng là bộ tệp để đăng khi đã có nơi host.

```
python3 spikes/tts_benchmark/tool/fetch_models.py    # chỉ lần đầu
fvm dart run tool/pack_models.dart
```

**Mở `/dev/tts` với giọng thật.** Cho app bản debug tải từ máy dev, cài gói trong app, rồi vào Cài đặt → Thử giọng đọc:

```
(cd build/model_packs && python3 -m http.server 8099) &
adb reverse tcp:8099 tcp:8099
fvm flutter run --dart-define=MODEL_MANIFEST_URL=http://127.0.0.1:8099/manifest.json
```

**Integration test.** `integration_test/tts_test.dart` đọc gói từ `/data/local/tmp/ls_model_packs`; thiếu thì các test dùng model thật bị bỏ qua:

```
adb push build/model_packs/. /data/local/tmp/ls_model_packs/
adb shell chmod -R a+rX /data/local/tmp/ls_model_packs
```
