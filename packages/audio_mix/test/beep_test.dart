import 'dart:math';

import 'package:audio_mix/audio_mix.dart';
import 'package:test/test.dart';

void main() {
  test('beep: sóng sin 1 kHz, 0,5 giây, êm ở hai đầu, -18 dBFS', () {
    const rate = 24000;
    final samples = beep(rate);
    expect(samples, hasLength(rate ~/ 2));
    // Mỗi chu kỳ qua 0 từ dưới lên đúng một lần.
    var rises = 0;
    for (var i = 1; i < samples.length; i++) {
      if (samples[i - 1] <= 0 && samples[i] > 0) rises++;
    }
    expect(rises, closeTo(500, 1));

    // Không có bước nhảy gây tiếng click.
    expect(samples.first, 0);
    expect(samples.last.abs(), lessThan(0.001));
    double peak(int from, int to) =>
        samples.sublist(from, to).fold(0, (a, b) => max(a, b.abs()));
    final loud = peak(1200, 1224) * 0.15;
    expect(peak(0, 24), lessThan(loud));
    expect(peak(samples.length - 24, samples.length), lessThan(loud));

    final middle = samples.sublist(1200, samples.length - 1200);
    final power = middle.fold(0.0, (sum, s) => sum + s * s) / middle.length;
    expect(10 * log(power) / ln10, closeTo(-18, 0.1));
  });
}
