import 'package:material_ui/material_ui.dart';

import '../app/theme/app_dimensions.dart';
import '../app/theme/app_theme_extensions.dart';

/// Khung vàng báo một việc giáo viên cần sửa trước khi làm tiếp.
class WarningBox extends StatelessWidget {
  const WarningBox(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.warning,
          borderRadius: BorderRadius.circular(AppRadius.button),
          border: Border.all(color: colors.warningBorder, width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            spacing: AppSpacing.sm,
            children: [
              Icon(Icons.warning_amber_outlined, color: colors.onWarning),
              Expanded(
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall!
                      .copyWith(color: colors.onWarning),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
