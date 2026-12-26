import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../domain/character.dart';
import '../../domain/dialogue_import.dart';
import '../../domain/passage.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/warning_box.dart';
import 'dialogue_template_controller.dart';
import 'import_name_list.dart';

/// Mở màn xem trước. [onImport] ghi các lượt thoại vào bài và trả về false khi
/// không ghi được; khi đó màn vẫn mở để thử lại. Trả về số lượt đã import, null
/// khi giáo viên huỷ.
///
/// [cast] là nhân vật đang có của bài, [append] là chèn vào cuối bài.
Future<int?> showImportPreview(
  BuildContext context, {
  required String fileName,
  required List<ImportSheet> sheets,
  required Future<bool> Function(List<ImportedTurn> turns) onImport,
  List<Character> cast = const [],
  bool append = false,
}) {
  // Nút Hoàn tác của lần xoá trước không được chen vào bài sắp thay.
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  // Phủ cả thanh tab khi mở từ Thư viện.
  return Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<int>(
      builder: (_) => ImportPreviewScreen(
        fileName: fileName,
        sheets: sheets,
        cast: cast,
        append: append,
        onImport: onImport,
      ),
    ),
  );
}

/// Xem trước hội thoại đọc từ bảng tính: chọn sheet, dòng tiêu đề, gộp hoặc bỏ
/// tên, thấy trước dòng nào bị bỏ qua.
class ImportPreviewScreen extends StatefulWidget {
  const ImportPreviewScreen({
    required this.fileName,
    required this.sheets,
    required this.cast,
    required this.append,
    required this.onImport,
    super.key,
  });

  final String fileName;

  /// Có ít nhất một sheet.
  final List<ImportSheet> sheets;
  final List<Character> cast;
  final bool append;
  final Future<bool> Function(List<ImportedTurn> turns) onImport;

  @override
  State<ImportPreviewScreen> createState() => _ImportPreviewScreenState();
}

class _ImportPreviewScreenState extends State<ImportPreviewScreen> {
  late ImportSheet _sheet;
  late bool _hasHeader;
  final _merged = <String, String>{};
  final _removed = <String>{};
  late ImportPlan _plan;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _open(widget.sheets.first);
  }

  void _open(ImportSheet sheet, {bool? hasHeader}) {
    _sheet = sheet;
    _hasHeader = hasHeader ?? sheet.hasHeader;
    _resetNames();
  }

  void _resetNames() {
    _merged.clear();
    _removed.clear();
    _update();
  }

  void _update() => _plan = ImportPlan(
    _sheet,
    hasHeader: _hasHeader,
    cast: widget.cast,
    append: widget.append,
    merged: _merged,
    removed: _removed,
  );

  Future<void> _import() async {
    setState(() => _saving = true);
    final turns = _plan.turns;
    final saved = await widget.onImport(turns);
    if (!mounted) return;
    // Bỏ khoá nút Back trước khi đóng màn.
    setState(() => _saving = false);
    if (saved) Navigator.of(context).pop(turns.length);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return PopScope(
      canPop: !_saving,
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: AppBackgrounds.of(context).green),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            toolbarHeight: AppSize.editorToolbar,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.importPreviewTitle),
                Text(
                  _sheet.name.isEmpty
                      ? widget.fileName
                      : l10n.importPreviewSource(widget.fileName, _sheet.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall!.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          body: AbsorbPointer(absorbing: _saving, child: _content(l10n)),
          bottomNavigationBar: _actions(l10n),
        ),
      ),
    );
  }

  Widget _content(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final rows = _plan.rows;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.xxs,
            AppSpacing.screen,
            AppSpacing.xs,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                _Stats(_plan),
                if (_plan.turnCount == 0)
                  WarningBox(l10n.importNoTurns)
                else if (_plan.isTooLong)
                  WarningBox(
                    l10n.importTooLong(_plan.wordCount, maxPassageWords),
                  ),
                _options(l10n),
                if (_plan.characters.isNotEmpty ||
                    _merged.isNotEmpty ||
                    _removed.isNotEmpty)
                  ImportNameList(
                    // Tên đang chọn của sheet hay cách đọc cũ không còn đúng.
                    key: ValueKey((_sheet, _hasHeader)),
                    plan: _plan,
                    onMerge: (keys, target) => setState(() {
                      for (final key in keys) {
                        if (key != target) _merged[key] = target;
                      }
                      _update();
                    }),
                    onRemove: (keys) => setState(() {
                      _removed.addAll(keys);
                      _update();
                    }),
                    onReset: _merged.isEmpty && _removed.isEmpty
                        ? null
                        : () => setState(_resetNames),
                  ),
                Semantics(
                  header: true,
                  child: Text(
                    l10n.importPreviewRows(rows.length),
                    style: theme.textTheme.labelMedium!.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          sliver: SliverList.builder(
            itemCount: rows.length,
            itemBuilder: (_, i) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: _Row(rows[i]),
            ),
          ),
        ),
      ],
    );
  }

  Widget _options(AppLocalizations l10n) {
    final style = Theme.of(context).textTheme.titleMedium;
    return ImportCard(
      children: [
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          title: Text(l10n.importPreviewHeader, style: style),
          value: _hasHeader,
          onChanged: (value) => setState(() => _open(_sheet, hasHeader: value)),
        ),
        if (widget.sheets.length > 1) ...[
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              spacing: AppSpacing.md,
              children: [
                Text(l10n.importPreviewSheet, style: style),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SegmentedButton<ImportSheet>(
                        showSelectedIcon: false,
                        segments: [
                          for (final sheet in widget.sheets)
                            ButtonSegment(
                              value: sheet,
                              label: Text(sheet.name),
                            ),
                        ],
                        selected: {_sheet},
                        onSelectionChanged: (selection) =>
                            setState(() => _open(selection.single)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const Divider(height: 1),
        const DialogueTemplateTile(),
      ],
    );
  }

  Widget _actions(AppLocalizations l10n) => SafeArea(
    minimum: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.xs,
        AppSpacing.screen,
        AppSpacing.xxs,
      ),
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          AppButton(
            label: l10n.actionCancel,
            variant: AppButtonVariant.outline,
            size: AppButtonSize.large,
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: AppButton(
              label: l10n.importPreviewSubmit(_plan.turnCount),
              icon: Icons.check,
              size: AppButtonSize.large,
              onPressed: _plan.canImport && !_saving ? _import : null,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Ba ô số liệu ở đầu màn.
class _Stats extends StatelessWidget {
  const _Stats(this.plan);

  final ImportPlan plan;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          for (final (icon, count, label, color) in [
            (
              Icons.check,
              plan.turnCount,
              l10n.importPreviewTurns,
              colors.onAudioReady,
            ),
            (
              Icons.people_outline,
              plan.speakerCount,
              l10n.importPreviewCharacters,
              scheme.primary,
            ),
            (
              Icons.warning_amber_outlined,
              plan.skippedCount,
              l10n.importPreviewSkipped,
              scheme.onSecondaryContainer,
            ),
          ])
            Expanded(child: _Stat(icon, count, label, color)),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.count, this.label, this.color);

  final IconData icon;
  final int count;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: ImportCard(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.xxs,
              children: [
                Icon(icon, size: 20, color: color),
                Text(
                  '$count',
                  style: theme.textTheme.headlineSmall!.copyWith(color: color),
                ),
                Text(
                  label,
                  style: theme.textTheme.bodySmall!.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Một dòng của file; dòng bị bỏ qua có nền vàng, biểu tượng và lý do.
class _Row extends StatelessWidget {
  const _Row(this.planned);

  final PlannedRow planned;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final (:row, :speaker, :colorIndex, :skipped) = planned;
    final body = theme.textTheme.bodyMedium!;
    final number = Text(
      '${row.number}',
      semanticsLabel: l10n.importPreviewRowNumber(row.number),
      style: theme.textTheme.labelMedium!.copyWith(
        color: skipped == null ? scheme.onSurfaceVariant : colors.onWarning,
      ),
    );
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: skipped == null ? scheme.surface : colors.warning,
          borderRadius: BorderRadius.circular(AppRadius.small),
          border: Border.all(
            color: skipped == null ? colors.cardBorder : colors.warningBorder,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.xs,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: AppSpacing.lg),
                child: number,
              ),
              if (skipped == null)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.xxs,
                    children: [
                      Text(
                        speaker,
                        style: theme.textTheme.labelMedium!.copyWith(
                          color: CharacterColors.of(context)
                              .colors[colorIndex]
                              .text,
                        ),
                      ),
                      Text(row.line, style: body),
                    ],
                  ),
                )
              else ...[
                Icon(
                  Icons.warning_amber_outlined,
                  size: 20,
                  color: colors.onWarning,
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        if (speaker.isNotEmpty) ...[
                          TextSpan(
                            text: speaker,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const TextSpan(text: ' · '),
                        ],
                        TextSpan(
                          text: switch (skipped) {
                            SkipReason.emptyLine when speaker.isEmpty =>
                              l10n.importRowBlank,
                            SkipReason.emptyLine => l10n.importRowEmptyLine,
                            SkipReason.noSpeaker => l10n.importRowNoSpeaker,
                            SkipReason.removedSpeaker => l10n.importRowRemoved,
                          },
                        ),
                      ],
                    ),
                    style: body.copyWith(color: colors.onWarning),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
