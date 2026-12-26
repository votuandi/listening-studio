import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../l10n/generated/app_localizations.dart';
import '../library/library_labels.dart';

/// Thanh tua: sóng âm của bài, vạch chia ở đầu mỗi lượt và vạch cam ở chỗ đang
/// nghe. Vẫn là [Slider] nên kéo, bàn phím và trình đọc màn hình dùng được sẵn.
class WaveSeekBar extends StatefulWidget {
  const WaveSeekBar({
    required this.position,
    required this.duration,
    required this.peaks,
    required this.turnStarts,
    required this.onSeek,
    super.key,
  });

  final ValueListenable<Duration> position;
  final Duration duration;

  /// Độ lớn 0–1 của từng khúc; rỗng khi chưa đọc xong tệp.
  final List<double> peaks;
  final List<Duration> turnStarts;
  final ValueChanged<Duration> onSeek;

  @override
  State<WaveSeekBar> createState() => _WaveSeekBarState();
}

class _WaveSeekBarState extends State<WaveSeekBar> {
  /// Chỗ đang kéo tới; chỉ nhảy khi thả tay.
  double? _dragged;

  Duration _at(double value) => widget.duration * value;

  double _fraction(Duration position) => widget.duration == Duration.zero
      ? 0
      : (position.inMicroseconds / widget.duration.inMicroseconds).clamp(0, 1);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final time = theme.textTheme.bodySmall!.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final marks = [for (final start in widget.turnStarts) _fraction(start)];
    return ValueListenableBuilder(
      valueListenable: widget.position,
      builder: (context, position, _) {
        final value = _dragged ?? _fraction(position);
        return Column(
          children: [
            SliderTheme(
              data: SliderThemeData(
                trackHeight: _WaveTrackShape.height,
                trackShape: _WaveTrackShape(widget.peaks, marks),
                thumbShape: SliderComponentShape.noThumb,
                overlayShape: SliderComponentShape.noOverlay,
                activeTrackColor: scheme.primary,
                inactiveTrackColor: scheme.outlineVariant,
                secondaryActiveTrackColor: scheme.onSurfaceVariant,
                thumbColor: scheme.secondary,
              ),
              child: Semantics(
                label: l10n.playerSeek,
                child: Slider(
                  value: value,
                  semanticFormatterCallback: (value) =>
                      minutesSeconds(_at(value)),
                  onChanged: (value) => setState(() => _dragged = value),
                  onChangeEnd: (value) {
                    setState(() => _dragged = null);
                    widget.onSeek(_at(value));
                  },
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(minutesSeconds(_at(value)), style: time),
                  Text(minutesSeconds(widget.duration), style: time),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Sóng âm ở trên, vạch chia lượt ở hàng dưới cùng.
class _WaveTrackShape extends SliderTrackShape {
  const _WaveTrackShape(this.peaks, this.marks);

  final List<double> peaks;

  /// Vị trí 0–1 của từng vạch chia.
  final List<double> marks;

  static const double height = 48;
  static const double _markHeight = 6;

  /// Vạch gần nhau hơn mức này thì bỏ bớt, không thì bài dài thành một dải liền.
  static const double _markGap = 4;

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) => Rect.fromLTWH(
    offset.dx,
    offset.dy + (parentBox.size.height - height) / 2,
    parentBox.size.width,
    height,
  );

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isEnabled = false,
    bool isDiscrete = false,
    required TextDirection textDirection,
  }) {
    final rect = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
    );
    final canvas = context.canvas;
    final played = Paint()..color = sliderTheme.activeTrackColor!;
    final left = Paint()..color = sliderTheme.inactiveTrackColor!;
    final waveHeight = height - _markHeight - AppSpacing.xxs;
    void bar(double center, double width, double height, Paint paint) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(center, rect.top + waveHeight / 2),
              width: width,
              height: height,
            ),
            Radius.circular(width / 2),
          ),
          paint,
        );

    if (peaks.isEmpty) {
      bar(rect.center.dx, rect.width, AppSpacing.xxs, left);
    }
    final loudest = peaks.fold(0.01, max);
    final slot = rect.width / max(1, peaks.length);
    for (final (i, peak) in peaks.indexed) {
      final center = rect.left + slot * (i + 0.5);
      bar(
        center,
        slot * 0.6,
        max(AppSpacing.xxs, waveHeight * peak / loudest),
        center <= thumbCenter.dx ? played : left,
      );
    }

    final mark = Paint()
      ..color = sliderTheme.secondaryActiveTrackColor!
      ..strokeWidth = 1.5;
    double? last;
    for (final fraction in marks) {
      final x = rect.left + rect.width * fraction;
      if (last != null && x - last < _markGap) continue;
      last = x;
      canvas.drawLine(
        Offset(x, rect.bottom - _markHeight),
        Offset(x, rect.bottom),
        mark,
      );
    }
    bar(
      thumbCenter.dx.clamp(rect.left + 2, rect.right - 2),
      AppSpacing.xxs,
      waveHeight,
      Paint()..color = sliderTheme.thumbColor!,
    );
  }
}
