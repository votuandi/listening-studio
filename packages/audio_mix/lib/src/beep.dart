import 'dart:math';
import 'dart:typed_data';

const _hertz = 1000;
const _fadeSeconds = 0.01;

/// Thời gian của tiếng beep.
const beepLength = Duration(milliseconds: 500);

/// Mức RMS của giọng đọc sau khi cân bằng âm lượng (US-30), dBFS.
const _speechLevel = -18;

/// Tiếng beep đầu và cuối bài: sóng sin 1 kHz, to ngang giọng đọc, tăng và giảm
/// dần ở hai đầu để không có tiếng click.
Float32List beep(int sampleRate) {
  final length = beepLength.inMilliseconds * sampleRate ~/ 1000;
  final fade = _fadeSeconds * sampleRate;
  // Đỉnh của sóng sin cao gấp √2 lần RMS.
  final peak = sqrt2 * pow(10, _speechLevel / 20);
  return Float32List.fromList([
    for (var i = 0; i < length; i++)
      peak *
          min(1, min(i, length - 1 - i) / fade) *
          sin(2 * pi * _hertz * i / sampleRate),
  ]);
}
