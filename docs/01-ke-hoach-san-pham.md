# Phân tích và kế hoạch sản phẩm

Listening Studio là app di động (iOS và Android) giúp giáo viên tiếng Anh tạo bài nghe: một đoạn văn do một người đọc, hoặc hội thoại 2–4 nhân vật. Âm thanh được sinh bằng model text-to-speech chạy ngay trên máy, không cần mạng, rồi xuất ra MP3/M4A/WAV để phát trên loa lớp, USB hay gửi qua Zalo.

## 1. Người dùng và bài toán

- **Người dùng chính:** giáo viên tiếng Anh THCS/THPT và trung tâm ngoại ngữ, dùng Android tầm trung (RAM 3–6 GB) hoặc iPhone.
- **Bài toán:** sách và đề thi có transcript nhưng không phải lúc nào cũng có file nghe đúng nội dung giáo viên muốn. Thu âm tự làm thì mất công, giọng một người khó đóng nhiều vai, dịch vụ TTS cloud thì tốn phí và cần mạng.
- **Giá trị:** gõ hoặc import nội dung, gán giọng cho từng nhân vật, bấm một nút là có bài nghe theo cấu trúc đề thi (beep, câu dẫn, phát 2 lần, thời gian đọc câu hỏi).

## 2. Phạm vi chức năng

| Nhóm | Yêu cầu gốc | Bổ sung để dùng được trong lớp |
| --- | --- | --- |
| Đoạn văn | Nhập tay, import .txt / .doc / .docx | Tách câu tự động, xem trước dạng câu, sửa từng câu |
| Hội thoại | Thêm từng lượt (nhân vật + lời thoại); import Excel cột A = nhân vật, cột B = lời thoại | Nhận cả .csv; gán giọng từng nhân vật (tự xen kẽ nữ/nam); kéo thả đổi thứ tự |
| Giọng đọc | 2–4 người | Accent Mỹ / Anh; nghe thử trước khi gán |
| Điều khiển | — | Tốc độ 0.7–1.2x; nghỉ giữa câu, giữa lượt; tag `[pause N]`; phát lại N lần kèm "Now listen again"; beep |
| Phát âm | — | `{spell:SMITH}` đánh vần; `{digits:0912…}` đọc từng chữ số; từ điển phát âm cho tên riêng |
| Xuất | File âm thanh | MP3 (loa kéo, USB), M4A (nhẹ), WAV (gốc); transcript PDF/TXT; chia sẻ |
| Quản lý | — | Thư viện project; cache theo câu để sửa một câu chỉ tạo lại câu đó |

**Phi chức năng:** chạy offline hoàn toàn; bản cài nhẹ (≤ 35 MB Android, model tải sau); máy tầm trung tạo được bài 3 phút trong khoảng 3 phút; không treo UI; âm thanh rõ, phát âm chuẩn là đủ, không cần biểu cảm.

**Quyết định phạm vi:** MVP không hỗ trợ .doc (Word 97–2003) và .xls vì Dart không có parser tốt cho định dạng nhị phân; app hướng dẫn lưu lại thành .docx / .xlsx (US-15).

## 3. Chọn model TTS

| Model | Dung lượng | Giọng | Ưu điểm | Nhược điểm |
| --- | --- | --- | --- | --- |
| **Kokoro-82M int8** (chọn) | khoảng 80–100 MB | Khoảng 20+ giọng tiếng Anh, US và UK, nam và nữ | Chất lượng tốt nhất trong nhóm model nhỏ; một model cho mọi giọng (mỗi giọng là một vector nhỏ); Apache 2.0 | Chậm hơn Kitten; cần benchmark máy yếu |
| **Kitten TTS v0.8** (gói Nhẹ) | Nano int8 khoảng 25 MB; có bản micro 40M, mini 80M tham số | 8 giọng (4 nam, 4 nữ), chỉ Mỹ | Rất nhẹ và nhanh; Apache 2.0 | Bản nano int8 có báo lỗi; không có giọng Anh-Anh |
| Supertonic 3 | khoảng 305 MB | Bộ giọng cố định | Rất nhanh, tự đọc số, ngày, tiền | Nặng; license OpenRAIL có giới hạn sử dụng |
| Piper | khoảng 60 MB mỗi giọng | Mỗi giọng một model | Ổn định | Hội thoại 4 người phải tải 4 model |
| TTS hệ điều hành (dự phòng) | 0 MB | Tuỳ máy | Không tốn dung lượng | Chất lượng không đồng nhất giữa các máy |

Kokoro được chọn vì có cả giọng Anh-Anh lẫn Anh-Mỹ và đủ giọng phân biệt rõ cho 4 nhân vật. Kitten là gói Nhẹ cho máy yếu. TTS hệ điều hành (`TextToSpeech.synthesizeToFile`, `AVSpeechSynthesizer.write`) là phương án 0 MB (US-37). Số liệu thật chốt ở Gate 1 (US-01).

## 4. Công nghệ

| Lớp | Lựa chọn | Ghi chú |
| --- | --- | --- |
| UI | Flutter, Riverpod, go_router, Material 3 theo `design/tokens.json` | Một codebase Android + iOS |
| TTS | `sherpa_onnx` | Package Flutter chính thức; chạy Kokoro, Kitten, Piper, VITS qua một API; Android và iOS |
| Import .docx | `archive` + `xml` | Đọc `word/document.xml`, mỗi `<w:p>` là một đoạn |
| Import Excel | `archive` + `xml` (.xlsx), `csv` | Tự nhận dòng tiêu đề, cảnh báo ô trống |
| Chuẩn hoá văn bản | Module Dart `TextPrep` (US-16) | Số, giờ, tiền, viết tắt, tag |
| Encode | Platform channel: MediaCodec (Android), AVAudioConverter (iOS) cho AAC; LAME qua `dart:ffi` cho MP3 | Không dùng ffmpeg-kit (nặng, đã ngừng phát triển) |
| Phát | `just_audio` | Phát nền, điều khiển trên màn hình khoá |
| Lưu trữ | `drift` (SQLite) | Project, nhân vật, lượt thoại, cache audio, lịch sử xuất |
| Tải model | `background_downloader` | Tải tiếp khi mất mạng, kiểm SHA256, đọc `manifest.json` trên CDN |

## 5. Kiến trúc và pipeline

```
Input (text / docx / xlsx / csv)
  → Parse thành Script { segments: [ {speaker, text} ] }
  → TextPrep: chuẩn hoá + tách câu (Kokoro giới hạn khoảng 510 token mỗi lần)
  → Mỗi câu: tra cache theo hash(text + voice + speed + model + modelVersion)
        ├ có → dùng lại
        └ chưa → TtsEngine (sherpa-onnx, isolate riêng) sinh PCM 24 kHz
  → Mixer: chuẩn hoá âm lượng, khoảng lặng, beep, câu dẫn, lặp N lần
  → WAV + timeline.json → Encoder (M4A / MP3) → lưu, chia sẻ
```

**Mô hình dữ liệu (US-05):** `projects` (id, title, type, accent, settings_json, created_at, updated_at) · `characters` (id, project_id, name, voice_id, order) · `segments` (id, project_id, character_id, text, order, paragraph_index) · `audio_cache` (hash, file_path, duration_ms, model_id) · `exports` (id, project_id, format, file_path, size) · `pronunciations` (word, replacement).

**Tối ưu dung lượng:** bản cài không chứa model; chỉ build arm64 và armeabi-v7a, phát hành App Bundle; file xuất AAC 64 kbps mono khoảng 0,5 MB/phút thay vì WAV khoảng 2,9 MB/phút.

**Tối ưu tốc độ:** sinh theo từng câu để nghe thử ngay; cache theo câu; chỉnh tốc độ bằng tham số `speed` của model (không time-stretch); Android chạy foreground service khi tạo bài dài; tự chuyển gói Nhẹ khi máy chậm.

## 6. Phase 2: AI tạo câu hỏi trắc nghiệm

Transcript đã có sẵn nên LLM chỉ cần đọc chữ, không cần nghe audio.

| Lựa chọn | Dung lượng | Thiết bị | License / điều khoản |
| --- | --- | --- | --- |
| Gemma 4 E2B (đề xuất) | Cỡ vài GB | Máy tầm trung–khá, nên RAM ≥ 6 GB | Apache 2.0 |
| Qwen3 0.6B / 1.7B | Vài trăm MB đến khoảng 1 GB | Máy yếu hơn | Apache 2.0; câu hỏi kém hơn rõ rệt |
| Apple Foundation Models (iOS 26+) | 0 MB | Máy có Apple Intelligence | Miễn phí; theo danh sách cấm dùng của Apple |
| Gemini Nano (ML Kit Prompt API) | 0 MB | Rất ít máy (Pixel 9/10, một số flagship); API Alpha | Miễn phí; điều khoản ML Kit GenAI |

Thư viện Flutter: `flutter_gemma` (Gemma 4, Qwen3, Phi-4 Mini; gói tuỳ chọn gọi Gemini Nano và Apple Foundation Models). Tránh Gemma 3 và Llama vì license riêng phức tạp.

- **Chi phí:** không có phí theo lượt gọi. Chỉ tốn băng thông tải model, phí tài khoản developer, pin và dung lượng máy người dùng. Apache 2.0 chỉ yêu cầu giữ LICENSE/NOTICE.
- **Google Play:** app có nội dung do AI tạo, kể cả app năng suất dùng AI để cải thiện tính năng, phải có chức năng báo cáo nội dung xúc phạm ngay trong app; nên lưu tài liệu test an toàn.
- **App Store:** dùng Apple Foundation Models thì tuân thủ yêu cầu sử dụng của Apple; chạy on-device nên khai báo quyền riêng tư đơn giản.
- **Chất lượng:** model 2–4B sẽ có lỗi. Ép output JSON theo schema, kiểm tự động (đủ 4 phương án, không trùng, câu trích dẫn có thật trong transcript), giáo viên bắt buộc duyệt và sửa.
- **Liên kết 1001 bộ đề:** câu hỏi có đúng định dạng 4 phương án, 1 đáp án đúng; dùng chung định dạng export để giáo viên trộn mã đề, in và chấm bằng camera.

## 7. Rủi ro cần kiểm chứng sớm

1. **License espeak-ng (GPL-3.0):** Kokoro và Kitten dùng espeak-ng để chuyển chữ thành âm vị. Cần biết `sherpa_onnx` liên kết nó thế nào và rủi ro khi bán app closed-source; hướng tránh là G2P dạng lexicon hoặc malsami (US-02).
2. **Tốc độ Kokoro int8** trên máy Android tầm 3–4 triệu đồng (US-01).
3. **Đánh vần và đọc số** theo dạng IELTS Part 1 (US-16, US-27).
4. **Encode MP3 trên iOS** qua LAME (US-32).

## Nguồn

- [sherpa_onnx trên pub.dev](https://pub.dev/packages/sherpa_onnx)
- [KittenTTS trên GitHub](https://github.com/KittenML/KittenTTS)
- [Supertonic trên Hugging Face](https://huggingface.co/Supertone/supertonic)
- [Gemma 4 – Google](https://blog.google/innovation-and-ai/technology/developers-tools/gemma-4/)
- [flutter_gemma trên pub.dev](https://pub.dev/documentation/flutter_gemma/)
- [ML Kit GenAI APIs](https://developers.google.com/ml-kit/genai)
- [Google Play – AI-Generated Content policy](https://support.google.com/googleplay/android-developer/answer/14094294)
- [Apple – Acceptable use requirements for the Foundation Models framework](https://developer.apple.com/apple-intelligence/acceptable-use-requirements-for-the-foundation-models-framework/)
