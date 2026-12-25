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

  @override
  String get actionRetry => 'Thử lại';

  @override
  String get devComponentsOpen => 'Xem component';

  @override
  String get devComponentsTitle => 'Component dùng chung';

  @override
  String get devButtonVariants => 'Kiểu nút';

  @override
  String get devButtonSizes => 'Cỡ nút';

  @override
  String get devTextFields => 'Ô nhập';

  @override
  String get devOverlays => 'Bảng trượt, hộp thoại, thông báo';

  @override
  String get devEmptyState => 'Trạng thái rỗng';

  @override
  String get devVariantPrimary => 'Nút chính';

  @override
  String get devVariantSecondary => 'Nút phụ nổi bật';

  @override
  String get devVariantSuccess => 'Nút thành công';

  @override
  String get devVariantDanger => 'Nút nguy hiểm';

  @override
  String get devVariantOutline => 'Nút viền';

  @override
  String get devVariantSoft => 'Nút nền nhạt';

  @override
  String get devVariantGhost => 'Nút chữ';

  @override
  String get devButtonDisabled => 'Nút bị tắt';

  @override
  String get devSizeLarge => 'Cỡ lớn';

  @override
  String get devSizeRegular => 'Cỡ thường';

  @override
  String get devSizeMedium => 'Cỡ vừa';

  @override
  String get devSizeSmall => 'Cỡ nhỏ';

  @override
  String get devFieldNormal => 'Ô thường';

  @override
  String get devFieldError => 'Ô có lỗi';

  @override
  String get devFieldDisabled => 'Ô bị tắt';

  @override
  String get devFieldMultiline => 'Ô nhiều dòng';

  @override
  String get devFieldHint => 'Nhập nội dung';

  @override
  String get devFieldHelper => 'Dòng giải thích dưới ô';

  @override
  String get devFieldErrorText => 'Không được để trống';

  @override
  String get devOpenSheet => 'Mở bảng trượt';

  @override
  String get devOpenConfirm => 'Mở hộp thoại xác nhận';

  @override
  String get devOpenDestructive => 'Mở hộp thoại xoá';

  @override
  String get devOpenToast => 'Hiện thông báo';

  @override
  String get devOpenToastAction => 'Hiện thông báo có nút';

  @override
  String get devSampleTitle => 'Tiêu đề mẫu';

  @override
  String get devSampleMessage => 'Nội dung mẫu để xem chữ, màu và khoảng cách.';

  @override
  String get devSampleConfirm => 'Đồng ý';

  @override
  String get devSampleToast => 'Đây là thông báo mẫu';

  @override
  String get devDatabaseOpen => 'Xem database';

  @override
  String get devDatabaseTitle => 'Database';

  @override
  String devDatabaseRows(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString bản ghi';
  }

  @override
  String get devDatabaseSeed => 'Seed dữ liệu mẫu';

  @override
  String get devDatabaseSeeded => 'Đã thêm 1 đoạn văn và 1 hội thoại';

  @override
  String get devDatabaseSeedFailed => 'Không thêm được dữ liệu mẫu';

  @override
  String get devDatabaseErrorTitle => 'Không đọc được database';

  @override
  String get devDatabaseErrorMessage => 'Thử lại hoặc cài lại bản dev.';
}
