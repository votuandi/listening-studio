import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/render_script.dart';
import '../audio/sentence_audio.dart';
import '../models/voice_pack_status.dart';
import '../tts/tts_providers.dart';
import 'lesson_renderer.dart';
import 'project_audio_store.dart';
import 'render_service.dart';

/// Tình trạng tạo của một bài.
sealed class RenderStatus {
  const RenderStatus();
}

/// Đang chờ bài khác tạo xong.
class RenderWaiting extends RenderStatus {
  const RenderWaiting();
}

class RenderRunning extends RenderStatus {
  const RenderRunning(this.progress);

  final RenderProgress progress;
}

/// Vừa tạo xong trong lần mở app này.
class RenderDone extends RenderStatus {
  const RenderDone(this.title);

  final String title;
}

class RenderFailed extends RenderStatus {
  const RenderFailed(this.title, this.error);

  /// Null khi chưa đọc được bài.
  final String? title;
  final RenderException error;
}

/// Một lần tạo bài.
class _Job {
  _Job(this.projectId) : control = RenderControl('render-${++_lastJob}');

  /// Dùng chung cho cả app vì engine nhớ mã tác vụ đã huỷ.
  static int _lastJob = 0;

  final int projectId;
  final RenderControl control;

  /// Null khi chưa đọc xong bài.
  RenderScript? script;

  /// Bị huỷ để tạo lại ngay với nội dung mới.
  bool isRestarting = false;
}

/// Hàng đợi tạo bài: mỗi lúc một bài, các bài khác chờ theo thứ tự bấm. Trạng
/// thái theo id bài chỉ nằm trong bộ nhớ, nên app bị tắt giữa chừng thì lần mở
/// sau không có bài nào kẹt ở "đang tạo".
class RenderQueue extends Notifier<Map<int, RenderStatus>> {
  /// Android bỏ bớt thông báo khi cập nhật quá dày.
  static const _noticeInterval = Duration(milliseconds: 500);

  late RenderService _service;
  final _waiting = <_Job>[];
  _Job? _current;
  bool _isRunning = false;
  Stopwatch? _sinceNotice;

  @override
  Map<int, RenderStatus> build() {
    _service = ref.watch(renderServiceProvider)
      ..onExpire = () {
        if (!_isVisible) _current?.control.pause();
      };
    final lifecycle = AppLifecycleListener(onShow: _onShow);
    ref.onDispose(() {
      lifecycle.dispose();
      _service.onExpire = null;
      _waiting.clear();
      if (_current case final job?) _cancel(job);
    });
    return const {};
  }

  /// Tạo bài, hoặc xếp hàng nếu đang tạo bài khác. Bài đang tạo mà đã bị sửa
  /// thì tạo lại từ đầu với nội dung mới; phần không đổi lấy từ cache.
  void start(int projectId) {
    switch (state[projectId]) {
      case RenderWaiting():
        return;
      case RenderRunning():
        unawaited(_restartIfChanged(_current!));
      case RenderDone() || RenderFailed() || null:
        _waiting.add(_Job(projectId));
        _set(projectId, const RenderWaiting());
        if (!_isRunning) unawaited(_run());
    }
  }

  /// Dừng hoặc bỏ khỏi hàng đợi. Các câu đã đọc vẫn nằm trong cache, kể cả câu
  /// model đang đọc dở.
  void cancel(int projectId) {
    if (state[projectId] is! RenderWaiting &&
        state[projectId] is! RenderRunning) {
      return;
    }
    _waiting.removeWhere((job) => job.projectId == projectId);
    if (_current case final job? when job.projectId == projectId) {
      job.isRestarting = false;
      _cancel(job);
    }
    _set(projectId, null);
  }

  void _cancel(_Job job) {
    job.control.cancel();
    ref.read(ttsEngineProvider).cancel(job.control.jobId);
  }

  Future<void> _restartIfChanged(_Job job) async {
    final script = job.script;
    if (script == null) return;
    final isCurrent =
        script.pack == (ref.read(activeVoicePackProvider) ?? script.pack) &&
        await ref.read(projectAudioRepositoryProvider).isCurrent(script);
    if (isCurrent || !ref.mounted || job != _current) return;
    if (job.control.isCancelled) return;
    job.isRestarting = true;
    _cancel(job);
  }

  Future<void> _run() async {
    _isRunning = true;
    // Để `start` trả về trước khi trạng thái đổi tiếp.
    await null;
    while (ref.mounted && _waiting.isNotEmpty) {
      var job = _current = _waiting.removeAt(0);
      while (true) {
        final status = await _render(job);
        if (!ref.mounted) return;
        if (job.isRestarting) {
          job = _current = _Job(job.projectId);
          continue;
        }
        // Đã huỷ thì trạng thái đã được bỏ, và có thể bài đã xếp hàng lại.
        if (!job.control.isCancelled) {
          _set(job.projectId, status);
          _announce(job.projectId, status);
        }
        break;
      }
      _current = null;
    }
    _isRunning = false;
    if (ref.mounted) await _service.stop();
  }

  /// Null khi bài không còn.
  Future<RenderStatus?> _render(_Job job) async {
    final id = job.projectId;
    _set(id, const RenderRunning(RenderProgress()));
    try {
      final audios = ref.read(projectAudioRepositoryProvider);
      final pack =
          ref.read(activeVoicePackProvider) ?? await audios.findPackForMix(id);
      if (!ref.mounted) return null;
      if (pack == null) throw const RenderNoVoiceException();
      final script = job.script = await audios.readScript(id, pack);
      if (script == null || !ref.mounted) return null;
      if (job.control.isCancelled) return null;
      _notify(script.title, const RenderProgress(), always: true);
      final store = await ref.read(projectAudioStoreProvider.future);
      if (!ref.mounted) return null;
      await LessonRenderer(
        sentences: ref.read(sentenceAudioProvider),
        audios: audios,
        store: store,
      ).render(
        script,
        control: job.control,
        onProgress: (progress) {
          if (!ref.mounted || job.control.isCancelled) return;
          _set(id, RenderRunning(progress));
          _notify(script.title, progress);
        },
      );
      return RenderDone(script.title);
    } on RenderCancelledException {
      return null;
    } on RenderException catch (error) {
      return RenderFailed(job.script?.title, error);
    } on Object {
      // Kể cả lỗi lập trình: bài kẹt ở "đang tạo" sẽ chặn mọi bài sau.
      return RenderFailed(job.script?.title, const RenderNotSavedException());
    }
  }

  void _notify(String title, RenderProgress progress, {bool always = false}) {
    final last = _sinceNotice;
    if (!always && last != null && last.elapsed < _noticeInterval) return;
    _sinceNotice = Stopwatch()..start();
    unawaited(_service.show(title, progress));
  }

  static bool get _isVisible =>
      switch (WidgetsBinding.instance.lifecycleState) {
        AppLifecycleState.hidden ||
        AppLifecycleState.paused ||
        AppLifecycleState.detached => false,
        _ => true,
      };

  void _announce(int projectId, RenderStatus? status) {
    if (_isVisible) return;
    final (title, isDone) = switch (status) {
      RenderDone(:final title) => (title, true),
      RenderFailed(:final title) => (title, false),
      _ => (null, false),
    };
    if (title == null) return;
    unawaited(_service.announce(projectId, title, isDone: isDone));
  }

  /// App trở lại: chạy tiếp phần iOS đã tạm dừng, và dựng lại thông báo nếu hệ
  /// điều hành đã dừng dịch vụ nền.
  void _onShow() {
    final job = _current;
    if (job == null) return;
    job.control.resume();
    if ((job.script, state[job.projectId]) case (
      final script?,
      RenderRunning(:final progress),
    )) {
      _notify(script.title, progress, always: true);
    }
  }

  void _set(int projectId, RenderStatus? status) {
    state = {
      for (final MapEntry(:key, :value) in state.entries)
        if (key != projectId) key: value,
      projectId: ?status,
    };
  }
}

final renderQueueProvider =
    NotifierProvider<RenderQueue, Map<int, RenderStatus>>(RenderQueue.new);
