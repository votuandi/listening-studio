@Tags(['vectors'])
library;

import 'dart:convert';

import 'package:audio_mix/audio_mix.dart';
import 'package:test/test.dart';

void main() {
  /// Mỗi phần tử là (lượt, số mẫu). Trả về timeline và khoảng lặng trước mỗi câu.
  (Timeline, List<int>) mix(List<(int, int)> clips, {Pauses? pauses}) {
    final builder = TimelineBuilder(
      sampleRate: 24000,
      pauses: pauses ?? const Pauses(),
    );
    final silences = [
      for (final (i, (turn, length)) in clips.indexed)
        builder.add(segmentId: turn, text: 'Câu $i.', sampleCount: length),
    ];
    return (builder.build(), silences);
  }

  List<(int, int)> spans(Timeline timeline) => [
    for (final s in timeline.sentences) (s.startSample, s.endSample),
  ];

  test('0,4 giây giữa câu, 0,8 giây giữa lượt, không cộng cả hai, '
      'không thừa ở đầu và cuối', () {
    final (timeline, silences) = mix([(7, 1000), (7, 501), (9, 333)]);
    expect(silences, [0, 9600, 19200]);
    expect(spans(timeline), [(0, 1000), (10600, 11101), (30301, 30634)]);
    expect(timeline.sampleCount, 30634);
  });

  test('câu không có tiếng nằm đúng chỗ, dài 0, không thêm khoảng lặng', () {
    final (timeline, silences) = mix([
      (1, 0), (1, 100), (2, 0), (3, 100), (3, 0), (3, 100), (4, 0), //
    ]);
    expect(silences, [0, 0, 0, 19200, 0, 9600, 0]);
    expect(spans(timeline), [
      (0, 0), (0, 100), (100, 100), (19300, 19400), (19400, 19400), //
      (29000, 29100), (29100, 29100),
    ]);
    expect(timeline.sampleCount, 29100);
  });

  test('khoảng nghỉ khác, kể cả 0', () {
    const pauses = Pauses(
      sentence: Duration.zero,
      turn: Duration(milliseconds: 1500),
    );
    final (_, silences) = mix([(1, 10), (1, 10), (2, 10)], pauses: pauses);
    expect(silences, [0, 0, 36000]);
  });

  group('[pause N]', () {
    const pauses = Pauses(edge: Duration(milliseconds: 1500));

    /// Mỗi phần tử là (lượt, số mẫu, khoảng nghỉ của tag trước câu).
    (Timeline, List<int>) tagged(List<(int, int, int)> clips, {int end = 0}) {
      final builder = TimelineBuilder(sampleRate: 24000, pauses: pauses);
      final silences = [
        for (final (turn, length, pause) in clips)
          builder.add(
            segmentId: turn,
            text: 'Câu.',
            sampleCount: length,
            tagPause: pause,
          ),
      ];
      return (builder.build(tagPause: end), silences);
    }

    test('thay cho nghỉ câu, nghỉ lượt, nghỉ đầu và cuối bài, không cộng thêm, '
        'kể cả khi ngắn hơn', () {
      final (timeline, silences) = tagged([
        (1, 100, 72000), (1, 100, 48000), (2, 100, 2400), (2, 100, 0), //
      ], end: 24000);
      expect(silences, [72000, 48000, 2400, 9600]);
      expect(timeline.trailingSilence, 24000);
      expect(timeline.sampleCount, 400 + 72000 + 48000 + 2400 + 9600 + 24000);
    });

    test('câu không có tiếng ở giữa thì khoảng nghỉ dồn cho câu sau', () {
      final (timeline, silences) = tagged([
        (1, 100, 0), (1, 0, 2400), (2, 100, 4800), (2, 0, 1200), //
      ], end: 600);
      expect(silences, [36000, 0, 7200, 0]);
      expect(timeline.trailingSilence, 1800);
    });

    test('ghép lại và đọc lại từ JSON vẫn giữ khoảng nghỉ của tag', () {
      final (timeline, _) = tagged([
        (1, 100, 0), (1, 100, 48000), (2, 0, 100), (2, 100, 0), //
      ], end: 24000);
      final read = Timeline.fromJson(jsonDecode(jsonEncode(timeline)));
      expect(read.toJson(), timeline.toJson());
      const none = Pauses(sentence: Duration.zero, turn: Duration.zero);
      final mixed = read.withPauses(none);
      expect(spans(mixed), [
        (0, 100), (48100, 48200), (48200, 48200), (48300, 48400), //
      ]);
      expect(mixed.sampleCount, 48400 + 24000);
      expect(mixed.withPauses(pauses).toJson(), timeline.toJson());
    });

    test('bài không có tag ghi ra đúng dạng cũ', () {
      final (timeline, _) = mix([(1, 100), (2, 100)]);
      expect(jsonEncode(timeline), isNot(contains('agPause')));
    });
  });

  test('nghỉ đầu và cuối bài: chỉ hai đầu, kể cả khi có câu không tiếng', () {
    const pauses = Pauses(edge: Duration(milliseconds: 1500));
    final (timeline, silences) = mix([
      (1, 0), (1, 100), (2, 100), (2, 0), //
    ], pauses: pauses);
    expect(silences, [0, 36000, 19200, 0]);
    expect(spans(timeline), [
      (0, 0), (36000, 36100), (55300, 55400), (55400, 55400), //
    ]);
    expect(timeline.sampleCount, 55400 + 36000);
    expect(timeline.trailingSilence, 36000);
    // Trong lúc nghỉ đầu bài chưa câu nào được tô, nghỉ cuối thuộc câu cuối.
    expect(timeline.sentenceAt(const Duration(milliseconds: 1499)), isNull);
    expect(timeline.sentenceAt(const Duration(milliseconds: 1500)), 1);
    expect(timeline.sentenceAt(timeline.duration), 2);
    expect(timeline.turnStarts, [timeline.sentences[2].start]);
  });

  test('bài không có tiếng thì không có nghỉ đầu và cuối', () {
    const pauses = Pauses(edge: Duration(seconds: 5));
    final (timeline, silences) = mix([(1, 0), (2, 0)], pauses: pauses);
    expect(silences, [0, 0]);
    expect(timeline.sampleCount, 0);
  });

  test('đổi khoảng nghỉ của bài đã ghép giống hệt ghép từ đầu', () {
    const clips = [(1, 100), (1, 0), (1, 50), (2, 0), (3, 70), (3, 1)];
    const before = Pauses(edge: Duration(milliseconds: 300));
    for (final after in const [
      Pauses(),
      Pauses(sentence: Duration.zero, turn: Duration.zero),
      Pauses(
        sentence: Duration(seconds: 2),
        turn: Duration(seconds: 5),
        edge: Duration(seconds: 5),
      ),
    ]) {
      final (old, _) = mix(clips, pauses: before);
      final (expected, _) = mix(clips, pauses: after);
      expect(old.withPauses(after).toJson(), expected.toJson());
    }
  });

  test('chỗ đang nghe chuyển sang bản có khoảng nghỉ khác: đúng câu, đúng chỗ '
      'trong câu; đang ở khoảng lặng thì đứng ở cuối câu trước', () {
    final (old, _) = mix([(1, 24000), (1, 24000), (2, 24000)]);
    final wider = old.withPauses(
      const Pauses(
        sentence: Duration(seconds: 2),
        turn: Duration(seconds: 3),
        edge: Duration(seconds: 1),
      ),
    );
    Duration ms(int value) => Duration(milliseconds: value);
    for (final (from, to) in [
      (0, 0),
      (500, 1500),
      (1000, 2000),
      // Khoảng lặng cũ 1,0–1,4 giây.
      (1200, 2000),
      (1400, 4000),
      (1900, 4500),
      // Lượt 2 cũ bắt đầu ở 3,2 giây.
      (3200, 8000),
      (3700, 8500),
    ]) {
      expect(old.movePosition(ms(from), wider), ms(to), reason: '$from');
    }
    expect(wider.movePosition(ms(8500), old), ms(3700));
    // Đang ở nghỉ đầu bài.
    expect(wider.movePosition(ms(400), old), Duration.zero);
  });

  test('mốc thời gian tính từ số mẫu nên không dồn sai số', () {
    // 1/3 mili giây mỗi câu: làm tròn từng câu rồi cộng sẽ lệch.
    final (timeline, _) = mix([for (var i = 0; i < 3000; i++) (1, 8)]);
    final last = timeline.sentences.last;
    expect(last.startSample, 2999 * (8 + 9600));
    expect(last.start.inMicroseconds, (last.startSample * 1e6 / 24000).round());
    expect(timeline.duration, last.end);
  });

  test('ghi ra JSON rồi đọc lại đúng, chữ giữ nguyên bản gốc', () {
    final builder = TimelineBuilder(sampleRate: 24000)
      ..add(
        segmentId: 4,
        characterId: 2,
        text: '“It’s £2.50 – Nguyễn”',
        sampleCount: 24000,
        unknownWords: ['Nguyễn'],
      )
      ..add(segmentId: 5, text: 'Bye.', sampleCount: 1);
    final json = jsonEncode(builder.build().toJson());
    expect(jsonDecode(json), {
      'version': 1,
      'sampleRate': 24000,
      'sampleCount': 24000 + 19200 + 1,
      'sentences': [
        {
          'segmentId': 4,
          'characterId': 2,
          'text': '“It’s £2.50 – Nguyễn”',
          'startSample': 0,
          'endSample': 24000,
          'unknownWords': ['Nguyễn'],
        },
        {
          'segmentId': 5,
          'characterId': null,
          'text': 'Bye.',
          'startSample': 43200,
          'endSample': 43201,
          'unknownWords': <String>[],
        },
      ],
    });
    final read = Timeline.fromJson(jsonDecode(json));
    expect(read.toJson(), builder.build().toJson());
    expect(read.sentences.first.end, const Duration(seconds: 1));
  });

  test('JSON hỏng hoặc của bản khác thì báo FormatException', () {
    for (final json in [
      null,
      <Object?>[],
      {
        'version': 2,
        'sampleRate': 24000,
        'sampleCount': 0,
        'sentences': <Object?>[],
      },
      {'version': 1, 'sampleRate': 24000, 'sampleCount': 0},
      {
        'version': 1,
        'sampleRate': 24000,
        'sampleCount': 0,
        'sentences': [
          {'text': 'a'},
        ],
      },
    ]) {
      expect(() => Timeline.fromJson(json), throwsFormatException);
    }
  });

  group('câu đang phát', () {
    int? at(Timeline timeline, int sample) => timeline.sentenceAt(
      Duration(microseconds: (sample * 1000000 / 24000).ceil()),
    );

    test('đổi đúng ở mẫu đầu của câu kế tiếp; khoảng lặng thuộc câu trước', () {
      // Câu ở (0, 1000), (10600, 11101), (30301, 30634).
      final (timeline, _) = mix([(7, 1000), (7, 501), (9, 333)]);
      expect(
        [
          for (final sample in [
            0, 999, 1000, 10599, 10600, 11101, 30300, 30301, 30634, 99999, //
          ])
            at(timeline, sample),
        ],
        [0, 0, 0, 0, 1, 1, 1, 2, 2, 2],
      );
    });

    test('câu chỉ có dấu câu không bao giờ là câu đang phát', () {
      final (timeline, _) = mix([
        (1, 0), (1, 100), (2, 0), (3, 100), (3, 0), (4, 0), //
      ]);
      expect(at(timeline, 0), 1);
      expect(at(timeline, 100), 1);
      expect(at(timeline, 19300), 3);
      expect(at(timeline, 99999), 3);
      expect(mix([(1, 0)]).$1.sentenceAt(Duration.zero), isNull);
    });

    test('nhảy tới câu nào thì đúng câu đó đang phát, kể cả khi trình phát bỏ '
        'phần lẻ của mili giây', () {
      final (timeline, _) = mix([
        for (var i = 0; i < 500; i++) (i ~/ 3, 1 + i * 37 % 997),
      ]);
      for (final (i, sentence) in timeline.sentences.indexed) {
        final position = sentence.seekPosition;
        expect(position.inMicroseconds % 1000, 0);
        expect(timeline.sentenceAt(position), i);
        expect(
          position - sentence.start,
          lessThanOrEqualTo(const Duration(milliseconds: 1)),
        );
      }
    });
  });

  test('vạch chia ở đầu mỗi lượt có tiếng, trừ lượt đầu', () {
    final (timeline, _) = mix([
      (1, 0), (2, 24000), (2, 24000), (3, 0), (4, 24000), (4, 0), //
    ]);
    // 1 + 0,4 + 1 + 0,8 giây.
    expect(timeline.turnStarts, [const Duration(milliseconds: 3200)]);
    expect(mix([(1, 10)]).$1.turnStarts, isEmpty);
  });
}
