import 'dart:typed_data';

/// Tệp WAV PCM 16 bit, mono, từ mẫu float. Mẫu ngoài -1..1 bị chặn ở biên.
Uint8List encodeWav16(Float32List samples, int sampleRate) {
  const header = 44;
  final dataBytes = samples.length * 2;
  final wav = ByteData(header + dataBytes);
  void tag(int offset, String text) {
    for (var i = 0; i < text.length; i++) {
      wav.setUint8(offset + i, text.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  wav.setUint32(4, header - 8 + dataBytes, Endian.little);
  tag(8, 'WAVEfmt ');
  wav
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, sampleRate, Endian.little)
    ..setUint32(28, sampleRate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  tag(36, 'data');
  wav.setUint32(40, dataBytes, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    final value = (samples[i].clamp(-1.0, 1.0) * 32767).round();
    wav.setInt16(header + i * 2, value, Endian.little);
  }
  return wav.buffer.asUint8List();
}

/// Mẫu của tệp do [encodeWav16] tạo. Null khi tệp bị cắt, hỏng header hoặc khác
/// [sampleRate].
Float32List? decodeWav16(Uint8List wav, int sampleRate) {
  const header = 44;
  if (wav.length < header || wav.length.isOdd) return null;
  final expected = encodeWav16(Float32List(0), sampleRate);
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
