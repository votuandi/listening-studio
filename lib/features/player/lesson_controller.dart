import 'dart:async';

import 'package:audio_mix/audio_mix.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/lesson_player.dart';
import '../../core/render/project_audio_store.dart';
import '../../data/providers.dart';
import '../../data/repositories/project_audio_repository.dart';
import '../editor/project_voices.dart';
import '../voices/voice_preview.dart';

/// Một bản bài nghe đã tạo. Mọi mốc thời gian lấy từ [timeline]. [position] là
/// chỗ đang nghe dở lúc bản này được mở.
typedef Lesson = ({
  String directory,
  String wavPath,
  Timeline timeline,
  Duration position,
});

/// Bài nghe của một bài soạn; null khi chưa tạo hoặc tệp đã mất. Có bản mới khi
/// bài được tạo lại.
final lessonProvider = StreamProvider.autoDispose.family<Lesson?, int>((
  ref,
  projectId,
) async* {
  final audios = ref.watch(projectAudioRepositoryProvider);
  final store = await ref.watch(projectAudioStoreProvider.future);
  yield* audios
      .watch(projectId)
      // Lưu chỗ nghe dở cũng đổi dòng này.
      .distinct((a, b) => a?.directory == b?.directory)
      .asyncMap((audio) async {
        if (audio == null) return null;
        final timeline = await store.readTimeline(audio.directory);
        if (timeline == null) return null;
        return (
          directory: audio.directory,
          wavPath: store.wavPath(audio.directory),
          timeline: timeline,
          position: Duration(milliseconds: audio.positionMs),
        );
      });
}, retry: (_, _) => null);

/// Số vạch sóng âm trên thanh tua.
const _peakCount = 56;

/// Độ lớn từng khúc của tệp WAV, để vẽ sóng âm.
final lessonPeaksProvider = FutureProvider.autoDispose
    .family<List<double>, String>(
      (ref, wavPath) => ProjectAudioStore.readPeaks(wavPath, _peakCount),
      retry: (_, _) => null,
    );

/// Trạng thái của trình phát, trừ vị trí vì nó đổi liên tục, xem
/// [LessonController.position].
typedef LessonState = ({
  bool isPlaying,

  /// Vị trí trong `timeline.sentences`, null trước câu đầu tiên.
  int? sentence,

  /// Lần phát của câu đó, từ 1.
  int? play,
  double speed,

  /// Lần bấm phát gần nhất không phát được.
  bool hasFailed,
});

/// Nghe một bài: nối [LessonPlayer] với timeline và nhớ chỗ nghe dở. Mở bài
/// khác thì trình phát chuyển sang bài đó, còn bài này dừng ở chỗ đang nghe.
class LessonController extends Notifier<LessonState> {
  LessonController(this.projectId);

  final int projectId;

  static const _saveInterval = Duration(seconds: 5);

  final _position = ValueNotifier(Duration.zero);
  ValueNotifier<Duration> get position => _position;

  late LessonPlayer _player;
  late ProjectAudioRepository _audios;
  Lesson? _lesson;

  /// Bài này trong [_player]; null khi chưa nạp, đã bị bài khác thay hoặc trình
  /// phát đã đóng.
  LessonTrack? _track;
  bool _isLoading = false;

  /// Chỗ giáo viên nhảy tới trong lúc trình phát còn đang nạp.
  Duration? _wanted;

  /// Đã rời màn, dù hiệu ứng đóng còn chạy: việc đang chờ không được phát nữa.
  bool _hasLeft = false;
  Duration? _saved;

  @override
  LessonState build() {
    _player = ref.watch(lessonPlayerProvider);
    _audios = ref.watch(projectAudioRepositoryProvider);
    final changes = _player.changes.listen(_follow);
    final failures = _player.failures.listen((_) {
      if (_track != null) _set(isPlaying: false, hasFailed: true);
    });
    final lifecycle = AppLifecycleListener(onHide: _save);
    ref
      // Giữ tên bài sẵn cho [play].
      ..listen(projectProvider(projectId), (_, _) {})
      ..listen(lessonProvider(projectId), (_, lesson) {
        if (lesson case AsyncData(:final value)) _open(value);
      })
      ..onDispose(() {
        unawaited(changes.cancel());
        unawaited(failures.cancel());
        leave();
        lifecycle.dispose();
      });
    return (
      isPlaying: false,
      sentence: null,
      play: null,
      speed: 1,
      hasFailed: false,
    );
  }

  Duration get _duration => _lesson?.timeline.duration ?? Duration.zero;

  /// Mở màn thì phát ngay từ chỗ đang nghe dở. App đang ở nền thì không tự kêu.
  Future<void> start() async {
    // Mở lại ngay khi màn cũ còn đang đóng thì vẫn là controller này.
    _hasLeft = false;
    // Câu nghe thử model còn đang đọc sẽ chen vào giữa bài.
    stopVoicePreview(ref.container);
    final Lesson? lesson;
    try {
      lesson = await ref.read(lessonProvider(projectId).future);
    } on Object {
      // Màn hình đã báo lỗi, hoặc đã đóng.
      return;
    }
    if (!ref.mounted || _hasLeft) return;
    _open(lesson);
    if (_isVisible) await play();
  }

  static bool get _isVisible =>
      switch (WidgetsBinding.instance.lifecycleState) {
        AppLifecycleState.hidden ||
        AppLifecycleState.paused ||
        AppLifecycleState.detached => false,
        _ => true,
      };

  /// Bài vừa được tạo lại thì bỏ bản cũ vì tệp của nó đã bị xoá.
  void _open(Lesson? lesson) {
    if (lesson?.directory == _lesson?.directory) return;
    _release();
    _lesson = lesson;
    final start = lesson?.position ?? Duration.zero;
    _saved = start;
    _show(start < _duration ? start : Duration.zero, isPlaying: false);
  }

  Future<void> play() async {
    final lesson = _lesson;
    if (lesson == null || _hasLeft) return;
    _set(hasFailed: false);
    try {
      if (_track == null) {
        final project = await ref.read(projectProvider(projectId).future);
        if (!ref.mounted || _hasLeft || lesson != _lesson) return;
        final track = _track = (
          path: lesson.wavPath,
          title: project?.title ?? '',
          duration: _duration,
        );
        await _load(track);
        // Rời màn hoặc mở bài khác trong lúc nạp.
        if (!ref.mounted || !_isLoaded) return;
      }
      await _player.play();
    } on Exception {
      if (!ref.mounted) return;
      _track = null;
      _set(isPlaying: false, hasFailed: true);
    }
  }

  /// Nạp [track] ở chỗ đang nghe, rồi áp dụng những gì giáo viên bấm trong lúc
  /// chờ.
  Future<void> _load(LessonTrack track) async {
    final position = _position.value;
    final speed = state.speed;
    _isLoading = true;
    try {
      try {
        await _player.load(
          track,
          position: position < _duration ? position : Duration.zero,
          speed: speed,
        );
      } finally {
        _isLoading = false;
      }
      if (!ref.mounted || !_isLoaded) return;
      if (state.speed != speed) await _player.setSpeed(state.speed);
      if (_wanted case final wanted?) await _player.seek(wanted);
    } finally {
      _wanted = null;
    }
  }

  bool get _isLoaded => _track != null && _player.playback.track == _track;

  Future<void> pause() async {
    if (_isLoaded) await _player.pause();
  }

  /// Nhảy tới [position]; đang dừng thì vẫn dừng.
  Future<void> seek(Duration position) async {
    if (_lesson == null) return;
    final target = position < Duration.zero
        ? Duration.zero
        : position > _duration
        ? _duration
        : position;
    _show(target, isPlaying: state.isPlaying);
    if (_isLoading) {
      _wanted = target;
    } else if (_isLoaded) {
      _wanted = null;
      await _player.seek(target);
    }
    if (ref.mounted && !state.isPlaying) _save();
  }

  Future<void> skip(Duration distance) => seek(_position.value + distance);

  /// Chỉ là tốc độ lúc nghe: không đổi tệp, không lưu lại.
  Future<void> setSpeed(double speed) async {
    _set(speed: speed);
    if (_isLoaded) await _player.setSpeed(speed);
  }

  /// Rời màn: dừng và nhớ chỗ đang nghe.
  void leave() {
    _hasLeft = true;
    _save();
    _release();
  }

  /// Bài khác đã thay thì không đụng tới nó.
  void _release() {
    final isMine = _isLoaded || _isLoading;
    _track = null;
    _wanted = null;
    if (isMine) unawaited(_player.stop());
  }

  void _follow(LessonPlayback event) {
    final track = _track;
    if (track == null) return;
    // Tin gửi trước lúc nhảy câu có thể tới sau, làm highlight nháy về chỗ cũ.
    // Chỉ dùng vị trí trong tin khi trình phát đã bỏ bài này.
    final now = _player.playback;
    final playback = now.track == track ? now : event;
    if (playback.track != track) {
      if (_isLoading) return;
      _track = null;
      _set(isPlaying: false);
      return _save();
    }
    // Trình phát chưa tới chỗ vừa nhảy lúc nạp: đừng nháy về chỗ cũ.
    if (_wanted != null) return;
    final wasPlaying = state.isPlaying;
    _show(
      playback.isFinished ? _duration : playback.position,
      isPlaying: playback.isPlaying,
    );
    final saved = _saved ?? Duration.zero;
    if (wasPlaying != playback.isPlaying ||
        (_position.value - saved).abs() >= _saveInterval) {
      _save();
    }
  }

  void _show(Duration position, {required bool isPlaying}) {
    _position.value = position;
    _set(
      isPlaying: isPlaying,
      sentence: () => _lesson?.timeline.sentenceAt(position),
    );
  }

  void _set({
    bool? isPlaying,
    int? Function()? sentence,
    double? speed,
    bool? hasFailed,
  }) {
    final index = sentence == null ? state.sentence : sentence();
    state = (
      isPlaying: isPlaying ?? state.isPlaying,
      sentence: index,
      play: index == null ? null : _lesson?.timeline.sentences[index].play,
      speed: speed ?? state.speed,
      hasFailed: hasFailed ?? state.hasFailed,
    );
  }

  /// Nghe hết bài thì lần sau nghe từ đầu.
  void _save() {
    final lesson = _lesson;
    if (lesson == null) return;
    final position = _position.value < _duration
        ? _position.value
        : Duration.zero;
    if (position == _saved) return;
    _saved = position;
    _audios
        .savePosition(
          projectId,
          directory: lesson.directory,
          position: position,
        )
        .ignore();
  }
}

final lessonControllerProvider = NotifierProvider.autoDispose
    .family<LessonController, LessonState, int>(LessonController.new);
