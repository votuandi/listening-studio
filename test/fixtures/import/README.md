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

## .xlsx, .csv và .xls

Do Excel 16 trên Windows lưu (US-19).

| Tệp | Nội dung |
| --- | --- |
| `excel_hotel.xlsx` | Dòng tiêu đề, dòng 2–26 có 3 nhân vật, dòng 17 trống lời thoại; `Sheet2` có một dòng, không tiêu đề |
| `excel_cells.xlsx` | Ô số, ngày, giờ, phần trăm, công thức, ô lỗi, ô gộp, chữ nhiều định dạng |
| `excel_password.xlsx` | Mật khẩu mở file là `test` |
| `excel97.xls` | Tệp Excel 97–2003 |
| `excel_utf8.csv` | Lưu kiểu "CSV UTF-8", có BOM |
| `excel_unicode_tab.csv` | Lưu kiểu "Unicode Text": UTF-16, ngăn bằng tab |
