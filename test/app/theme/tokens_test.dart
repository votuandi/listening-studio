import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/theme/app_palette.dart';
import 'package:listening_studio/app/theme/app_theme.dart';
import 'package:listening_studio/app/theme/app_theme_extensions.dart';
import 'package:material_ui/material_ui.dart';

typedef Json = Map<String, Object?>;

/// `#RRGGBB` hoặc `rgba(r,g,b,a)` như trong `design/tokens.json`.
Color cssColor(String css) {
  if (css.startsWith('#')) {
    return Color(0xFF000000 | int.parse(css.substring(1), radix: 16));
  }
  final parts = RegExp(r'[\d.]+')
      .allMatches(css)
      .map((m) => num.parse(m[0]!))
      .toList();
  return Color.fromRGBO(
    parts[0].toInt(),
    parts[1].toInt(),
    parts[2].toInt(),
    parts[3].toDouble(),
  );
}

double contrast(Color a, Color b) {
  final la = a.computeLuminance() + 0.05;
  final lb = b.computeLuminance() + 0.05;
  return la > lb ? la / lb : lb / la;
}

void main() {
  final tokens =
      jsonDecode(File('design/tokens.json').readAsStringSync()) as Json;

  test('bảng màu sáng khớp mọi màu trong design/tokens.json', () {
    const p = AppPalette.light;
    final ours = {
      'primary': p.primary,
      'primaryDark': p.primaryDark,
      'primarySoft': p.primarySoft,
      'primaryBorder': p.primaryBorder,
      'onPrimary': p.onPrimary,
      'orange': p.orange,
      'orangeDark': p.orangeDark,
      'orangeSoft': p.orangeSoft,
      'orangeText': p.orangeText,
      'onOrange': p.onOrange,
      'green': p.green,
      'greenDark': p.greenDark,
      'greenSoft': p.greenSoft,
      'greenText': p.greenText,
      'onGreen': p.onGreen,
      'danger': p.danger,
      'dangerDark': p.dangerDark,
      'dangerSoft': p.dangerSoft,
      'ink': p.ink,
      'muted': p.muted,
      'line': p.line,
      'surface': p.surface,
      'surfaceSubtle': p.surfaceSubtle,
      'track': p.track,
      'disabledBg': p.disabledBg,
      'disabledText': p.disabledText,
      'scrim': p.scrim,
      'warningBg': p.warningBg,
      'warningBorder': p.warningBorder,
      'warningText': p.warningText,
    };
    expect(ours, {
      for (final MapEntry(:key, :value) in (tokens['color']! as Json).entries)
        key: cssColor(value! as String),
    });
  });

  test('màu nhân vật và nền chuyển màu khớp token', () {
    const palette = AppPalette.light;
    expect(
      [for (final c in CharacterColors.light.colors) c.text],
      [palette.primary, palette.orangeText, palette.greenText, palette.ink],
    );
    expect(
      [
        for (final c in CharacterColors.light.colors)
          (background: c.background, foreground: c.foreground),
      ],
      [
        for (final c in (tokens['characterColors']! as List).cast<Json>())
          (
            background: cssColor(c['bg']! as String),
            foreground: cssColor(c['on']! as String),
          ),
      ],
    );

    const b = AppBackgrounds.light;
    final ours = {
      'purple': b.purple,
      'orange': b.orange,
      'green': b.green,
      'onboarding': b.onboarding,
    };
    final background = tokens['background']! as Json;
    expect(ours.keys, background.keys);
    for (final MapEntry(:key, :value) in background.entries) {
      final stops = RegExp(r'(#\w{6}) (\d+)%')
          .allMatches(value! as String)
          .toList();
      expect(ours[key]!.colors, [for (final s in stops) cssColor(s[1]!)]);
      expect(ours[key]!.stops, [for (final s in stops) int.parse(s[2]!) / 100]);
    }
  });

  test('kiểu chữ khớp token và dùng đúng hai font', () {
    final text = AppTheme.light.textTheme;
    final ours = {
      'display': text.displaySmall!,
      'h1': text.headlineSmall!,
      'h2': text.titleLarge!,
      'button': text.labelLarge!,
      'body': text.bodyMedium!,
      'bodyStrong': text.titleMedium!,
      'caption': text.bodySmall!,
      'overline': text.labelSmall!,
    };
    final type = tokens['type']! as Json;
    expect(ours.keys.toSet(), type.keys.toSet());
    for (final MapEntry(:key, :value) in type.entries) {
      final token = value! as Json;
      final style = ours[key]!;
      expect(
        style.fontFamily,
        token['family'] == 'heading' ? 'Baloo 2' : 'Be Vietnam Pro',
        reason: key,
      );
      expect(style.fontSize, token['size'], reason: key);
      expect(style.fontWeight!.value, token['weight'], reason: key);
      if (token['lineHeight'] case final num lineHeight) {
        expect(
          style.height! * style.fontSize!,
          closeTo(lineHeight, 0.01),
          reason: key,
        );
      }
    }
  });

  for (final (name, theme) in [
    ('sáng', AppTheme.light),
    ('tối', AppTheme.dark),
  ]) {
    test('chữ đọc rõ trên nền ở chế độ $name (4,5:1)', () {
      final s = theme.colorScheme;
      final c = theme.extension<AppColors>()!;
      final backgrounds = theme.extension<AppBackgrounds>()!;
      final pairs = {
        'chữ chính': (s.onSurface, s.surface),
        'chữ phụ': (s.onSurfaceVariant, s.surface),
        'chữ phụ trên thẻ nhạt': (s.onSurfaceVariant, s.surfaceContainerLow),
        'chữ tím': (s.primary, s.surface),
        'nút tím': (s.onPrimary, s.primary),
        'nền tím nhạt': (s.onPrimaryContainer, s.primaryContainer),
        'nút cam': (s.onSecondary, s.secondary),
        'nền cam nhạt': (s.onSecondaryContainer, s.secondaryContainer),
        'nút xanh': (s.onTertiary, s.tertiary),
        'nền xanh nhạt': (s.onTertiaryContainer, s.tertiaryContainer),
        'nút nguy hiểm': (s.onError, s.error),
        'nền lỗi nhạt': (s.onErrorContainer, s.errorContainer),
        'chữ lỗi': (s.onErrorContainer, s.surface),
        'cảnh báo': (c.onWarning, c.warning),
        'đã tạo': (c.onAudioReady, c.audioReady),
        'cần tạo lại': (c.onAudioStale, c.audioStale),
        'toast': (s.onInverseSurface, s.inverseSurface),
        'nút trong toast': (s.inversePrimary, s.inverseSurface),
        for (final (i, p) in theme.extension<CharacterColors>()!.colors.indexed)
          'nhân vật $i': (p.foreground, p.background),
        for (final (i, p) in theme.extension<CharacterColors>()!.colors.indexed)
          'tên nhân vật $i': (p.text, s.surface),
      };
      final failures = {
        for (final MapEntry(:key, :value) in pairs.entries)
          if (contrast(value.$1, value.$2) < 4.5)
            key: contrast(value.$1, value.$2).toStringAsFixed(2),
      };
      expect(failures, isEmpty);

      for (final gradient in [
        backgrounds.purple,
        backgrounds.orange,
        backgrounds.green,
        backgrounds.onboarding,
      ]) {
        for (final color in gradient.colors) {
          expect(contrast(s.onSurface, color), greaterThan(4.5));
          // Token đã duyệt chỉ đạt 4,03 cho chữ phụ ở mép trên nền tím nhạt
          // và onboarding; test giữ mức này không tụt thêm.
          expect(contrast(s.onSurfaceVariant, color), greaterThan(4));
        }
      }
    });
  }
}
