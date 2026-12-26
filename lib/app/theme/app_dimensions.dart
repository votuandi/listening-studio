/// Khoảng cách, bo góc và kích thước từ `spacing`, `radius`, `size` trong
/// `design/tokens.json`. Không đổi theo chế độ sáng/tối nên là hằng số.
abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;

  /// Lề ngang của màn hình (`screen.paddingX`).
  static const double screen = 20;
  static const double lg = 24;
  static const double xl = 28;
  static const double xxl = 32;
}

abstract final class AppRadius {
  static const double small = 12;
  static const double button = 16;
  static const double card = 20;
  static const double fab = 22;
  static const double navBar = 24;
  static const double dialog = 28;
  static const double sheetTop = 30;
}

abstract final class AppSize {
  static const double buttonLarge = 56;
  static const double button = 52;
  static const double buttonMedium = 48;
  static const double buttonSmall = 36;
  static const double iconButton = 44;

  /// Nút phát tròn của trình phát.
  static const double playLarge = 76;

  /// Cột mốc thời gian của transcript ở cỡ chữ thường.
  static const double transcriptTime = 34;
  static const double input = 52;
  static const double navBar = 68;
  static const double fab = 64;

  /// Thanh tiêu đề hai dòng: tên màn và trạng thái tự lưu.
  static const double editorToolbar = 72;

  /// Ô vuông chứa biểu tượng ở đầu thẻ.
  static const double iconTile = 48;
  static const double dialogMaxWidth = 290;

  /// Độ dày gờ đáy của nút nổi, cũng là quãng nút lún xuống khi nhấn.
  static const double buttonLedge = 4;
}
