import 'dart:math';

/// Các phần của bài nghe, kể cả phần không có lời. Lưu theo tên trong
/// `timeline.json`, nên không đổi tên.
enum LessonPart {
  beep,

  /// Câu giới thiệu.
  intro,

  /// Câu báo thời gian đọc câu hỏi.
  question,

  /// Im lặng để đọc câu hỏi.
  questionTime,

  /// Nội dung của bài.
  body,

  /// Câu báo nghe lại, trước lần phát thứ hai và thứ ba.
  again,
}

/// Khoảng lặng khi ghép. Mỗi chỗ nối chỉ có một khoảng: [sentence] trong cùng
/// một lượt, [turn] giữa hai lượt và giữa hai phần của bài, [edge] ở đầu và cuối
/// tệp. Chỗ giáo viên đặt `[pause N]` thì nghỉ đúng N giây, thay cho cả ba. Thời
/// gian đọc câu hỏi thay cho mọi khoảng nghỉ ở chỗ của nó, kể cả `[pause N]`.
class Pauses {
  const Pauses({
    this.sentence = const Duration(milliseconds: 400),
    this.turn = const Duration(milliseconds: 800),
    this.edge = Duration.zero,
  });

  final Duration sentence;

  /// Giữa hai lượt thoại, hai đoạn hoặc hai phần của bài.
  final Duration turn;

  /// Trước tiếng đầu tiên và sau tiếng cuối cùng của tệp, kể cả beep.
  final Duration edge;
}

/// Một câu và chỗ của nó trong tệp âm thanh. Bài phát nhiều lần thì mỗi câu có
/// một mục cho từng lần.
class TimelineSentence {
  const TimelineSentence({
    required this.sampleRate,
    this.part = LessonPart.body,
    this.play = 1,
    this.segmentId,
    required this.characterId,
    required this.text,
    required this.startSample,
    required this.endSample,
    required this.unknownWords,
  });

  final int sampleRate;

  /// [LessonPart.body] hoặc một trong các câu dẫn.
  final LessonPart part;

  /// Thuộc lần phát thứ mấy, từ 1. Câu dẫn thuộc lần phát ngay sau nó.
  final int play;

  /// Lượt thoại hoặc đoạn chứa câu này, null với câu dẫn.
  final int? segmentId;

  /// Null với đoạn văn và câu dẫn.
  final int? characterId;

  /// Chữ cho transcript: chữ gốc với tag ở dạng dễ đọc, không phải bản đọc.
  final String text;
  final int startSample;

  /// Mẫu đầu tiên sau câu. Bằng [startSample] khi câu chỉ có dấu câu nên không
  /// có tiếng.
  final int endSample;

  /// Từ đọc đoán hoặc bị bỏ, giáo viên cần nghe lại. Không ghi vào log.
  final List<String> unknownWords;

  /// Có tiếng, tức là nghe được và nhảy tới được.
  bool get isAudible => endSample > startSample;

  Duration get start => _toDuration(startSample, sampleRate);

  /// Vị trí để phát từ câu này. Trình phát chỉ nhận mili giây và bỏ phần lẻ, nên
  /// phải làm tròn lên: làm tròn xuống thì vẫn còn ở khoảng lặng trước câu.
  Duration get seekPosition =>
      Duration(milliseconds: (startSample * 1000 / sampleRate).ceil());

  Duration get end => _toDuration(endSample, sampleRate);

  /// Hai câu liền nhau nằm trong cùng một lượt của cùng một lần phát.
  bool _isInTurnOf(TimelineSentence? other) =>
      other != null &&
      part == other.part &&
      play == other.play &&
      segmentId == other.segmentId;
}

/// Phần không có lời của bài: [LessonPart.beep] hoặc [LessonPart.questionTime].
typedef TimelineSound = ({LessonPart part, int startSample, int endSample});

/// Nội dung của `timeline.json`: nguồn duy nhất cho mốc thời gian của bài. Vị
/// trí ghi bằng số mẫu; giây được tính ra từ đó nên không dồn sai số.
class Timeline {
  Timeline({
    required this.sampleRate,
    required this.sampleCount,
    required this.sentences,
    this.sounds = const [],
  });

  /// Ném [FormatException] khi [json] không phải do [toJson] tạo. Bản 1 (trước
  /// khi có cấu trúc bài thi) chỉ có thân bài, phát một lần.
  factory Timeline.fromJson(Object? json) {
    if (json case {
      'version': final int version && (1 || _version),
      'sampleRate': final int sampleRate,
      'sampleCount': final int sampleCount,
      'sentences': final List<Object?> sentences,
    }) {
      return Timeline(
        sampleRate: sampleRate,
        sampleCount: sampleCount,
        sentences: [
          for (final sentence in sentences)
            _sentence(
              version == 1 && sentence is Map
                  ? {...sentence, 'part': LessonPart.body.name, 'play': 1}
                  : sentence,
              sampleRate,
            ),
        ],
        sounds: version == 1 ? const [] : _sounds(json['sounds']),
      );
    }
    throw const FormatException('timeline');
  }

  static const _version = 2;

  final int sampleRate;

  /// Số mẫu của cả tệp âm thanh.
  final int sampleCount;

  /// Mọi câu của bài và câu dẫn, đúng thứ tự nghe.
  final List<TimelineSentence> sentences;

  /// Beep và thời gian đọc câu hỏi, đúng thứ tự nghe.
  final List<TimelineSound> sounds;

  Duration get duration => _toDuration(sampleCount, sampleRate);

  /// Số mẫu im lặng ở cuối tệp, sau tiếng cuối cùng.
  int get trailingSilence =>
      sampleCount -
      [
        sentences.lastOrNull?.endSample ?? 0,
        sounds.lastOrNull?.endSample ?? 0,
      ].reduce(max);

  /// Các dòng của transcript: mỗi câu đúng một dòng dù bài phát mấy lần. Mỗi dòng
  /// là vị trí trong [sentences] của câu đó ở từng lần phát, theo thứ tự nghe.
  late final List<List<int>> transcript = () {
    final rows = <(LessonPart, int), List<int>>{};
    for (var i = 0; i < sentences.length; i++) {
      (rows[(sentences[i].part, _orders[i])] ??= []).add(i);
    }
    return [...rows.values];
  }();

  /// Thứ tự của từng câu trong phần chứa nó, ở lần phát của nó.
  late final List<int> _orders = () {
    final counts = <(LessonPart, int), int>{};
    return [
      for (final TimelineSentence(:part, :play) in sentences)
        counts[(part, play)] = (counts[(part, play)] ?? -1) + 1,
    ];
  }();

  /// Chỗ trong [other], một bản ghép khác của chính bài này, ứng với
  /// [position]: cùng câu, cùng lần phát, cùng chỗ trong câu. Khoảng lặng sau một
  /// câu tính là cuối câu đó; đầu bài vẫn là đầu bài. Bản kia không có lần phát
  /// đó thì lấy lần cuối; không có câu dẫn đó thì lấy đầu bài hoặc đầu lần phát.
  Duration movePosition(Duration position, Timeline other) {
    final index = sentenceAt(position);
    if (index == null || position == Duration.zero) return Duration.zero;
    final sentence = sentences[index];
    TimelineSentence? find(LessonPart part, int order) {
      TimelineSentence? found;
      for (final (i, candidate) in other.sentences.indexed) {
        if (candidate.part == part &&
            other._orders[i] == order &&
            candidate.play <= sentence.play) {
          found = candidate;
        }
      }
      return found;
    }

    final same = find(sentence.part, _orders[index]);
    if (same == null) {
      return sentence.part == LessonPart.again
          ? other.playStarts[min(sentence.play, other.playStarts.length) - 1]
          : Duration.zero;
    }
    final heard = position - sentence.start;
    final length = same.end - same.start;
    return same.start + (heard < length ? heard : length);
  }

  /// Câu đang phát tại [position]: câu có tiếng gần nhất đã bắt đầu. Khoảng lặng
  /// và beep sau một câu vẫn thuộc câu đó, cho đến đúng mẫu đầu tiên của câu kế
  /// tiếp. Null khi chưa câu nào bắt đầu.
  int? sentenceAt(Duration position) {
    final sample =
        position.inMicroseconds * sampleRate ~/ Duration.microsecondsPerSecond;
    var low = 0;
    var high = sentences.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (sentences[middle].startSample <= sample) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    for (var i = low - 1; i >= 0; i--) {
      if (sentences[i].isAudible) return i;
    }
    return null;
  }

  /// Lần phát đang nghe tại [position], từ 1. Câu báo nghe lại đã thuộc lần sau.
  int playAt(Duration position) => switch (sentenceAt(position)) {
    null => 1,
    final index => sentences[index].play,
  };

  /// Chỗ bắt đầu nội dung của mỗi lần phát, không tính câu dẫn.
  late final List<Duration> playStarts = () {
    final starts = <int, Duration>{};
    for (final sentence in _heardBody) {
      starts[sentence.play] ??= sentence.start;
    }
    return [...starts.values];
  }();

  /// Chỗ bắt đầu của mỗi lượt thoại hoặc đoạn ở mọi lần phát, trừ lượt đầu tiên.
  /// Lượt không có tiếng thì bỏ qua.
  List<Duration> get turnStarts {
    final starts = <Duration>[];
    TimelineSentence? last;
    for (final sentence in _heardBody) {
      if (last != null && !sentence._isInTurnOf(last)) {
        starts.add(sentence.start);
      }
      last = sentence;
    }
    return starts;
  }

  Iterable<TimelineSentence> get _heardBody =>
      sentences.where((s) => s.part == LessonPart.body && s.isAudible);

  Map<String, Object?> toJson() => {
    'version': _version,
    'sampleRate': sampleRate,
    'sampleCount': sampleCount,
    'sentences': [
      for (final sentence in sentences)
        {
          'part': sentence.part.name,
          'play': sentence.play,
          'segmentId': sentence.segmentId,
          'characterId': sentence.characterId,
          'text': sentence.text,
          'startSample': sentence.startSample,
          'endSample': sentence.endSample,
          'unknownWords': sentence.unknownWords,
        },
    ],
    'sounds': [
      for (final (:part, :startSample, :endSample) in sounds)
        {'part': part.name, 'startSample': startSample, 'endSample': endSample},
    ],
  };

  static TimelineSentence _sentence(Object? json, int sampleRate) {
    if (json case {
      'part': final String part,
      'play': final int play,
      'segmentId': final int? segmentId,
      'characterId': final int? characterId,
      'text': final String text,
      'startSample': final int startSample,
      'endSample': final int endSample,
      'unknownWords': final List<Object?> unknownWords,
    }) {
      return TimelineSentence(
        sampleRate: sampleRate,
        part: _part(part),
        play: play,
        segmentId: segmentId,
        characterId: characterId,
        text: text,
        startSample: startSample,
        endSample: endSample,
        unknownWords: [...unknownWords.whereType<String>()],
      );
    }
    throw const FormatException('timeline');
  }

  static List<TimelineSound> _sounds(Object? json) => [
    if (json is List<Object?>)
      for (final sound in json)
        if (sound case {
          'part': final String part,
          'startSample': final int startSample,
          'endSample': final int endSample,
        })
          (part: _part(part), startSample: startSample, endSample: endSample)
        else
          throw const FormatException('timeline')
    else
      throw const FormatException('timeline'),
  ];

  static LessonPart _part(String name) =>
      LessonPart.values.asNameMap()[name] ??
      (throw const FormatException('timeline'));
}

/// Xếp các phần của bài theo thứ tự và quyết định khoảng lặng giữa chúng.
class TimelineBuilder {
  TimelineBuilder({required this.sampleRate, this.pauses = const Pauses()});

  final int sampleRate;
  final Pauses pauses;
  final _sentences = <TimelineSentence>[];
  final _sounds = <TimelineSound>[];

  /// Số mẫu đã xếp.
  int get length => _length;
  int _length = 0;

  /// Đã có tiếng nào chưa, và câu gần nhất nếu tiếng gần nhất là một câu.
  bool _hasSound = false;
  TimelineSentence? _heard;

  /// `[pause N]` chưa ghi, vì sau nó chưa có tiếng nào.
  int _rest = 0;

  /// Thời gian đọc câu hỏi chưa ghi.
  int _questionTime = 0;

  /// Thêm câu kế tiếp dài [sampleCount] mẫu. Trả về số mẫu im lặng phải ghi
  /// ngay trước nó. Câu dài 0 mẫu không tạo khoảng lặng. Hết bài thì phải ghi
  /// thêm [Timeline.trailingSilence].
  int add({
    LessonPart part = LessonPart.body,
    int play = 1,
    int? segmentId,
    int? characterId,
    required String text,
    required int sampleCount,
    List<String> unknownWords = const [],
  }) {
    TimelineSentence at(int start) => TimelineSentence(
      sampleRate: sampleRate,
      part: part,
      play: play,
      segmentId: segmentId,
      characterId: characterId,
      text: text,
      startSample: start,
      endSample: start + sampleCount,
      unknownWords: unknownWords,
    );
    final silence = sampleCount == 0
        ? 0
        : _silenceBefore(isSameTurn: at(0)._isInTurnOf(_heard));
    final sentence = at(_length + silence);
    _sentences.add(sentence);
    _length = sentence.endSample;
    if (sampleCount > 0) _heard = sentence;
    return silence;
  }

  /// Thêm tiếng beep dài [sampleCount] mẫu. Trả về như [add].
  int addBeep(int sampleCount) {
    final silence = _silenceBefore(isSameTurn: false);
    final start = _length + silence;
    _length = start + sampleCount;
    _heard = null;
    _sounds.add((
      part: LessonPart.beep,
      startSample: start,
      endSample: _length,
    ));
    return silence;
  }

  /// `[pause N]` dài [sampleCount] mẫu. Nhiều lần liền nhau thì cộng lại.
  void rest(int sampleCount) => _rest += sampleCount;

  /// Từ đây tới tiếng kế tiếp im lặng đúng [sampleCount] mẫu.
  void addQuestionTime(int sampleCount) => _questionTime = sampleCount;

  int _silenceBefore({required bool isSameTurn}) {
    final silence = _questionTime > 0
        ? _questionTime
        : _rest > 0
        ? _rest
        : _samples(
            !_hasSound
                ? pauses.edge
                : isSameTurn
                ? pauses.sentence
                : pauses.turn,
          );
    if (_questionTime > 0) {
      _sounds.add((
        part: LessonPart.questionTime,
        startSample: _length,
        endSample: _length + silence,
      ));
    }
    _hasSound = true;
    _rest = _questionTime = 0;
    return silence;
  }

  Timeline build() => Timeline(
    sampleRate: sampleRate,
    sampleCount:
        _length +
        (!_hasSound
            ? 0
            : _rest > 0
            ? _rest
            : _samples(pauses.edge)),
    sentences: [..._sentences],
    sounds: [..._sounds],
  );

  int _samples(Duration duration) =>
      (duration.inMicroseconds * sampleRate / Duration.microsecondsPerSecond)
          .round();
}

Duration _toDuration(int samples, int sampleRate) => Duration(
  microseconds: (samples * Duration.microsecondsPerSecond / sampleRate).round(),
);
