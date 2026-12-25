import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_sheet.dart';

/// Định dạng Office 97–2003, app không đọc được.
enum OldFormat { doc, xls }

/// Bảng hướng dẫn ba bước lưu file sang định dạng mới, mỗi bước một hình.
Future<void> showConvertGuide(BuildContext context, OldFormat format) {
  final l10n = AppLocalizations.of(context);
  final isDoc = format == OldFormat.doc;
  final steps = [
    (
      isDoc ? l10n.importGuideDocStep1 : l10n.importGuideXlsStep1,
      _OpenFilePicture(
        icon: isDoc ? Icons.description_outlined : Icons.table_chart_outlined,
        fileName: isDoc ? l10n.importGuideDocSample : l10n.importGuideXlsSample,
      ),
    ),
    (l10n.importGuideStep2, const _SaveAsPicture()),
    (
      isDoc ? l10n.importGuideDocStep3 : l10n.importGuideXlsStep3,
      _FileTypePicture(extensions: isDoc ? ['.docx'] : ['.xlsx', '.csv']),
    ),
  ];
  return showAppSheet<void>(
    context,
    title: isDoc ? l10n.importGuideDocTitle : l10n.importGuideXlsTitle,
    builder: (context) => Column(
      spacing: AppSpacing.lg,
      children: [
        for (final (i, (text, picture)) in steps.indexed)
          _Step(number: i + 1, text: text, picture: picture),
      ],
    ),
  );
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.text,
    required this.picture,
  });

  final int number;
  final String text;
  final Widget picture;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.sm,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.primary,
            shape: BoxShape.circle,
          ),
          child: SizedBox.square(
            dimension: 28,
            child: Center(
              child: Text(
                '$number',
                textScaler: TextScaler.noScaling,
                style: theme.textTheme.titleMedium!.copyWith(
                  color: scheme.onPrimary,
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.xs,
            children: [
              Text(text, style: theme.textTheme.bodyMedium),
              // Hình chỉ vẽ lại điều câu trên đã nói.
              ExcludeSemantics(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Center(child: picture),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Khung trắng như một cửa sổ nhỏ trong hình.
class _Window extends StatelessWidget {
  const _Window({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    borderRadius: BorderRadius.circular(AppRadius.small),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

/// Biểu tượng và chữ trên một dòng; mục được chọn tô màu chính.
class _Item extends StatelessWidget {
  const _Item({required this.icon, required this.label, this.selected = false});

  final IconData icon;
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = selected ? scheme.onPrimary : scheme.onSurface;
    return ColoredBox(
      color: selected ? scheme.primary : scheme.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.xs,
          children: [
            Icon(icon, size: 20, color: color),
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.labelMedium!.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OpenFilePicture extends StatelessWidget {
  const _OpenFilePicture({required this.icon, required this.fileName});

  final IconData icon;
  final String fileName;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.xs,
    children: [
      _Window(
        child: _Item(icon: icon, label: fileName),
      ),
      Icon(
        Icons.arrow_forward,
        color: Theme.of(context).colorScheme.onPrimaryContainer,
      ),
      const _Window(child: _BlankPage()),
    ],
  );
}

/// Trang tài liệu đang mở, chữ vẽ thành vạch.
class _BlankPage extends StatelessWidget {
  const _BlankPage();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.sm),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.xs,
      children: [
        for (final width in [56.0, 72.0, 40.0])
          DecoratedBox(
            decoration: ShapeDecoration(
              color: Theme.of(context).colorScheme.outlineVariant,
              shape: const StadiumBorder(),
            ),
            child: SizedBox(width: width, height: AppSpacing.xxs),
          ),
      ],
    ),
  );
}

class _SaveAsPicture extends StatelessWidget {
  const _SaveAsPicture();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _Window(
      child: IntrinsicWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Item(icon: Icons.save_outlined, label: l10n.importGuideSave),
            _Item(
              icon: Icons.save_as_outlined,
              label: l10n.importGuideSaveAs,
              selected: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _FileTypePicture extends StatelessWidget {
  const _FileTypePicture({required this.extensions});

  final List<String> extensions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      spacing: AppSpacing.xs,
      children: [
        Text(
          l10n.importGuideFileType,
          style: theme.textTheme.labelMedium!.copyWith(
            color: theme.colorScheme.onPrimaryContainer,
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final extension in extensions)
              _Window(
                child: _Item(icon: Icons.check, label: extension),
              ),
            _Window(
              child: _Item(
                icon: Icons.save_outlined,
                label: l10n.importGuideSave,
                selected: true,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
