import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:audio_mix/audio_mix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../device/device_storage.dart';

/// Tệp của các bài nghe đã tạo. Mỗi lần tạo có một thư mục riêng chứa đủ WAV và
/// `timeline.json`; DB ghi bài nào đang dùng thư mục nào. Nhờ vậy hai tệp luôn
/// cùng một lần tạo, và bản cũ còn nguyên cho đến khi DB trỏ sang bản mới.
class ProjectAudioStore {
  ProjectAudioStore(this.root);

  final Directory root;

  static const _wav = 'audio.wav';
  static const _timeline = 'timeline.json';
  static const _temporary = '.tmp';

  String wavPath(String directory) => p.join(root.path, directory, _wav);

  /// Null khi thư mục mất hoặc hỏng.
  Future<Timeline?> readTimeline(String directory) {
    final path = p.join(root.path, directory, _timeline);
    final wav = wavPath(directory);
    return Isolate.run(() {
      try {
        final timeline = Timeline.fromJson(
          jsonDecode(File(path).readAsStringSync()),
        );
        final length = wavHeaderLength + timeline.sampleCount * 2;
        return File(wav).lengthSync() == length ? timeline : null;
      } on FileSystemException {
        return null;
      } on FormatException {
        return null;
      }
    });
  }

  /// Độ lớn 0–1 của [count] khúc đều nhau trong tệp WAV ở [path], để vẽ sóng
  /// âm. Rỗng khi không đọc được. Khúc dài chỉ xét phần giữa nên bài dài cũng
  /// nhanh.
  static Future<List<double>> readPeaks(String path, int count) =>
      Isolate.run(() {
        try {
          final file = File(path).openSync();
          try {
            final samples = (file.lengthSync() - wavHeaderLength) ~/ 2;
            return [
              for (var i = 0; i < count; i++)
                _peak(file, samples * i ~/ count, samples * (i + 1) ~/ count),
            ];
          } finally {
            file.closeSync();
          }
        } on FileSystemException {
          return const [];
        }
      });

  static double _peak(RandomAccessFile file, int from, int to) {
    const most = 1 << 15;
    final length = min(to - from, most);
    if (length <= 0) return 0;
    final first = from + (to - from - length) ~/ 2;
    file.setPositionSync(wavHeaderLength + first * 2);
    final data = ByteData.sublistView(file.readSync(length * 2));
    var peak = 0;
    for (var i = 0; i + 1 < data.lengthInBytes; i += 2) {
      peak = max(peak, data.getInt16(i, Endian.little).abs());
    }
    return peak / 32768;
  }

  /// Bắt đầu ghi một bài. Thư mục mang tên tạm cho đến khi ghi xong.
  Future<ProjectAudioDraft> create(int projectId) async {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final directory = p.join(root.path, '$projectId-$stamp$_temporary');
    await Isolate.run(() {
      Directory(directory).createSync(recursive: true);
      // Chừa chỗ cho header, ghi khi đã biết bài dài bao nhiêu.
      File(p.join(directory, _wav))
          .writeAsBytesSync(Uint8List(wavHeaderLength));
    });
    return ProjectAudioDraft._(directory);
  }

  /// Xoá một bản không còn dùng. Không bao giờ báo lỗi.
  Future<void> delete(String directory) =>
      _delete(p.join(root.path, directory));

  static Future<void> _delete(String path) => Isolate.run(() {
    try {
      Directory(path).deleteSync(recursive: true);
    } on FileSystemException {
      // Không còn, hoặc để `deleteUnused` dọn sau.
    }
  });

  /// Xoá mọi thư mục không nằm trong [used]: bản cũ đã được thay, bản dở do app
  /// bị tắt giữa chừng, bài đã xoá. Không gọi khi đang ghi một bài.
  Future<void> deleteUnused(Set<String> used) {
    final path = root.path;
    return Isolate.run(() {
      final directory = Directory(path);
      if (!directory.existsSync()) return;
      for (final entry in directory.listSync()) {
        if (used.contains(p.basename(entry.path))) continue;
        try {
          entry.deleteSync(recursive: true);
        } on FileSystemException {
          // Lần sau xoá lại.
        }
      }
    });
  }
}

/// Tệp của bản đang có không còn đọc được.
class ProjectAudioLostException implements Exception {
  const ProjectAudioLostException();
}

/// Một bài đang được ghi dần, nên bài dài cũng không nằm trọn trong bộ nhớ.
class ProjectAudioDraft {
  ProjectAudioDraft._(this._path);

  final String _path;
  String get _wav => p.join(_path, ProjectAudioStore._wav);

  /// Ghi [silence] mẫu im lặng rồi tới [samples] vào cuối bài.
  Future<void> append(int silence, Float32List samples) {
    final path = _wav;
    return Isolate.run(() {
      final file = File(path).openSync(mode: FileMode.append);
      try {
        _writeSilence(file, silence);
        file.writeFromSync(encodePcm16(samples));
      } finally {
        file.closeSync();
      }
    });
  }

  /// Ghi các câu của bản [old] ở [path] theo khoảng nghỉ của [timeline], bản
  /// ghép lại của nó. Chép thẳng từng mẫu nên tiếng không đổi. Ném
  /// [ProjectAudioLostException] khi không đọc được bản cũ.
  Future<void> copyFrom(String path, Timeline old, Timeline timeline) {
    final wav = _wav;
    return Isolate.run(() {
      final RandomAccessFile source;
      try {
        source = File(path).openSync();
      } on FileSystemException {
        throw const ProjectAudioLostException();
      }
      // Đọc từng câu: bài dài chiếm cả trăm MB.
      Uint8List read(TimelineSentence sentence) {
        final length = (sentence.endSample - sentence.startSample) * 2;
        final Uint8List bytes;
        try {
          source.setPositionSync(wavHeaderLength + sentence.startSample * 2);
          bytes = source.readSync(length);
        } on FileSystemException {
          throw const ProjectAudioLostException();
        }
        if (bytes.length != length) throw const ProjectAudioLostException();
        return bytes;
      }

      try {
        final file = File(wav).openSync(mode: FileMode.append);
        try {
          var end = 0;
          for (final (i, sentence) in timeline.sentences.indexed) {
            _writeSilence(file, sentence.startSample - end);
            file.writeFromSync(read(old.sentences[i]));
            end = sentence.endSample;
          }
          _writeSilence(file, timeline.trailingSilence);
        } finally {
          file.closeSync();
        }
      } finally {
        source.closeSync();
      }
    });
  }

  /// Ghi header và [timeline]. Trả về tên thư mục để lưu vào DB.
  Future<String> finish(Timeline timeline) {
    final (path, wav) = (_path, _wav);
    return Isolate.run(() {
      final length = File(wav).lengthSync();
      if (length != wavHeaderLength + timeline.sampleCount * 2) {
        throw FileSystemException('audio does not match timeline', wav);
      }
      // `append` không xoá phần đã có, và vẫn ghi được ở đầu tệp.
      final file = File(wav).openSync(mode: FileMode.append);
      try {
        file
          ..setPositionSync(0)
          ..writeFromSync(wavHeader(timeline.sampleCount, timeline.sampleRate))
          ..flushSync();
      } finally {
        file.closeSync();
      }
      File(p.join(path, ProjectAudioStore._timeline))
          .writeAsStringSync(jsonEncode(timeline.toJson()), flush: true);
      final name = p.basenameWithoutExtension(path);
      Directory(path).renameSync(p.join(p.dirname(path), name));
      return name;
    });
  }

  /// Bỏ bản dở. Không bao giờ báo lỗi.
  Future<void> discard() => ProjectAudioStore._delete(_path);
}

/// Trong Application Support, vì hệ điều hành không được tự dọn bài nghe. Không
/// sao lưu lên đám mây: iOS bằng cờ, Android bằng `res/xml/backup_rules.xml`.
final projectAudioStoreProvider = FutureProvider<ProjectAudioStore>((
  ref,
) async {
  final support = await getApplicationSupportDirectory();
  final root = Directory(p.join(support.path, 'project_audio'));
  await root.create(recursive: true);
  await const NativeDeviceStorage().excludeFromBackup(root.path);
  return ProjectAudioStore(root);
});

/// Ghi [samples] mẫu im lặng theo từng khối nhỏ: `[pause N]` của nhiều lượt liền
/// nhau có thể dài hàng chục phút.
void _writeSilence(RandomAccessFile file, int samples) {
  final block = Uint8List(min(samples * 2, 1 << 16));
  for (var left = samples * 2; left > 0; left -= block.length) {
    file.writeFromSync(block, 0, min(left, block.length));
  }
}
