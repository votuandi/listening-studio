import 'project.dart';

/// Tình trạng file âm thanh của một bài.
enum AudioStatus { notCreated, ready, stale }

/// Tình trạng của một bài đã tạo bằng [modelId]. [activeModelId] là model đang
/// dùng để đọc, null khi máy không có gói nào.
AudioStatus audioStatusOf({
  required bool isStale,
  required String modelId,
  required String? activeModelId,
}) => isStale || (activeModelId ?? modelId) != modelId
    ? AudioStatus.stale
    : AudioStatus.ready;

/// Một bài kèm các số liệu hiện trên thẻ ở Thư viện.
class ProjectSummary {
  const ProjectSummary({
    required this.project,
    required this.characterCount,
    required this.wordCount,
    this.audioStatus = AudioStatus.notCreated,
  });

  final Project project;
  final int characterCount;
  final int wordCount;

  final AudioStatus audioStatus;

  Duration get estimatedDuration => estimateDuration(wordCount);
}

const _wordsPerMinute = 150;

/// Thời lượng đọc ước tính ở tốc độ 1×.
Duration estimateDuration(int wordCount) => Duration(
  milliseconds: wordCount * Duration.millisecondsPerMinute ~/ _wordsPerMinute,
);

final _whitespace = RegExp(r'\s');

/// Số từ cách nhau bởi khoảng trắng.
int countWords(String text) {
  var count = 0;
  var inWord = false;
  for (var i = 0; i < text.length; i++) {
    final code = text.codeUnitAt(i);
    // Ngoài ASCII mới cần regex: nhanh hơn hẳn với cả thư viện.
    final isSpace = code < 128
        ? code == 32 || (code >= 9 && code <= 13)
        : _whitespace.hasMatch(text[i]);
    if (!isSpace && !inWord) count++;
    inWord = !isSpace;
  }
  return count;
}
