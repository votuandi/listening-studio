import 'project.dart';

/// Gói giọng đọc tải về máy. Dung lượng là số làm tròn để hiển thị; US-07 lấy
/// số chính xác từ `manifest.json`.
enum VoicePack {
  /// Kokoro-82M int8.
  standard(
    sizeMb: 90,
    voiceCount: 28,
    accents: [Accent.us, Accent.uk],
    sampleAsset: 'assets/samples/standard.m4a',
  ),

  /// Kitten TTS nano, cho máy yếu.
  light(
    sizeMb: 25,
    voiceCount: 8,
    accents: [Accent.us],
    sampleAsset: 'assets/samples/light.m4a',
  );

  const VoicePack({
    required this.sizeMb,
    required this.voiceCount,
    required this.accents,
    required this.sampleAsset,
  });

  final int sizeMb;
  final int voiceCount;
  final List<Accent> accents;
  final String sampleAsset;
}

/// Ngưỡng tạm theo US-01, chỉnh lại sau khi đo trên máy thật (Gate 1).
const _standardPackMinRamGb = 4;

/// Gói nên dùng cho máy có [ramMb], hoặc `null` khi không cần gợi ý.
///
/// Hệ điều hành báo ít hơn RAM ghi trên hộp vì nhân giữ lại một phần (máy 4 GB
/// thường báo 3,6–3,8 GB), nên làm tròn lên trước khi so.
VoicePack? recommendedVoicePack(int? ramMb) {
  if (ramMb == null || ramMb <= 0) return null;
  return (ramMb / 1024).ceil() < _standardPackMinRamGb ? VoicePack.light : null;
}
