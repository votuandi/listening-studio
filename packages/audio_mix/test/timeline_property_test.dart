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
      Duration pause(int most) =>
          Duration(milliseconds: random.nextInt(most ~/ 100 + 1) * 100);
      final pauses = Pauses(
        sentence: pause(2000),
        turn: pause(5000),
        edge: pause(5000),
      );
      final builder = TimelineBuilder(sampleRate: 24000, pauses: pauses);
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
      written += timeline.trailingSilence;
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
        final expected = added[i].length == 0
            ? Duration.zero
            : heard == null
            ? pauses.edge
            : heard == added[i].turn
            ? pauses.sentence
            : pauses.turn;
        expect(gap, expected.inMilliseconds * 24);
        if (added[i].length > 0) heard = added[i].turn;
        end = s.endSample;
      }
      final last = heard == null ? 0 : pauses.edge.inMilliseconds * 24;
      expect(timeline.sampleCount - end, last);
      expect(timeline.withPauses(pauses).toJson(), timeline.toJson());
    }
  });
}
