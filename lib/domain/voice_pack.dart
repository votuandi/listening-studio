import 'project.dart';

/// 1 MB theo cách cửa hàng ứng dụng và hệ điều hành ghi dung lượng.
const bytesPerMb = 1000 * 1000;

/// Gói giọng đọc tải về máy. Dung lượng và số giọng ở đây chỉ để hiển thị khi
/// chưa đọc được `manifest.json`.
enum VoicePack {
  /// Kokoro-82M int8.
  standard(
    modelId: 'kokoro-82m-int8',
    sizeMb: 90,
    voiceCount: 10,
    accents: [Accent.us, Accent.uk],
    sampleAsset: 'assets/samples/standard.m4a',
  ),

  /// Kitten TTS nano, cho máy yếu.
  light(
    modelId: 'kitten-nano-int8',
    sizeMb: 25,
    voiceCount: 8,
    accents: [Accent.us],
    sampleAsset: 'assets/samples/light.m4a',
  );

  const VoicePack({
    required this.modelId,
    required this.sizeMb,
    required this.voiceCount,
    required this.accents,
    required this.sampleAsset,
  });

  /// `id` của model trong `manifest.json`.
  final String modelId;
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
