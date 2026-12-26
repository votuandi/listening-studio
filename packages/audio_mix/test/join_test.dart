@Tags(['vectors'])
library;

import 'dart:math';
import 'dart:typed_data';

import 'package:audio_mix/audio_mix.dart';
import 'package:test/test.dart';

const _rate = 24000;

/// Tiếng dài [sound] mẫu, có [before] và [after] mẫu gần như im lặng ở hai đầu,
/// như model trả về.
Float32List _clip(int before, int sound, int after) => Float32List.fromList([
  for (var i = 0; i < before; i++) 0.0005,
  for (var i = 0; i < sound; i++) 0.3 * sin(2 * pi * 220 * i / _rate),
  for (var i = 0; i < after; i++) -0.0005,
]);

/// Các quãng im lặng dài hơn 50 ms, tính bằng mili giây: (bắt đầu, kết thúc).
List<(int, int)> _silences(Float32List samples) {
  final silences = <(int, int)>[];
  var start = 0;
  for (var i = 0; i <= samples.length; i++) {
    if (i < samples.length && samples[i].abs() < 0.01) continue;
    if (i - start > _rate ~/ 20) silences.add((start ~/ 24, i ~/ 24));
    start = i + 1;
  }
  return silences;
}

void main() {
  test('một phần thì giữ nguyên từng mẫu', () {
    final clip = _clip(1200, 4800, 2400);
    expect(joinClips([(silence: 0, samples: clip)], _rate), clip);
  });

  test('đánh vần: khoảng lặng giữa hai chữ đo được 0,3 giây dù model để thừa '
      'bao nhiêu im lặng', () {
    for (final (before, after) in [(0, 0), (1200, 2400), (1900, 7000)]) {
      final joined = joinClips([
        for (var i = 0; i < 5; i++)
          (silence: i == 0 ? 0 : 7200, samples: _clip(before, 9600, after)),
      ], _rate);
      final gaps = _silences(joined).where((s) => s.$1 > 0).take(4);
      expect(gaps, hasLength(4));
      for (final (start, end) in gaps) {
        expect(end - start, inInclusiveRange(290, 345));
      }
    }
  });

  test('giữ im lặng của model ở đầu phần đầu và cuối phần cuối', () {
    final joined = joinClips([
      (silence: 0, samples: _clip(2400, 9600, 4800)),
      (silence: 72000, samples: _clip(2400, 9600, 4800)),
    ], _rate);
    final silences = _silences(joined);
    expect(silences.first.$1, 0);
    expect(silences.first.$2, closeTo(100, 2));
    expect(silences[1].$2 - silences[1].$1, inInclusiveRange(2990, 3045));
    expect(silences.last.$2 - silences.last.$1, closeTo(200, 2));
  });

  test('chỗ nối không có tiếng tách: mép mỗi phần nhỏ dần về 0', () {
    final loud = Float32List(4800)..fillRange(0, 4800, 0.5);
    final joined = joinClips([
      (silence: 0, samples: loud),
      (silence: 100, samples: loud),
    ], _rate);
    expect(joined, hasLength(9700));
    for (var i = 1; i < joined.length; i++) {
      expect((joined[i] - joined[i - 1]).abs(), lessThan(0.01));
    }
  });

  test('phần toàn im lặng hoặc rỗng không làm hỏng', () {
    final silent = Float32List(100);
    expect(
      joinClips([
        (silence: 5, samples: silent),
        (silence: 10, samples: Float32List(0)),
        (silence: 20, samples: silent),
      ], _rate),
      hasLength(235),
    );
    expect(joinClips([], _rate), isEmpty);
  });
}
