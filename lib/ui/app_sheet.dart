import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme/app_dimensions.dart';
import '../l10n/generated/app_localizations.dart';

/// Mở bảng trượt có tay nắm, tiêu đề và nút đóng. Nội dung dài tự cuộn và
/// không bị bàn phím che; [liveSubtitle] thay [subtitle] khi chữ đổi trong lúc bảng
/// đang mở; [scrolls] là false thì nội dung tự lo phần cuộn. Trả về giá trị truyền cho `Navigator.pop`.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
  String? subtitle,
  ValueListenable<String>? liveSubtitle,
  bool scrolls = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    // Phủ lên cả thanh điều hướng 3 tab.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _AppSheet(
      title: title,
      subtitle: liveSubtitle ?? AlwaysStoppedAnimation(subtitle),
      maxTitleLines: scrolls ? null : 2,
      child: scrolls
          ? SingleChildScrollView(child: builder(context))
          : builder(context),
    ),
  );
}

class _AppSheet extends StatelessWidget {
  const _AppSheet({
    required this.title,
    required this.child,
    required this.subtitle,
    this.maxTitleLines,
  });

  final String title;
  final ValueListenable<String?> subtitle;

  /// Giới hạn phần tiêu đề để chừa chỗ cho nội dung tự cuộn khi chữ to.
  final int? maxTitleLines;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.screen,
        right: AppSpacing.screen,
        bottom:
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom +
            AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.sm,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        maxLines: maxTitleLines,
                        overflow: maxTitleLines == null
                            ? null
                            : TextOverflow.ellipsis,
                        style: theme.textTheme.headlineSmall,
                      ),
                    ),
                    ValueListenableBuilder(
                      valueListenable: subtitle,
                      builder: (_, subtitle, _) => subtitle == null
                          ? const SizedBox.shrink()
                          : Text(
                              subtitle,
                              maxLines: maxTitleLines,
                              overflow: maxTitleLines == null
                                  ? null
                                  : TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall!.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                onPressed: () => Navigator.of(context).pop(),
                tooltip: AppLocalizations.of(context).actionClose,
                style: IconButton.styleFrom(
                  backgroundColor: theme.colorScheme.primaryContainer,
                  foregroundColor: theme.colorScheme.onPrimaryContainer,
                ),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Flexible(child: child),
        ],
      ),
    );
  }
}
