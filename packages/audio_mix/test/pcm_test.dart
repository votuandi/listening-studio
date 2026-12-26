@Tags(['vectors'])
library;

import 'dart:math';
import 'dart:typed_data';

import 'package:audio_mix/audio_mix.dart';
import 'package:test/test.dart';

void main() {
  test('header WAV: PCM 16 bit, mono, 24 kHz, đúng kích thước', () {
    expect(wavHeader(3, 24000), [
      ...'RIFF'.codeUnits, 42, 0, 0, 0, // 44 - 8 + 6
      ...'WAVE'.codeUnits,
      ...'fmt '.codeUnits, 16, 0, 0, 0,
      1, 0, // PCM
      1, 0, // mono
      0xC0, 0x5D, 0, 0, // 24000
      0x80, 0xBB, 0, 0, // 48000 byte mỗi giây
      2, 0, 16, 0,
      ...'data'.codeUnits, 6, 0, 0, 0,
    ]);
  });

  test('đổi sang int16 không tràn, kể cả mẫu vượt biên và NaN', () {
    final bytes = encodePcm16(
      Float32List.fromList([
        0, 1, -1, 1.5, -7, double.infinity, double.negativeInfinity, //
        double.nan, 0.5,
      ]),
    );
    final data = ByteData.sublistView(bytes);
    expect(
      [
        for (var i = 0; i < bytes.length; i += 2)
          data.getInt16(i, Endian.little),
      ],
      [0, 32767, -32767, 32767, -32767, 32767, -32767, 0, 16384],
    );
  });

  group('đổi tần số', () {
    Float32List tone(int rate, double hertz, int length) =>
        Float32List.fromList([
          for (var i = 0; i < length; i++) 0.5 * sin(2 * pi * hertz * i / rate),
        ]);
    double rms(Float32List samples) =>
        sqrt(samples.fold<double>(0, (sum, s) => sum + s * s) / samples.length);

    test('cùng tần số thì giữ nguyên', () {
      final samples = tone(24000, 440, 100);
      expect(resample(samples, 24000, 24000), same(samples));
    });

    for (final rate in [16000, 22050, 44100, 48000]) {
      test('$rate Hz về 24000 Hz giữ đúng thời lượng và cao độ', () {
        final result = resample(tone(rate, 440, rate), rate, 24000);
        expect(result, hasLength(24000));
        final expected = tone(24000, 440, 24000);
        // Bỏ hai mép, nơi bộ lọc thiếu mẫu.
        for (var i = 100; i < 23900; i++) {
          expect(result[i], closeTo(expected[i], 0.01), reason: 'mẫu $i');
        }
      });
    }

    test('âm cao hơn nửa tần số mới bị lọc, không gập thành tiếng lạ', () {
      final result = resample(tone(48000, 18000, 48000), 48000, 24000);
      expect(rms(Float32List.sublistView(result, 100, 23900)), lessThan(0.01));
    });

    test('không có mẫu nào', () {
      expect(resample(Float32List(0), 48000, 24000), isEmpty);
    });
  });
}
