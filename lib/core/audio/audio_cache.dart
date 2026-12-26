import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:audio_mix/audio_mix.dart' show wavHeaderLength;
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:text_prep/text_prep.dart';

import '../../data/providers.dart';
import '../../data/repositories/audio_cache_repository.dart';
import '../../domain/voice_pack.dart';
import '../device/device_storage.dart';
import '../tts/tts_backend.dart';
import 'wav.dart';

/// Khoá cache của một câu. [spokenText] là bản đọc từ `explain`; [voiceId],
/// [modelId] và [modelVersion] là giọng và model thật sự đọc, không phải giọng
/// đã gán. Có cả [g2pVersion] vì đổi cách ra âm vị là đổi âm thanh.
String audioCacheKey({
  required String spokenText,
  required String voiceId,
  required double speed,
  required String modelId,
  required String modelVersion,
}) {
  final parts = [spokenText, voiceId, speed, modelId, modelVersion, g2pVersion];
  // JSON để hai phần cạnh nhau không lẫn vào nhau.
  return '${sha1.convert(utf8.encode(jsonEncode(parts)))}';
}

/// Tệp âm thanh từng câu và bảng tra của chúng. Một câu chỉ được coi là có khi
/// bảng tra có dòng của nó và tệp đọc lại được trọn vẹn.
///
/// Mọi việc đụng tới tệp chạy lần lượt, nên dọn, ghi và xoá không chen vào
/// nhau. Thời điểm dùng gần nhất của một câu là thời điểm sửa của tệp: ghi ngay
/// lúc đọc tệp, không tốn thêm lần ghi DB cho từng câu.
class AudioCacheStore {
  AudioCacheStore(this.directory, this._entries, {this.limit = defaultLimit});

  static const defaultLimit = 500 * bytesPerMb;

  final Directory directory;

  /// Số byte tối đa. Chỉ vượt khi các câu đang được giữ đã nhiều hơn mức này.
  final int limit;

  /// Dọn thì dọn dư ra một phần, không thì cache đầy sẽ phải quét lại cả thư mục
  /// sau mỗi câu ghi mới.
  int get _target => limit * 9 ~/ 10;
  final AudioCacheRepository _entries;
  int _writes = 0;
  Future<void> _last = Future.value();

  /// Số nơi đang giữ từng khoá, xem [hold].
  final _holds = <String, int>{};

  /// Số byte đang chiếm theo lần đo gần nhất cộng các câu ghi sau đó; null khi
  /// chưa đo.
  int? _size;

  /// Bảng tra chỉ ghi tên tệp, vì iOS đổi thư mục của app sau mỗi lần cập nhật.
  static String _fileName(String hash) => '$hash.wav';

  /// Chạy [action] sau khi mọi việc trước đó xong.
  Future<T> _exclusive<T>(Future<T> Function() action) {
    final result = _last.then((_) => action());
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Âm thanh đã lưu, null khi chưa có. Tệp mất hoặc hỏng thì bỏ luôn dòng của
  /// nó và coi như chưa có.
  Future<PcmAudio?> read(String hash) => _exclusive(() async {
    final entry = await _entries.find(hash);
    if (entry == null) return null;
    final samples = await _readFile(p.join(directory.path, entry.filePath));
    if (samples != null) {
      final audio = PcmAudio(samples, unknownWords: entry.unknownWords);
      if (audio.durationMs == entry.durationMs) return audio;
    }
    await _entries.delete([hash]);
    return null;
  });

  // Các hàm chạy ở isolate khác là hàm static, để không kéo theo DB.
  static Future<Float32List?> _readFile(String path) => Isolate.run(() {
    final file = File(path);
    try {
      final samples = decodeWav16(file.readAsBytesSync(), PcmAudio.sampleRate);
      if (samples != null) _touch(file);
      return samples;
    } on FileSystemException {
      return null;
    }
  });

  static void _touch(File file) {
    try {
      file.setLastModifiedSync(DateTime.now());
    } on FileSystemException {
      // Chỉ làm câu này bị dọn sớm hơn.
    }
  }

  /// Các khoá trong [hashes] đã có và đọc lại được. Chỉ đọc header của tệp.
  Future<Set<String>> known(Iterable<String> hashes) => _exclusive(
    () async => _readable(directory.path, await _entries.known(hashes)),
  );

  static Future<Set<String>> _readable(
    String path,
    Map<String, int> durations,
  ) => Isolate.run(
    () => {
      for (final MapEntry(key: hash, value: durationMs) in durations.entries)
        if (_durationMs(File(p.join(path, _fileName(hash)))) == durationMs)
          hash,
    },
  );

  /// Null khi tệp mất hoặc hỏng.
  static int? _durationMs(File file) {
    try {
      final opened = file.openSync();
      try {
        final count = wav16SampleCount(
          opened.readSync(wavHeaderLength),
          opened.lengthSync(),
          PcmAudio.sampleRate,
        );
        return count == null ? null : PcmAudio.durationOf(count);
      } finally {
        opened.closeSync();
      }
    } on FileSystemException {
      return null;
    }
  }

  /// Không dọn các câu [hashes] cho đến khi gọi hàm trả về, kể cả câu chưa ghi.
  /// Chỉ chặn [trim], không chặn [clear].
  Future<void Function()> hold(Iterable<String> hashes) {
    final held = {...hashes};
    return _exclusive(() async {
      for (final hash in held) {
        _holds.update(hash, (count) => count + 1, ifAbsent: () => 1);
      }
      return () {
        if (held.isEmpty) return;
        for (final hash in held) {
          final count = _holds.remove(hash)! - 1;
          if (count > 0) _holds[hash] = count;
        }
        held.clear();
        if ((_size ?? 0) > limit) trim().ignore();
      };
    });
  }

  /// Ghi xong tệp dưới tên tạm rồi mới đổi tên và thêm vào bảng tra, nên dừng ở
  /// đâu cũng không để lại câu dở dang. Vượt [limit] thì dọn luôn.
  Future<void> write(String hash, PcmAudio audio, {required String modelId}) =>
      _exclusive(() async {
        final path = p.join(directory.path, _fileName(hash));
        final length = await _writeFile(
          path,
          temporary: '$path.${++_writes}.tmp',
          samples: audio.samples,
        );
        await _entries.save(
          hash: hash,
          filePath: _fileName(hash),
          durationMs: audio.durationMs,
          modelId: modelId,
          unknownWords: audio.unknownWords,
        );
        final size = _size = switch (_size) {
          null => null,
          final size => size + length,
        };
        if (size != null && size <= limit) return;
        try {
          await _trim();
        } on Exception {
          // Câu đã ghi xong; lần ghi sau dọn lại.
        }
      });

  /// Trả về số byte của tệp.
  static Future<int> _writeFile(
    String path, {
    required String temporary,
    required Float32List samples,
  }) => Isolate.run(() {
    final file = File(temporary);
    try {
      final bytes = encodeWav16(samples, PcmAudio.sampleRate);
      file
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes, flush: true)
        ..renameSync(path);
      return bytes.length;
    } on FileSystemException {
      // Máy hết chỗ thì phần đã ghi càng phải trả lại.
      if (file.existsSync()) file.deleteSync();
      rethrow;
    }
  });

  /// Bỏ tệp tạm, tệp không có trong bảng tra và dòng đã mất tệp. Còn vượt
  /// [limit] thì xoá dần câu lâu không dùng nhất, trừ câu đang được giữ, cho tới
  /// khi còn 90% của [limit].
  Future<void> trim() => _exclusive(_trim);

  Future<void> _trim() async {
    final rows = {
      for (final entry in await _entries.getAll()) entry.filePath: entry.hash,
    };
    final held = {..._holds.keys};
    final (:size, :missing, :oldest) = await _scan(
      directory.path,
      rows,
      held,
      limit: limit,
      target: _target,
    );
    _size = size;
    if (missing.isEmpty && oldest.isEmpty) return;
    // Bảng tra trước, cùng lý do như [clear].
    await _entries.delete([...missing, ...oldest.keys]);
    await _deleteFiles(directory.path, [...oldest.keys]);
    _size = size - oldest.values.fold(0, (sum, length) => sum + length);
  }

  /// Xoá tệp thừa rồi đo phần còn lại. [rows] là tên tệp → khoá. Trả về các
  /// khoá đã mất tệp, và khoá → số byte của các câu cần xoá.
  static Future<({int size, List<String> missing, Map<String, int> oldest})>
  _scan(
    String path,
    Map<String, String> rows,
    Set<String> held, {
    required int limit,
    required int target,
  }) => Isolate.run(() {
    final missing = {...rows};
    final found = <({String hash, FileStat stat})>[];
    var size = 0;
    final directory = Directory(path);
    if (directory.existsSync()) {
      for (final file in directory.listSync().whereType<File>()) {
        final hash = missing.remove(p.basename(file.path));
        if (hash == null) {
          _delete(file);
          continue;
        }
        final stat = file.statSync();
        size += stat.size;
        found.add((hash: hash, stat: stat));
      }
    }
    found.sort((a, b) => a.stat.modified.compareTo(b.stat.modified));
    final oldest = <String, int>{};
    var left = size;
    for (final (:hash, :stat) in found) {
      if (size <= limit || left <= target) break;
      if (held.contains(hash)) continue;
      oldest[hash] = stat.size;
      left -= stat.size;
    }
    return (size: size, missing: [...missing.values], oldest: oldest);
  });

  static Future<void> _deleteFiles(String path, List<String> hashes) =>
      Isolate.run(() {
        for (final hash in hashes) {
          _delete(File(p.join(path, _fileName(hash))));
        }
      });

  static void _delete(File file) {
    try {
      file.deleteSync();
    } on FileSystemException {
      // Lần dọn sau xoá lại.
    }
  }

  /// Số byte đang chiếm, đo từ đĩa.
  Future<int> size() => _exclusive(() => directorySize(directory));

  /// Xoá bảng tra trước: dừng giữa chừng thì chỉ thừa tệp, xoá lại được, chứ
  /// không có câu nào trỏ tới tệp đã mất.
  Future<void> clear() => _exclusive(() async {
    await _entries.deleteAll();
    _size = null;
    try {
      await directory.delete(recursive: true);
    } on PathNotFoundException {
      // Chưa có cache.
    }
  });
}

/// Nằm trong thư mục cache của hệ điều hành nên không bị sao lưu; hệ điều hành
/// có thể tự dọn khi máy thiếu chỗ.
final audioCacheStoreProvider = FutureProvider<AudioCacheStore>((ref) async {
  final cache = await getApplicationCacheDirectory();
  final store = AudioCacheStore(
    Directory(p.join(cache.path, 'audio_cache')),
    ref.watch(audioCacheRepositoryProvider),
  );
  // Phần dở dang của lần app bị tắt trước đó.
  store.trim().ignore();
  return store;
});
