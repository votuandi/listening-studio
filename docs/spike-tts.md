# US-01: benchmark Kokoro và Kitten

**Trạng thái: chưa đo trên máy thật. Gate 1 chưa đạt.** App benchmark và file mẫu đã sẵn sàng. Ngày 2026-12-24 chủ dự án quyết định đo máy thật sau và phát triển tiếp trên máy ảo; phần đo (AC1, AC3) là nợ phải trả trước khi phát hành. Model mặc định và ngưỡng chuyển bên dưới là **tạm thời**. Số từ máy ảo và máy dev chỉ chứng minh luồng chạy đúng.

- App: `spikes/tts_benchmark` (Flutter 3.50.3, `sherpa_onnx` 2.0.4). Mã thử nghiệm, bỏ đi sau Gate 1.
- File mẫu để nghe ngay: `docs/spikes/us-01-samples/<model>/` (sinh trên máy dev, nén AAC 48 kbps; nghe WAV gốc trong app).

## Số liệu máy thật (AC1)

Nợ `before_release`: cần một máy Android RAM 4 GB, một máy Android RAM 3 GB và một iPhone.

| Máy | HĐH | RAM | Model | Luồng | Load | RTF 100 từ | RAM peak | Dung lượng model |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Android RAM 4 GB | chưa đo | | cả 3 model | | | | | |
| Android RAM 3 GB | chưa đo | | cả 3 model | | | | | |
| iPhone | chưa đo | | cả 3 model | | | | | |

Dung lượng đã biết, không phụ thuộc máy:

| Model | Tệp ONNX | Cần trên máy (ONNX, giọng, token, từ điển) | Gói tải `.tar.bz2` gốc |
| --- | --- | --- | --- |
| `kokoro-int8-multi-lang-v1_0` | 109 MB | 148 MB | 126 MB |
| `kitten-nano-en-v0_8-int8` | 23 MB | 32 MB | 30 MB |
| `kitten-micro-en-v0_8` | 39 MB | 49 MB | 42 MB |

Gói Kokoro có thể nhỏ hơn: `voices.bin` 27 MB chứa 54 giọng mọi ngôn ngữ, app chỉ dùng khoảng 10.

`integration_test/benchmark_test.dart` đi hết user journey trên máy ảo với cả 3 model: đo, lưu số liệu, ghi 10 mẫu mỗi model, bấm nghe. Kết quả nằm ở check `android-integration` của PR 2; log có cả bảng số đo của máy ảo, gồm độ trễ UI. Số đó không dùng cho Gate 1, độ trễ UI phải xem lại trên máy thật.

## Cách đo

1. `cd spikes/tts_benchmark && fvm flutter pub get && python3 tool/fetch_models.py`
2. Android: `fvm flutter build apk --release --target-platform android-arm64` (máy 32 bit: `android-arm`), rồi `adb install build/app/outputs/flutter-apk/app-release.apk`. iPhone: trên Mac, `fvm flutter run --release` với team ký của chủ dự án.
3. Máy sạc trên 50%, tắt tiết kiệm pin, để nguội 5 phút. Mở app lần đầu để app chép model, rồi tắt hẳn app.
4. Với **từng model**: mở app, chỉ chọn model đó, 4 luồng, bấm **Benchmark**; xong thì tắt hẳn app. Mỗi lần mở app đo một model vì bộ nhớ model trước có thể chưa trả lại hệ điều hành. Lặp lại với 2 luồng.
5. Bấm nút chia sẻ để lấy tệp JSON của máy. `fvm dart run tool/report.dart may1.json may2.json may3.json` in ra bảng.
6. Nghe các file mẫu trong app, ghi nhận xét vào mục Nghe so sánh.

RTF là thời gian sinh chia thời lượng audio, trung vị 3 lần đọc đoạn 100 từ theo từng câu, sau một câu khởi động. RAM peak là RSS cả tiến trình, lấy mẫu mỗi 50 ms. Mỗi kết quả lưu loại build lúc đo, nên số đo bằng bản debug không bị tính cho Gate 1 sau khi cài đè bản release. Nếu hệ điều hành dừng app vì hết RAM, lần đo đó hiện "bị dừng giữa chừng" khi mở lại; đó cũng là kết quả cần ghi.

## File mẫu (AC2)

Mỗi model có 10 mẫu: `01`–`05` câu thường, `06`–`07` số, giờ, tiền, `08` đánh vần tên, `09`–`10` Anh-Anh, và thêm `00-passage` là đoạn 100 từ. Số và giờ được viết thành chữ bằng tay vì `TextPrep` chưa có.

**Kitten không có giọng Anh-Anh**, nên mẫu `09`–`10` của Kitten đọc bằng giọng Mỹ. AC đòi "2 câu giọng Anh-Anh cho mỗi model"; phần này Kitten không đáp ứng được, cần chủ dự án chấp nhận.

Khi sinh file có cho Whisper `base.en` chép lại 33 file trên máy dev, kết quả gần đúng nguyên văn. **Lần chạy này không lưu log nên không tính là bằng chứng.** Hai chỗ cần nghe bằng tai: Kokoro `08-spelling` (Whisper nghe "P-A-R" thành "P, D") và Kokoro `00-passage` (mất chữ "a" trong "a local writer").

### Nghe so sánh

Chưa có nhận xét của người nghe.

## Kết luận (AC3)

**Tạm thời, chờ đo máy thật.** Các story sau dùng giá trị này và đặt ở một chỗ để đổi được sau khi đo:

- Mặc định: Kokoro-82M v1.0 int8. Đây là model duy nhất trong ba model có giọng Anh-Anh.
- Gói Nhẹ: Kitten nano v0.8 int8. Cân nhắc Kitten micro nếu nghe hay hơn rõ và máy 3 GB chịu được.
- Ngưỡng chuyển sang gói Nhẹ: RTF > 1.0 với đoạn 100 từ, hoặc RAM < 4 GB.

Sau khi đo: điền bảng AC1, giữ hoặc đổi ba giá trị trên, rồi mới ghi Gate 1 đạt.

Trên máy dev x86 (đang chạy việc khác) Kokoro int8 có RTF trên 1. Điều này không nói lên tốc độ điện thoại ARM, nhưng là lý do phải đo thật trước khi giữ Kokoro làm mặc định.

## Giọng Kokoro sẽ dùng (AC4)

`sid` là chỉ số giọng trong `kokoro-int8-multi-lang-v1_0`. Điểm lấy từ [VOICES.md](https://huggingface.co/hexgrad/Kokoro-82M/blob/main/VOICES.md) của tác giả model.

| sid | Giọng | Vùng | Giới tính | Điểm |
| --- | --- | --- | --- | --- |
| 3 | `af_heart` | US | Nữ | A |
| 2 | `af_bella` | US | Nữ | A- |
| 9 | `af_sarah` | US | Nữ | C+ |
| 16 | `am_michael` | US | Nam | C+ |
| 14 | `am_fenrir` | US | Nam | C+ |
| 18 | `am_puck` | US | Nam | C+ |
| 21 | `bf_emma` | UK | Nữ | B- |
| 22 | `bf_isabella` | UK | Nữ | C |
| 26 | `bm_george` | UK | Nam | C |
| 25 | `bm_fable` | UK | Nam | C |

Mười giọng, mỗi nhóm vùng và giới tính có ít nhất 2, đủ cho hội thoại 4 người. Giọng nam điểm thấp hơn giọng nữ; nên nghe thử trước khi chốt ở US-09.

## Phát hiện ảnh hưởng story khác

1. **`sherpa_onnx` từ 2.0 không còn dùng espeak-ng.** `dataDir` và `lang` bị bỏ qua, engine đọc theo tệp từ điển. US-02 cần đánh giá lại câu hỏi GPL theo bản này. Từ điển của Kitten ghi nguồn `en_list`, trùng tên tệp GPL-3.0 của espeak-ng; chi tiết ở `docs/licenses.md`.
2. **Từ ngoài từ điển bị bỏ qua, không báo lỗi cho app.** Từ điển Mỹ của Kokoro thiếu cả dạng biến đổi thông thường: "students", "questions", "tickets", "minutes", "wanted", "opened", và tên riêng như "Nguyen", "Hargreaves". Từ điển của Kitten thiếu "or", "her". Dùng nguyên trạng thì bài nghe mất từ. Cần một bước G2P trước engine (thêm quy tắc đuôi từ và cách xử lý từ lạ), truyền âm vị qua `phonemeCodepoints`, hoặc bổ sung từ điển (US-02, US-08, US-16).
3. **Chữ số cũng bị bỏ qua**, nên `TextPrep` (US-16) là bắt buộc, không chỉ để đọc hay hơn.
4. **Kitten làm sập cả app khi một lần gọi quá dài.** Đưa nguyên đoạn khoảng 100 từ vào một lần gọi làm ONNX Runtime `abort` tiến trình ("invalid expand shape"), Dart không bắt được. Từng câu thì chạy ổn. US-08 phải chặn độ dài trước khi gọi.
5. **Đổi Anh-Mỹ và Anh-Anh phải nạp lại engine**, vì từ điển gắn với engine lúc khởi tạo. Hội thoại trộn hai giọng vùng nên gom câu theo vùng, hoặc dùng âm vị tính sẵn.
