import 'package:material_ui/material_ui.dart';

import '../app/theme/app_dimensions.dart';
import '../app/theme/app_theme_extensions.dart';

/// Chấm cam kèm chữ, báo âm thanh không còn khớp với bài.
class StaleMark extends StatelessWidget {
  const StaleMark(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xxs,
      children: [
        Icon(Icons.circle, size: AppSpacing.xs, color: colors.audioPlaying),
        Flexible(
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall!
                .copyWith(color: colors.onAudioStale, letterSpacing: 0),
          ),
        ),
      ],
    );
  }
}
