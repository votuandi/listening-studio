import 'package:material_ui/material_ui.dart';

/// Chip lọc bo tròn. [color] và [onColor] là màu khi đang chọn.
class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onColor,
    required this.onSelected,
    this.icon,
    super.key,
  });

  final String label;
  final bool selected;
  final Color color;
  final Color onColor;
  final VoidCallback onSelected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final foreground = selected ? onColor : scheme.onSurface;
    return FilterChip(
      avatar: icon == null ? null : Icon(icon, color: foreground),
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      shape: const StadiumBorder(),
      side: BorderSide(
        color: selected ? color : scheme.outlineVariant,
        width: 1.5,
      ),
      backgroundColor: scheme.surface,
      selectedColor: color,
      labelStyle: theme.textTheme.labelMedium!.copyWith(color: foreground),
      onSelected: (_) => onSelected(),
    );
  }
}
