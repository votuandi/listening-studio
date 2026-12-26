import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/audio/wav.dart';

void main() {
  test('header và mẫu đọc lại đúng, mẫu vượt biên bị chặn', () {
    final wav = encodeWav16(
      Float32List.fromList([0, 1, -1, 2, -2, 0.5]),
      24000,
    );
    final data = ByteData.sublistView(wav);
    String tag(int at) => String.fromCharCodes(wav, at, at + 4);
    int u32(int at) => data.getUint32(at, Endian.little);
    int u16(int at) => data.getUint16(at, Endian.little);

    expect(wav, hasLength(44 + 12));
    expect(
      [tag(0), tag(8), tag(12), tag(36)],
      ['RIFF', 'WAVE', 'fmt ', 'data'],
    );
    expect(u32(4), wav.length - 8);
    expect([u32(16), u16(20), u16(22)], [16, 1, 1]);
    expect([u32(24), u32(28), u16(32), u16(34)], [24000, 48000, 2, 16]);
    expect(u32(40), 12);
    expect(
      [for (var i = 0; i < 6; i++) data.getInt16(44 + i * 2, Endian.little)],
      [0, 32767, -32767, 32767, -32767, 16384],
    );
  });

  test('đọc lại đúng mẫu đã ghi; tệp cắt cụt, hỏng, khác tần số thì bỏ', () {
    final wav = encodeWav16(Float32List.fromList([0, 1, -1, 0.5]), 24000);
    final samples = decodeWav16(wav, 24000)!;
    expect(samples, hasLength(4));
    // Ghi lại lần nữa vẫn ra đúng tệp đó, không mất dần chất lượng.
    expect(encodeWav16(samples, 24000), wav);

    expect(decodeWav16(wav, 22050), isNull);
    for (var length = 0; length < wav.length; length++) {
      expect(decodeWav16(Uint8List.sublistView(wav, 0, length), 24000), isNull);
    }
    expect(decodeWav16(Uint8List(wav.length), 24000), isNull);
    for (var i = 0; i < 44; i++) {
      final broken = Uint8List.fromList(wav)..[i] ^= 0xFF;
      expect(decodeWav16(broken, 24000), isNull, reason: 'byte $i');
    }
  });
}
