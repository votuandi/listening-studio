import 'package:material_ui/material_ui.dart';

import '../app/theme/app_theme_extensions.dart';

/// Vòng tròn có chữ cái đầu của nhân vật, màu theo `Character.colorIndex`.
/// Trình đọc màn hình bỏ qua vì tên luôn nằm bên cạnh.
class CharacterAvatar extends StatelessWidget {
  const CharacterAvatar({
    required this.name,
    required this.colorIndex,
    this.radius = 16,
    super.key,
  });

  final String name;
  final int colorIndex;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final color = CharacterColors.of(context).colors[colorIndex];
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: radius,
        backgroundColor: color.background,
        child: Text(
          name.characters.first.toUpperCase(),
          textScaler: TextScaler.noScaling,
          style: Theme.of(context).textTheme.titleMedium!
              .copyWith(color: color.foreground),
        ),
      ),
    );
  }
}
