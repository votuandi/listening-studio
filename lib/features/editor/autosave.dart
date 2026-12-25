import 'dart:async';

import 'package:flutter/foundation.dart';

enum AutosaveStatus { saved, pending, failed }

/// Lưu văn bản sau khi ngừng gõ một giây. Gõ liên tục thì vẫn lưu vài giây một
/// lần, để app bị dừng đột ngột cũng chỉ mất mấy chữ cuối.
class Autosave extends ChangeNotifier {
  Autosave({required String saved, required this._save})
    : _saved = saved,
      _current = saved;

  static const idleDelay = Duration(seconds: 1);
  static const maxDelay = Duration(seconds: 3);
  static const retryDelay = Duration(seconds: 5);

  /// Trả về false hoặc ném lỗi khi không ghi được.
  final Future<bool> Function(String text) _save;

  String _saved;
  String _current;
  Timer? _idle;
  Timer? _max;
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
    _idle?.cancel();
    _idle = Timer(idleDelay, flush);
    _max ??= Timer(maxDelay, flush);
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
        if (!_disposed) _idle ??= Timer(retryDelay, flush);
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
    _idle?.cancel();
    _max?.cancel();
    _idle = _max = null;
  }

  /// Vẫn ghi nốt phần chưa lưu.
  @override
  void dispose() {
    _disposed = true;
    unawaited(flush());
    super.dispose();
  }
}
