import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../l10n/generated/app_localizations.dart';
import '../library/library_labels.dart';

/// Thanh tua: sóng âm của bài, vạch chia ở đầu mỗi lượt và vạch cam ở chỗ đang
/// nghe. Bài phát nhiều lần thì có vạch cao và nhãn "Lần 1", "Lần 2" ở chỗ bắt
/// đầu mỗi lần. Vẫn là [Slider] nên kéo, bàn phím và trình đọc màn hình dùng được sẵn.
class WaveSeekBar extends StatefulWidget {
  const WaveSeekBar({
    required this.position,
    required this.duration,
    required this.peaks,
    required this.turnStarts,
    required this.playStarts,
    required this.onSeek,
    super.key,
  });

  final ValueListenable<Duration> position;
  final Duration duration;

  /// Độ lớn 0–1 của từng khúc; rỗng khi chưa đọc xong tệp.
  final List<double> peaks;
  final List<Duration> turnStarts;

  /// Chỗ bắt đầu mỗi lần phát.
  final List<Duration> playStarts;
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
    final playStarts = widget.playStarts.length > 1
        ? widget.playStarts
        : const <Duration>[];
    final playMarks = [for (final start in playStarts) _fraction(start)];
    // Từ 0; trước lần đầu thì vẫn tính là lần đầu.
    int playAt(double value) =>
        max(0, playStarts.lastIndexWhere((start) => start <= _at(value)));
    return ValueListenableBuilder(
      valueListenable: widget.position,
      builder: (context, position, _) {
        final value = _dragged ?? _fraction(position);
        return Column(
          children: [
            if (playStarts.isNotEmpty) ...[
              _PlayLabels(
                playStarts,
                fractions: playMarks,
                current: playAt(value),
              ),
              const SizedBox(height: AppSpacing.xxs),
            ],
            SliderTheme(
              data: SliderThemeData(
                trackHeight: _WaveTrackShape.height,
                trackShape: _WaveTrackShape(widget.peaks, marks, playMarks),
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
                  semanticFormatterCallback: (value) {
                    final time = minutesSeconds(_at(value));
                    return playStarts.isEmpty
                        ? time
                        : l10n.playerSeekValue(time, playAt(value) + 1);
                  },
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

/// Nhãn "Lần 1", "Lần 2" ngay trên vạch của mỗi lần phát. Các lần quá gần nhau
/// thì nhãn sau lùi sang phải; không đủ chỗ thì xếp xuống dòng.
class _PlayLabels extends StatelessWidget {
  const _PlayLabels(
    this.starts, {
    required this.fractions,
    required this.current,
  });

  final List<Duration> starts;
  final List<double> fractions;
  final int current;

  static const double _gap = AppSpacing.xxs;
  static const _padding = EdgeInsets.symmetric(
    horizontal: AppSpacing.xs,
    vertical: 2,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final style = theme.textTheme.labelSmall!;
    final scaler = MediaQuery.textScalerOf(context);
    final labels = [
      for (final (i, start) in starts.indexed)
        Semantics(
          label: l10n.playerPlayNumberLabel(i + 1, minutesSeconds(start)),
          selected: i == current,
          excludeSemantics: true,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: i == current
                  ? scheme.primaryContainer
                  : scheme.surfaceContainerHigh,
              shape: const StadiumBorder(),
            ),
            child: Padding(
              padding: _padding,
              child: Text(
                l10n.playerPlayNumber(i + 1),
                maxLines: 1,
                softWrap: false,
                style: style.copyWith(
                  color: i == current
                      ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
    ];
    final sizes = [
      for (var i = 0; i < starts.length; i++)
        _measure(l10n.playerPlayNumber(i + 1), style, scaler),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final needed =
            sizes.fold(0.0, (sum, size) => sum + size.width) +
            _gap * (sizes.length - 1);
        if (needed > width) {
          return Wrap(spacing: _gap, runSpacing: _gap, children: labels);
        }
        // Từ phải sang trái để nhãn cuối không tràn, rồi ngược lại để không đè.
        final lefts = [for (final fraction in fractions) width * fraction];
        var right = width;
        for (var i = lefts.length - 1; i >= 0; i--) {
          lefts[i] = min(lefts[i], right - sizes[i].width);
          right = lefts[i] - _gap;
        }
        var left = 0.0;
        for (var i = 0; i < lefts.length; i++) {
          lefts[i] = max(lefts[i], left);
          left = lefts[i] + sizes[i].width + _gap;
        }
        return SizedBox(
          width: width,
          height: sizes.map((size) => size.height).reduce(max),
          child: Stack(
            children: [
              for (final (i, label) in labels.indexed)
                Positioned(left: lefts[i], top: 0, child: label),
            ],
          ),
        );
      },
    );
  }

  static Size _measure(String text, TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final size = _padding.inflateSize(painter.size);
    painter.dispose();
    // Làm tròn lên để chữ không bị cắt vì sai số.
    return Size(size.width.ceilToDouble(), size.height.ceilToDouble());
  }
}

/// Sóng âm ở trên, vạch chia lượt ở hàng dưới cùng.
class _WaveTrackShape extends SliderTrackShape {
  const _WaveTrackShape(this.peaks, this.marks, this.playMarks);

  final List<double> peaks;

  /// Vị trí 0–1 của từng vạch chia.
  final List<double> marks;

  /// Vị trí 0–1 của chỗ bắt đầu mỗi lần phát, vạch cao hết thanh.
  final List<double> playMarks;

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
    mark.strokeWidth = 2;
    for (final fraction in playMarks) {
      final x = (rect.left + rect.width * fraction).clamp(
        rect.left + 1,
        rect.right - 1,
      );
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), mark);
    }
    bar(
      thumbCenter.dx.clamp(rect.left + 2, rect.right - 2),
      AppSpacing.xxs,
      waveHeight,
      Paint()..color = sliderTheme.thumbColor!,
    );
  }
}
