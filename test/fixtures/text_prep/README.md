# Vector cho TextPrep

`vectors.json`, mỗi mục gồm:

- `input`: văn bản giáo viên gõ.
- `sentences`: các câu tách ra. Đây cũng là bản hiển thị, nên phải giữ nguyên từng chữ của `input`.
- `spoken`: bản đọc của từng câu, theo đúng thứ tự của `sentences`.
- `unknown` nếu có: từ lạ phải báo cho giáo viên. Không ghi nghĩa là mọi từ đều đọc được.
- `note` nếu cần.

Câu do agent viết theo các dạng đề IELTS, Cambridge và THPT, không chép từ đề thật. Test đọc tệp này gắn tag `vectors`.
