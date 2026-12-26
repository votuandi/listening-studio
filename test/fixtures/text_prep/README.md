# Vector cho TextPrep

`vectors.json`, mỗi mục gồm:

- `input`: văn bản giáo viên gõ.
- `sentences`: các câu tách ra. Đây cũng là bản hiển thị, nên phải giữ nguyên từng chữ của `input`.
- `spoken`: bản đọc của từng câu, theo đúng thứ tự của `sentences`.
- `unknown` nếu có: từ lạ phải báo cho giáo viên. Không ghi nghĩa là mọi từ đều đọc được.
- `note` nếu cần.

Câu do agent viết theo các dạng đề IELTS, Cambridge và THPT, không chép từ đề thật. Test đọc tệp này gắn tag `vectors`.

`tags.json` là vector cho tag inline (US-27), mỗi mục gồm:

- `input` và `display`: chữ gốc và chữ trong transcript.
- `sentences` nếu có: từng câu với `text` (chữ gốc), `parts` là các cặp [khoảng lặng trước, tính bằng mili giây; bản đọc], và `pauseAfter`.
- `problems` nếu có: đoạn sai cú pháp và tên `TagProblem`. Không ghi nghĩa là không có lỗi nào.
- `options` và `accent` nếu khác mặc định.

`dictionary.json` là vector cho từ điển phát âm (US-29), mỗi mục gồm `input` (một câu), `dictionary` (các mục `word`, `reading`, và `matchCase` nếu phân biệt hoa thường), `parts` là bản đọc của từng phần, và `note` nếu cần.
