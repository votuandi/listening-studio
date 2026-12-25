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
    this.subtitle,
    this.banner,
    this.centerBody = true,
    super.key,
  }) : slivers = null,
       controller = null;

  /// Nội dung là danh sách dài, chỉ dựng những dòng đang thấy.
  const TabPage.slivers({
    required this.title,
    required this.background,
    required List<Widget> this.slivers,
    this.eyebrow,
    this.subtitle,
    this.banner,
    this.controller,
    super.key,
  }) : body = null,
       centerBody = false;

  final String title;

  /// Dòng nhỏ phía trên tiêu đề; có dòng này thì tiêu đề dùng cỡ lớn nhất.
  final String? eyebrow;

  /// Dòng nhỏ phía dưới tiêu đề.
  final String? subtitle;
  final LinearGradient background;

  /// Thông báo nằm giữa tiêu đề và nội dung.
  final Widget? banner;

  final Widget? body;

  /// Thay cho [body]; lề ngang và lề đáy do màn này thêm.
  final List<Widget>? slivers;
  final ScrollController? controller;

  /// Căn giữa [body] trong phần còn lại của màn hình; `false` cho nội dung dài
  /// bắt đầu ngay dưới tiêu đề.
  final bool centerBody;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final padding = MediaQuery.paddingOf(context);
    // Thanh điều hướng nổi nằm trong padding đáy của Scaffold.
    final bodyPadding = EdgeInsets.fromLTRB(
      AppSpacing.screen,
      centerBody ? AppSpacing.md : AppSpacing.xxs,
      AppSpacing.screen,
      padding.bottom + AppSpacing.lg,
    );
    final paddedBody = Padding(
      padding: bodyPadding,
      child: centerBody ? Center(child: body) : body,
    );
    return DecoratedBox(
      decoration: BoxDecoration(gradient: background),
      child: CustomScrollView(
        controller: controller,
        keyboardDismissBehavior: slivers == null
            ? null
            : ScrollViewKeyboardDismissBehavior.onDrag,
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
                      // Màu chữ phụ trên nền tím không đủ tương phản 4,5.
                      style: theme.textTheme.bodySmall,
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
                  if (subtitle case final subtitle?)
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall!.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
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
          if (slivers case final slivers?)
            SliverPadding(
              padding: bodyPadding,
              sliver: SliverMainAxisGroup(slivers: slivers),
            )
          else if (centerBody)
            SliverFillRemaining(hasScrollBody: false, child: paddedBody)
          else
            SliverToBoxAdapter(child: paddedBody),
        ],
      ),
    );
  }
}
