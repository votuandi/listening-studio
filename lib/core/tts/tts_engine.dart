import 'dart:async';
import 'dart:collection';
import 'dart:isolate';

import 'tts_backend.dart';
import 'tts_config.dart';

/// Thứ tự phục vụ; mức đứng trước được làm trước.
enum TtsPriority {
  /// Nghe thử một câu, chen lên trước bài đang tạo.
  preview,

  /// Tạo cả bài.
  render,
}

/// Chọn backend đọc được giọng `voiceId`. Ném [TtsVoiceUnavailableException]
/// khi không có.
typedef ResolveTtsBackend = Future<TtsBackendSpec> Function(String voiceId);

/// Dịch vụ TTS của app. Model nằm trong một isolate riêng, nạp ở lần gọi đầu và
/// giữ lại; mỗi lúc chỉ đọc một câu, các câu khác chờ trong hàng đợi.
class TtsEngine {
  TtsEngine(
    this._resolve, {
    this._releaseAfter = ttsReleaseAfter,
    this._now = DateTime.now,
  });

  final ResolveTtsBackend _resolve;
  final Duration _releaseAfter;

  /// Giờ thật, vẫn chạy khi hệ điều hành đóng băng app; [Timer] thì không.
  final DateTime Function() _now;

  final _queues = [for (final _ in TtsPriority.values) Queue<_Request>()];
  final _cancelledJobs = <String>{};
  _Worker? _worker;
  Future<void> _releasing = Future.value();
  Future<void>? _pumping;

  /// Câu đang đọc, tính cả lúc nạp model. Không bao giờ báo lỗi.
  Future<void> _reading = Future.value();
  Timer? _releaseTimer;
  DateTime? _releaseAt;
  bool _inBackground = false;
  bool _closed = false;

  static final _readable = RegExp(r'[\p{L}\p{N}]', unicode: true);

  /// Đọc trọn một câu; [text] là bản đọc từ `explain` của `text_prep`. Lỗi luôn là [TtsException].
  ///
  /// Âm thanh trả về luôn đủ cả câu nên ghi thẳng vào cache được. [jobId] gom
  /// các câu của một lần tạo bài để [cancel] cùng lúc.
  Future<PcmAudio> synthesize(
    String text, {
    required String voiceId,
    double speed = 1,
    String? jobId,
    TtsPriority priority = TtsPriority.render,
  }) async {
    if (!speed.isFinite || speed <= 0) {
      throw ArgumentError.value(speed, 'speed', 'must be positive');
    }
    if (!_readable.hasMatch(text)) throw const TtsNothingToReadException();
    if (_closed || _cancelledJobs.contains(jobId)) {
      throw const TtsCancelledException();
    }
    final request = _Request(text, voiceId, speed, jobId);
    _queues[priority.index].add(request);
    _pumping ??= _pump();
    return request.result.future;
  }

  /// Dừng tác vụ [jobId] trước câu kế tiếp: câu đang chờ và mọi câu gửi sau này
  /// với cùng mã đều báo [TtsCancelledException]. Câu đang đọc dở vẫn đọc hết
  /// và trả về bình thường. Mỗi lần tạo bài phải dùng một mã mới.
  void cancel(String jobId) {
    _cancelledJobs.add(jobId);
    _failQueued((request) => request.jobId == jobId);
  }

  /// App vào nền: hẹn giải phóng model. Đang tạo bài thì đợi tới khi rảnh.
  void enterBackground() {
    _inBackground = true;
    _scheduleRelease();
  }

  /// App trở lại. Đã quá hạn thì luôn giải phóng, kể cả khi app bị đóng băng
  /// nên hẹn giờ chưa kịp chạy: kết quả không phụ thuộc việc nào tới trước.
  void enterForeground() {
    final releaseAt = _releaseAt;
    _inBackground = false;
    _scheduleRelease();
    if (releaseAt != null && !_now().isBefore(releaseAt)) _release();
  }

  /// Gói giọng trên máy vừa đổi: giải phóng model không còn dùng được. Câu đang
  /// đọc vẫn đọc hết. Xong thì không còn model nào giữ tệp của gói đã gỡ.
  Future<void> releaseRemoved() async {
    await _reading;
    if (_worker case final worker?) {
      String? key;
      try {
        key = (await _resolve(worker.voiceId)).key;
      } on Object {
        // Gói đã gỡ.
      }
      if (identical(worker, _worker) && worker.key != key) {
        await _release();
      }
    }
    await _releasing;
  }

  Future<void> close() async {
    _closed = true;
    _failQueued((_) => true);
    await _pumping;
    _cancelRelease();
    await _release();
  }

  void _failQueued(bool Function(_Request) test) {
    for (final queue in _queues) {
      final failed = queue.where(test).toList();
      queue.removeWhere(test);
      for (final request in failed) {
        request.result.completeError(const TtsCancelledException());
      }
    }
  }

  Future<void> _pump() async {
    _cancelRelease();
    while (true) {
      final queue = _queues.where((queue) => queue.isNotEmpty).firstOrNull;
      if (queue == null) break;
      final request = queue.removeFirst();
      _reading = request.result.future.then((_) {}, onError: (_) {});
      try {
        request.result.complete(await _run(request));
      } on TtsException catch (error, stack) {
        request.result.completeError(error, stack);
      } on Object catch (error, stack) {
        request.result.completeError(_failure(error), stack);
      }
    }
    _pumping = null;
    _scheduleRelease();
  }

  Future<PcmAudio> _run(_Request request) async {
    final spec = await _resolve(request.voiceId);
    var worker = _worker;
    if (worker == null || !worker.isAlive || worker.key != spec.key) {
      // Đợi model cũ trả bộ nhớ rồi mới nạp model mới.
      await _release();
      worker = _worker = await _Worker.start(spec, request.voiceId);
    }
    // Có thể bị huỷ trong lúc nạp model.
    if (_closed || _cancelledJobs.contains(request.jobId)) {
      throw const TtsCancelledException();
    }
    return worker.synthesize(request);
  }

  void _scheduleRelease() {
    _cancelRelease();
    if (_inBackground && _pumping == null && _worker != null) {
      _releaseAt = _now().add(_releaseAfter);
      _releaseTimer = Timer(_releaseAfter, _release);
    }
  }

  void _cancelRelease() {
    _releaseTimer?.cancel();
    _releaseAt = null;
  }

  Future<void> _release() {
    if (_worker case final worker?) {
      _worker = null;
      _releasing = worker.close();
    }
    return _releasing;
  }
}

class _Request {
  _Request(this.text, this.voiceId, this.speed, this.jobId);

  final String text;
  final String voiceId;
  final double speed;
  final String? jobId;
  final result = Completer<PcmAudio>();
}

TtsException _failure(Object error) =>
    error is TtsException ? error : TtsFailedException('${error.runtimeType}');

typedef _Command = ({String text, String voiceId, double speed});

/// Đầu bên này của isolate TTS. Mỗi lúc chỉ có một lệnh đang chờ trả lời.
class _Worker {
  _Worker._(this.key, this.voiceId) {
    _messages.listen(_onMessage);
  }

  /// Trả về sau khi model đã nạp xong.
  static Future<_Worker> start(TtsBackendSpec spec, String voiceId) async {
    final worker = _Worker._(spec.key, voiceId);
    final port = worker._messages.sendPort;
    final ready = worker._reply = Completer<PcmAudio?>();
    try {
      await Isolate.spawn(
        _serve,
        (port, spec),
        onError: port,
        onExit: port,
        debugName: 'tts',
      );
    } on Object {
      worker._messages.close();
      rethrow;
    }
    await ready.future;
    return worker;
  }

  final String key;

  /// Giọng đầu tiên đọc bằng model này, để hỏi lại model còn trên máy không.
  final String voiceId;
  final _messages = ReceivePort();
  final _exited = Completer<void>();
  late final SendPort _commands;
  Completer<PcmAudio?>? _reply;

  bool get isAlive => !_exited.isCompleted;

  Future<PcmAudio> synthesize(_Request request) async {
    final reply = _reply = Completer<PcmAudio?>();
    _commands.send((
      text: request.text,
      voiceId: request.voiceId,
      speed: request.speed,
    ));
    return (await reply.future)!;
  }

  Future<void> close() {
    if (isAlive) _commands.send(null);
    return _exited.future;
  }

  void _onMessage(Object? message) {
    final reply = _reply;
    switch (message) {
      case final SendPort commands:
        _commands = commands;
        _reply = null;
        reply?.complete(null);
      case final PcmAudio audio:
        _reply = null;
        reply?.complete(audio);
      case final TtsException error:
        _reply = null;
        reply?.completeError(error);
      // null là isolate đã dừng. Lỗi không ai bắt gửi một List trước đó; bỏ qua
      // nội dung vì có thể chứa văn bản.
      case null:
        _messages.close();
        _exited.complete();
        _reply = null;
        reply?.completeError(const TtsFailedException('isolate stopped'));
    }
  }
}

Future<void> _serve((SendPort, TtsBackendSpec) args) async {
  final (replies, spec) = args;
  final backend = spec.create();
  try {
    await backend.load();
  } on Object catch (error) {
    replies.send(_failure(error));
    await backend.dispose();
    return;
  }
  final commands = ReceivePort();
  replies.send(commands.sendPort);
  await for (final command in commands) {
    if (command is! _Command) break;
    try {
      replies.send(
        await backend.synthesize(command.text, command.voiceId, command.speed),
      );
    } on Object catch (error) {
      replies.send(_failure(error));
    }
  }
  await backend.dispose();
}
