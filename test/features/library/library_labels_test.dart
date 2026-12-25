import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/features/library/library_labels.dart';
import 'package:listening_studio/l10n/generated/app_localizations_vi.dart';

void main() {
  test('thời gian sửa theo mốc phút, giờ, hôm qua, ngày', () {
    final now = DateTime(2026, 12, 14, 9, 30);
    for (final (editedAt, label) in [
      (DateTime(2026, 12, 14, 9, 29, 30), 'Sửa vừa xong'),
      (DateTime(2026, 12, 14, 9, 20), 'Sửa 10 phút trước'),
      (DateTime(2026, 12, 14, 8, 30), 'Sửa 1 giờ trước'),
      (DateTime(2026, 12, 14), 'Sửa 9 giờ trước'),
      (DateTime(2026, 12, 13, 23, 59), 'Sửa hôm qua'),
      (DateTime(2026, 12, 13), 'Sửa hôm qua'),
      (DateTime(2026, 12, 12, 23, 59), 'Sửa 12/12'),
      (DateTime(2026, 1, 5), 'Sửa 05/01'),
      (DateTime(2025, 12, 31), 'Sửa 31/12/2025'),
      // Đồng hồ máy bị chỉnh lùi.
      (DateTime(2026, 12, 20), 'Sửa 20/12'),
    ]) {
      expect(editedLabel(AppLocalizationsVi(), editedAt, now), label);
    }
    expect(
      editedLabel(
        AppLocalizationsVi(),
        DateTime(2026, 12, 13, 23, 50),
        DateTime(2026, 12, 14, 0, 10),
      ),
      'Sửa 20 phút trước',
    );
    expect(
      editedLabel(
        AppLocalizationsVi(),
        DateTime(2025, 12, 31, 8),
        DateTime(2026, 1, 1, 12),
      ),
      'Sửa hôm qua',
    );
  });

  test('thời lượng dạng phút:giây', () {
    expect(minutesSeconds(Duration.zero), '0:00');
    expect(minutesSeconds(const Duration(seconds: 165)), '2:45');
    expect(minutesSeconds(const Duration(minutes: 75, seconds: 4)), '75:04');
  });
}
