import 'dart:typed_data';

import 'package:audio_mix/audio_mix.dart';

/// Tệp WAV PCM 16 bit, mono, từ mẫu float. Mẫu ngoài -1..1 bị chặn ở biên.
Uint8List encodeWav16(Float32List samples, int sampleRate) =>
    Uint8List(wavHeaderLength + samples.length * 2)
      ..setAll(0, wavHeader(samples.length, sampleRate))
      ..setAll(wavHeaderLength, encodePcm16(samples));

/// Số mẫu của tệp dài [length] byte mà phần đầu là [start], theo đúng dạng
/// [encodeWav16] ghi. Null khi tệp bị cắt, hỏng header hoặc khác [sampleRate].
int? wav16SampleCount(Uint8List start, int length, int sampleRate) {
  const header = wavHeaderLength;
  if (start.length < header || length < header || length.isOdd) return null;
  final count = (length - header) ~/ 2;
  final expected = wavHeader(count, sampleRate);
  for (var i = 0; i < header; i++) {
    if (start[i] != expected[i]) return null;
  }
  return count;
}

/// Mẫu của tệp do [encodeWav16] tạo. Null khi [wav16SampleCount] là null.
Float32List? decodeWav16(Uint8List wav, int sampleRate) {
  if (wav16SampleCount(wav, wav.length, sampleRate) == null) return null;
  final data = ByteData.sublistView(wav);
  return Float32List.fromList([
    for (var i = wavHeaderLength; i < wav.length; i += 2)
      data.getInt16(i, Endian.little) / 32767,
  ]);
}
