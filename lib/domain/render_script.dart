import 'voice_pack.dart';

/// Một lượt thoại hoặc một đoạn cần đọc. [text] là chữ gốc; [voiceId] là giọng
/// thật sự đọc với gói của bài, null khi người đọc chưa có giọng.
typedef RenderLine = ({
  int segmentId,
  int? characterId,
  String text,
  String? voiceId,
});

/// Bản chụp mọi thứ quyết định âm thanh của một bài, lấy trong một lần đọc DB.
/// Giáo viên sửa bài trong lúc tạo thì bản chụp không đổi theo.
class RenderScript {
  const RenderScript({
    required this.projectId,
    required this.title,
    required this.pack,
    required this.lines,
  });

  final int projectId;
  final String title;
  final VoicePack pack;
  final List<RenderLine> lines;
}
