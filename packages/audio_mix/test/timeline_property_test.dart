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
      final added = <({int turn, String text, int length, int pause})>[];
      var written = 0;
      var turn = 0;
      for (var i = random.nextInt(40); i >= 0; i--) {
        if (random.nextInt(3) == 0) turn++;
        final clip = (
          turn: turn,
          text: 'Câu $i ${random.nextInt(1 << 20)}',
          length: random.nextInt(5) == 0 ? 0 : random.nextInt(200000),
          pause: random.nextInt(4) == 0 ? 1 + random.nextInt(99999) : 0,
        );
        added.add(clip);
        written += clip.length;
        written += builder.add(
          segmentId: clip.turn,
          text: clip.text,
          sampleCount: clip.length,
          tagPause: clip.pause,
        );
      }
      final endPause = random.nextInt(3) == 0 ? random.nextInt(9999) : 0;
      final timeline = builder.build(tagPause: endPause);
      written += timeline.trailingSilence;
      expect(timeline.sampleCount, written);
      expect(
        [for (final s in timeline.sentences) s.text],
        [for (final clip in added) clip.text],
      );
      var end = 0;
      int? heard;
      var tagged = 0;
      for (final (i, s) in timeline.sentences.indexed) {
        expect(s.endSample - s.startSample, added[i].length);
        final gap = s.startSample - end;
        tagged += added[i].pause;
        final rule = heard == null
            ? pauses.edge
            : heard == added[i].turn
            ? pauses.sentence
            : pauses.turn;
        if (added[i].length == 0) {
          expect(gap, 0);
        } else {
          expect(gap, tagged > 0 ? tagged : rule.inMilliseconds * 24);
          heard = added[i].turn;
          tagged = 0;
        }
        end = s.endSample;
      }
      tagged += endPause;
      final last = heard == null
          ? 0
          : tagged > 0
          ? tagged
          : pauses.edge.inMilliseconds * 24;
      expect(timeline.sampleCount - end, last);
      expect(timeline.withPauses(pauses).toJson(), timeline.toJson());
    }
  });
}
