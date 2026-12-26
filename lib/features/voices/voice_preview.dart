import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/pcm_player.dart';
import '../../core/models/voice_pack_status.dart';
import '../../core/tts/spoken_sample.dart';
import '../../core/tts/tts_backend.dart';
import '../../core/tts/tts_engine.dart';
import '../../core/tts/tts_providers.dart';

/// Giọng đang nghe thử. [isPlaying] là `false` trong lúc model đang tạo câu;
/// [unknownWords] có khi bắt đầu phát.
typedef VoicePreviewState = ({
  String voiceId,
  bool isPlaying,
  List<String> unknownWords,
});

/// Nghe thử từng giọng, mỗi lúc chỉ một giọng. `null` khi im lặng.
class VoicePreview extends Notifier<VoicePreviewState?> {
  /// Tăng mỗi lần bấm, để kết quả của lần cũ đến muộn bị bỏ. Dùng chung cho cả
  /// app vì engine nhớ mã tác vụ đã huỷ.
  static int _lastTurn = 0;

  late TtsEngine _engine;
  late PcmPlayer _player;
  int? _turn;

  @override
  VoicePreviewState? build() {
    _engine = ref.watch(ttsEngineProvider);
    // Giữ trình phát sống từ lúc bấm nghe đến khi model đọc xong.
    _player = ref.watch(pcmPlayerProvider);
    final lifecycle = AppLifecycleListener(onHide: stop);
    // Giọng đang đọc không còn trong danh sách, có khi gói của nó sắp bị xoá.
    ref.listen(activeVoicePackProvider, (_, _) => stop());
    ref.onDispose(() {
      lifecycle.dispose();
      _cancel();
    });
    return null;
  }

  /// Đọc [text] bằng [voiceId], hoặc dừng nếu chính giọng đó đang đọc. Giọng
  /// khác đang đọc thì dừng ngay. Ném [TtsException] khi không tạo được câu,
  /// [Exception] khác khi không phát được.
  Future<void> toggle(String voiceId, String text) async {
    final stopping = state?.voiceId == voiceId;
    final stopped = stop();
    if (stopping) return stopped;

    final turn = _turn = ++_lastTurn;
    state = (voiceId: voiceId, isPlaying: false, unknownWords: const []);
    try {
      await stopped;
      if (!_isCurrent(turn)) return;
      final audio = await _engine.synthesize(
        spokenSample(text),
        voiceId: voiceId,
        jobId: _job(turn),
        priority: TtsPriority.preview,
      );
      if (!_isCurrent(turn)) return;
      state = (
        voiceId: voiceId,
        isPlaying: true,
        unknownWords: audio.unknownWords,
      );
      await _player.play(audio);
    } on Exception {
      // Lỗi của lần bấm đã bị thay thế là do chính app ngắt nó.
      if (_isCurrent(turn)) rethrow;
    } finally {
      if (_isCurrent(turn)) {
        _turn = null;
        state = null;
      }
    }
  }

  Future<void> stop() async {
    if (_turn == null) return;
    _cancel();
    state = null;
    await _player.stop();
  }

  void _cancel() {
    if (_turn case final turn?) _engine.cancel(_job(turn));
    _turn = null;
  }

  bool _isCurrent(int turn) => ref.mounted && _turn == turn;

  static String _job(int turn) => 'voice-preview-$turn';
}

final voicePreviewProvider =
    NotifierProvider.autoDispose<VoicePreview, VoicePreviewState?>(
      VoicePreview.new,
    );
