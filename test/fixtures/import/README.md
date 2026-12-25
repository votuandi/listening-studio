# Tệp mẫu cho import

Git không đổi byte của thư mục này (`.gitattributes`). Nội dung do agent viết.

## .txt

Cùng một bài, lưu bằng các bảng mã khác nhau (US-13).

| Tệp | Bảng mã | Xuống dòng |
| --- | --- | --- |
| `utf8.txt` | UTF-8 | LF |
| `utf8_bom.txt` | UTF-8 có BOM | CRLF |
| `utf16le.txt` | UTF-16 LE có BOM | CRLF |
| `utf16be.txt` | UTF-16 BE có BOM | CRLF |
| `windows1252.txt` | Windows-1252, không có dòng tiếng Việt cuối bài | CRLF |

## .docx

Các tệp `word_*` do Word 16 trên Windows lưu, đã xoá tên tác giả (US-14).

| Tệp | Nội dung |
| --- | --- |
| `word_plain.docx` | Tiêu đề, nhiều run trong một đoạn, tab, ngắt dòng mềm, liên kết, đoạn trống |
| `word_table.docx` | Bảng 3×2, có ô hai đoạn |
| `word_image.docx` | Ảnh có chữ thay thế |
| `word_list.docx` | Danh sách `1.` và `a.`, dấu đầu dòng |
| `word_mixed.docx` | Header, footer, footnote, bình luận, text box, Track Changes |
| `word_password.docx` | Mật khẩu mở file là `test` |
| `word97_renamed.docx` | Tệp .doc của Word 97 đổi đuôi |
| `google_docs_handmade.docx` | **Dựng tay** theo cấu trúc tệp Google Docs xuất ra, không phải bản xuất thật |
