/// Tag giáo viên đặt trong nội dung: `[pause 3]`, `{spell:SMITH}`,
/// `{digits:0912 345}` và `{say:read|red}`.
///
/// Quy tắc cú pháp:
/// - Tên tag gồm chữ cái ASCII, không phân biệt hoa thường; được thừa khoảng trắng quanh tên và
///   quanh nội dung. Tag phải đóng trên cùng một dòng và không lồng nhau.
/// - Ngoặc không mở đầu bằng tên tag (`[note]`, `{x}`) là chữ thường.
/// - `[pause N]`: 0.1 đến 60 giây, phần lẻ viết bằng dấu chấm hoặc dấu phẩy.
/// - Các `[pause N]` trong một câu cộng lại tối đa hai phút. Dòng trống luôn hết
///   câu, kể cả khi trước nó chỉ có `[pause N]`.
/// - Tag sai được giữ nguyên trong văn bản và kèm [TagProblem].
library;

import 'dart:collection';
import 'dart:math';

import 'package:unorm_dart/unorm_dart.dart' as unorm;

import 'fold.dart';
import 'g2p.dart' show Accent;
import 'split.dart';

enum TagKind { pause, spell, digits, say }

/// Tag sai ở đâu.
enum TagProblem {
  /// Thiếu ngoặc đóng trên cùng dòng.
  unclosed,

  /// Có tag khác nằm bên trong.
  nested,

  /// `{spell SMITH}`.
  missingColon,

  /// Không có gì để đọc.
  empty,

  /// Dài quá [maxTagLength].
  tooLong,

  /// Không phải một con số.
  pauseSeconds,

  /// Ngoài khoảng [minTagPause] đến [maxTagPause].
  pauseRange,

  /// Cộng với các `[pause N]` trước nó trong cùng câu thì quá [maxSentencePause].
  pauseTotal,

  /// Có chữ không đánh vần được bằng tên chữ cái tiếng Anh.
  spellLetters,

  /// `{digits:}` có thứ khác ngoài chữ số và dấu ngăn cách.
  digitsOnly,

  /// `{say:}` phải có đúng một dấu `|`.
  sayBar,
}

const minTagPause = Duration(milliseconds: 100);
const maxTagPause = Duration(seconds: 60);

/// Tổng `[pause N]` tối đa trong một câu. Âm thanh của câu, kể cả im lặng, nằm
/// trọn trong bộ nhớ: hai phút là khoảng 12 MB.
const maxSentencePause = Duration(minutes: 2);

/// Số ký tự tối đa của một tag, để câu chứa nó vẫn trong giới hạn của câu.
const maxTagLength = 200;

const _searchLength = 5 * maxTagLength;

/// Khoảng lặng giữa hai chữ cái đánh vần; giữa hai từ thì dài gấp đôi.
const spellGap = Duration(milliseconds: 300);

/// Cách đọc giáo viên chọn cho cả bài. Mặc định theo hai ví dụ của US-27:
/// WALLACE nghe "double L", còn 07700 nghe đủ "seven, seven, oh, oh".
class TagOptions {
  const TagOptions({
    this.doubleLetters = true,
    this.doubleDigits = false,
    this.zeroAsOh = true,
  });

  /// `{spell:}`: hai ký tự giống nhau liền kề đọc là "double L".
  final bool doubleLetters;

  /// `{digits:}`: hai số giống nhau liền kề đọc là "double seven".
  final bool doubleDigits;

  /// Số 0 đọc là "oh", nếu không thì "zero".
  final bool zeroAsOh;

  @override
  bool operator ==(Object other) =>
      other is TagOptions &&
      doubleLetters == other.doubleLetters &&
      doubleDigits == other.doubleDigits &&
      zeroAsOh == other.zeroAsOh;

  @override
  int get hashCode => Object.hash(doubleLetters, doubleDigits, zeroAsOh);
}

/// Một tag tìm thấy trong văn bản, đúng hoặc sai cú pháp.
class InlineTag {
  const InlineTag._(
    this.kind,
    this.start,
    this.end, {
    this.problem,
    this.pause = Duration.zero,
    this.display = '',
    this.spoken = '',
  });

  final TagKind kind;

  /// Vị trí trong văn bản gốc, tính bằng mã UTF-16.
  final int start;
  final int end;

  /// Null khi đúng cú pháp. Các trường dưới chỉ có nghĩa khi đó.
  final TagProblem? problem;

  /// Khoảng nghỉ của `[pause N]`.
  final Duration pause;

  /// Chữ thay cho tag trong transcript; rỗng với `[pause N]`.
  final String display;

  /// Nội dung để đọc: chữ bên phải của `{say:}`, chữ gõ trong `{spell:}` và
  /// `{digits:}`.
  final String spoken;

  /// Từng tiếng của `{spell:}`, kèm khoảng lặng trước nó so với tiếng trước. Dấu
  /// chấm làm model đọc trọn một chữ cái đứng riêng: đo bằng nhận dạng giọng nói
  /// với giọng Emma, số chữ nghe đúng tăng từ 18 lên 33 trên 48.
  List<({Duration gap, String text})> spelling(
    TagOptions options,
    Accent accent,
  ) => [
    for (final (isNewWord, text) in _spelling(spoken, options))
      (
        gap: isNewWord ? spellGap * 2 : spellGap,
        text: accent == Accent.uk && _endsWithZ.hasMatch(text)
            ? '${text.replaceFirst(_endsWithZ, 'zed')}.'
            : '$text.',
      ),
  ];

  /// `{digits:}` thành chữ: các số cách nhau dấu phẩy, các nhóm cách nhau dấu
  /// ba chấm.
  String digitWords(TagOptions options) => [
    for (final group in spoken.split(_digitSeparators))
      if (group.isNotEmpty)
        [
          if (group.startsWith('+')) 'plus',
          ..._units(
            [for (final m in _digit.allMatches(group)) m[0]!],
            isDoubled: options.doubleDigits,
            zeroAsOh: options.zeroAsOh,
          ),
        ].join(', '),
  ].join('... ');
}

/// Mọi tag trong [text] theo thứ tự, không chồng lên nhau. Không bao giờ ném
/// lỗi.
List<InlineTag> parseTags(String text) {
  final tags = scanTags(text);
  final over = _overlongPauses(text, tags);
  if (over.isEmpty) return tags;
  return [
    for (final tag in tags)
      over.contains(tag.start)
          ? InlineTag._(
              tag.kind,
              tag.start,
              tag.end,
              problem: TagProblem.pauseTotal,
            )
          : tag,
  ];
}

/// Vị trí của các `[pause N]` làm một câu nghỉ quá [maxSentencePause].
Set<int> _overlongPauses(String text, List<InlineTag> tags) {
  if (!_mayPauseTooLong(text, tags)) return const {};
  final over = <int>{};
  var next = 0;
  var start = 0;
  // Bài được lưu và đọc theo từng đoạn, nên câu không vắt qua dòng trống.
  for (final paragraph in splitParagraphs(text)) {
    var from = start;
    for (final sentence in splitSentences(paragraph)) {
      from = text.indexOf(sentence, from) + sentence.length;
      var total = Duration.zero;
      for (; next < tags.length && tags[next].start < from; next++) {
        final InlineTag(:pause, :start) = tags[next];
        if (total + pause > maxSentencePause) {
          over.add(start);
        } else {
          total += pause;
        }
      }
    }
    start += paragraph.length;
  }
  return over;
}

/// Có đoạn nào đủ ngắn để là một câu mà nghỉ quá mức hay không. Bài bình thường
/// dừng ở đây, không phải tách câu.
bool _mayPauseTooLong(String text, List<InlineTag> tags) {
  // (khoảng nghỉ, số ký tự ít nhất đứng trước nó tính từ khoảng nghỉ trước).
  final window = Queue<(Duration, int)>();
  var total = Duration.zero;
  var letters = 0;
  var gap = 0;
  var end = 0;
  for (final tag in tags) {
    for (var i = end; i < tag.start; i++) {
      if (_isInk(text.codeUnitAt(i))) gap++;
    }
    end = tag.end;
    if (tag.pause == Duration.zero) {
      gap++;
      continue;
    }
    window.add((tag.pause, gap));
    total += tag.pause;
    letters += window.length == 1 ? 0 : gap;
    gap = 0;
    while (letters > maxSentenceLength) {
      total -= window.removeFirst().$1;
      letters -= window.first.$2;
    }
    if (total > maxSentencePause) return true;
  }
  return false;
}

/// Chắc chắn không phải khoảng trắng.
bool _isInk(int code) =>
    code > 0x20 && code < 0x7F ||
    code >= 0xC0 &&
        code != 0x1680 &&
        (code < 0x2000 || code > 0x206F) &&
        code != 0x3000 &&
        code != 0xFEFF;

/// Mọi tag trong [text] khi chưa xét giới hạn của cả câu, để tách câu dùng.
List<InlineTag> scanTags(String text) {
  if (!text.contains(_bracket)) return const [];
  final tags = <InlineTag>[];
  var from = 0;
  while (true) {
    final open = _nextOpener(text, from);
    if (open == null) return tags;
    final tag = _parse(text, open);
    tags.add(tag);
    from = tag.end;
  }
}

/// Số tag sai trong [text].
int countTagProblems(String text) =>
    parseTags(text).where((tag) => tag.problem != null).length;

/// [text] ở dạng dễ đọc cho transcript: `{spell:SMITH}` thành `S-M-I-T-H`,
/// `{digits:0912 345}` thành `0912 345`, `{say:read|red}` thành `read`, còn
/// `[pause 3]` bị bỏ cùng khoảng trắng thừa. Tag sai cú pháp giữ nguyên.
String transcriptText(String text) {
  final tags = [
    for (final tag in parseTags(text))
      if (tag.problem == null) tag,
  ];
  if (tags.isEmpty) return text;
  final out = StringBuffer();
  // Khoảng trắng chưa ghi: sau `[pause N]` phải gộp nó với khoảng trắng kế tiếp.
  var space = '';
  var isAfterPause = false;
  void write(String piece) {
    final body = piece.trim();
    if (body.isEmpty) {
      space = isAfterPause ? _moreLines(space, piece) : '$space$piece';
      return;
    }
    final start = piece.length - piece.trimLeft().length;
    final before = piece.substring(0, start);
    if (!isAfterPause) {
      out.write('$space$before');
    } else if (out.isNotEmpty) {
      final gap = _moreLines(space, before);
      if (gap.contains('\n') || !_closingMark.hasMatch(body)) {
        out.write(gap.isEmpty ? ' ' : gap);
      }
    }
    out.write(body);
    space = piece.substring(start + body.length);
    isAfterPause = false;
  }

  var end = 0;
  for (final tag in tags) {
    write(text.substring(end, tag.start));
    if (tag.kind == TagKind.pause) {
      isAfterPause = true;
    } else {
      write(tag.display);
    }
    end = tag.end;
  }
  write(text.substring(end));
  // Đoạn văn giữ dòng trống ở cuối để ghép lại được.
  if (!isAfterPause || out.isNotEmpty && space.contains('\n')) out.write(space);
  return out.toString();
}

/// Bản đọc của [text] có khác nhau giữa hai cách chọn hay không.
bool readsDifferently(String text, TagOptions a, TagOptions b) {
  if (a == b) return false;
  return parseTags(text).any(
    (tag) =>
        tag.problem == null &&
        switch (tag.kind) {
          TagKind.spell =>
            tag.spelling(a, Accent.us).map((u) => u.text).join(' ') !=
                tag.spelling(b, Accent.us).map((u) => u.text).join(' '),
          TagKind.digits => tag.digitWords(a) != tag.digitWords(b),
          TagKind.pause || TagKind.say => false,
        },
  );
}

final _bracket = RegExp(r'[\[{]');

// Không dùng `caseSensitive: false`: với Unicode nó nhận cả "ſ" là "s".
String _anyCase(String name) =>
    [for (final letter in name.split('')) '[$letter${letter.toUpperCase()}]']
        .join();

final _opener = RegExp(
  '\\[[^\\S\\r\\n]*(${_anyCase('pause')})(?![\\p{L}\\p{M}_])|'
  '\\{[^\\S\\r\\n]*(${['spell', 'digits', 'say'].map(_anyCase).join('|')})'
  '(?![\\p{L}\\p{M}\\p{N}_])',
  unicode: true,
);

/// Chỉ thử biểu thức ở chỗ có ngoặc: nhanh hơn hẳn với cả bài dài.
Match? _nextOpener(String text, int from) {
  for (var i = from; i < text.length; i++) {
    final code = text.codeUnitAt(i);
    if (code != 0x5B && code != 0x7B) continue;
    if (_opener.matchAsPrefix(text, i) case final match?) return match;
  }
  return null;
}

final _colon = RegExp(r'[^\S\r\n]*:');
final _lineEnd = RegExp(r'[\r\n]');
final _unclosedPause = RegExp(r'(?:[^\S\r\n]*\d[\d.,]*)?');
final _seconds = RegExp(r'^(\d+)(?:[.,](\d{1,3}))?$');
final _readable = RegExp(r'[\p{L}\p{N}]', unicode: true);
final _digit = RegExp(r'\d');
final _digitsContent = RegExp(r'^[\d\s().,/+–-]+$');
final _digitSeparators = RegExp(r'[^\d+]+');
final _endsWithZ = RegExp(r'\bZ$');
final _closingMark = RegExp(r'^[.,;:!?…)\]}”’»]');

InlineTag _parse(String text, Match open) {
  final kind = TagKind.values.byName((open[1] ?? open[2])!.toLowerCase());
  final close = _findClose(text, open.start);
  InlineTag wrong(TagProblem problem, int end) =>
      InlineTag._(kind, open.start, end, problem: problem);
  if (close == null) {
    return wrong(TagProblem.unclosed, _unclosedEnd(text, open, kind));
  }
  final end = close + 1;
  InlineTag bad(TagProblem problem) => wrong(problem, end);
  if (_opener.hasMatch(text.substring(open.end, close))) {
    return bad(TagProblem.nested);
  }
  if (end - open.start > maxTagLength) return bad(TagProblem.tooLong);
  if (kind == TagKind.pause) {
    final match = _seconds.firstMatch(text.substring(open.end, close).trim());
    if (match == null) return bad(TagProblem.pauseSeconds);
    final pause = Duration(
      // Số dài hơn bốn chữ số chắc chắn vượt mức, và `int.parse` có giới hạn.
      seconds: match[1]!.length > 4 ? 9999 : int.parse(match[1]!),
      milliseconds: int.parse((match[2] ?? '').padRight(3, '0')),
    );
    if (pause < minTagPause || pause > maxTagPause) {
      return bad(TagProblem.pauseRange);
    }
    return InlineTag._(kind, open.start, end, pause: pause);
  }
  final colon = _colon.matchAsPrefix(text, open.end);
  if (colon == null) return bad(TagProblem.missingColon);
  final content = text.substring(colon.end, close).trim();
  InlineTag tag(String display, [String? spoken]) => InlineTag._(
    kind,
    open.start,
    end,
    display: display,
    spoken: spoken ?? content,
  );
  if (content.isEmpty) return bad(TagProblem.empty);
  switch (kind) {
    case TagKind.spell:
      if (!_readable.hasMatch(content)) return bad(TagProblem.empty);
      if (_readable
          .allMatches(content)
          .any((m) => !_plain.hasMatch(foldMarks(m[0]!.toLowerCase())))) {
        return bad(TagProblem.spellLetters);
      }
      return tag(_spelled(content));
    case TagKind.digits:
      if (!_digitsContent.hasMatch(content)) return bad(TagProblem.digitsOnly);
      if (!_digit.hasMatch(content)) return bad(TagProblem.empty);
      return tag(content);
    case TagKind.say:
      final sides = content.split('|');
      if (sides.length != 2) return bad(TagProblem.sayBar);
      final [shown, spoken] = [for (final side in sides) side.trim()];
      if (shown.isEmpty || !_readable.hasMatch(spoken)) {
        return bad(TagProblem.empty);
      }
      return tag(shown, spoken);
    case TagKind.pause:
      throw StateError('đã xử lý ở trên');
  }
}

/// Ngoặc đóng của ngoặc mở ở [start], trên cùng một dòng.
int? _findClose(String text, int start) {
  final isSquare = text[start] == '[';
  final (open, close) = isSquare ? ('[', ']') : ('{', '}');
  var depth = 0;
  // Xa hơn thế này thì chắc chắn là quên đóng, và không phải quét cả bài.
  final limit = min(text.length, start + _searchLength);
  for (var i = start; i < limit; i++) {
    final char = text[i];
    if (char == '\n' || char == '\r') return null;
    if (char == open) depth++;
    if (char == close && --depth == 0) return i;
  }
  return null;
}

/// Phần bị coi là tag hỏng: `[pause 10`, hoặc tới tag kế tiếp hay hết dòng.
int _unclosedEnd(String text, Match open, TagKind kind) {
  if (kind == TagKind.pause) {
    return _unclosedPause.matchAsPrefix(text, open.end)!.end;
  }
  final rest = text.substring(
    open.end,
    min(text.length, open.end + _searchLength),
  );
  final end = min(
    _lineEnd.firstMatch(rest)?.start ?? rest.length,
    _opener.firstMatch(rest)?.start ?? rest.length,
  );
  return open.end + rest.substring(0, end).trimRight().length;
}

String _moreLines(String a, String b) =>
    '\n'.allMatches(b).length > '\n'.allMatches(a).length || a.isEmpty ? b : a;

// ---- Đánh vần

final _plain = RegExp(r'^[a-z0-9]+$');
final _unit = RegExp(r'\p{L}\p{M}*|\p{N}|\s+|[^\p{L}\p{N}\s]', unicode: true);

/// Giáo viên tự ngăn từng chữ: `S-M-I-T-H`, `S, M, I`, `U.S.A.`.
final _separated = RegExp(
  r'^[\p{L}\p{N}]\p{M}*(?:[\s,.–-]+[\p{L}\p{N}]\p{M}*)+\.?$',
  unicode: true,
);
final _separators = RegExp(r'[\s,.–-]+');
const _marks = {
  '-': 'hyphen', '–': 'hyphen', "'": 'apostrophe', '’': 'apostrophe', //
  '.': 'dot', '@': 'at', '_': 'underscore', '/': 'slash', '&': 'and',
  '+': 'plus', '#': 'hash',
};
const _digitNames = [
  'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', //
  'nine',
];

/// Các ký tự đọc được của [content], chia theo từ. Dấu không có tên đọc và dấu
/// chấm ở cuối từ thì bỏ.
List<List<String>> _spelledWords(String content) {
  final text = unorm.nfc(content);
  if (_separated.hasMatch(text)) {
    return [
      [
        for (final letter in text.split(_separators))
          if (letter.isNotEmpty) letter,
      ],
    ];
  }
  return [
    for (final word in text.split(RegExp(r'\s+')))
      if ([
            for (final m in _unit.allMatches(word))
              if (_readable.hasMatch(m[0]!) ||
                  _marks.containsKey(m[0]) &&
                      !(m[0] == '.' && m.end == word.length))
                m[0]!,
          ]
          case final units when units.isNotEmpty)
        units,
  ];
}

String _spelled(String content) => [
  for (final word in _spelledWords(content))
    word.join('-').replaceAll('---', ' - '),
].join(' ');

/// (bắt đầu từ mới, tiếng để đọc).
List<(bool, String)> _spelling(String content, TagOptions options) {
  final units = <(bool, String)>[];
  for (final word in _spelledWords(content)) {
    final letters = [
      for (final unit in word)
        // "æ" tách thành hai chữ.
        ..._readable.hasMatch(unit)
            ? foldMarks(unit.toLowerCase()).toUpperCase().split('')
            : [unit],
    ];
    final spoken = _units(
      letters,
      isDoubled: options.doubleLetters,
      zeroAsOh: options.zeroAsOh,
    );
    for (final (i, text) in spoken.indexed) {
      units.add((i == 0 && units.isNotEmpty, text));
    }
  }
  return units;
}

List<String> _units(
  List<String> characters, {
  required bool isDoubled,
  required bool zeroAsOh,
}) {
  final units = <String>[];
  for (var i = 0; i < characters.length; i++) {
    final char = characters[i];
    final name =
        _marks[char] ??
        switch (int.tryParse(char)) {
          null => char,
          0 when zeroAsOh => 'oh',
          final digit => _digitNames[digit],
        };
    if (isDoubled &&
        !_marks.containsKey(char) &&
        i + 1 < characters.length &&
        characters[i + 1] == char) {
      units.add('double $name');
      i++;
    } else {
      units.add(name);
    }
  }
  return units;
}
