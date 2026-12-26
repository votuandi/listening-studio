import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';

/// Màu vai trò không có chỗ trong [ColorScheme].
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.disabled,
    required this.onDisabled,
    required this.warning,
    required this.warningBorder,
    required this.onWarning,
    required this.audioReady,
    required this.onAudioReady,
    required this.audioStale,
    required this.onAudioStale,
    required this.audioPlaying,
    required this.cardBorder,
  });

  AppColors.fromPalette(AppPalette p)
    : this(
        disabled: p.disabledBg,
        onDisabled: p.disabledText,
        warning: p.warningBg,
        warningBorder: p.warningBorder,
        onWarning: p.warningText,
        audioReady: p.greenSoft,
        onAudioReady: p.greenText,
        audioStale: p.orangeSoft,
        onAudioStale: p.orangeText,
        audioPlaying: p.orange,
        cardBorder: p.cardBorder,
      );

  final Color disabled;
  final Color onDisabled;
  final Color warning;
  final Color warningBorder;
  final Color onWarning;

  /// Trạng thái "Đã tạo".
  final Color audioReady;
  final Color onAudioReady;

  /// Trạng thái "Cần tạo lại".
  final Color audioStale;
  final Color onAudioStale;

  /// Viền của câu hoặc giọng đang phát.
  final Color audioPlaying;
  final Color cardBorder;

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>()!;

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      disabled: mix(disabled, other.disabled),
      onDisabled: mix(onDisabled, other.onDisabled),
      warning: mix(warning, other.warning),
      warningBorder: mix(warningBorder, other.warningBorder),
      onWarning: mix(onWarning, other.onWarning),
      audioReady: mix(audioReady, other.audioReady),
      onAudioReady: mix(onAudioReady, other.onAudioReady),
      audioStale: mix(audioStale, other.audioStale),
      onAudioStale: mix(onAudioStale, other.onAudioStale),
      audioPlaying: mix(audioPlaying, other.audioPlaying),
      cardBorder: mix(cardBorder, other.cardBorder),
    );
  }
}

/// [text] là màu tên nhân vật trên nền thẻ, đậm hơn [background] để đủ tương
/// phản.
typedef CharacterColor = ({Color background, Color foreground, Color text});

/// Bốn màu nhân vật (0–3), chọn theo `Character.colorIndex` nên cố định trong
/// cả bài.
class CharacterColors extends ThemeExtension<CharacterColors> {
  const CharacterColors(this.colors);

  final List<CharacterColor> colors;

  static const light = CharacterColors([
    (
      background: Color(0xFF6D3FE0),
      foreground: Color(0xFFFFFFFF),
      text: Color(0xFF6D3FE0),
    ),
    (
      background: Color(0xFFFF8A3D),
      foreground: Color(0xFF3A1600),
      text: Color(0xFFB4480A),
    ),
    (
      background: Color(0xFF34C774),
      foreground: Color(0xFF06331A),
      text: Color(0xFF157A3F),
    ),
    (
      background: Color(0xFF2A1F4D),
      foreground: Color(0xFFFFFFFF),
      text: Color(0xFF2A1F4D),
    ),
  ]);

  /// Màu mực chìm vào nền tối nên nhân vật thứ tư đảo thành mực sáng.
  static const dark = CharacterColors([
    (
      background: Color(0xFFB79CFF),
      foreground: Color(0xFF24105E),
      text: Color(0xFFB79CFF),
    ),
    (
      background: Color(0xFFFF8A3D),
      foreground: Color(0xFF3A1600),
      text: Color(0xFFFFB98A),
    ),
    (
      background: Color(0xFF34C774),
      foreground: Color(0xFF06331A),
      text: Color(0xFF7FE3AC),
    ),
    (
      background: Color(0xFFF1ECFF),
      foreground: Color(0xFF2A1F4D),
      text: Color(0xFFF1ECFF),
    ),
  ]);

  static CharacterColors of(BuildContext context) =>
      Theme.of(context).extension<CharacterColors>()!;

  @override
  CharacterColors copyWith() => this;

  @override
  CharacterColors lerp(CharacterColors? other, double t) {
    if (other == null) return this;
    return CharacterColors([
      for (final (i, c) in colors.indexed)
        (
          background: Color.lerp(c.background, other.colors[i].background, t)!,
          foreground: Color.lerp(c.foreground, other.colors[i].foreground, t)!,
          text: Color.lerp(c.text, other.colors[i].text, t)!,
        ),
    ]);
  }
}

/// Nền chuyển màu của màn hình.
class AppBackgrounds extends ThemeExtension<AppBackgrounds> {
  const AppBackgrounds({
    required this.purple,
    required this.orange,
    required this.green,
    required this.onboarding,
  });

  final LinearGradient purple;
  final LinearGradient orange;
  final LinearGradient green;
  final LinearGradient onboarding;

  static const light = AppBackgrounds(
    purple: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFE8DEFF), Color(0xFFF6F2FF), Color(0xFFFFFFFF)],
      stops: _screenStops,
    ),
    orange: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFFFE3CF), Color(0xFFFFF5EE), Color(0xFFFFFFFF)],
      stops: _screenStops,
    ),
    green: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFD3F4E1), Color(0xFFF1FBF5), Color(0xFFFFFFFF)],
      stops: _screenStops,
    ),
    onboarding: LinearGradient(
      begin: _onboardingBegin,
      end: _onboardingEnd,
      colors: [Color(0xFFE3D6FF), Color(0xFFFFEBDD), Color(0xFFFFFFFF)],
      stops: _onboardingStops,
    ),
  );

  static const dark = AppBackgrounds(
    purple: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF35265F), Color(0xFF241B40), Color(0xFF1C1530)],
      stops: _screenStops,
    ),
    orange: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF432818), Color(0xFF281B2B), Color(0xFF1C1530)],
      stops: _screenStops,
    ),
    green: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF173A2C), Color(0xFF1A2430), Color(0xFF1C1530)],
      stops: _screenStops,
    ),
    onboarding: LinearGradient(
      begin: _onboardingBegin,
      end: _onboardingEnd,
      colors: [Color(0xFF3A2A6B), Color(0xFF432818), Color(0xFF1C1530)],
      stops: _onboardingStops,
    ),
  );

  static const _screenStops = [0.0, 0.34, 0.68];

  // 165deg của CSS: từ trên xuống, nghiêng 15° sang phải.
  static const _onboardingBegin = Alignment(-0.26, -1);
  static const _onboardingEnd = Alignment(0.26, 1);
  static const _onboardingStops = [0.0, 0.48, 0.78];

  static AppBackgrounds of(BuildContext context) =>
      Theme.of(context).extension<AppBackgrounds>()!;

  @override
  AppBackgrounds copyWith() => this;

  @override
  AppBackgrounds lerp(AppBackgrounds? other, double t) {
    if (other == null) return this;
    return AppBackgrounds(
      purple: LinearGradient.lerp(purple, other.purple, t)!,
      orange: LinearGradient.lerp(orange, other.orange, t)!,
      green: LinearGradient.lerp(green, other.green, t)!,
      onboarding: LinearGradient.lerp(onboarding, other.onboarding, t)!,
    );
  }
}

/// Đổ bóng hai lớp: gờ cứng không blur và bóng mềm bên dưới.
class AppElevation extends ThemeExtension<AppElevation> {
  const AppElevation({
    required this.buttonPrimary,
    required this.buttonOrange,
    required this.buttonGreen,
    required this.buttonDanger,
    required this.buttonDangerOutline,
    required this.buttonOutline,
    required this.buttonDisabled,
    required this.card,
    required this.navBar,
  });

  AppElevation.fromPalette(AppPalette p, {required Color softShadow})
    : this(
        buttonPrimary: _raised(p.primaryDark, p.primary, 0.30),
        buttonOrange: _raised(p.orangeDark, p.orange, 0.30),
        buttonGreen: _raised(p.greenDark, p.green, 0.28),
        buttonDanger: _raised(p.dangerDark, p.danger, 0.25),
        buttonDangerOutline: [_ledge(p.dangerSoft, 3)],
        buttonOutline: [_ledge(p.primaryBorder, 3)],
        buttonDisabled: [_ledge(p.disabledEdge, 3)],
        card: [
          _ledge(p.cardEdge, 3),
          BoxShadow(
            color: softShadow.withValues(alpha: 0.08),
            offset: const Offset(0, 10),
            blurRadius: 24,
          ),
        ],
        navBar: [
          _ledge(p.cardEdge, 4),
          BoxShadow(
            color: softShadow.withValues(alpha: 0.14),
            offset: const Offset(0, 14),
            blurRadius: 30,
          ),
        ],
      );

  final List<BoxShadow> buttonPrimary;
  final List<BoxShadow> buttonOrange;
  final List<BoxShadow> buttonGreen;
  final List<BoxShadow> buttonDanger;
  final List<BoxShadow> buttonDangerOutline;
  final List<BoxShadow> buttonOutline;
  final List<BoxShadow> buttonDisabled;
  final List<BoxShadow> card;
  final List<BoxShadow> navBar;

  static BoxShadow _ledge(Color color, double depth) =>
      BoxShadow(color: color, offset: Offset(0, depth));

  static List<BoxShadow> _raised(Color edge, Color glow, double alpha) => [
    _ledge(edge, 4),
    BoxShadow(
      color: glow.withValues(alpha: alpha),
      offset: const Offset(0, 10),
      blurRadius: 22,
    ),
  ];

  static AppElevation of(BuildContext context) =>
      Theme.of(context).extension<AppElevation>()!;

  @override
  AppElevation copyWith() => this;

  @override
  AppElevation lerp(AppElevation? other, double t) {
    if (other == null) return this;
    List<BoxShadow> mix(List<BoxShadow> a, List<BoxShadow> b) =>
        BoxShadow.lerpList(a, b, t)!;
    return AppElevation(
      buttonPrimary: mix(buttonPrimary, other.buttonPrimary),
      buttonOrange: mix(buttonOrange, other.buttonOrange),
      buttonGreen: mix(buttonGreen, other.buttonGreen),
      buttonDanger: mix(buttonDanger, other.buttonDanger),
      buttonDangerOutline: mix(buttonDangerOutline, other.buttonDangerOutline),
      buttonOutline: mix(buttonOutline, other.buttonOutline),
      buttonDisabled: mix(buttonDisabled, other.buttonDisabled),
      card: mix(card, other.card),
      navBar: mix(navBar, other.navBar),
    );
  }
}
