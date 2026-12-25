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
}
