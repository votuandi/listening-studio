import 'package:drift/drift.dart';

import '../../core/tts/voice_assignment.dart';
import '../../domain/character.dart';
import '../../domain/voice_pack.dart';
import '../database.dart';
import 'project_repository.dart';

/// Mọi thay đổi ở đây cũng đặt lại thời gian sửa của bài.
class CharacterRepository {
  CharacterRepository(this._db, {this._clock = DateTime.now});

  final AppDatabase _db;
  final DateTime Function() _clock;

  /// Thêm nhân vật vào cuối danh sách của bài, với màu đầu tiên còn trống.
  /// Không có [name] thì đặt theo màu: A, B, C, D. Báo [CharacterException] khi
  /// bài đã đủ nhân vật hoặc tên không dùng được.
  Future<Character> create({
    required int projectId,
    String? name,
    String? voiceId,
  }) => _db.transaction(() async {
    final others = await getByProject(projectId);
    if (others.length >= maxCharacters) {
      throw const CharacterException(CharacterProblem.tooMany);
    }
    final usedColors = {for (final other in others) other.colorIndex};
    var colorIndex = 0;
    while (usedColors.contains(colorIndex)) {
      colorIndex++;
    }
    final names = [for (final other in others) other.name];
    final newName = name ?? _defaultName(colorIndex, names);
    _checkName(newName, names);
    final last = _db.characters.order.max();
    final lastOrder =
        await (_db.selectOnly(_db.characters)
              ..addColumns([last])
              ..where(_db.characters.projectId.equals(projectId)))
            .map((row) => row.read(last))
            .getSingle();
    await touchProject(_db, projectId, _clock());
    return _db
        .into(_db.characters)
        .insertReturning(
          CharactersCompanion.insert(
            projectId: projectId,
            name: cleanCharacterName(newName),
            voiceId: Value(voiceId),
            order: (lastOrder ?? -1) + 1,
            colorIndex: colorIndex,
          ),
        );
  });

  Stream<List<Character>> watchByProject(int projectId) =>
      _byProject(projectId).watch();

  Future<List<Character>> getByProject(int projectId) =>
      _byProject(projectId).get();

  /// Đổi tên, không đụng tới giọng. Lượt thoại trỏ tới nhân vật theo id nên
  /// đổi theo ngay. Trả về false khi nhân vật không còn; báo
  /// [CharacterException] khi tên không dùng được.
  Future<bool> rename(int id, String name) => _db.transaction(() async {
    final character = await _findById(id);
    if (character == null) return false;
    return update(character.copyWith(name: name));
  });

  /// Lưu tên, giọng, thứ tự; màu không đổi. Trả về false khi nhân vật không
  /// còn; báo [CharacterException] khi tên mới không dùng được.
  Future<bool> update(Character character) => _db.transaction(() async {
    final old = await _findById(character.id);
    if (old == null) return false;
    if (character.name != old.name) {
      _checkName(character.name, [
        for (final other in await getByProject(old.projectId))
          if (other.id != old.id) other.name,
      ]);
    }
    await (_db.update(_db.characters)..where((c) => c.id.equals(old.id))).write(
      CharactersCompanion(
        name: Value(cleanCharacterName(character.name)),
        voiceId: Value(character.voiceId),
        order: Value(character.order),
      ),
    );
    await touchProject(_db, old.projectId, _clock());
    return true;
  });

  /// Xoá nhân vật. Nhân vật còn lượt thoại thì phải chuyển các lượt cho
  /// [moveTurnsTo] (nhân vật khác cùng bài) hoặc cho phép [deleteTurns]; không
  /// chọn thì báo lỗi khoá ngoại và không xoá gì. Báo [CharacterException] khi
  /// bài chỉ còn [minCharacters] nhân vật.
  Future<void> delete(int id, {int? moveTurnsTo, bool deleteTurns = false}) =>
      _db.transaction(() async {
        final character = await _findById(id);
        if (character == null) return;
        if (await countTurns(id) > 0) {
          await markAudioStale(_db, character.projectId);
        }
        final all = await getByProject(character.projectId);
        await _markChangedVoices(character, all);
        if (all.length <= minCharacters) {
          throw const CharacterException(CharacterProblem.tooFew);
        }
        if (moveTurnsTo != null) {
          if (moveTurnsTo == id || !all.any((c) => c.id == moveTurnsTo)) {
            throw ArgumentError.value(moveTurnsTo, 'moveTurnsTo');
          }
          await (_db.update(
            _db.segments,
          )..where((s) => s.characterId.equals(id))).write(
            SegmentsCompanion(
              characterId: Value(moveTurnsTo),
              audioStale: const Value(true),
            ),
          );
        } else if (deleteTurns) {
          await (_db.delete(
            _db.segments,
          )..where((s) => s.characterId.equals(id))).go();
        }
        await (_db.delete(_db.characters)..where((c) => c.id.equals(id))).go();
        await touchProject(_db, character.projectId, _clock());
      });

  /// Bỏ [removed] khỏi [all] có thể làm người khác, đang được quy đổi từ gói
  /// khác, đọc bằng giọng khác. So theo gói đã tạo bài.
  Future<void> _markChangedVoices(
    Character removed,
    List<Character> all,
  ) async {
    final projectId = removed.projectId;
    final audio = await (_db.select(
      _db.projectAudios,
    )..where((a) => a.projectId.equals(projectId))).getSingleOrNull();
    final pack = VoicePack.values
        .where((pack) => pack.modelId == audio?.modelId)
        .firstOrNull;
    if (pack == null) return;
    final cast = {for (final c in all) c.id: c.voiceId};
    final before = spokenVoices(cast, pack);
    final after = spokenVoices({...cast}..remove(removed.id), pack);
    final changed = [
      for (final MapEntry(key: id, value: voice) in after.entries)
        if (before[id] != voice && await countTurns(id) > 0) id,
    ];
    if (changed.isEmpty) return;
    await markAudioStale(_db, projectId);
    await (_db.update(_db.segments)..where((s) => s.characterId.isIn(changed)))
        .write(const SegmentsCompanion(audioStale: Value(true)));
  }

  /// Chuẩn bị nhân vật để đưa hội thoại từ file vào bài: mỗi tên trong [names]
  /// có một nhân vật, trả về id theo [characterNameKey]. Người trùng tên giữ
  /// giọng và màu cũ. [keepOthers] là giữ những người khác của bài; nếu không
  /// thì họ bị xoá, khi đó bài không được còn lượt thoại nào. Báo
  /// [CharacterException] khi quá [maxCharacters] hoặc tên không dùng được.
  Future<Map<String, int>> prepareCast(
    int projectId,
    Iterable<String> names, {
    required bool keepOthers,
  }) => _db.transaction(() async {
    final wanted = {for (final name in names) characterNameKey(name): name};
    final ids = <String, int>{};
    for (final character in await getByProject(projectId)) {
      final key = characterNameKey(character.name);
      if (keepOthers || wanted.containsKey(key)) {
        ids[key] = character.id;
      } else {
        await (_db.delete(
          _db.characters,
        )..where((c) => c.id.equals(character.id))).go();
      }
    }
    for (final MapEntry(:key, value: name) in wanted.entries) {
      ids[key] ??= (await create(projectId: projectId, name: name)).id;
    }
    if (!keepOthers) {
      // Thứ tự và cách viết tên theo file.
      for (final (i, MapEntry(:key, value: name)) in wanted.entries.indexed) {
        await (_db.update(
          _db.characters,
        )..where((c) => c.id.equals(ids[key]!))).write(
          CharactersCompanion(
            name: Value(cleanCharacterName(name)),
            order: Value(i),
          ),
        );
      }
    }
    for (var i = ids.length; i < minCharacters; i++) {
      await create(projectId: projectId);
    }
    return ids;
  });

  Future<int> countTurns(int id) =>
      _db.segments.count(where: (s) => s.characterId.equals(id)).getSingle();

  Future<Character?> _findById(int id) => (_db.select(
    _db.characters,
  )..where((c) => c.id.equals(id))).getSingleOrNull();

  void _checkName(String name, List<String> others) {
    final problem = checkCharacterName(name, others);
    if (problem != null) throw CharacterException(problem);
  }

  /// Chữ cái ứng với màu, hoặc chữ đầu tiên chưa ai dùng.
  String _defaultName(int colorIndex, List<String> others) {
    const letters = ['A', 'B', 'C', 'D'];
    return [
      letters[colorIndex],
      ...letters,
    ].firstWhere((letter) => checkCharacterName(letter, others) == null);
  }

  SimpleSelectStatement<$CharactersTable, Character> _byProject(
    int projectId,
  ) => _db.select(_db.characters)
    ..where((c) => c.projectId.equals(projectId))
    ..orderBy([
      (c) => OrderingTerm.asc(c.order),
      (c) => OrderingTerm.asc(c.id),
    ]);
}
