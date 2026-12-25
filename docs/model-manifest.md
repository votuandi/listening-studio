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
| `version` | Chuỗi, đổi mỗi khi nội dung gói đổi. Cùng quy tắc ký tự với `id` |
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
