import 'dart:async';
import 'dart:typed_data';

/// Âm thanh của một câu: PCM float 32 bit, 24 kHz, mono, biên độ -1 đến 1.
class PcmAudio {
  const PcmAudio(this.samples, {this.unknownWords = const []});

  static const sampleRate = 24000;

  final Float32List samples;

  /// Từ lạ trong câu: đọc đoán theo mặt chữ, hoặc bị bỏ khi không phải chữ
  /// Latinh. Phải báo cho giáo viên nghe lại; không ghi vào log.
  final List<String> unknownWords;

  int get durationMs => durationOf(samples.length);

  /// Thời lượng của [count] mẫu, tính bằng mili giây.
  static int durationOf(int count) => (count * 1000 / sampleRate).round();
}

/// Một cách sinh giọng: Kokoro hoặc Kitten qua sherpa-onnx, sau này là TTS hệ
/// điều hành (US-37). Chỉ được tạo và gọi trong isolate TTS.
abstract interface class TtsBackend {
  /// Nạp model. Gọi một lần, trước [synthesize].
  FutureOr<void> load();

  /// Đọc trọn một câu. Ném [TtsException] khi không đọc được.
  FutureOr<PcmAudio> synthesize(String text, String voiceId, double speed);

  /// Giải phóng model; cũng được gọi khi [load] thất bại.
  FutureOr<void> dispose();
}

/// Thông tin để tạo [TtsBackend] trong isolate TTS, nên phải gửi được qua
/// isolate.
abstract interface class TtsBackendSpec {
  /// Hai spec cùng [key] dùng chung model đang nạp.
  String get key;

  TtsBackend create();
}

/// Lỗi của TTS. `toString` không bao giờ chứa nội dung bài nghe, để ghi log
/// được.
sealed class TtsException implements Exception {
  const TtsException();

  @override
  String toString() => '$runtimeType';
}

/// Văn bản rỗng hoặc chỉ có dấu câu, ký hiệu.
class TtsNothingToReadException extends TtsException {
  const TtsNothingToReadException();
}

/// Cả câu không có từ nào đọc được, ví dụ câu chữ Hán.
class TtsUnreadableWordsException extends TtsException {
  const TtsUnreadableWordsException(this.words);

  /// Để hiện cho giáo viên, không ghi vào log.
  final List<String> words;
}

/// Câu thử dài hơn một câu của bài.
class TtsTextTooLongException extends TtsException {
  const TtsTextTooLongException();
}

/// Câu có tag sai cú pháp, đọc lên thì nghe thấy cả cú pháp.
class TtsTagException extends TtsException {
  const TtsTagException(this.count);

  final int count;
}

/// Không có giọng này, hoặc gói giọng chứa nó chưa được cài.
class TtsVoiceUnavailableException extends TtsException {
  const TtsVoiceUnavailableException();
}

/// Tác vụ đã bị huỷ trước khi tới câu này.
class TtsCancelledException extends TtsException {
  const TtsCancelledException();
}

/// Không nạp được model hoặc model lỗi khi đọc.
class TtsFailedException extends TtsException {
  const TtsFailedException(this.cause);

  /// Loại lỗi, không kèm thông điệp gốc vì nó có thể chứa văn bản.
  final String cause;

  @override
  String toString() => 'TtsFailedException: $cause';
}
