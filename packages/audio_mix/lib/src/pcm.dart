import 'dart:typed_data';

/// Số byte của header do [wavHeader] tạo.
const wavHeaderLength = 44;

/// Header của tệp WAV PCM 16 bit, mono, có [sampleCount] mẫu.
Uint8List wavHeader(int sampleCount, int sampleRate) {
  final header = ByteData(wavHeaderLength);
  void tag(int offset, String text) {
    for (var i = 0; i < text.length; i++) {
      header.setUint8(offset + i, text.codeUnitAt(i));
    }
  }

  final dataBytes = sampleCount * 2;
  tag(0, 'RIFF');
  header.setUint32(4, wavHeaderLength - 8 + dataBytes, Endian.little);
  tag(8, 'WAVEfmt ');
  header
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, sampleRate, Endian.little)
    ..setUint32(28, sampleRate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  tag(36, 'data');
  header.setUint32(40, dataBytes, Endian.little);
  return header.buffer.asUint8List();
}

/// Mẫu float thành PCM 16 bit little-endian. Mẫu ngoài -1..1 bị chặn ở biên,
/// NaN thành im lặng.
Uint8List encodePcm16(Float32List samples) {
  final data = ByteData(samples.length * 2);
  for (var i = 0; i < samples.length; i++) {
    final sample = samples[i];
    final value = sample.isNaN ? 0 : (sample.clamp(-1.0, 1.0) * 32767).round();
    data.setInt16(i * 2, value, Endian.little);
  }
  return data.buffer.asUint8List();
}
