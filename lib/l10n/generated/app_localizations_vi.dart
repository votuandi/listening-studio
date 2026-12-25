// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get navLibrary => 'Thư viện';

  @override
  String get navVoices => 'Giọng đọc';

  @override
  String get navSettings => 'Cài đặt';

  @override
  String get libraryGreeting => 'Chào mừng bạn,';

  @override
  String get libraryTitle => 'Thư viện bài nghe';

  @override
  String get libraryEmptyTitle => 'Chưa có bài nghe nào';

  @override
  String get libraryEmptyMessage => 'Tạo đoạn văn hoặc hội thoại đầu tiên.';

  @override
  String get voicesTitle => 'Giọng đọc';

  @override
  String get voicesEmptyTitle => 'Chưa có giọng đọc nào';

  @override
  String get voicesEmptyMessage =>
      'Các giọng đọc sẽ hiện ở đây sau khi bạn tải gói giọng.';

  @override
  String get settingsTitle => 'Cài đặt';

  @override
  String get settingsEmptyTitle => 'Chưa có mục cài đặt nào';

  @override
  String get settingsEmptyMessage =>
      'Các tuỳ chọn cho bài nghe mới sẽ hiện ở đây.';

  @override
  String get actionCancel => 'Huỷ';

  @override
  String get actionClose => 'Đóng';
}
