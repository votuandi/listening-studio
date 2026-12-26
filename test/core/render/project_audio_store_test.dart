import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/audio/wav.dart';
import 'package:listening_studio/core/render/project_audio_store.dart';

void main() {
  test(
    'sóng âm: độ lớn từng khúc của tệp; tệp mất hay rỗng không báo lỗi',
    () async {
      final root = Directory.systemTemp.createTempSync('ls_peaks_');
      addTearDown(() => root.deleteSync(recursive: true));
      final file = File('${root.path}/a.wav')
        ..writeAsBytesSync(
          encodeWav16(
            Float32List.fromList([
              for (var i = 0; i < 400; i++) i < 200 ? 0 : (i < 300 ? 0.5 : -1),
            ]),
            24000,
          ),
        );
      final peaks = await ProjectAudioStore.readPeaks(file.path, 4);
      expect(peaks, [0, 0, closeTo(0.5, 0.001), closeTo(1, 0.001)]);

      expect(
        await ProjectAudioStore.readPeaks('${root.path}/b.wav', 4),
        isEmpty,
      );
      file.writeAsBytesSync([]);
      expect(await ProjectAudioStore.readPeaks(file.path, 2), [0, 0]);
    },
  );
}
