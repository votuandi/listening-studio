import 'dart:math';
import 'dart:typed_data';

/// Nửa bề rộng của bộ lọc, tính bằng số lần đổi dấu của sinc.
const _halfWidth = 16;

/// Đổi [samples] từ [from] Hz sang [to] Hz, giữ thời lượng và cao độ. Dùng sinc
/// có cửa sổ Hann; khi giảm tần số thì lọc luôn phần cao hơn tần số mới ghi
/// được, để nó không gập xuống thành tiếng lạ.
Float32List resample(Float32List samples, int from, int to) {
  if (from <= 0 || to <= 0) throw ArgumentError('$from → $to');
  if (from == to) return samples;
  final step = from / to;
  final cutoff = min(1.0, to / from);
  final reach = _halfWidth / cutoff;
  final result = Float32List((samples.length * to / from).round());
  for (var i = 0; i < result.length; i++) {
    final center = i * step;
    final first = max(0, (center - reach).ceil());
    final last = min(samples.length - 1, (center + reach).floor());
    var sum = 0.0;
    var weights = 0.0;
    for (var j = first; j <= last; j++) {
      final x = j - center;
      final angle = pi * x * cutoff;
      final sinc = angle == 0 ? 1.0 : sin(angle) / angle;
      final weight = sinc * (0.5 + 0.5 * cos(pi * x / reach));
      sum += samples[j] * weight;
      weights += weight;
    }
    if (weights != 0) result[i] = sum / weights;
  }
  return result;
}
