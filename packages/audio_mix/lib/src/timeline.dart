/// Khoảng lặng khi ghép. Giữa hai lượt chỉ có [turn], không cộng thêm
/// [sentence].
class Pauses {
  const Pauses({
    this.sentence = const Duration(milliseconds: 400),
    this.turn = const Duration(milliseconds: 800),
  });

  final Duration sentence;

  /// Giữa hai lượt thoại hoặc hai đoạn.
  final Duration turn;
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
  });

  final int sampleRate;

  /// Lượt thoại hoặc đoạn chứa câu này.
  final int segmentId;

  /// Null với đoạn văn.
  final int? characterId;

  /// Chữ gốc, không phải bản đọc.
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
}

/// Nội dung của `timeline.json`: nguồn duy nhất cho mốc thời gian của bài. Vị
/// trí ghi bằng số mẫu; giây được tính ra từ đó nên không dồn sai số.
class Timeline {
  const Timeline({
    required this.sampleRate,
    required this.sampleCount,
    required this.sentences,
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

  Duration get duration => _toDuration(sampleCount, sampleRate);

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
    'sentences': [
      for (final sentence in sentences)
        {
          'segmentId': sentence.segmentId,
          'characterId': sentence.characterId,
          'text': sentence.text,
          'startSample': sentence.startSample,
          'endSample': sentence.endSample,
          'unknownWords': sentence.unknownWords,
        },
    ],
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

  /// Thêm câu kế tiếp dài [sampleCount] mẫu. Trả về số mẫu im lặng phải ghi
  /// ngay trước nó. Câu dài 0 mẫu không tạo khoảng lặng.
  int add({
    required int segmentId,
    int? characterId,
    required String text,
    required int sampleCount,
    List<String> unknownWords = const [],
  }) {
    final silence = sampleCount == 0 || _heardSegment == null
        ? 0
        : _samples(_heardSegment == segmentId ? pauses.sentence : pauses.turn);
    if (sampleCount > 0) _heardSegment = segmentId;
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
      ),
    );
    return silence;
  }

  Timeline build() => Timeline(
    sampleRate: sampleRate,
    sampleCount: _length,
    sentences: [..._sentences],
  );

  int _samples(Duration duration) =>
      (duration.inMicroseconds * sampleRate / Duration.microsecondsPerSecond)
          .round();
}

Duration _toDuration(int samples, int sampleRate) => Duration(
  microseconds: (samples * Duration.microsecondsPerSecond / sampleRate).round(),
);
