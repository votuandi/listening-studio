import 'package:text_prep/text_prep.dart' show ReadingDictionary;

import 'lesson_settings.dart';
import 'voice_pack.dart';

/// Một lượt thoại hoặc một đoạn cần đọc. [text] là chữ gốc; [voiceId] là giọng
/// thật sự đọc với gói của bài, null khi người đọc chưa có giọng; [speed] là
/// tốc độ của người đọc, xem [normalSpeed].
typedef RenderLine = ({
  int segmentId,
  int? characterId,
  String text,
  String? voiceId,
  int speed,
});

/// Bản chụp mọi thứ quyết định âm thanh của một bài, lấy trong một lần đọc DB.
/// Giáo viên sửa bài trong lúc tạo thì bản chụp không đổi theo.
class RenderScript {
  const RenderScript({
    required this.projectId,
    required this.title,
    required this.pack,
    required this.settings,
    required this.lines,
    this.dictionary = ReadingDictionary.empty,
  });

  final int projectId;
  final String title;
  final VoicePack pack;

  /// Bản chốt, xem [LessonSettings.resolve]. Có đủ câu dẫn và giọng đọc chúng.
  final LessonSettings settings;
  final List<RenderLine> lines;

  /// Từ điển phát âm của giáo viên.
  final ReadingDictionary dictionary;
}
