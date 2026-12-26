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

  Duration ms(int value) => Duration(milliseconds: value);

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
          (builder..rest(pause)).add(
            segmentId: turn,
            text: 'Câu.',
            sampleCount: length,
          ),
      ];
      return ((builder..rest(end)).build(), silences);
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

  test('chỗ đang nghe chuyển sang bản có khoảng nghỉ khác: đúng câu, đúng chỗ '
      'trong câu; đang ở khoảng lặng thì đứng ở cuối câu trước', () {
    const clips = [(1, 24000), (1, 24000), (2, 24000)];
    final (old, _) = mix(clips);
    final (wider, _) = mix(
      clips,
      pauses: const Pauses(
        sentence: Duration(seconds: 2),
        turn: Duration(seconds: 3),
        edge: Duration(seconds: 1),
      ),
    );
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
      'version': 2,
      'sampleRate': 24000,
      'sampleCount': 24000 + 19200 + 1,
      'sentences': [
        {
          'part': 'body',
          'play': 1,
          'segmentId': 4,
          'characterId': 2,
          'text': '“It’s £2.50 – Nguyễn”',
          'startSample': 0,
          'endSample': 24000,
          'unknownWords': ['Nguyễn'],
        },
        {
          'part': 'body',
          'play': 1,
          'segmentId': 5,
          'characterId': null,
          'text': 'Bye.',
          'startSample': 43200,
          'endSample': 43201,
          'unknownWords': <String>[],
        },
      ],
      'sounds': <Object?>[],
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
        'version': 3,
        'sampleRate': 24000,
        'sampleCount': 0,
        'sentences': <Object?>[],
        'sounds': <Object?>[],
      },
      {
        'version': 2,
        'sampleRate': 24000,
        'sampleCount': 0,
        'sentences': <Object?>[],
        'sounds': [
          {'part': 'ding', 'startSample': 0, 'endSample': 1},
        ],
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

  test('đọc được timeline của bản app trước: mọi câu là thân bài, lần 1', () {
    final read = Timeline.fromJson(
      jsonDecode(
        '{"version":1,"sampleRate":24000,"sampleCount":100,"endTagPause":24,'
        '"sentences":[{"segmentId":4,"characterId":null,"text":"Hi.",'
        '"startSample":0,"endSample":76,"unknownWords":[],"tagPause":12}]}',
      ),
    );
    final sentence = read.sentences.single;
    expect((sentence.part, sentence.play), (LessonPart.body, 1));
    expect((sentence.segmentId, sentence.text), (4, 'Hi.'));
    expect(read.sounds, isEmpty);
    expect(read.playStarts, [Duration.zero]);
    expect(read.sampleCount, 100);
  });

  group('cấu trúc bài thi', () {
    const pauses = Pauses(edge: Duration(milliseconds: 1500));
    const second = 24000;

    /// Bài có hai lượt: 1 giây và 2 giây.
    Timeline exam({
      bool beep = true,
      int introEnd = 0,
      bool intro = true,
      bool question = true,
      int seconds = 20,
      bool again = true,
      int plays = 2,
      int bodyStart = 0,
      int bodyEnd = 0,
    }) {
      final builder = TimelineBuilder(sampleRate: second, pauses: pauses);
      void say(LessonPart part, int play) => builder.add(
        part: part,
        play: play,
        text: part.name,
        sampleCount: second,
      );
      if (beep) builder.addBeep(12000);
      if (intro) say(LessonPart.intro, 1);
      builder.rest(introEnd);
      if (question) say(LessonPart.question, 1);
      if (seconds > 0) builder.addQuestionTime(seconds * second);
      for (var play = 1; play <= plays; play++) {
        if (play > 1 && again) say(LessonPart.again, play);
        builder
          ..rest(bodyStart)
          ..add(play: play, segmentId: 7, text: 'A.', sampleCount: second)
          ..add(play: play, segmentId: 8, text: 'B.', sampleCount: 2 * second)
          ..rest(bodyEnd);
      }
      if (beep) builder.addBeep(12000);
      return builder.build();
    }

    /// Mọi phần có tiếng kèm số mẫu im lặng trước nó, và im lặng cuối tệp.
    List<(String, int)> layout(Timeline timeline) {
      final heard = [
        for (final s in timeline.sentences)
          (
            s.part == LessonPart.body ? s.text : s.part.name,
            s.startSample,
            s.endSample,
          ),
        for (final s in timeline.sounds)
          if (s.part == LessonPart.beep) ('beep', s.startSample, s.endSample),
      ]..sort((a, b) => a.$2.compareTo(b.$2));
      var end = 0;
      final result = <(String, int)>[];
      for (final (name, start, stop) in heard) {
        result.add((name, start - end));
        end = stop;
      }
      return [...result, ('', timeline.sampleCount - end)];
    }

    test('đủ phần: nghỉ đầu cuối ở hai đầu tệp, nghỉ lượt giữa các phần, im '
        'lặng đúng 20 giây trước bài', () {
      const edge = 36000;
      const turn = 19200;
      final timeline = exam();
      expect(layout(timeline), [
        ('beep', edge), ('intro', turn), ('question', turn), //
        ('A.', 20 * second), ('B.', turn),
        ('again', turn), ('A.', turn), ('B.', turn),
        ('beep', turn), ('', edge),
      ]);
      final time = timeline.sounds.singleWhere(
        (s) => s.part == LessonPart.questionTime,
      );
      expect(time.startSample, timeline.sentences[1].endSample);
      expect(time.endSample, timeline.sentences[2].startSample);
      expect(
        [for (final s in timeline.sentences) s.play],
        [
          1, 1, 1, 1, 2, 2, 2, //
        ],
      );
    });

    test('tắt phần nào thì các phần còn lại vẫn đúng chỗ, không thừa nghỉ', () {
      const edge = 36000;
      const turn = 19200;
      expect(layout(exam(beep: false)), [
        ('intro', edge), ('question', turn), ('A.', 20 * second), //
        ('B.', turn), ('again', turn), ('A.', turn), ('B.', turn), ('', edge),
      ]);
      expect(
        layout(exam(intro: false, question: false, seconds: 0, plays: 1)),
        [
          ('beep', edge),
          ('A.', turn),
          ('B.', turn),
          ('beep', turn),
          ('', edge),
        ],
      );
      // Chỉ có thời gian đọc câu hỏi: đúng 20 giây, không cộng nghỉ đầu bài.
      expect(
        layout(exam(beep: false, intro: false, question: false, plays: 1)),
        [('A.', 20 * second), ('B.', turn), ('', edge)],
      );
      expect(
        layout(
          exam(
            beep: false,
            intro: false,
            question: false,
            seconds: 0,
            again: false,
            plays: 3,
          ),
        ),
        [
          ('A.', edge), ('B.', turn), ('A.', turn), ('B.', turn), //
          ('A.', turn), ('B.', turn), ('', edge),
        ],
      );
    });

    test('[pause N] ở mép mỗi phần thay cho nghỉ lượt ở đó, hai bên cộng lại; '
        'thời gian đọc câu hỏi thì luôn đúng N giây', () {
      const turn = 19200;
      final timeline = exam(
        introEnd: 100,
        bodyStart: 200,
        bodyEnd: 300,
        again: false,
      );
      expect(layout(timeline), [
        ('beep', 36000), ('intro', turn), ('question', 100), //
        ('A.', 20 * second), ('B.', turn),
        ('A.', 500), ('B.', turn),
        ('beep', 300), ('', 36000),
      ]);
    });

    test('transcript có mỗi câu một lần, biết chỗ của câu ở từng lần phát', () {
      final timeline = exam(plays: 3);
      expect(
        [
          for (final row in timeline.transcript)
            [for (final i in row) timeline.sentences[i].text],
        ],
        [
          ['intro'],
          ['question'],
          ['A.', 'A.', 'A.'],
          ['B.', 'B.', 'B.'],
          ['again', 'again'],
        ],
      );
      expect(
        [for (final i in timeline.transcript[2]) timeline.sentences[i].play],
        [1, 2, 3],
      );
    });

    test('vạch chia: đầu mỗi lần phát, và đầu mỗi lượt của mọi lần', () {
      final timeline = exam();
      final s = timeline.sentences;
      expect(timeline.playStarts, [s[2].start, s[5].start]);
      expect(timeline.turnStarts, [s[3].start, s[5].start, s[6].start]);
    });

    test('ghi ra JSON rồi đọc lại giữ đủ lần phát, loại, beep và im lặng', () {
      final timeline = exam(plays: 3);
      final read = Timeline.fromJson(jsonDecode(jsonEncode(timeline)));
      expect(read.toJson(), timeline.toJson());
      expect(
        [for (final s in read.sounds) s.part],
        [LessonPart.beep, LessonPart.questionTime, LessonPart.beep],
      );
    });

    test('chỗ đang nghe chuyển sang bản có cấu trúc khác', () {
      final full = exam(plays: 3);
      final twice = exam(beep: false, intro: false, seconds: 0);
      final plain = exam(
        beep: false,
        intro: false,
        question: false,
        seconds: 0,
        plays: 1,
      );
      Duration inside(Timeline timeline, int sentence) =>
          timeline.sentences[sentence].start + ms(300);
      // full: intro, question, A, B, again, A, B, again, A, B.
      // twice: question, A, B, again, A, B.
      for (final (from, to) in [(1, 0), (2, 1), (4, 3), (5, 4), (9, 5)]) {
        expect(
          full.movePosition(inside(full, from), twice),
          inside(twice, to),
          reason: '$from',
        );
      }
      // Phần không còn: câu giới thiệu về đầu bài, câu nghe lại về đầu lần phát.
      expect(full.movePosition(inside(full, 0), twice), Duration.zero);
      expect(
        full.movePosition(inside(full, 4), plain),
        plain.sentences.first.start,
      );
      expect(full.movePosition(inside(full, 6), plain), inside(plain, 1));
      expect(plain.movePosition(inside(plain, 1), full), inside(full, 3));
    });
  });
}
