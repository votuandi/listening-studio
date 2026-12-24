import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/app/flavor.dart';

void main() {
  for (final (flavor, name) in [
    (Flavor.dev, 'Listening Studio (dev)'),
    (Flavor.prod, 'Listening Studio'),
  ]) {
    testWidgets('bản ${flavor.name} mở màn đầu với tên "$name"', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [flavorProvider.overrideWithValue(flavor)],
          child: const App(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(name), findsOneWidget);
    });
  }

  test('flavor thiếu hoặc lạ không được bật công cụ dev', () {
    expect(Flavor.fromName('dev'), Flavor.dev);
    expect(Flavor.fromName('prod'), Flavor.prod);
    expect(Flavor.fromName(null), Flavor.prod);
    expect(Flavor.fromName('staging'), Flavor.prod);
  });
}
