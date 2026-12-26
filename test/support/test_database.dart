import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/project_audio_repository.dart';
import 'package:listening_studio/domain/voice_pack.dart';

/// DB mới trong bộ nhớ. Stream đóng đồng bộ để widget test không kết thúc khi
/// còn timer.
AppDatabase openTestDatabase([QueryExecutor? executor]) => AppDatabase(
  DatabaseConnection(
    executor ?? NativeDatabase.memory(),
    closeStreamsSynchronously: true,
  ),
);

/// Cho app dùng DB trong bộ nhớ thay cho tệp thật.
List<Override> testDatabaseOverrides() => [
  appDatabaseProvider.overrideWith((ref) {
    final db = openTestDatabase();
    ref.onDispose(db.close);
    return db;
  }),
];

/// Gọi DB từ widget test. `await` thẳng một lời gọi Drift trong `testWidgets`
/// sẽ treo vì đồng hồ giả không tự chạy.
Future<T> runDb<T>(WidgetTester tester, Future<T> Function() body) async =>
    (await tester.runAsync(body)) as T;

/// Ghi như bài [projectId] vừa tạo xong bằng gói Chuẩn. Không có tệp thật.
Future<void> saveFakeAudio(AppDatabase db, int projectId) async {
  final audios = ProjectAudioRepository(db);
  final script = await audios.readScript(projectId, VoicePack.standard);
  await audios.save(
    script!,
    directory: 'fake-$projectId',
    duration: const Duration(minutes: 1),
  );
}
