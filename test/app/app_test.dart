import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/app/flavor.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (flavor, name) in [
    (Flavor.dev, 'Listening Studio (dev)'),
    (Flavor.prod, 'Listening Studio'),
  ]) {
    testWidgets('bản ${flavor.name} báo tên "$name" cho hệ thống', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [flavorProvider.overrideWithValue(flavor)],
          child: const App(),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.widget<Title>(find.byType(Title)).title, name);
    });
  }

  test('flavor thiếu hoặc lạ không được bật công cụ dev', () {
    expect(Flavor.fromName('dev'), Flavor.dev);
    expect(Flavor.fromName('prod'), Flavor.prod);
    expect(Flavor.fromName(null), Flavor.prod);
    expect(Flavor.fromName('staging'), Flavor.prod);
  });
}
