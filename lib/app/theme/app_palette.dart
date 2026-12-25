import 'package:material_ui/material_ui.dart';

/// Màu theo vai trò. [light] chép từ `color` trong `design/tokens.json`
/// (`test/app/theme/tokens_test.dart` so từng giá trị). Token chưa có chế độ
/// tối nên [dark] chọn ở đây, cùng tông và đạt tương phản 4,5:1 cho chữ.
class AppPalette {
  const AppPalette._({
    required this.primary,
    required this.primaryDark,
    required this.primarySoft,
    required this.primaryBorder,
    required this.onPrimary,
    required this.orange,
    required this.orangeDark,
    required this.orangeSoft,
    required this.orangeText,
    required this.onOrange,
    required this.green,
    required this.greenDark,
    required this.greenSoft,
    required this.greenText,
    required this.onGreen,
    required this.danger,
    required this.dangerDark,
    required this.dangerSoft,
    required this.dangerText,
    required this.onDanger,
    required this.ink,
    required this.muted,
    required this.line,
    required this.surface,
    required this.surfaceSubtle,
    required this.track,
    required this.disabledBg,
    required this.disabledEdge,
    required this.disabledText,
    required this.scrim,
    required this.warningBg,
    required this.warningBorder,
    required this.warningText,
    required this.cardEdge,
    required this.cardBorder,
  });

  final Color primary;
  final Color primaryDark;
  final Color primarySoft;
  final Color primaryBorder;
  final Color onPrimary;
  final Color orange;
  final Color orangeDark;
  final Color orangeSoft;
  final Color orangeText;
  final Color onOrange;
  final Color green;
  final Color greenDark;
  final Color greenSoft;
  final Color greenText;
  final Color onGreen;
  final Color danger;
  final Color dangerDark;
  final Color dangerSoft;
  final Color dangerText;
  final Color onDanger;
  final Color ink;
  final Color muted;
  final Color line;
  final Color surface;
  final Color surfaceSubtle;
  final Color track;
  final Color disabledBg;
  final Color disabledEdge;
  final Color disabledText;
  final Color scrim;
  final Color warningBg;
  final Color warningBorder;
  final Color warningText;
  final Color cardEdge;
  final Color cardBorder;

  static const light = AppPalette._(
    primary: Color(0xFF6D3FE0),
    primaryDark: Color(0xFF4B23B0),
    primarySoft: Color(0xFFEFE8FF),
    primaryBorder: Color(0xFFE3D8FF),
    onPrimary: Color(0xFFFFFFFF),
    orange: Color(0xFFFF8A3D),
    orangeDark: Color(0xFFD9661C),
    orangeSoft: Color(0xFFFFEBDD),
    orangeText: Color(0xFFB4480A),
    onOrange: Color(0xFF3A1600),
    green: Color(0xFF34C774),
    greenDark: Color(0xFF1F9A52),
    greenSoft: Color(0xFFDDF6E8),
    greenText: Color(0xFF157A3F),
    onGreen: Color(0xFF06331A),
    danger: Color(0xFFD92F35),
    dangerDark: Color(0xFFA81C22),
    dangerSoft: Color(0xFFFDE4E5),
    dangerText: Color(0xFFB3232A),
    onDanger: Color(0xFFFFFFFF),
    ink: Color(0xFF2A1F4D),
    muted: Color(0xFF6B6488),
    line: Color(0xFFECE6FA),
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFFBF9FF),
    track: Color(0xFFF3EEFF),
    disabledBg: Color(0xFFECE8F5),
    disabledEdge: Color(0xFFDCD6EA),
    disabledText: Color(0xFF8C86A3),
    scrim: Color.fromRGBO(42, 31, 77, 0.48),
    warningBg: Color(0xFFFFF3C9),
    warningBorder: Color(0xFFF5D46B),
    warningText: Color(0xFF6B4E00),
    cardEdge: Color(0xFFEDE6FF),
    cardBorder: Color(0xFFF0EAFF),
  );

  static const dark = AppPalette._(
    primary: Color(0xFFB79CFF),
    primaryDark: Color(0xFF7E5FD6),
    primarySoft: Color(0xFF3A2A6B),
    primaryBorder: Color(0xFF4A3B7D),
    onPrimary: Color(0xFF24105E),
    orange: Color(0xFFFF8A3D),
    orangeDark: Color(0xFFB8561A),
    orangeSoft: Color(0xFF4A2A14),
    orangeText: Color(0xFFFFB98A),
    onOrange: Color(0xFF3A1600),
    green: Color(0xFF34C774),
    greenDark: Color(0xFF1B7F45),
    greenSoft: Color(0xFF16402A),
    greenText: Color(0xFF7FE3AC),
    onGreen: Color(0xFF06331A),
    danger: Color(0xFFFF8A8E),
    dangerDark: Color(0xFFC2555A),
    dangerSoft: Color(0xFF4D1C22),
    dangerText: Color(0xFFFFB8BB),
    onDanger: Color(0xFF4A0A0E),
    ink: Color(0xFFF1ECFF),
    muted: Color(0xFFB6ADD3),
    line: Color(0xFF3A3058),
    surface: Color(0xFF1C1530),
    surfaceSubtle: Color(0xFF221A3A),
    track: Color(0xFF30264E),
    disabledBg: Color(0xFF2E2748),
    disabledEdge: Color(0xFF241E3A),
    disabledText: Color(0xFF8C84A8),
    scrim: Color.fromRGBO(8, 4, 20, 0.64),
    warningBg: Color(0xFF453709),
    warningBorder: Color(0xFF7A6215),
    warningText: Color(0xFFFFE08A),
    cardEdge: Color(0xFF120D20),
    cardBorder: Color(0xFF3A3058),
  );
}
