import 'package:background_downloader/background_downloader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/models/model_transfer.dart';

void main() {
  late RequireWiFi applied;
  late List<RequireWiFi> sent;
  late bool lost;

  /// Hệ thống giả: bỏ qua lệnh khi [lost].
  WifiRequirement open() => WifiRequirement(
    read: () async => applied,
    write: (value) async {
      sent.add(value);
      if (!lost) applied = value;
    },
    timeout: const Duration(milliseconds: 120),
  );

  setUp(() {
    applied = RequireWiFi.asSetByTask;
    sent = [];
    lost = false;
  });

  test(
    'áp dụng được: gửi một lần, lần sau cùng giá trị thì không gửi',
    () async {
      final wifi = open();
      expect(await wifi.set(RequireWiFi.forNoTasks), isTrue);
      expect(await wifi.set(RequireWiFi.forNoTasks), isTrue);
      expect(sent, [RequireWiFi.forNoTasks]);
    },
  );

  test('quá hạn thì báo không được, lần sau gửi lại', () async {
    final wifi = open();
    lost = true;
    expect(await wifi.set(RequireWiFi.forNoTasks), isFalse);
    lost = false;
    expect(await wifi.set(RequireWiFi.forNoTasks), isTrue);
    expect(sent, [RequireWiFi.forNoTasks, RequireWiFi.forNoTasks]);
    expect(applied, RequireWiFi.forNoTasks);
  });
}
