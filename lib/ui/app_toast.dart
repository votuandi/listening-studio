import 'package:material_ui/material_ui.dart';

/// Hiện thông báo ngắn rồi tự ẩn, thay thông báo đang hiện nếu có. Truyền
/// [action] cho nút như Hoàn tác.
void showAppToast(
  BuildContext context,
  String message, {
  ({String label, VoidCallback onPressed})? action,
  Duration duration = const Duration(seconds: 4),
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: duration,
        // Mặc định SnackBar có nút sẽ nằm lại đến khi người dùng đóng.
        persist: false,
        action: action == null
            ? null
            : SnackBarAction(label: action.label, onPressed: action.onPressed),
      ),
    );
}
