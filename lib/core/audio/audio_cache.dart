import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../data/providers.dart';
import '../../data/repositories/audio_cache_repository.dart';
import '../device/device_storage.dart';

/// Tệp âm thanh từng câu và bảng tra của chúng. US-24 ghi tệp vào [directory].
class AudioCacheStore {
  const AudioCacheStore(this.directory, this._entries);

  final Directory directory;
  final AudioCacheRepository _entries;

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
