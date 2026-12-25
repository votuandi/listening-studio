import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:listening_studio/core/tts/tts_backend.dart';

/// Backend giả chạy trong isolate TTS thật. Mỗi câu dài đúng một mẫu cho mỗi
/// mã ký tự, giá trị là vị trí của ký tự chia 1000, nên câu bị cắt hay lẫn là
/// thấy ngay. Văn bản đặc biệt: `crash` làm dừng isolate, `throw …` ném lỗi.
class FakeTtsBackendSpec implements TtsBackendSpec {
  const FakeTtsBackendSpec(
    this.events, {
    this.key = 'fake',
    this.sentenceTime = const Duration(milliseconds: 20),
    this.loadTime = Duration.zero,
    this.failLoad = false,
  });

  /// Nhận 'load', 'start …', 'end …' kèm câu, 'dispose' theo thứ tự xảy ra.
  final SendPort events;

  @override
  final String key;

  /// Thời gian chặn hẳn isolate, giống lời gọi native.
  final Duration sentenceTime;
  final Duration loadTime;
  final bool failLoad;

  @override
  TtsBackend create() => _FakeTtsBackend(this);
}

class _FakeTtsBackend implements TtsBackend {
  _FakeTtsBackend(this._spec);

  final FakeTtsBackendSpec _spec;

  @override
  void load() {
    _spec.events.send('load ${_spec.key}');
    sleep(_spec.loadTime);
    if (_spec.failLoad) throw const FileSystemException('bí mật');
  }

  @override
  PcmAudio synthesize(String text, String voiceId, double speed) {
    _spec.events.send('start $text');
    if (text == 'crash') Isolate.exit();
    if (text.startsWith('throw')) throw FormatException('lỗi', text);
    sleep(_spec.sentenceTime);
    _spec.events.send('end $text');
    return fakeAudio(text);
  }

  @override
  void dispose() => _spec.events.send('dispose ${_spec.key}');
}

PcmAudio fakeAudio(String text) => PcmAudio(
  Float32List.fromList([for (var i = 0; i < text.length; i++) i / 1000]),
);
