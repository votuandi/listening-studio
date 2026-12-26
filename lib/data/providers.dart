import 'dart:isolate';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:text_prep/text_prep.dart' show ReadingRule;

import '../domain/dictionary_index.dart';
import 'database.dart';
import 'dev_database.dart';
import 'repositories/app_settings_repository.dart';
import 'repositories/audio_cache_repository.dart';
import 'repositories/character_repository.dart';
import 'repositories/export_repository.dart';
import 'repositories/favorite_voice_repository.dart';
import 'repositories/project_audio_repository.dart';
import 'repositories/project_repository.dart';
import 'repositories/pronunciation_repository.dart';
import 'repositories/segment_repository.dart';
import 'repositories/voice_repository.dart';

/// DB duy nhất của app, mở ở lần đọc đầu tiên. Test thay bằng DB trong bộ nhớ.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase(openDatabaseConnection());
  ref.onDispose(db.close);
  return db;
});

final appSettingsRepositoryProvider = Provider(
  (ref) => AppSettingsRepository(ref.watch(appDatabaseProvider)),
);

final projectRepositoryProvider = Provider(
  (ref) => ProjectRepository(ref.watch(appDatabaseProvider)),
);

final characterRepositoryProvider = Provider(
  (ref) => CharacterRepository(ref.watch(appDatabaseProvider)),
);

final segmentRepositoryProvider = Provider(
  (ref) => SegmentRepository(ref.watch(appDatabaseProvider)),
);

final projectAudioRepositoryProvider = Provider(
  (ref) => ProjectAudioRepository(ref.watch(appDatabaseProvider)),
);

final audioCacheRepositoryProvider = Provider(
  (ref) => AudioCacheRepository(ref.watch(appDatabaseProvider)),
);

final exportRepositoryProvider = Provider(
  (ref) => ExportRepository(ref.watch(appDatabaseProvider)),
);

final voiceRepositoryProvider = Provider(
  (ref) => VoiceRepository(ref.watch(appDatabaseProvider)),
);

final favoriteVoiceRepositoryProvider = Provider(
  (ref) => FavoriteVoiceRepository(ref.watch(appDatabaseProvider)),
);

final pronunciationRepositoryProvider = Provider(
  (ref) => PronunciationRepository(ref.watch(appDatabaseProvider)),
);

/// Các mục của từ điển phát âm, chưa sắp xếp.
final dictionaryRulesProvider = StreamProvider.autoDispose<List<ReadingRule>>(
  (ref) => ref.watch(pronunciationRepositoryProvider).watchAll(),
  retry: (_, _) => null,
);

/// Từ điển đã xếp thứ tự, chỉ tính lại khi từ điển đổi.
final dictionaryIndexProvider = StreamProvider.autoDispose<DictionaryIndex>(
  (ref) => ref
      .watch(pronunciationRepositoryProvider)
      .watchAll()
      .asyncMap(
        (rules) => rules.length <= maxInstantRules
            ? DictionaryIndex(rules)
            : Isolate.run(() => DictionaryIndex(rules)),
      ),
  retry: (_, _) => null,
);

final devDatabaseProvider = Provider(
  (ref) => DevDatabase(ref.watch(appDatabaseProvider)),
);
