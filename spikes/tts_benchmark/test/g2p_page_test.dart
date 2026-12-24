import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tts_benchmark/src/g2p_page.dart';

class _Bundle extends CachingAssetBundle {
  _Bundle({this.dict});
  final String? dict;

  @override
  Future<ByteData> load(String key) => throw UnimplementedError();

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    if (key.endsWith('.tsv')) return '# chú thích\nhome\thoʊm\thəʊm\n';
    return dict ?? (throw FlutterError('thiếu $key'));
  }
}

void main() {
  setUp(() {
    // AudioPlayer gọi kênh native ngay khi tạo.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.ryanheise.just_audio.methods'),
          (_) async => null,
        );
  });

  Future<void> open(WidgetTester tester, _Bundle bundle) async {
    tester.view.physicalSize = const Size(1200, 3000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: G2pPage(bundle: bundle)));
    // Từ điển được đọc trong isolate thật, ngoài đồng hồ giả.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump();
  }

  testWidgets('nhập danh sách từ và xem từ đọc sai lên đầu', (tester) async {
    await open(tester, _Bundle(dict: 'home HH OW1 M\nbath B AE1 TH\n'));
    expect(find.text('home\thoʊm\thəʊm'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField),
      'home\thoʊm\thəʊm\nbath\n\nnguyen\nhomes\thoʊm\thəʊmz',
    );
    await tester.tap(find.text('Kiểm phát âm'));
    await tester.pump();

    expect(
      find.text('Anh-Mỹ: sai 2/3 từ (66.7%), 1 từ chưa có phiên âm đối chiếu'),
      findsOneWidget,
    );
    expect(find.text('Vượt ngưỡng 2%'), findsOneWidget);
    expect(find.textContaining('không đọc được'), findsOneWidget);
    expect(find.textContaining('sai, đọc hˈOmz, đúng là hoʊm'), findsOneWidget);
    double top(String word) => tester.getTopLeft(find.text(word)).dy;
    expect(top('nguyen'), lessThan(top('homes')));
    expect(top('homes'), lessThan(top('bath')));
    expect(top('bath'), lessThan(top('home')));
  });

  testWidgets('bản cài thiếu từ điển thì báo cách sửa', (tester) async {
    await open(tester, _Bundle());
    expect(find.textContaining('tool/fetch_g2p.py'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
  });
}
