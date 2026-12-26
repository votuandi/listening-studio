# License của thành phần bên thứ ba

Kết luận của [US-02](stories/US-02.md), tra ngày 2026-12-24. Chi tiết và số đo G2P: [spikes/us-02-g2p.md](spikes/us-02-g2p.md). [US-40](stories/US-40.md) đưa danh sách này vào màn Giấy phép. Đây là tra cứu kỹ thuật, không phải tư vấn pháp lý.

## Tóm tắt

| Thành phần | License | Quyết định |
| --- | --- | --- |
| sherpa-onnx 2.0.4, ONNX Runtime 1.28.2 | Apache-2.0, MIT | Dùng |
| espeak-ng, `espeak-ng-data` | GPL-3.0-or-later | **Không dùng, không phân phối** |
| `lexicon-en-us.txt` | Sinh từ espeak-ng | **Không dùng** |
| `lexicon-us-en.txt`, `lexicon-gb-en.txt`, gói `malsami` | Một phần sinh từ espeak-ng, phần còn lại không rõ nguồn | **Không dùng** khi tác giả chưa làm rõ |
| CMUdict và luật tự viết | BSD-2-Clause | Dùng cho G2P |
| Kokoro-82M, Kitten nano, Kitten micro | Apache-2.0 | Dùng, đóng gói lại không kèm espeak |
| LAME 4.1 | LGPL-2.0-or-later | Dùng dạng thư viện động. **iOS chờ chủ dự án** |
| Package Flutter | BSD, MIT, Apache-2.0 | Dùng |

## Runtime

| Thành phần | Phiên bản | License | Nghĩa vụ |
| --- | --- | --- | --- |
| [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx/blob/v2.0.4/LICENSE) | 2.0.4 | Apache-2.0 | Kèm LICENSE |
| [ONNX Runtime](https://github.com/microsoft/onnxruntime/blob/v1.28.2/LICENSE) | 1.28.2 | MIT | Kèm LICENSE và [ThirdPartyNotices](https://github.com/microsoft/onnxruntime/blob/v1.28.2/ThirdPartyNotices.txt) |
| espeak-ng, piper-phonemize | không có | GPL-3.0-or-later | Không có trong bản 2.0.4 |

**espeak-ng đã ra khỏi tệp nhị phân.** Bản 2.0.0 gỡ nó ([#4055](https://github.com/k2-fsa/sherpa-onnx/pull/4055)). Đã quét `libsherpa-onnx-c-api.so` của 4 ABI Android và framework iOS trong gói pub 2.0.4: 0 chuỗi của espeak-ng (`phontab`, `phondata`, `espeak_*`…). Cùng phép quét trên bản arm64 1.13.8 ra 22 chuỗi. **Không hạ xuống bản 1.x**, vì bản đó liên kết tĩnh espeak-ng.

Thư viện được khai báo trong [`cmake/`](https://github.com/k2-fsa/sherpa-onnx/tree/v2.0.4/cmake) của sherpa-onnx. Đưa tất cả vào màn Giấy phép, kể cả khi một số có thể không nằm trong bản di động:

| Thành phần | Phiên bản | License |
| --- | --- | --- |
| [kaldi-native-fbank](https://github.com/csukuangfj/kaldi-native-fbank/blob/v1.23.3/LICENSE) | 1.23.3 | Apache-2.0 |
| [kaldi-decoder](https://github.com/k2-fsa/kaldi-decoder/blob/v0.6.5/LICENSE) | 0.6.5 | Apache-2.0 |
| [kaldifst](https://github.com/k2-fsa/kaldifst/blob/v1.9.2/LICENSE) | 1.9.2 | Apache-2.0 |
| [kaldi_native_io](https://github.com/csukuangfj/kaldi_native_io/blob/v1.23.2/LICENSE) | 1.23.2 | Apache-2.0 |
| [OpenFst](https://github.com/csukuangfj/openfst/blob/v1.8.5-2026-11-21/COPYING) | 1.8.5 | Apache-2.0 |
| [simple-sentencepiece](https://github.com/pkufool/simple-sentencepiece/blob/v0.7/LICENSE) | 0.7 | Apache-2.0 |
| [KISS FFT](https://github.com/mborgerding/kissfft/blob/febd4caeed32e33ad8b2e0bb5ea77542c40f18ec/COPYING) | febd4ca | BSD-3-Clause |
| [utf8proc](https://github.com/JuliaStrings/utf8proc/blob/v2.12.0/LICENSE.md) | 2.12.0 | MIT |
| [nlohmann/json](https://github.com/nlohmann/json/blob/v3.12.0/LICENSE.MIT) | 3.12.0 | MIT |
| [hclust-cpp](https://github.com/csukuangfj/hclust-cpp/blob/2026-02-25/LICENSE) | 2026-02-25 | BSD-2-Clause |
| [Eigen](https://gitlab.com/libeigen/eigen/-/blob/5.0.1/COPYING.README) | 5.0.1 | MPL-2.0, vài tệp BSD |

Eigen (MPL-2.0) chỉ đòi công khai tệp Eigen bị sửa. App không sửa, nên chỉ cần ghi nguồn.

## Model

| Thành phần | License | Nghĩa vụ |
| --- | --- | --- |
| [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) (`kokoro-int8-multi-lang-v1_0`) | Apache-2.0 | Kèm LICENSE. Ghi công Koniwa (CC BY 3.0) và SIWIS (CC BY 4.0) |
| [Kitten nano 0.8 int8](https://huggingface.co/KittenML/kitten-tts-nano-0.8-int8) | Apache-2.0 | Kèm LICENSE |
| [Kitten micro 0.8](https://huggingface.co/KittenML/kitten-tts-micro-0.8) | Apache-2.0 | Kèm LICENSE |

- **Không cho app tải thẳng gói `.tar.bz2` của sherpa-onnx.** Cả ba gói đều kèm thư mục `espeak-ng-data` (GPL-3.0) mà không có tệp license của nó. US-07 phải host gói riêng, chỉ gồm `model*.onnx`, `voices.bin`, `tokens.txt` và `LICENSE`.
- Koniwa và SIWIS là dữ liệu huấn luyện nêu trong model card. Chưa rõ CC BY có buộc ghi công với người dùng model không. Đề xuất vẫn ghi vì chỉ tốn hai dòng.
- Tác giả Kokoro nói dữ liệu huấn luyện gồm audio có license mở và audio tổng hợp từ TTS thương mại. Kitten không công bố dữ liệu huấn luyện. Phần này không kiểm chứng được từ bên ngoài.

## Dữ liệu phát âm

| Thành phần | Kết luận | Căn cứ |
| --- | --- | --- |
| [CMUdict](https://github.com/cmusphinx/cmudict/blob/74790861f652b15e4ac49015a90074ad62a27690/LICENSE), commit `7479086` | BSD-2-Clause, **dùng**. Kèm LICENSE và ghi nguồn Carnegie Mellon | README cho dùng thương mại không giới hạn |
| `lexicon-en-us.txt` (Kitten) | **Không dùng** | 2.914 trên 3.000 từ lấy ngẫu nhiên trùng từng ký tự với đầu ra espeak-ng 1.52. Tệp chứa 973 trong 1.194 từ chỉ có ở `en_list` của espeak-ng mà không có ở CMUdict. Chạy lại: `spikes/tts_benchmark/tool/lexicon_origin.py` |
| `lexicon-us-en.txt`, `lexicon-gb-en.txt` (Kokoro) | **Không dùng** | Gộp hai bộ của [misaki](https://github.com/hexgrad/misaki). Tác giả nói bộ silver [chạy từ espeak-ng 1.52](https://github.com/hexgrad/misaki/issues/51), bộ gold từ "một số dữ liệu IPA có sẵn" không nêu tên. Câu hỏi về license ([#107](https://github.com/hexgrad/misaki/issues/107), [#113](https://github.com/hexgrad/misaki/issues/113)) chưa được trả lời |
| [`malsami`](https://pub.dev/packages/malsami) 0.0.3 | **Không dùng** | Mã MIT nhưng kèm đúng bốn tệp gold và silver của misaki |
| [Britfone](https://github.com/JoseLlarena/Britfone) 3.0.1 | **Không đưa vào app** | Ghi MIT, nhưng nguồn gồm Wiktionary và các từ điển Collins, Oxford, Cambridge, MacMillan |

Bảng ngoại lệ, tên Việt Nam (`packages/text_prep/lib/src/vietnamese_names.dart`) và luật đoán từ lạ do agent viết tay cho dự án, không lấy từ từ điển nào ở bảng trên và chưa có người kiểm.

App đóng gói CMUdict ở `assets/g2p/cmudict.dict.gz` (nén gzip, nội dung không đổi, test kiểm SHA256) cùng `cmudict-LICENSE.txt`.

Dữ liệu sinh từ espeak-ng có phải tuân theo GPL không là câu hỏi pháp lý chưa ngã ngũ. [GPL-3.0 mục 2](https://spdx.org/licenses/GPL-3.0-or-later.html) nói đầu ra chỉ chịu GPL khi bản thân nội dung đó là tác phẩm phái sinh, và một từ điển chép hàng loạt phát âm từ `dictsource/` có thể bị xem như vậy. Đã có CMUdict thay thế nên không cần nhận rủi ro này.

33 file âm thanh mẫu ở `docs/spikes/us-01-samples/` là giọng đọc câu văn tự viết, không chứa từ điển hay mã espeak-ng. Giữ lại làm mẫu nội bộ, không đưa vào app.

Hai câu nghe mẫu trong app (`assets/samples/`, US-06) được tạo riêng bằng Kokoro (`bf_emma`) và Kitten nano với G2P từ CMUdict, không qua từ điển nào ở bảng trên. Tạo lại: `spikes/tts_benchmark/tool/pack_samples.dart`.

## LAME (MP3, US-32)

[LAME 4.1](https://sourceforge.net/projects/lame/files/lame/4.1/), GNU Library GPL 2.0 trở lên. App bán đóng mã vẫn dùng được với các điều kiện:

1. Build thành thư viện động riêng (`libmp3lame.so`, framework trên iOS), không gộp tĩnh vào app.
2. Build với `--disable-decoder`, vì app chỉ cần encode.
3. Màn Giấy phép ghi app dùng LAME, có link `https://lame.sourceforge.io/` và toàn văn LGPL.
4. Công khai mã nguồn LAME đúng phiên bản, script build và mọi bản vá.
5. Điều khoản sử dụng không được cấm người dùng sửa LAME cho mục đích riêng hay dịch ngược để gỡ lỗi việc sửa đó.

**iOS còn vướng:** LGPL đòi người dùng thay được bản LAME khác, nhưng app từ App Store được ký nên họ không tự thay được. Cách giảm rủi ro là công khai thêm object file và hướng dẫn liên kết lại. Cách tránh hẳn là không xuất MP3 trên iOS, chỉ M4A và WAV; cách này đổi AC của US-32.

Bằng sáng chế MP3: chương trình cấp phép [đã kết thúc ngày 2017-04-23](https://www.iis.fraunhofer.de/en/ff/amm/consumer-electronics/mp3.html). Tệp `libmp3lame/fft.c` có ghi chú của tác giả rằng đoạn mã bắt nguồn từ bản ông từng phát hành theo GPL; dự án LAME phân phối nó theo LGPL từ lâu.

## Package Flutter

License đọc từ tệp `LICENSE` trong gói đúng phiên bản ở `pubspec.lock` của `spikes/tts_benchmark`:

| Thành phần | Phiên bản | License |
| --- | --- | --- |
| Flutter SDK | 3.50.3 | BSD-3-Clause |
| `sherpa_onnx` và các gói native theo nền tảng | 2.0.4 | Apache-2.0 |
| `just_audio` | 0.10.6 | MIT và Apache-2.0 |
| AndroidX Media3 ExoPlayer (qua `just_audio`) | 1.4.1 | Apache-2.0 |
| `device_info_plus` | 13.3.0 | BSD-3-Clause |
| `material_ui` | 1.14.0 | BSD-3-Clause |
| `path_provider` | 2.1.7 | BSD-3-Clause |
| `share_plus` | 13.3.1 | BSD-3-Clause |

Mọi gói gián tiếp trong tệp khoá đó dùng BSD, MIT hoặc Apache-2.0.

App chính, theo `pubspec.lock` ở gốc repo:

| Thành phần | Phiên bản | License |
| --- | --- | --- |
| `flutter_riverpod`, `riverpod` | 3.5.0 | MIT |
| `go_router` | 18.2.1 | BSD-3-Clause |
| `material_ui` | 1.14.0 | BSD-3-Clause |
| `intl` | 0.20.3 | BSD-3-Clause |
| `drift`, `drift_flutter` | 2.36.0, 0.3.1 | MIT |
| `sqlite3` | 3.9.4 | MIT (SQLite đi kèm thuộc phạm vi công cộng) |
| `path_provider` | 2.1.7 | BSD-3-Clause |
| `shared_preferences` | 2.5.6 | BSD-3-Clause |
| `connectivity_plus`, `device_info_plus` | 7.3.2, 13.3.0 | BSD-3-Clause |
| `nm`, `dbus` (kéo theo bởi `connectivity_plus`, chỉ chạy trên Linux) | 0.6.0, 0.8.1 | MPL-2.0, không sửa mã nên chỉ cần ghi nguồn |
| `just_audio` | 0.10.6 | MIT và Apache-2.0 |
| `audio_session`; `rxdart` (kéo theo bởi `just_audio`) | 0.2.4, 0.28.0 | MIT, Apache-2.0 |
| `audio_service`, `audio_service_platform_interface`, `audio_service_web` (phát nền và màn hình khoá; bản web không vào app) | 0.18.19, 0.1.3, 0.1.4 | MIT |
| `flutter_cache_manager` (kéo theo bởi `audio_service` để tải ảnh bìa; app không dùng ảnh bìa) | 3.6.0 | MIT |
| `sqflite` và các gói theo nền tảng (kéo theo bởi `flutter_cache_manager`) | 2.4.8 | BSD-2-Clause |
| AndroidX Media và Core (qua `audio_service`) | 1.7.0, 1.13.1 | Apache-2.0 |
| AndroidX Media3 ExoPlayer (qua `just_audio`) | 1.4.1 | Apache-2.0 |
| `synchronized` (kéo theo bởi `just_audio`) | 3.6.1+3 | MIT |
| `xml`, `petitparser` (kéo theo bởi `xml` và `dbus`) | 7.2.0, 7.3.0 | MIT |
| `background_downloader` | 9.8.1 | BSD-3-Clause và MIT |
| AndroidX WorkManager, Preference, Core và kotlinx-serialization (qua `background_downloader`) | 2.11.0, 1.2.1, 1.17.0, 1.9.0 | Apache-2.0 |
| `archive`, `posix` | 4.8.0, 6.5.4 | MIT |
| `csv` | 9.0.0 | MIT |
| `file_picker` và các gói theo nền tảng (`android_file_picker` 2.4.1, `file_picker_darwin` 2.7.1) | 13.6.3 | MIT |
| `cross_file` (kéo theo bởi `file_picker`) | 0.3.5+5 | BSD-3-Clause |
| `share_plus`, `share_plus_platform_interface` | 13.3.1, 7.2.0 | BSD-3-Clause |
| `mime`, `url_launcher_platform_interface` và các gói web, Linux, Windows (kéo theo bởi `share_plus`; bản web, Linux, Windows không vào app) | 2.1.0, 2.3.2 | BSD-3-Clause |
| kotlinx-coroutines, AndroidX Core và Annotation (qua `share_plus`) | 1.11.0, 1.16.0, 1.9.1 | Apache-2.0 |
| `unorm_dart` (qua `packages/text_prep`) | 0.3.4 | MIT |
| `crypto`, `path`, `http`, `characters` | 3.0.8, 1.9.1, 1.7.0, 1.4.1 | BSD-3-Clause |
| `sherpa_onnx` và các gói native theo nền tảng (kèm ONNX Runtime và các thư viện ở mục Runtime) | 2.0.4 | Apache-2.0 |
| `drift_dev`, `build_runner` (chỉ dùng khi build và test) | 2.36.0, 2.17.2 | MIT, BSD-3-Clause |
| `fake_async` (chỉ dùng khi test) | 1.3.3 | Apache-2.0 |
| `analyzer` (chỉ dùng khi test) | 14.8.0 | BSD-3-Clause |

Gói dự kiến cho app chính. License theo pub.dev của bản mới nhất; kiểm lại theo `pubspec.lock` khi thêm gói:

| Thành phần | Bản đã tra | License |
| --- | --- | --- |
| `ffi` | 2.2.0 | BSD-3-Clause |

`excel` 4.0.6 (MIT) **không dùng**, dù license hợp lệ: bản này đòi `archive` 3 và `xml` dưới 7, còn app dùng `archive` 4 và `xml` 7 để đọc .docx, ép phiên bản thì không biên dịch được. App đọc .xlsx bằng `archive` và `xml` sẵn có (US-19).

## Font

[Baloo 2](https://github.com/google/fonts/blob/main/ofl/baloo2/OFL.txt) và [Be Vietnam Pro](https://github.com/google/fonts/blob/main/ofl/bevietnampro/OFL.txt): SIL OFL 1.1. Được đóng gói trong app bán tiền; phải kèm OFL và không bán font riêng. Tệp font và hai tệp `*-OFL.txt` nằm trong `assets/fonts/`, tải từ google/fonts ngày 2026-12-25.

## Khi thêm hoặc nâng cấp

- Thêm một dòng ở đây trong cùng PR: phiên bản, license, link, nghĩa vụ.
- Nâng `sherpa_onnx` thì quét lại tệp nhị phân: `strings -a <tệp .so> | grep -cE 'phontab|phondata|espeak-ng-data|espeak_Initialize'` phải ra 0.
