# Tính đúng của văn bản và âm thanh

Đọc sai một con số, mất một câu hay lặp một lượt thoại là cả lớp nghe sai đề. Áp dụng cho `packages/text_prep` (chuẩn hoá, tách câu, tag, từ điển phát âm: US-16, US-27, US-29), cache audio (US-24), `packages/audio_mix` và pipeline tạo bài (US-23, US-26, US-28, US-30), `timeline.json` (US-25, US-34) và encoder (US-31, US-32). Mỗi thay đổi đi qua các bước sau, theo thứ tự.

1. **Đọc AC và đúng mục** "Kiến trúc và pipeline" trong `docs/01-ke-hoach-san-pham.md`. Không đọc cả tệp kế hoạch.
2. **Viết test trước** bằng `package:test` (skill `dart-add-unit-test`). Test chạy qua bộ vector chung trong `test/fixtures/text_prep/vectors.json` (US-16 tạo): mỗi vector có `input`, `display`, `spoken`, `sentences`, và `note` khi cần. Không chép kỳ vọng vào từng test. Trường hợp biên từ AC: viết tắt (Mr., Dr., a.m., e.g.), số thập phân, dấu ba chấm, câu trong ngoặc kép, câu dài hơn ngưỡng token của model, tag sai cú pháp, tag lồng nhau.
3. **Bất biến**, gắn tag `property` (`@Tags(['property'])`), chạy trên ít nhất 1.000 văn bản sinh từ seed cố định:
   - Ghép lại các câu đã tách (bỏ khoảng trắng chuẩn hoá) ra đúng văn bản hiển thị: không mất, không lặp chữ nào.
   - Bản hiển thị giữ nguyên văn bản gốc; chỉ bản đưa vào TTS bị chuẩn hoá.
   - Mọi đoạn đưa vào TTS ngắn hơn ngưỡng token của model đã chốt ở US-01.
   - Cùng đầu vào, cùng từ điển phát âm thì cùng kết quả.
   - Thứ tự segment sau ghép đúng thứ tự trong editor; mỗi segment xuất hiện đúng số lần phát đã chọn.
4. **Hàm thuần.** `TextPrep` và `audio_mix` không đọc giờ máy, cấu hình, DB hay `Random()` không seed. Từ điển phát âm, tốc độ, khoảng nghỉ đi vào qua tham số.
5. **Khoá cache** là `hash(normalizedText + voiceId + speed + modelId + modelVersion)`. Đổi bất kỳ thành phần nào phải sinh lại đúng câu đó và chỉ câu đó. Đổi khoảng nghỉ, số lần phát, beep chỉ ghép lại, không sinh lại audio. Không ghi vào cache một câu bị huỷ giữa chừng.
6. **Ghép và cân bằng âm lượng.** Mỗi câu chuẩn hoá về cùng mức RMS (khoảng -18 dBFS), limiter -1 dBFS, fade 10 ms ở hai đầu, cắt khoảng lặng thừa của model. Kiểm bằng số đo trong test (độ lệch RMS ≤ 2 dB, không có mẫu vượt 0 dBFS), không bằng tai.
7. **Timeline là nguồn duy nhất** cho highlight transcript, mốc thời gian khi xuất và vạch "Lần 1 / Lần 2". Tổng thời lượng trong `timeline.json` khớp số mẫu của file WAV; test so sánh đến từng mẫu.
8. **Encoder.** Kiểm file đầu ra bằng cách đọc lại header và thời lượng (sai lệch ≤ 50 ms so với WAV gốc), không chỉ kiểm lệnh chạy xong. MP3 và M4A phải mở được bằng trình phát của hệ điều hành trong integration test.
9. **Hiệu năng.** Đo bằng test có `Stopwatch` hoặc số liệu của `android.py integration`, theo ngưỡng trong AC (US-16: 5.000 từ < 200 ms; US-30: bài 5 phút < 1 giây). Không ước lượng bằng cảm giác.
10. **Khi tìm ra lỗi:** thêm vector hoặc test tái hiện trước, rồi mới sửa. Không sửa kỳ vọng cho khớp mã.

Khi vector và AC khác nhau, AC thắng; nếu AC tự mâu thuẫn, dừng, ghi trong backlog và hỏi chủ dự án.

## Thiết bị

Tốc độ sinh giọng (RTF), RAM và việc chạy nền khi tắt màn hình chỉ kiểm được trên máy thật. Báo rõ máy, hệ điều hành, model và gói giọng. Máy ảo chỉ chứng minh luồng chạy đúng, không chứng minh tốc độ.

## Dấu hiệu làm sai

Chuẩn hoá văn bản ngay trong widget; khoá cache thiếu `modelVersion`; TTS chạy trên isolate UI; time-stretch để đổi tốc độ thay vì tham số `speed`; highlight tính từ ước lượng thời lượng thay vì `timeline.json`; xoá vector khó để test qua.
