import '../../domain/lesson_settings.dart';
import '../../domain/project.dart';
import '../../l10n/generated/app_localizations.dart';

String _twoDigits(int value) => value.toString().padLeft(2, '0');

/// Ngày dạng 14/12.
String dayMonth(DateTime date) =>
    '${_twoDigits(date.day)}/${_twoDigits(date.month)}';

/// Thời lượng dạng 2:45.
String minutesSeconds(Duration duration) =>
    '${duration.inMinutes}:${_twoDigits(duration.inSeconds % 60)}';

/// Tốc độ đọc 85 phần trăm thành "0.85".
String speedText(int speed) => (speed / normalSpeed).toStringAsFixed(2);

extension ProjectTypeLabel on ProjectType {
  String label(AppLocalizations l10n) => switch (this) {
    ProjectType.passage => l10n.projectTypePassage,
    ProjectType.dialogue => l10n.projectTypeDialogue,
  };
}

/// "Sửa 10 phút trước", "Sửa hôm qua", "Sửa 12/12".
String editedLabel(AppLocalizations l10n, DateTime editedAt, DateTime now) {
  final elapsed = now.difference(editedAt);
  // Âm khi đồng hồ máy bị chỉnh lùi: ghi ngày thay vì đoán.
  if (!elapsed.isNegative) {
    if (elapsed.inMinutes < 1) return l10n.libraryEditedNow;
    if (elapsed.inHours < 1) {
      return l10n.libraryEditedMinutes(elapsed.inMinutes);
    }
    if (_isSameDay(editedAt, now)) {
      return l10n.libraryEditedHours(elapsed.inHours);
    }
    if (_isSameDay(editedAt, DateTime(now.year, now.month, now.day - 1))) {
      return l10n.libraryEditedYesterday;
    }
  }
  final date = dayMonth(editedAt);
  return l10n.libraryEditedOn(
    editedAt.year == now.year ? date : '$date/${editedAt.year}',
  );
}

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
