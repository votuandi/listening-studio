import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';

/// Số 0 thừa sau dấu chấm; 120 thì giữ nguyên.
final _trailingZeros = RegExp(r'\.0+(?=\D*$)|(?<=\.\d*[1-9])0+(?=\D*$)');

/// Một nhóm tuỳ chỉnh có tiêu đề.
class SettingsCard extends StatelessWidget {
  const SettingsCard({required this.children, this.title, super.key});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: AppColors.of(context).cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.xs,
          children: [
            if (title case final title?)
              Text(title, style: theme.textTheme.labelLarge),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Thanh trượt có tên, giá trị đang chọn và hai đầu mút.
class LabeledSlider extends StatelessWidget {
  const LabeledSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.color,
    required this.textColor,
    required this.format,
    required this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.semanticFormat,
    super.key,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final int step;
  final Color color;
  final Color textColor;
  final String Function(int value) format;

  /// Cách đọc giá trị cho trình đọc màn hình, mặc định như [format].
  final String Function(int value)? semanticFormat;
  final ValueChanged<int> onChanged;
  final VoidCallback? onChangeStart;
  final VoidCallback? onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ends = theme.textTheme.labelSmall!.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    // Tính lại theo nấc để không giữ phần lẻ của vị trí ngón tay.
    // 0.70x thành 0.7x, 2.0 s thành 2 s.
    String short(int value) => format(value).replaceFirst(_trailingZeros, '');
    int snap(double value) => (value / step).round() * step;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Row(
            spacing: AppSpacing.xs,
            children: [
              Expanded(child: Text(label, style: theme.textTheme.labelMedium)),
              Text(
                format(value),
                style: theme.textTheme.labelLarge!.copyWith(color: textColor),
              ),
            ],
          ),
        ),
        MergeSemantics(
          child: Semantics(
            label: label,
            child: Slider(
              value: value.toDouble(),
              min: min.toDouble(),
              max: max.toDouble(),
              divisions: (max - min) ~/ step,
              activeColor: color,
              semanticFormatterCallback: (value) =>
                  (semanticFormat ?? format)(snap(value)),
              onChanged: (value) => onChanged(snap(value)),
              onChangeStart: (_) => onChangeStart?.call(),
              onChangeEnd: (_) => onChangeEnd?.call(),
            ),
          ),
        ),
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(short(min), style: ends),
              Text(short(max), style: ends),
            ],
          ),
        ),
      ],
    );
  }
}
