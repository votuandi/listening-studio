import 'dart:math';
import 'dart:typed_data';

/// Một phần của câu và số mẫu im lặng phải có trước nó.
typedef JoinClip = ({int silence, Float32List samples});

/// Nối các phần của một câu thành một đoạn. Im lặng model để thừa ở chỗ nối bị
/// cắt, nên khoảng lặng nghe được đúng bằng `silence` cộng tối đa vài phần trăm
/// giây. Đầu phần đầu tiên và cuối phần cuối cùng giữ nguyên.
Float32List joinClips(List<JoinClip> clips, int sampleRate) {
  final window = sampleRate ~/ 100;
  final spans = [
    for (final (i, clip) in clips.indexed)
      _span(
        clip.samples,
        window,
        trimsStart: i > 0,
        trimsEnd: i < clips.length - 1,
      ),
  ];
  var length = 0;
  for (final (i, (start, end)) in spans.indexed) {
    length += clips[i].silence + end - start;
  }
  final joined = Float32List(length);
  var at = 0;
  for (final (i, (start, end)) in spans.indexed) {
    at += clips[i].silence;
    joined.setRange(at, at + end - start, clips[i].samples, start);
    final fade = min(window, end - start);
    if (i > 0) {
      for (var j = 0; j < fade; j++) {
        joined[at + j] *= j / fade;
      }
    }
    at += end - start;
    if (i < clips.length - 1) {
      for (var j = 0; j < fade; j++) {
        joined[at - 1 - j] *= j / fade;
      }
    }
  }
  return joined;
}

/// Coi là im lặng khi nhỏ hơn tiếng lớn nhất chừng này lần, khoảng -34 dB. Đủ
/// thấp để giữ âm gió ở cuối "S" và "F".
const _quiet = 0.02;

/// Phần có tiếng của [samples], chừa một cửa sổ ở mỗi đầu bị cắt.
(int, int) _span(
  Float32List samples,
  int window, {
  required bool trimsStart,
  required bool trimsEnd,
}) {
  final length = samples.length;
  var peak = 0.0;
  for (final sample in samples) {
    peak = max(peak, sample.abs());
  }
  if (peak == 0) return (0, length);
  bool isLoud(int from) {
    var sum = 0.0;
    final to = min(length, from + window);
    for (var i = from; i < to; i++) {
      sum += samples[i] * samples[i];
    }
    return sum > (to - from) * pow(peak * _quiet, 2);
  }

  var start = 0;
  if (trimsStart) {
    while (start < length && !isLoud(start)) {
      start += window;
    }
    start = max(0, start - window);
  }
  var end = length;
  if (trimsEnd) {
    while (end > start && !isLoud(max(0, end - window))) {
      end -= window;
    }
    end = min(length, end + window);
  }
  return (start, end);
}
