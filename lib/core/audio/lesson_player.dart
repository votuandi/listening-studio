import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../l10n/generated/app_localizations.dart';
import 'playback_turn.dart';

/// Bài đang nằm trong trình phát. [title] hiện ở màn hình khoá; không đưa nội
/// dung bài vào đây.
typedef LessonTrack = ({String path, String title, Duration duration});

/// Tình trạng phát tại một thời điểm.
typedef LessonPlayback = ({
  /// Null khi chưa nạp bài nào, hoặc trình phát đã bị đóng từ thông báo.
  LessonTrack? track,

  /// False khi đang dừng hoặc đã hết bài.
  bool isPlaying,

  /// Đã phát tới cuối; phát tiếp là phát lại từ đầu.
  bool isFinished,
  Duration position,
});

/// Phát một bài nghe từ tệp, kể cả khi app ở nền hoặc màn hình khoá.
abstract interface class LessonPlayer {
  LessonPlayback get playback;

  /// Báo mỗi khi [playback] đổi; đang phát thì cách nhau 50 mili giây để
  /// highlight kịp câu mới.
  Stream<LessonPlayback> get changes;

  /// Trình phát hỏng giữa chừng, ví dụ tệp vừa mất.
  Stream<void> get failures;

  /// Thay bài đang có bằng [track], dừng sẵn ở [position] với tốc độ nghe
  /// [speed]. Ném [Exception] khi không mở được tệp.
  Future<void> load(
    LessonTrack track, {
    Duration position = Duration.zero,
    double speed = 1,
  });

  /// Phát tiếp, hoặc từ đầu khi đã hết bài. Không làm gì khi chưa nạp bài, hoặc
  /// khi đang có cuộc gọi.
  Future<void> play();
  Future<void> pause();

  /// Vị trí ngoài bài thì lấy đầu hoặc cuối bài.
  Future<void> seek(Duration position);
  Future<void> setSpeed(double speed);

  /// Bỏ bài đang có và gỡ điều khiển khỏi màn hình khoá.
  Future<void> stop();
}

/// Bước tua của trình phát và của màn hình khoá.
const lessonSkip = Duration(seconds: 5);

/// `audio_service` chỉ cho đăng ký một lần trong một tiến trình, nên trình phát
/// này sống suốt tiến trình. Không dùng `just_audio_background` vì gói đó chỉ
/// cho phép một `AudioPlayer`, còn app có thêm hai trình phát để nghe thử.
class BackgroundLessonPlayer extends BaseAudioHandler implements LessonPlayer {
  BackgroundLessonPlayer._()
    : _player = AudioPlayer(handleInterruptions: false) {
    _listen();
    unawaited(_followSession());
    // Hỏng thì vẫn nghe được khi app đang mở, chỉ không có màn hình khoá.
    AudioService.init(
      builder: () => this,
      config: AudioServiceConfig(
        androidNotificationChannelId: 'lesson_playback',
        androidNotificationChannelName: _l10n.playerNotificationChannel,
        androidNotificationIcon: 'drawable/ic_notification',
        androidResumeOnClick: false,
        fastForwardInterval: lessonSkip,
        rewindInterval: lessonSkip,
      ),
    ).then<void>(
      (_) {},
      onError: (Object error) {
        debugPrint('lesson player: no media session (${error.runtimeType})');
      },
    );
  }

  /// Không nối với hệ điều hành.
  @visibleForTesting
  BackgroundLessonPlayer.test(this._player) {
    _listen();
  }

  void _listen() {
    _player
      ..playerEventStream.listen(
        (_) => _update(),
        onError: (Object _) => _fail(),
      )
      ..errorStream.listen((_) => _fail())
      ..processingStateStream.listen((state) {
        // `just_audio` vẫn coi là đang phát, nên tua lại sẽ tự kêu.
        if (state == ProcessingState.completed) unawaited(_player.pause());
      }, onError: (Object _) {});
  }

  static final instance = BackgroundLessonPlayer._();

  static const _tick = Duration(milliseconds: 50);

  final _l10n = lookupAppLocalizations(AppLocalizations.supportedLocales.first);
  final AudioPlayer _player;
  final _changes = StreamController<LessonPlayback>.broadcast();
  final _failures = StreamController<void>.broadcast();
  LessonTrack? _track;
  Timer? _ticker;

  /// Tăng mỗi lần nạp hoặc đóng, để tệp mở xong muộn không thành bài đang có.
  int _loads = 0;
  bool _isLoading = false;

  /// Chỗ đang nhảy tới; null khi đã tới. Trong lúc đó trình phát còn báo lẫn vị
  /// trí của lần nhảy trước, làm highlight nháy khi bấm nhanh nhiều câu.
  Duration? _target;

  /// Cuộc gọi, app khác phát hay rút tai nghe thì dừng. Không tự phát tiếp: lúc
  /// đó giáo viên có thể đang nói chuyện với lớp.
  Future<void> _followSession() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());
    session.becomingNoisyEventStream.listen((_) => pause());
    session.interruptionEventStream.listen((event) {
      if (event.begin) unawaited(pause());
    });
  }

  @override
  LessonPlayback get playback {
    final isFinished =
        !_isLoading && _player.processingState == ProcessingState.completed;
    return (
      track: _track,
      isPlaying: _track != null && _player.playing && !isFinished,
      isFinished: _track != null && isFinished,
      position: _target ?? _player.position,
    );
  }

  @override
  Stream<LessonPlayback> get changes => _changes.stream;

  @override
  Stream<void> get failures => _failures.stream;

  void _update() {
    if (_isLoading) return;
    final now = playback;
    _changes.add(now);
    if (!now.isPlaying) {
      _ticker?.cancel();
      _ticker = null;
    } else {
      _ticker ??= Timer.periodic(_tick, (_) => _changes.add(playback));
    }
    if (now.track == null) return;
    playbackState.add(
      PlaybackState(
        controls: [
          _control(MediaAction.rewind, 'fast_rewind', _l10n.playerBack),
          if (now.isPlaying)
            _control(MediaAction.pause, 'pause', _l10n.playerPause)
          else
            _control(MediaAction.play, 'play_arrow', _l10n.playerPlay),
          _control(
            MediaAction.fastForward,
            'fast_forward',
            _l10n.playerForward,
          ),
        ],
        androidCompactActionIndices: const [0, 1, 2],
        systemActions: const {MediaAction.seek},
        processingState: switch (_player.processingState) {
          ProcessingState.idle ||
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: now.isPlaying,
        updatePosition: now.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
      ),
    );
  }

  static MediaControl _control(MediaAction action, String icon, String label) =>
      MediaControl(
        androidIcon: 'drawable/audio_service_$icon',
        label: label,
        action: action,
      );

  void _fail() {
    if (_track == null || _isLoading) return;
    _failures.add(null);
    unawaited(stop());
  }

  @override
  Future<void> load(
    LessonTrack track, {
    Duration position = Duration.zero,
    double speed = 1,
  }) async {
    final load = ++_loads;
    // Báo vị trí cuối cùng của bài cũ trước khi bỏ nó.
    if (_track != null) _changes.add(playback);
    _isLoading = true;
    _track = null;
    _target = null;
    try {
      await _player.pause();
      await _player.setSpeed(speed);
      await _player.setFilePath(track.path, initialPosition: position);
    } on Exception {
      // Bài khác đã được nạp thay thì lỗi này là do chính nó ngắt.
      if (load != _loads) return;
      _isLoading = false;
      await stop();
      rethrow;
    }
    if (load != _loads) return;
    _track = track;
    _isLoading = false;
    mediaItem.add(
      MediaItem(id: 'lesson', title: track.title, duration: track.duration),
    );
    _update();
  }

  @override
  Future<void> play() async {
    if (_track == null) return;
    await playbackTurn.take(pause);
    if (_player.processingState == ProcessingState.completed) {
      await _player.seek(Duration.zero);
    }
    // Chỉ hoàn tất khi dừng hoặc hết bài.
    unawaited(_player.play().catchError((Object _) => _fail()));
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) async {
    final duration = _track?.duration;
    if (duration == null) return;
    final target = _target = position < Duration.zero
        ? Duration.zero
        : position > duration
        ? duration
        : position;
    try {
      await _player.seek(target);
    } finally {
      if (identical(target, _target)) {
        _target = null;
        _update();
      }
    }
  }

  @override
  Future<void> rewind() => seek(playback.position - lessonSkip);

  @override
  Future<void> fastForward() => seek(playback.position + lessonSkip);

  @override
  Future<void> setSpeed(double speed) async {
    if (!playback.isPlaying) return _player.setSpeed(speed);
    // Phần đã nằm trong bộ đệm của loa vẫn kêu theo tốc độ cũ, còn vị trí thì
    // tính ngay theo tốc độ mới: đo được lệch tới 250 ms cho đến hết bài. Nhảy
    // lại đúng chỗ đang nghe để bỏ phần đệm đó.
    final position = playback.position;
    await _player.setSpeed(speed);
    await seek(position);
  }

  @override
  Future<void> stop() async {
    _loads++;
    _isLoading = false;
    // Báo vị trí cuối cùng trước khi bỏ bài.
    if (_track != null) _changes.add(playback);
    _track = null;
    _target = null;
    _update();
    // Gỡ thông báo và dừng dịch vụ nền.
    playbackState.add(PlaybackState());
    // Trả bộ giải mã.
    await _player.stop();
  }

  /// Vuốt app khỏi màn đa nhiệm thì dừng, như việc tạo bài.
  @override
  Future<void> onTaskRemoved() => stop();
}

final lessonPlayerProvider = Provider<LessonPlayer>((ref) {
  final player = BackgroundLessonPlayer.instance;
  ref.onDispose(player.stop);
  return player;
});
