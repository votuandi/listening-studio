/// Khoảng lặng khi ghép. Giữa hai lượt chỉ có [turn], không cộng thêm
/// [sentence]; sau câu cuối bài chỉ có [edge]. Chỗ giáo viên đặt `[pause N]` thì
/// nghỉ đúng N giây, thay cho cả ba khoảng này.
class Pauses {
  const Pauses({
    this.sentence = const Duration(milliseconds: 400),
    this.turn = const Duration(milliseconds: 800),
    this.edge = Duration.zero,
  });

  final Duration sentence;

  /// Giữa hai lượt thoại hoặc hai đoạn.
  final Duration turn;

  /// Trước câu đầu tiên và sau câu cuối cùng của bài.
  final Duration edge;
}

/// Một câu và chỗ của nó trong tệp âm thanh.
class TimelineSentence {
  const TimelineSentence({
    required this.sampleRate,
    required this.segmentId,
    required this.characterId,
    required this.text,
    required this.startSample,
    required this.endSample,
    required this.unknownWords,
    this.tagPause = 0,
  });

  final int sampleRate;

  /// Lượt thoại hoặc đoạn chứa câu này.
  final int segmentId;

  /// Null với đoạn văn.
  final int? characterId;

  /// Chữ cho transcript: chữ gốc với tag ở dạng dễ đọc, không phải bản đọc.
  final String text;
  final int startSample;

  /// Mẫu đầu tiên sau câu. Bằng [startSample] khi câu chỉ có dấu câu nên không
  /// có tiếng.
  final int endSample;

  /// Từ đọc đoán hoặc bị bỏ, giáo viên cần nghe lại. Không ghi vào log.
  final List<String> unknownWords;

  /// Số mẫu của các `[pause N]` ngay trước câu, 0 khi không có. Khoảng nghỉ giữa
  /// câu thì nằm trong chính câu đó.
  final int tagPause;

  /// Có tiếng, tức là nghe được và nhảy tới được.
  bool get isAudible => endSample > startSample;

  Duration get start => _toDuration(startSample, sampleRate);

  /// Vị trí để phát từ câu này. Trình phát chỉ nhận mili giây và bỏ phần lẻ, nên
  /// phải làm tròn lên: làm tròn xuống thì vẫn còn ở khoảng lặng trước câu.
  Duration get seekPosition =>
      Duration(milliseconds: (startSample * 1000 / sampleRate).ceil());

  Duration get end => _toDuration(endSample, sampleRate);
}

/// Nội dung của `timeline.json`: nguồn duy nhất cho mốc thời gian của bài. Vị
/// trí ghi bằng số mẫu; giây được tính ra từ đó nên không dồn sai số.
class Timeline {
  const Timeline({
    required this.sampleRate,
    required this.sampleCount,
    required this.sentences,
    this.endTagPause = 0,
  });

  /// Ném [FormatException] khi [json] không phải do [toJson] tạo.
  factory Timeline.fromJson(Object? json) {
    if (json case {
      'version': _version,
      'sampleRate': final int sampleRate,
      'sampleCount': final int sampleCount,
      'sentences': final List<Object?> sentences,
    }) {
      return Timeline(
        sampleRate: sampleRate,
        sampleCount: sampleCount,
        sentences: [
          for (final sentence in sentences) _sentence(sentence, sampleRate),
        ],
        // Bản tạo trước khi có tag không có khoá này.
        endTagPause: _optional(json['endTagPause']),
      );
    }
    throw const FormatException('timeline');
  }

  static const _version = 1;

  final int sampleRate;

  /// Số mẫu của cả tệp âm thanh.
  final int sampleCount;

  /// Mọi câu của bài, đúng thứ tự.
  final List<TimelineSentence> sentences;

  /// Số mẫu của các `[pause N]` sau câu cuối cùng.
  final int endTagPause;

  Duration get duration => _toDuration(sampleCount, sampleRate);

  /// Số mẫu im lặng ở cuối tệp, sau câu cuối cùng.
  int get trailingSilence =>
      sampleCount - (sentences.lastOrNull?.endSample ?? 0);

  /// Cùng những câu này, ghép lại với [pauses].
  Timeline withPauses(Pauses pauses) {
    final builder = TimelineBuilder(sampleRate: sampleRate, pauses: pauses);
    for (final sentence in sentences) {
      builder.add(
        segmentId: sentence.segmentId,
        characterId: sentence.characterId,
        text: sentence.text,
        sampleCount: sentence.endSample - sentence.startSample,
        unknownWords: sentence.unknownWords,
        tagPause: sentence.tagPause,
      );
    }
    return builder.build(tagPause: endTagPause);
  }

  /// Chỗ trong [other], bản ghép lại của chính bài này, ứng với [position]: cùng
  /// câu, cùng chỗ trong câu. Khoảng lặng sau một câu tính là cuối câu đó; đầu
  /// bài vẫn là đầu bài.
  Duration movePosition(Duration position, Timeline other) {
    final index = sentenceAt(position);
    if (index == null || position == Duration.zero) return Duration.zero;
    final sentence = sentences[index];
    final heard = position - sentence.start;
    final length = sentence.end - sentence.start;
    return other.sentences[index].start + (heard < length ? heard : length);
  }

  /// Câu đang phát tại [position]: câu có tiếng gần nhất đã bắt đầu. Khoảng lặng
  /// sau một câu vẫn thuộc câu đó, cho đến đúng mẫu đầu tiên của câu kế tiếp.
  /// Null khi chưa câu nào bắt đầu.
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

  /// Chỗ bắt đầu của mỗi lượt thoại hoặc đoạn, trừ lượt đầu tiên. Lượt không có
  /// tiếng thì bỏ qua.
  List<Duration> get turnStarts {
    final starts = <Duration>[];
    int? turn;
    for (final sentence in sentences) {
      if (!sentence.isAudible || sentence.segmentId == turn) continue;
      if (turn != null) starts.add(sentence.start);
      turn = sentence.segmentId;
    }
    return starts;
  }

  Map<String, Object?> toJson() => {
    'version': _version,
    'sampleRate': sampleRate,
    'sampleCount': sampleCount,
    if (endTagPause > 0) 'endTagPause': endTagPause,
    'sentences': [
      for (final sentence in sentences)
        {
          'segmentId': sentence.segmentId,
          'characterId': sentence.characterId,
          'text': sentence.text,
          'startSample': sentence.startSample,
          'endSample': sentence.endSample,
          'unknownWords': sentence.unknownWords,
          if (sentence.tagPause > 0) 'tagPause': sentence.tagPause,
        },
    ],
  };

  static int _optional(Object? value) => switch (value) {
    null => 0,
    final int value => value,
    _ => throw const FormatException('timeline'),
  };

  static TimelineSentence _sentence(Object? json, int sampleRate) {
    if (json case {
      'segmentId': final int segmentId,
      'characterId': final int? characterId,
      'text': final String text,
      'startSample': final int startSample,
      'endSample': final int endSample,
      'unknownWords': final List<Object?> unknownWords,
    }) {
      return TimelineSentence(
        sampleRate: sampleRate,
        segmentId: segmentId,
        characterId: characterId,
        text: text,
        startSample: startSample,
        endSample: endSample,
        unknownWords: [...unknownWords.whereType<String>()],
        tagPause: _optional(json['tagPause']),
      );
    }
    throw const FormatException('timeline');
  }
}

/// Xếp các câu theo thứ tự và quyết định khoảng lặng giữa chúng.
class TimelineBuilder {
  TimelineBuilder({required this.sampleRate, this.pauses = const Pauses()});

  final int sampleRate;
  final Pauses pauses;
  final _sentences = <TimelineSentence>[];
  int _length = 0;

  /// Lượt của câu gần nhất có tiếng.
  int? _heardSegment;

  /// `[pause N]` chưa ghi, vì sau nó chưa có câu nào có tiếng.
  int _tagPause = 0;

  /// Thêm câu kế tiếp dài [sampleCount] mẫu. Trả về số mẫu im lặng phải ghi
  /// ngay trước nó. Câu dài 0 mẫu không tạo khoảng lặng. [tagPause] là số mẫu của
  /// các `[pause N]` trước câu. Hết câu thì phải ghi thêm
  /// [Timeline.trailingSilence].
  int add({
    required int segmentId,
    int? characterId,
    required String text,
    required int sampleCount,
    List<String> unknownWords = const [],
    int tagPause = 0,
  }) {
    _tagPause += tagPause;
    final silence = sampleCount == 0
        ? 0
        : _tagPause > 0
        ? _tagPause
        : _samples(switch (_heardSegment) {
            null => pauses.edge,
            final heard when heard == segmentId => pauses.sentence,
            _ => pauses.turn,
          });
    if (sampleCount > 0) {
      _heardSegment = segmentId;
      _tagPause = 0;
    }
    final start = _length + silence;
    _length = start + sampleCount;
    _sentences.add(
      TimelineSentence(
        sampleRate: sampleRate,
        segmentId: segmentId,
        characterId: characterId,
        text: text,
        startSample: start,
        endSample: _length,
        unknownWords: unknownWords,
        tagPause: tagPause,
      ),
    );
    return silence;
  }

  /// [tagPause] là số mẫu của các `[pause N]` sau câu cuối cùng.
  Timeline build({int tagPause = 0}) {
    final pause = _tagPause + tagPause;
    return Timeline(
      sampleRate: sampleRate,
      sampleCount:
          _length +
          (_heardSegment == null
              ? 0
              : pause > 0
              ? pause
              : _samples(pauses.edge)),
      sentences: [..._sentences],
      endTagPause: tagPause,
    );
  }

  int _samples(Duration duration) =>
      (duration.inMicroseconds * sampleRate / Duration.microsecondsPerSecond)
          .round();
}

Duration _toDuration(int samples, int sampleRate) => Duration(
  microseconds: (samples * Duration.microsecondsPerSecond / sampleRate).round(),
);
