/// Tên người và địa danh Việt Nam hay gặp trong đề, viết không dấu.
///
/// Bảng viết tay: âm tiếng Anh gần nhất mà model đọc được, dạng ARPAbet, chưa có
/// người kiểm. Tiếng Anh không có thanh nên "Huế" và "Huệ" đọc như nhau. Chỉ gồm
/// tên mà CMUdict thiếu hoặc đọc khác hẳn.
library;

const vietnameseNames = {
  'anh': 'AA1 N', 'bac': 'B AA1 K', 'banh': 'B AA1 N', 'bao': 'B AW1', //
  'bich': 'B IH1 K', 'binh': 'B IH1 N', 'cao': 'K AW1', 'chau': 'CH AW1',
  'chi': 'CH IY1',
  'cong': 'K AO1 NG',
  'cuc': 'K UH1 K',
  'cuong': 'K UW1 AH0 NG',
  'dai': 'D AY1', 'dao': 'D AW1', 'dang': 'D AA1 NG', 'dat': 'D AA1 T',
  'diem': 'D IY1 M', 'dien': 'D IY1 N', 'diep': 'D IY1 P', 'dieu': 'D Y UW1',
  'dinh': 'D IH1 N', 'do': 'D OW1', 'doan': 'D W AA1 N', 'duc': 'D UH1 K',
  'dung': 'Z UH1 NG', 'duong': 'Z UW1 AH0 NG', 'duy': 'Z W IY1',
  'duyen': 'Z W IY1 AH0 N', 'giang': 'Z AA1 NG', 'giao': 'Z AW1',
  'gia': 'Z AA1', 'ha': 'HH AA1', 'hai': 'HH AY1', 'hang': 'HH AA1 NG',
  'hanh': 'HH AA1 N', 'hao': 'HH AW1', 'hau': 'HH AW1', 'hien': 'HH IY1 N',
  'hiep': 'HH IY1 P', 'hieu': 'HH Y UW1', 'hoa': 'HH W AA1', 'hoai': 'HH W AY1',
  'hoan': 'HH W AA1 N', 'hoang': 'HH W AA1 NG', 'hoi': 'HH OY1',
  'hue': 'HH W EY1', 'hung': 'HH UH1 NG', 'huong': 'HH UW1 AH0 NG',
  'huu': 'HH UW1', 'huy': 'HH W IY1', 'huyen': 'HH W IY1 AH0 N',
  'huynh': 'HH W IH1 N',
  'khai': 'K AY1',
  'khang': 'K AA1 NG',
  'khanh': 'K AA1 N',
  'khoa': 'K W AA1',
  'khoi': 'K OY1',
  'khue': 'K W EY1',
  'khuong': 'K UW1 AH0 NG',
  'khuyen': 'K W IY1 AH0 N', 'kien': 'K IY1 N', 'kiet': 'K IY1 T',
  'kieu': 'K Y UW1', 'lien': 'L IY1 AH0 N', 'lieu': 'L Y UW1',
  'loan': 'L W AA1 N', 'loc': 'L AO1 K', 'loi': 'L OY1', 'luan': 'L W AA1 N',
  'luong': 'L UW1 AH0 NG', 'mai': 'M AY1', 'manh': 'M AA1 N', 'my': 'M IY1',
  'nga': 'N AA1', 'ngan': 'N AA1 N', 'nghi': 'N IY1', 'nghia': 'N IY1 AH0',
  'nghiem': 'N IY1 M', 'ngo': 'N OW1', 'ngoc': 'N AO1 K', 'nguyen': 'W IH1 N',
  'nguyet': 'N W IY1 T', 'nhan': 'N Y AA1 N', 'nhat': 'N Y AA1 T',
  'nhi': 'N Y IY1',
  'nhien': 'N Y IY1 N',
  'nhu': 'N Y UW1',
  'nhung': 'N Y UH1 NG',
  'ninh': 'N IH1 N', 'oanh': 'W AA1 N', 'phat': 'F AA1 T', 'phong': 'F AO1 NG',
  'phu': 'F UW1',
  'phuc': 'F UH1 K',
  'phung': 'F UH1 NG',
  'phuoc': 'F UW1 AH0 K',
  'phuong': 'F UW1 AH0 NG', 'quan': 'K W AA1 N', 'quang': 'K W AA1 NG',
  'quoc': 'K W AO1 K', 'quy': 'K W IY1', 'quyen': 'K W IY1 AH0 N',
  'quynh': 'K W IH1 N',
  'sinh': 'S IH1 N',
  'son': 'S AO1 N',
  'suong': 'S UW1 AH0 NG',
  'tai': 'T AY1', 'tam': 'T AA1 M', 'tan': 'T AA1 N', 'thai': 'T AY1',
  'thang': 'T AA1 NG', 'thanh': 'T AA1 N', 'thao': 'T AW1', 'thi': 'T IY1',
  'thien': 'T IY1 AH0 N', 'thinh': 'T IH1 N', 'tho': 'T OW1', 'thoa': 'T W AA1',
  'thu': 'T UW1',
  'thuan': 'T W AA1 N',
  'thuy': 'T W IY1',
  'thuong': 'T UW1 AH0 NG',
  'tien': 'T IY1 AH0 N', 'tin': 'T IY1 N', 'toan': 'T W AA1 N',
  'tran': 'CH AA1 N',
  'trang': 'CH AA1 NG',
  'tri': 'CH IY1',
  'trieu': 'CH Y UW1',
  'trinh': 'CH IH1 N', 'trong': 'CH AO1 NG', 'truc': 'CH UH1 K',
  'trung': 'CH UH1 NG',
  'truong': 'CH UW1 AH0 NG',
  'tu': 'T UW1',
  'tuan': 'T W AA1 N',
  'tuyen': 'T W IY1 AH0 N', 'tuyet': 'T W IY1 T', 'uyen': 'W IY1 AH0 N',
  'van': 'V AA1 N',
  'viet': 'V IY0 EH1 T',
  'vinh': 'V IH1 N',
  'vuong': 'V UW1 AH0 NG',
  'vy': 'V IY1', 'xuan': 'S W AA1 N', 'yen': 'IY1 AH0 N',

  // Địa danh.
  'dalat': 'D AA1 L AA1 T', 'danang': 'D AA1 N AA1 NG', 'nang': 'N AA1 NG',
  'nha': 'N Y AA1', 'haiphong': 'HH AY1 F AO1 NG', 'halong': 'HH AA1 L AO1 NG',
  'hanoi': 'HH AE0 N OY1', 'hoian': 'HH OY1 AA1 N', 'nhon': 'N Y AO1 N',
  'pleiku': 'P L EY1 K UW1', 'sapa': 'S AA1 P AA1', 'cu': 'K UW1',
  'vung': 'V UH1 NG', 'tau': 'T AW1', 'mekong': 'M EY1 K AO1 NG',
};

/// Tên trùng với từ hoặc họ tiếng Anh hay gặp: chỉ đọc theo bảng trên khi đứng
/// cạnh một tên Việt khác ("Nguyen Van Son"), không thì đọc như tiếng Anh.
const ambiguousNames = {
  'bac', 'chi', 'do', 'ha', 'hang', 'hoi', 'lien', 'loan', 'my', 'son', //
  'tai', 'tan', 'thai', 'tin', 'van', 'yen',
};
