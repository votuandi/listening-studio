# US-02: license espeak-ng và phương án G2P

Ngày 2026-12-24. License từng thành phần: [../licenses.md](../licenses.md).

## Kết luận: hướng (b), thay G2P

App tự đổi chữ thành âm vị bằng **CMUdict (BSD-2-Clause) cộng luật tự viết**, rồi truyền âm vị cho `sherpa_onnx` qua `phonemeCodepoints`. App không chứa espeak-ng, dữ liệu của nó, hay từ điển sinh từ nó. Model mặc định không đổi.

| Hướng | Đánh giá |
| --- | --- |
| (a) Dùng espeak-ng | Loại. Bản 1.x của `sherpa_onnx` liên kết tĩnh espeak-ng (GPL-3.0), nên phân phối app đóng mã sẽ vi phạm GPL. Bản 2.x đã bỏ nó |
| **(b) Thay G2P** | **Chọn.** Đạt ngưỡng 2%, chạy được với cả Kokoro và Kitten |
| (c) Mở mã nguồn phần liên quan | Loại. GPL áp lên cả app được liên kết, không chỉ lên phần gọi espeak-ng |

Chỉ dùng các từ điển đi kèm model cũng không đủ, vì hai lý do:

- **License:** `lexicon-en-us.txt` của Kitten là đầu ra espeak-ng. Từ điển của Kokoro và gói `malsami` có một phần như vậy, phần còn lại không rõ nguồn.
- **Mất từ:** engine bỏ qua từ ngoài từ điển mà không báo cho app. Từ điển Mỹ của Kokoro thiếu 11 trong 200 từ dưới đây, gồm "students", "questions", "wanted".

## Kết quả trên 200 từ (AC3)

Danh sách: [`exam_words.tsv`](../../spikes/tts_benchmark/assets/g2p/exam_words.tsv), 200 từ theo chủ đề hay gặp trong bài nghe, do agent chọn, không lấy từ thống kê đề thi. **Phiên âm đối chiếu Mỹ và Anh cũng do agent viết, chưa có người nào kiểm**; chúng được commit trước khi chỉnh luật. Từ không đọc được cũng tính là sai.

| Giọng | Lần chạy đầu | Sau khi chỉnh | Ngưỡng |
| --- | --- | --- | --- |
| Anh-Mỹ | 4/200 (2,0%) | **0/200** | 2% |
| Anh-Anh | 16/200 (8,0%) | **0/200** | 2% |

**0/200 là số sau khi sửa theo chính danh sách này**, và chỉ có nghĩa là G2P khớp với phiên âm của agent. Nếu agent viết sai một phiên âm thì phép đo này không phát hiện được. Hai phép kiểm dưới đây dùng nguồn khác để đối chiếu.

### Từ ngoài danh sách

1.494 từ thông dụng để riêng, không dùng khi chỉnh, so với từ điển gold của misaki và Britfone (chỉ dùng trên máy dev):

| Giọng | Khác từ điển đối chiếu | Lỗi thật theo agent xem từng từ |
| --- | --- | --- |
| Anh-Mỹ | 78 (5,2%) | khoảng 4 (0,3%) |
| Anh-Anh | 38 (2,5%) | khoảng 17 (1,1%) |

Phép so này coi mọi nguyên âm yếu là một; so chặt như AC3 thì hai số là 7,0% và 7,1%. Phần lớn khác biệt là hai cách đọc cùng đúng, ví dụ "finance", "advice", hay động từ và danh từ "transport". Cột cuối là nhận định của agent, chưa có người bản ngữ xác nhận.

Lỗi thật đã biết, giữ nguyên để số đo còn trung thực, sửa khi làm US-16:

- Cả hai giọng: engineering, inventory (sai trọng âm), convert, yeah.
- Anh-Anh: cause, auction, graphic, graphics, status, beta, guarantee, guaranteed, warranty, whatever, somewhat, webmaster, para.
- Anh-Anh: ngoại lệ không áp cho dạng biến đổi. "schedule" đọc /ʃ/ nhưng "scheduled" đọc /sk/; "laboratories" cũng lệch so với "laboratory".
- Chữ cái A được phân biệt với mạo từ bằng vị trí và chữ hoa. Còn sai khi chữ cái A mở đầu câu ("A is correct.") hoặc khi mạo từ viết hoa trong tiêu đề ("Buy A Car").

### Nghe lại bằng máy

Kokoro int8 đọc cả 200 từ trong câu "Please write the word … on the board." bằng `af_heart` và `bf_emma`, rồi Whisper `base.en` chép lại. Bỏ khác biệt chính tả, số viết bằng chữ số và từ đồng âm (bored/board, weather/whether), còn:

- Anh-Mỹ 2/200: "clothes" nghe thành "close", "visited" thành "visit it". Dùng từ điển gốc của Kokoro cũng nghe nhầm y như vậy.
- Anh-Anh 1/200: "although" nghe thành "also".

Whisper đoán theo ngữ cảnh nên đây chỉ là kiểm phụ. Mẫu để nghe bằng tai: [us.m4a](us-02-samples/us.m4a), [uk.m4a](us-02-samples/uk.m4a).

Kitten nano đọc 9 mẫu từ cùng G2P, Whisper chép lại đúng nguyên văn.

## Độ phủ

Số từ không có cách đọc trong 5.000 từ tiếng Anh thông dụng trên web (từ 3 chữ cái trở lên):

| Nguồn | Thiếu |
| --- | --- |
| CMUdict cộng luật | 62, phần lớn là viết tắt như "faq", "gmt" |
| `lexicon-en-us.txt` | 87 |
| Từ điển Anh-Anh của Kokoro | 475 |
| Từ điển Mỹ của Kokoro | 525 |

## Cách hoạt động

1. Tra bảng ngoại lệ viết tay, rồi CMUdict (khoảng 126.000 từ, giọng Mỹ).
2. Không có thì thử bỏ đuôi (-s, -ed, -ing, -ly), đổi chính tả Anh sang Mỹ, rồi tách từ ghép.
3. Giọng Anh-Anh suy từ mục Mỹ: bỏ r cuối âm tiết, đổi nguyên âm ("bath", "hot", "home"), thêm /j/ ("new", "student"). Khoảng 120 từ đọc khác hẳn nằm trong bảng ngoại lệ.
4. Vẫn không có thì trả về nguyên từ trong danh sách từ lạ để app báo cho giáo viên. Chữ số và ký hiệu như `&`, `$`, `%` cũng vậy khi TextPrep chưa đổi thành chữ.
5. Từ có dấu không bị bỏ dấu để tra, vì "Huệ" sẽ thành "hue". Chỉ vài từ mượn như "café", "naïve", "résumé" có trong bảng; từ khác được báo là từ lạ.

Mã: từ US-16 nằm ở [`packages/text_prep`](../../packages/text_prep/lib/src/g2p.dart), thuần Dart; công cụ đo của thử nghiệm dùng chung bản đó. CMUdict nặng 3,5 MB chưa nén.

## Giới hạn

- **Từ đồng tự** (lead, live, record, wind) chỉ có một cách đọc. Cần chọn theo ngữ cảnh hoặc cho sửa tay.
- **Tên riêng Việt Nam** viết có dấu được báo là từ lạ. Viết không dấu thì có thể đọc sai mà không báo: "Hanoi" ra /ˈhænɔɪ/. Từ điển phát âm của người dùng (US-29) xử lý phần này.
- Chưa có luật đánh vần cho từ hoàn toàn lạ; app phải báo thay vì bỏ qua.
- Chưa có người bản ngữ nghe. Giọng Anh-Anh cần nghe kỹ hơn vì được suy bằng luật.

## Cần chủ dự án quyết

1. **Nghe hai file mẫu** và danh sách trong app, xác nhận giọng Anh-Anh dùng được cho đề thi.
2. **LAME trên iOS (US-32).** Đề xuất: giữ MP3 trên cả hai nền tảng, công khai mã LAME kèm object file để liên kết lại. Muốn tránh hẳn rủi ro thì bỏ MP3 trên iOS, nhưng khi đó phải đổi AC của US-32.

## Cập nhật từ US-16

Các lỗi thật liệt kê ở trên và hai lỗi về chữ cái A đã sửa. Đo lại cùng cách:

| Giọng | 200 từ đề thi | Ngoài danh sách (1.494 từ), khác từ điển đối chiếu |
| --- | --- | --- |
| Anh-Mỹ | 0/200 | 72 (4,8%), trước là 78 |
| Anh-Anh | 0/200 | 24 (1,6%), trước là 38 |

Danh sách 1.494 từ này không còn là "để riêng" với các từ vừa sửa, vì chính nó đã chỉ ra chúng. Từ lạ nay được đọc đoán theo mặt chữ và vẫn báo cho giáo viên. Tên Việt hay gặp có bảng riêng, do agent viết, chưa có người kiểm.

## Việc cho story sau

- **US-07:** tự host gói model gồm `model*.onnx`, `voices.bin`, `tokens.txt`, `LICENSE`. Gói `.tar.bz2` của sherpa-onnx kèm `espeak-ng-data` (GPL-3.0).
- **US-08:** gọi engine bằng `phonemeCodepoints`, chặn độ dài theo số âm vị. Đổi giọng Mỹ và Anh không còn phải nạp lại engine. Khoá cache nên gồm phiên bản G2P, vì sửa luật làm đổi âm thanh.
- **US-16:** đưa G2P vào `packages/text_prep`, dùng 200 từ này làm vector hồi quy, sửa các lỗi đã biết ở trên.
- **US-29:** cách đọc do giáo viên nhập phải đi qua cùng G2P.
- **US-40:** màn Giấy phép lấy từ `docs/licenses.md`, có CMUdict, không có espeak-ng.

## Chạy lại

```
cd spikes/tts_benchmark
python3 tool/fetch_models.py && python3 tool/fetch_g2p.py
fvm dart run tool/g2p_report.dart                 # 200 từ, mã thoát 1 khi vượt 2%
python3 tool/holdout_words.py /tmp/g2p && fvm dart run tool/g2p_report.dart --loose /tmp/g2p/test.tsv
fvm dart run tool/g2p_audio.dart ~/.cache/ls-spike-models/unpacked /tmp/g2p-audio
uv run --no-project --with faster-whisper python tool/g2p_transcribe.py /tmp/g2p-audio
```

Trong app: mở app spike, bấm nút **Thử phát âm**, sửa danh sách nếu cần, bấm **Kiểm phát âm**. Từ sai nằm trên đầu, mỗi từ có nút nghe US và UK.
