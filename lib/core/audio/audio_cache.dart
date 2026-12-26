import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:text_prep/text_prep.dart';

import '../../data/providers.dart';
import '../../data/repositories/audio_cache_repository.dart';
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
class AudioCacheStore {
  AudioCacheStore(this.directory, this._entries);

  final Directory directory;
  final AudioCacheRepository _entries;
  int _writes = 0;

  /// Bảng tra chỉ ghi tên tệp, vì iOS đổi thư mục của app sau mỗi lần cập nhật.
  static String _fileName(String hash) => '$hash.wav';

  /// Âm thanh đã lưu, null khi chưa có. Tệp mất hoặc hỏng thì bỏ luôn dòng của
  /// nó và coi như chưa có.
  Future<PcmAudio?> read(String hash) async {
    final entry = await _entries.find(hash);
    if (entry == null) return null;
    final path = p.join(directory.path, entry.filePath);
    final samples = await Isolate.run(() {
      try {
        return decodeWav16(File(path).readAsBytesSync(), PcmAudio.sampleRate);
      } on FileSystemException {
        return null;
      }
    });
    if (samples != null) {
      final audio = PcmAudio(samples, unknownWords: entry.unknownWords);
      if (audio.durationMs == entry.durationMs) return audio;
    }
    await _entries.delete(hash);
    return null;
  }

  /// Các khoá trong [hashes] đã có. Chỉ hỏi bảng tra, không mở tệp.
  Future<Set<String>> known(Iterable<String> hashes) => _entries.known(hashes);

  /// Ghi xong tệp dưới tên tạm rồi mới đổi tên và thêm vào bảng tra, nên dừng ở
  /// đâu cũng không để lại câu dở dang.
  Future<void> write(
    String hash,
    PcmAudio audio, {
    required String modelId,
  }) async {
    final path = p.join(directory.path, _fileName(hash));
    final temporary = '$path.${++_writes}.tmp';
    final samples = audio.samples;
    await Isolate.run(() {
      final file = File(temporary);
      try {
        file
          ..createSync(recursive: true)
          ..writeAsBytesSync(
            encodeWav16(samples, PcmAudio.sampleRate),
            flush: true,
          )
          ..renameSync(path);
      } on FileSystemException {
        // Máy hết chỗ thì phần đã ghi càng phải trả lại.
        if (file.existsSync()) file.deleteSync();
        rethrow;
      }
    });
    await _entries.save(
      hash: hash,
      filePath: _fileName(hash),
      durationMs: audio.durationMs,
      modelId: modelId,
      unknownWords: audio.unknownWords,
    );
  }

  /// Số byte đang chiếm, đo từ đĩa.
  Future<int> size() => directorySize(directory);

  /// Xoá bảng tra trước: dừng giữa chừng thì chỉ thừa tệp, xoá lại được, chứ
  /// không có câu nào trỏ tới tệp đã mất.
  Future<void> clear() async {
    await _entries.deleteAll();
    try {
      await directory.delete(recursive: true);
    } on PathNotFoundException {
      // Chưa có cache.
    }
  }
}

/// Nằm trong thư mục cache của hệ điều hành nên không bị sao lưu; hệ điều hành
/// có thể tự dọn khi máy thiếu chỗ.
final audioCacheStoreProvider = FutureProvider<AudioCacheStore>((ref) async {
  final cache = await getApplicationCacheDirectory();
  return AudioCacheStore(
    Directory(p.join(cache.path, 'audio_cache')),
    ref.watch(audioCacheRepositoryProvider),
  );
});
