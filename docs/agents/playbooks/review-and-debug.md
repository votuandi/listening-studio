# Review và gỡ lỗi

## Review

Đọc AC của story, `docs/agents/rules.md`, diff từ base đến head và bằng chứng kiểm chứng. Thứ tự ưu tiên khi soát:

1. Bài nghe sai nội dung: câu bị mất, lặp hoặc sai thứ tự; tag `[pause]`, `{spell:}`, `{digits:}` bị đọc thành chữ; số, giờ, tiền đọc sai; văn bản hiển thị bị chuẩn hoá theo bản đọc.
2. Cache sai: sửa câu, đổi giọng, tốc độ hay model mà vẫn phát audio cũ; khoá cache thiếu thành phần; câu bị huỷ giữa chừng lọt vào cache.
3. Lệch thời gian: highlight, mốc transcript hay vạch "Lần 1 / Lần 2" không lấy từ `timeline.json`; thời lượng file khác timeline.
4. Mất dữ liệu: migration Drift thiếu bước, tự lưu mất quá 1 giây, xoá project không có hoàn tác, model tải dở bị coi là đã cài.
5. Nội dung bài nghe, transcript hay file âm thanh bị gửi ra ngoài máy, kể cả trong log báo lỗi hay crash report.
6. Quyền mua trong app bị lọt hoặc chặn nhầm; màn hình tự kiểm gói thay vì qua lớp quyền.
7. Việc nặng chạy trên isolate UI (TTS, parse .docx/.xlsx, ghép, encode) gây giật; job tạo bài chết khi tắt màn hình trên Android.
8. Hồi quy ở tính năng khác, rồi mới đến phong cách.

Mỗi phát hiện nêu: tệp và dòng, tình huống kích hoạt cụ thể, hành vi thực tế và mong đợi, ảnh hưởng tới giáo viên hoặc học sinh, cách kiểm lại. Phân biệt lỗi với sở thích. Không bịa phát hiện cho đủ số.

Một người viết trên một nhánh. Bàn giao review nêu SHA base và head, vùng thay đổi, lệnh đã chạy. Sau khi sửa, review lại các dòng đã đổi và chạy lại kiểm tra bị ảnh hưởng trên head cuối.

## Gỡ lỗi

1. Tái hiện bằng kịch bản nhỏ nhất; ghi thiết bị, hệ điều hành, phiên bản Flutter (`fvm flutter --version`), build, dữ liệu đầu vào (đoạn văn hoặc tệp import, giọng, tốc độ, model và phiên bản).
2. Lần theo ranh giới của pipeline: văn bản gốc, kết quả `TextPrep` (bản đọc, danh sách câu), khoá cache, PCM từ TtsEngine, kết quả `audio_mix`, `timeline.json`, file sau encoder. So giá trị trung gian với một vector đã biết.
3. Nêu một giả thuyết và quan sát nào sẽ bác bỏ nó. Thu quan sát đó trước khi sửa mã không liên quan. Lỗi runtime theo skill `dart-fix-runtime-errors`; lỗi bố cục theo `flutter-fix-layout-issues`; xung đột package theo `dart-resolve-package-conflicts`.
4. Sửa ở tầng sở hữu lỗi. Lỗi đọc sai hay tách câu: thêm vector tái hiện vào `test/fixtures/text_prep/vectors.json` trước, rồi sửa. Lỗi ghép, cache, timeline: thêm test tái hiện bằng PCM tổng hợp ngắn trước, rồi sửa.
5. Báo nguyên nhân gốc, cách sửa, kiểm chứng và giới hạn còn lại. Không ghi một kiểm tra bị bỏ qua là đã đạt.

Một bản sửa sẵn sàng khi bằng chứng cho thấy hành vi đúng và các kiểm tra bắt buộc đạt. Câu "mã trông đúng" không phải kiểm chứng.
