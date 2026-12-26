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
