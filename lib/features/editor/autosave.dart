import 'dart:async';

import 'package:flutter/foundation.dart';

enum AutosaveStatus { saved, pending, failed }

/// Lưu văn bản một giây sau lần gõ đầu tiên chưa được lưu. Gõ liên tục cũng
/// không dời hẹn, nên app bị dừng đột ngột chỉ mất chữ của giây cuối.
class Autosave extends ChangeNotifier {
  Autosave({required String saved, required this._save})
    : _saved = saved,
      _current = saved;

  static const delay = Duration(seconds: 1);
  static const retryDelay = Duration(seconds: 5);

  /// Trả về false hoặc ném lỗi khi không ghi được.
  final Future<bool> Function(String text) _save;

  String _saved;
  String _current;
  Timer? _timer;
  Timer? _retry;
  Future<bool>? _running;
  bool _disposed = false;

  AutosaveStatus _status = AutosaveStatus.saved;
  AutosaveStatus get status => _status;

  void change(String text) {
    _current = text;
    if (_running == null && _current == _saved) {
      _cancelTimers();
      _setStatus(AutosaveStatus.saved);
      return;
    }
    if (_status == AutosaveStatus.saved) _setStatus(AutosaveStatus.pending);
    _timer ??= Timer(delay, flush);
  }

  /// Lưu ngay. Trả về true khi mọi chữ đã nằm trong máy.
  Future<bool> flush() {
    _cancelTimers();
    return _running ??= _saveAll().whenComplete(() => _running = null);
  }

  /// Ghi lần lượt, chữ gõ thêm trong lúc ghi được ghi tiếp ngay sau đó.
  Future<bool> _saveAll() async {
    while (_current != _saved) {
      final text = _current;
      var saved = false;
      try {
        saved = await _save(text);
      } on Object {
        // Lỗi nào cũng là chưa lưu, báo qua [status].
      }
      if (!saved) {
        _setStatus(AutosaveStatus.failed);
        if (!_disposed) _retry = Timer(retryDelay, flush);
        return false;
      }
      _saved = text;
    }
    _cancelTimers();
    _setStatus(AutosaveStatus.saved);
    return true;
  }

  void _setStatus(AutosaveStatus status) {
    if (_disposed || status == _status) return;
    _status = status;
    notifyListeners();
  }

  void _cancelTimers() {
    _timer?.cancel();
    _retry?.cancel();
    _timer = _retry = null;
  }

  /// Vẫn ghi nốt phần chưa lưu.
  @override
  void dispose() {
    _disposed = true;
    unawaited(flush());
    super.dispose();
  }
}
