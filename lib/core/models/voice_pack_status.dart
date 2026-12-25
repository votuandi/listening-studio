import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/voice_pack.dart';
import 'model_manifest.dart';

/// Tình trạng gói giọng trên máy.
sealed class VoicePackStatus {
  const VoicePackStatus();

  /// Gói đang được yêu cầu tải, kể cả khi đang chờ hoặc bị lỗi.
  VoicePack? get requested => switch (this) {
    VoicePackQueued(:final pack) ||
    VoicePackDownloading(:final pack) ||
    VoicePackPaused(:final pack) ||
    VoicePackInstalling(:final pack) ||
    VoicePackFailed(:final pack) => pack,
    VoicePackMissing() || VoicePackReady() => null,
  };
}

/// Chưa có gói nào và chưa yêu cầu tải.
class VoicePackMissing extends VoicePackStatus {
  const VoicePackMissing();
}

/// Mạng đang thiếu để tải.
enum DownloadWait {
  network,

  /// Có dữ liệu di động nhưng giáo viên chưa đồng ý dùng để tải.
  wifi,
}

/// Giáo viên đã chọn tải nhưng chưa nhận được dữ liệu nào.
class VoicePackQueued extends VoicePackStatus {
  const VoicePackQueued(this.pack, {this.wait});

  final VoicePack pack;
  final DownloadWait? wait;
}

class VoicePackDownloading extends VoicePackStatus {
  const VoicePackDownloading(
    this.pack,
    this.progress, {
    this.totalBytes,
    this.timeRemaining,
  });

  final VoicePack pack;

  /// Từ 0 đến 1.
  final double progress;
  final int? totalBytes;
  final Duration? timeRemaining;
}

/// Đang tải dở. Phần đã tải được giữ lại.
class VoicePackPaused extends VoicePackStatus {
  const VoicePackPaused(this.pack, this.progress, {this.wait, this.totalBytes});

  final VoicePack pack;
  final double progress;

  /// `null` khi giáo viên tự bấm tạm dừng; còn lại thì tự tải tiếp khi có mạng.
  final DownloadWait? wait;
  final int? totalBytes;
}

/// Đã tải đủ, đang kiểm SHA256 và giải nén.
class VoicePackInstalling extends VoicePackStatus {
  const VoicePackInstalling(this.pack);

  final VoicePack pack;
}

enum VoicePackError {
  /// Sai SHA256; tệp đã bị xoá.
  corrupted,
  notEnoughSpace,

  /// Không kết nối được, hoặc máy chủ không có gói.
  connection,

  /// Bản app này còn địa chỉ manifest giữ chỗ hoặc không phải https.
  notConfigured,
  installFailed,
}

class VoicePackFailed extends VoicePackStatus {
  const VoicePackFailed(this.pack, this.error, {this.missingMb});

  final VoicePack pack;
  final VoicePackError error;

  /// Số MB cần dọn thêm, chỉ có khi thiếu chỗ và đo được.
  final int? missingMb;
}

/// Có ít nhất một gói dùng được.
class VoicePackReady extends VoicePackStatus {
  const VoicePackReady({this.voiceCount = 0});

  final int voiceCount;
}

/// Trình tải gói giọng. Mỗi lúc chỉ tải một gói.
abstract interface class VoicePackDownloads {
  VoicePackStatus get status;

  /// Mọi thay đổi của [status]; nhiều nơi nghe cùng lúc được.
  Stream<VoicePackStatus> get changes;

  /// Các gói dùng được trên máy, kể cả khi đang tải gói khác.
  Set<VoicePack> get installed;

  /// Gói dùng để đọc, `null` khi chưa có gói nào. Luôn là một gói đã cài.
  VoicePack? get defaultPack;

  /// Bản đang cài của [pack], `null` khi chưa cài.
  ModelPackage? installedPackage(VoicePack pack);

  /// Số byte mỗi gói đã cài đang chiếm, đo từ đĩa.
  Future<Map<VoicePack, int>> sizes();

  /// Bỏ qua khi [pack] chưa cài.
  Future<void> setDefault(VoicePack pack);

  /// Xoá [pack] và bỏ lần tải của chính nó nếu có. Xoá gói mặc định thì gói còn
  /// lại thành mặc định. Ném [FileSystemException] khi không xoá được.
  Future<void> remove(VoicePack pack);

  /// Được gọi khi một gói đã rời [installed] và sắp bị xoá tệp; việc xoá đợi nó
  /// xong.
  set releaseModel(Future<void> Function()? release);

  /// Tải [pack], thay gói đang tải nếu khác. [allowMobile] là `false` thì chỉ
  /// tải qua Wi-Fi, dù lúc bấm đang dùng mạng nào.
  Future<void> request(VoicePack pack, {required bool allowMobile});

  /// Bỏ yêu cầu; gói đang nhận dữ liệu hoặc đang cài thì giữ nguyên.
  Future<void> cancelRequest();
  Future<void> pause();
  Future<void> resume();
  Future<void> retry();
}

/// `main` mở trình tải xong rồi mới mở app, vì màn đầu tiên phụ thuộc việc máy
/// đã có giọng hay chưa.
final voicePackDownloadsProvider = Provider<VoicePackDownloads>(
  (ref) => throw UnimplementedError(),
);

/// Tình trạng gói giọng cho màn hình.
class VoicePackController extends Notifier<VoicePackStatus> {
  @override
  VoicePackStatus build() {
    final downloads = ref.watch(voicePackDownloadsProvider);
    final subscription = downloads.changes.listen((status) => state = status);
    ref.onDispose(subscription.cancel);
    return downloads.status;
  }

  // Gói đã cài và gói mặc định có thể đổi mà status vẫn như cũ.
  @override
  bool updateShouldNotify(VoicePackStatus previous, VoicePackStatus next) =>
      true;
}

final voicePackStatusProvider =
    NotifierProvider<VoicePackController, VoicePackStatus>(
      VoicePackController.new,
    );

/// Gói mặc định, dùng để đọc; `null` khi máy chưa có gói nào.
final activeVoicePackProvider = Provider<VoicePack?>((ref) {
  ref.watch(voicePackStatusProvider);
  return ref.watch(voicePackDownloadsProvider).defaultPack;
});
