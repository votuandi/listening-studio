import 'project.dart';

/// Tình trạng file âm thanh của một bài.
enum AudioStatus {
  notCreated,
  ready,

  /// Chỉ khoảng nghỉ hoặc cấu trúc đã đổi: ghép lại là xong, không phải đọc câu
  /// nào.
  needsMix,

  /// Có câu phải đọc lại.
  stale,
}

/// Tình trạng của một bài đã tạo bằng [modelId]. [activeModelId] là model đang
/// dùng để đọc, null khi máy không có gói nào. [readingChanged] là
/// có câu nghe khác đi vì đổi tốc độ, cách đọc tag hoặc câu dẫn. [isStale],
/// [readingChanged] và [layoutChanged] so với lần tạo gần nhất.
AudioStatus audioStatusOf({
  required bool isStale,
  required String modelId,
  required String? activeModelId,
  bool readingChanged = false,
  bool layoutChanged = false,
}) => isStale || readingChanged || (activeModelId ?? modelId) != modelId
    ? AudioStatus.stale
    : layoutChanged
    ? AudioStatus.needsMix
    : AudioStatus.ready;

/// Một bài kèm các số liệu hiện trên thẻ ở Thư viện.
class ProjectSummary {
  const ProjectSummary({
    required this.project,
    required this.characterCount,
    required this.wordCount,
    this.estimatedDuration = Duration.zero,
    this.audioStatus = AudioStatus.notCreated,
  });

  final Project project;
  final int characterCount;
  final int wordCount;

  final Duration estimatedDuration;
  final AudioStatus audioStatus;
}
