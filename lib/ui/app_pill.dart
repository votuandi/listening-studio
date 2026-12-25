import 'package:material_ui/material_ui.dart';

import '../app/theme/app_dimensions.dart';

/// Nhãn nhỏ bo tròn cho trạng thái và số liệu, không bấm được.
class AppPill extends StatelessWidget {
  const AppPill({
    required this.label,
    required this.background,
    required this.foreground,
    super.key,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: background,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xxs,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall!
              .copyWith(color: foreground, letterSpacing: 0),
        ),
      ),
    );
  }
}
