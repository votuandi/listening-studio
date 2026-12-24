# License của thành phần bên thứ ba

Mới có thành phần do US-01 đưa vào, dùng trong app thử nghiệm `spikes/tts_benchmark`. App chính chưa có mã. [US-02](stories/US-02.md) bổ sung nghĩa vụ, quyết định cho từng thành phần và các dòng ghi **chờ US-02**; [US-40](stories/US-40.md) đưa danh sách vào màn Giấy phép. Tra ngày 2026-12-24.

## Package Flutter

License đọc từ tệp `LICENSE` trong gói đúng phiên bản ở `pubspec.lock`.

| Thành phần | Phiên bản | License | Ghi chú |
| --- | --- | --- | --- |
| Flutter SDK | 3.50.3 | BSD-3-Clause | |
| [`sherpa_onnx`](https://pub.dev/packages/sherpa_onnx) và các gói thư viện native theo nền tảng | 2.0.4 | Apache-2.0 | Thành phần bên trong: bảng dưới |
| [`device_info_plus`](https://pub.dev/packages/device_info_plus) | 13.3.0 | BSD-3-Clause | |
| [`just_audio`](https://pub.dev/packages/just_audio) | 0.10.6 | MIT | Tệp LICENSE ghi có kèm ExoPlayer, Apache-2.0 |
| [`material_ui`](https://pub.dev/packages/material_ui) | 1.14.0 | BSD-3-Clause | |
| [`path_provider`](https://pub.dev/packages/path_provider) | 2.1.7 | BSD-3-Clause | |
| [`share_plus`](https://pub.dev/packages/share_plus) | 13.3.1 | BSD-3-Clause | |

Các gói gián tiếp trong `pubspec.lock` dùng BSD-3-Clause, MIT hoặc Apache-2.0. Danh sách đầy đủ cho app chính tự sinh từ `LicenseRegistry` (US-40).

## Thư viện trong `sherpa_onnx` 2.0.4

| Thành phần | License | Nguồn, ghi chú |
| --- | --- | --- |
| ONNX Runtime | MIT | [microsoft/onnxruntime](https://github.com/microsoft/onnxruntime); bản Android lấy từ `csukuangfj/onnxruntime-libs` |
| espeak-ng, piper-phonemize | Không còn | Gỡ từ bản 2.0.0 ([#4055](https://github.com/k2-fsa/sherpa-onnx/pull/4055)); US-02 xác nhận lại trên tệp nhị phân |
| Thư viện khác được build kèm (kaldi-native-fbank, kaldifst, openfst, kissfft, utf8proc, simple-sentencepiece…) | **chờ US-02** | Khai báo trong [`cmake/`](https://github.com/k2-fsa/sherpa-onnx/tree/v2.0.4/cmake). Chưa kiểm từng license |

## Model

| Thành phần | License | Nguồn, ghi chú |
| --- | --- | --- |
| `kokoro-int8-multi-lang-v1_0` | Apache-2.0 | [hexgrad/Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) và tệp LICENSE trong gói. Model card nêu dữ liệu huấn luyện có Koniwa (CC BY 3.0) và SIWIS (CC BY 4.0); có phải ghi công trong app không: **chờ US-02** |
| `kitten-nano-en-v0_8-int8` | Apache-2.0 | [KittenML/kitten-tts-nano-0.8-int8](https://huggingface.co/KittenML/kitten-tts-nano-0.8-int8) và tệp LICENSE trong gói |
| `kitten-micro-en-v0_8` | Apache-2.0 | [KittenML/kitten-tts-micro-0.8](https://huggingface.co/KittenML/kitten-tts-micro-0.8) và tệp LICENSE trong gói |

Model không commit vào repo; `tool/fetch_models.py` tải từ release [`tts-models`](https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models) của sherpa-onnx và kiểm SHA256.

## Từ điển phát âm

| Thành phần | License | Nguồn, ghi chú |
| --- | --- | --- |
| `lexicon-us-en.txt`, `lexicon-gb-en.txt` (trong gói Kokoro) | Apache-2.0 theo repo nguồn | [Script tạo tệp](https://github.com/k2-fsa/sherpa-onnx/blob/v2.0.4/scripts/kokoro/v1.0/generate_lexicon_en.py) lấy dữ liệu gold và silver của [hexgrad/misaki](https://github.com/hexgrad/misaki). README của misaki không nêu nguồn gốc hai bộ dữ liệu này: **chờ US-02** |
| `lexicon-en-us.txt` (tải riêng, dùng cho Kitten) | **chờ US-02** | Release `tts-models` không ghi license. Đầu tệp ghi nguồn là "CMUDict + en_list + compounds". [CMUdict](https://github.com/cmusphinx/cmudict/blob/master/LICENSE) có license dạng BSD. `en_list` trùng tên tệp [`dictsource/en_list`](https://github.com/espeak-ng/espeak-ng/blob/master/dictsource/en_list) của espeak-ng (GPL-3.0); chưa xác nhận có phải cùng nguồn không |

**Không đưa `lexicon-en-us.txt` vào app chính trước khi US-02 làm rõ nguồn `en_list`.**

## File âm thanh mẫu trong repo

33 file ở `docs/spikes/us-01-samples/` do `tool/host_run.dart` sinh từ ba model trên, văn bản đọc viết riêng cho US-01. Ba model đều Apache-2.0. File của Kitten sinh bằng `lexicon-en-us.txt`; việc này có tạo nghĩa vụ gì cho file âm thanh không: **chờ US-02**.
