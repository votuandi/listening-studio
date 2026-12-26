@Tags(['property'])
library;

import 'dart:math';

import 'package:audio_mix/audio_mix.dart';
import 'package:test/test.dart';

void main() {
  test('1.000 bài ngẫu nhiên: không mất, lặp, đảo câu; khoảng lặng đúng; '
      'tổng khớp từng mẫu', () {
    final random = Random(23);
    for (var lesson = 0; lesson < 1000; lesson++) {
      final builder = TimelineBuilder(sampleRate: 24000);
      final added = <({int turn, String text, int length})>[];
      var written = 0;
      var turn = 0;
      for (var i = random.nextInt(40); i >= 0; i--) {
        if (random.nextInt(3) == 0) turn++;
        final clip = (
          turn: turn,
          text: 'Câu $i ${random.nextInt(1 << 20)}',
          length: random.nextInt(5) == 0 ? 0 : random.nextInt(200000),
        );
        added.add(clip);
        written += clip.length;
        written += builder.add(
          segmentId: clip.turn,
          text: clip.text,
          sampleCount: clip.length,
        );
      }
      final timeline = builder.build();
      expect(timeline.sampleCount, written);
      expect(
        [for (final s in timeline.sentences) s.text],
        [for (final clip in added) clip.text],
      );
      var end = 0;
      int? heard;
      for (final (i, s) in timeline.sentences.indexed) {
        expect(s.endSample - s.startSample, added[i].length);
        final gap = s.startSample - end;
        if (added[i].length == 0 || heard == null) {
          expect(gap, 0);
        } else {
          expect(gap, heard == added[i].turn ? 9600 : 19200);
        }
        if (added[i].length > 0) heard = added[i].turn;
        end = s.endSample;
      }
      expect(end, timeline.sampleCount);
    }
  });
}
