import 'dart:typed_data';

import 'package:audio_mix/audio_mix.dart';

/// Tệp WAV PCM 16 bit, mono, từ mẫu float. Mẫu ngoài -1..1 bị chặn ở biên.
Uint8List encodeWav16(Float32List samples, int sampleRate) =>
    Uint8List(wavHeaderLength + samples.length * 2)
      ..setAll(0, wavHeader(samples.length, sampleRate))
      ..setAll(wavHeaderLength, encodePcm16(samples));

/// Mẫu của tệp do [encodeWav16] tạo. Null khi tệp bị cắt, hỏng header hoặc khác
/// [sampleRate].
Float32List? decodeWav16(Uint8List wav, int sampleRate) {
  const header = wavHeaderLength;
  if (wav.length < header || wav.length.isOdd) return null;
  final expected = wavHeader(0, sampleRate);
  final data = ByteData.sublistView(wav);
  final dataBytes = wav.length - header;
  if (data.getUint32(4, Endian.little) != header - 8 + dataBytes ||
      data.getUint32(40, Endian.little) != dataBytes) {
    return null;
  }
  for (var i = 0; i < header; i++) {
    final isSize = (i >= 4 && i < 8) || i >= 40;
    if (!isSize && wav[i] != expected[i]) return null;
  }
  return Float32List.fromList([
    for (var i = header; i < wav.length; i += 2)
      data.getInt16(i, Endian.little) / 32767,
  ]);
}
