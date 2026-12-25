import 'package:material_ui/material_ui.dart';

import '../app/theme/app_dimensions.dart';

/// Trạng thái rỗng: biểu tượng, tiêu đề, một câu giải thích và tối đa một
/// hành động.
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: SizedBox.square(
            dimension: 64,
            child: Icon(icon, size: 32, color: scheme.onPrimaryContainer),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          title,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        // Không dùng maxWidth: SliverFillRemaining đo chiều cao theo bề rộng
        // đầy đủ nên chữ bị xuống dòng thêm sẽ tràn.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium!.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
        if (action case final action?) ...[
          const SizedBox(height: AppSpacing.lg),
          action,
        ],
      ],
    );
  }
}
