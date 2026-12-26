/// Một lượt thoại, hoặc một đoạn của bài đọc.
class Segment {
  const Segment({
    required this.id,
    required this.projectId,
    required this.characterId,
    required this.content,
    required this.order,
    required this.paragraphIndex,
    this.audioStale = false,
    this.renderedSpeed,
    this.dictionaryStale = false,
  });

  final int id;
  final int projectId;

  /// Null với đoạn văn.
  final int? characterId;

  /// Văn bản gốc người dùng nhập, chưa qua TextPrep. Đoạn của bài đọc giữ cả
  /// dòng trống ngăn cách ở cuối.
  final String content;
  final int order;
  final int paragraphIndex;

  /// Chữ, người nói hoặc giọng đã đổi từ lần tạo âm thanh gần nhất. Chỉ có
  /// nghĩa khi bài đã có âm thanh.
  final bool audioStale;

  /// Tốc độ của lần tạo âm thanh gần nhất, null khi chưa tạo lần nào.
  final int? renderedSpeed;

  /// Từ điển phát âm bây giờ đọc lượt này khác với lần tạo âm thanh gần nhất.
  /// Đổi từ điển về như cũ thì lại là false.
  final bool dictionaryStale;

  /// Phải đọc lại nếu người nói có tốc độ [speed]. Chỉ có nghĩa khi bài đã có âm
  /// thanh. Đổi tốc độ rồi đổi về như cũ thì không phải đọc lại.
  bool needsReading(int speed) =>
      audioStale || dictionaryStale || hasOtherSpeed(speed);
  bool hasOtherSpeed(int speed) => (renderedSpeed ?? speed) != speed;

  /// [characterId] là hàm để phân biệt "giữ nguyên" với "bỏ nhân vật".
  Segment copyWith({
    int? Function()? characterId,
    String? content,
    int? order,
    int? paragraphIndex,
    bool? audioStale,
  }) => Segment(
    id: id,
    projectId: projectId,
    characterId: characterId == null ? this.characterId : characterId(),
    content: content ?? this.content,
    order: order ?? this.order,
    paragraphIndex: paragraphIndex ?? this.paragraphIndex,
    audioStale: audioStale ?? this.audioStale,
    renderedSpeed: renderedSpeed,
    dictionaryStale: dictionaryStale,
  );

  Object get _fields => (
    id,
    projectId,
    characterId,
    content,
    order,
    paragraphIndex,
    audioStale,
    renderedSpeed,
    dictionaryStale,
  );

  @override
  bool operator ==(Object other) =>
      other is Segment && other._fields == _fields;

  @override
  int get hashCode => _fields.hashCode;
}
