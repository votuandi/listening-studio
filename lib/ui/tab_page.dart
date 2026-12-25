import 'package:material_ui/material_ui.dart';

import '../app/theme/app_dimensions.dart';

/// Màn gốc của một tab: nền chuyển màu, tiêu đề không có nút quay lại và nội
/// dung cuộn được phía trên thanh điều hướng nổi.
class TabPage extends StatelessWidget {
  const TabPage({
    required this.title,
    required this.background,
    required this.body,
    this.eyebrow,
    this.banner,
    super.key,
  });

  final String title;

  /// Dòng nhỏ phía trên tiêu đề; có dòng này thì tiêu đề dùng cỡ lớn nhất.
  final String? eyebrow;
  final LinearGradient background;

  /// Thông báo nằm giữa tiêu đề và nội dung.
  final Widget? banner;

  /// Nội dung ngắn được căn giữa phần còn lại của màn hình.
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final padding = MediaQuery.paddingOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(gradient: background),
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screen,
              padding.top + AppSpacing.lg,
              AppSpacing.screen,
              AppSpacing.sm,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (eyebrow case final eyebrow?)
                    Text(
                      eyebrow,
                      style: theme.textTheme.bodySmall!.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: eyebrow == null
                          ? theme.textTheme.headlineSmall
                          : theme.textTheme.displaySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (banner case final banner?)
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screen,
              ),
              sliver: SliverToBoxAdapter(child: banner),
            ),
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              // Thanh điều hướng nổi nằm trong padding đáy của Scaffold.
              padding: EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.md,
                AppSpacing.screen,
                padding.bottom + AppSpacing.lg,
              ),
              child: Center(child: body),
            ),
          ),
        ],
      ),
    );
  }
}
