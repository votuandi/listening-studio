import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/domain/voice_pack.dart';

void main() {
  test('chỉ gợi ý gói Nhẹ cho máy có RAM dưới 4 GB', () {
    // Số hệ điều hành báo luôn thấp hơn số trên hộp.
    for (final (ramMb, expected) in [
      (1900, VoicePack.light),
      (2800, VoicePack.light),
      (3072, VoicePack.light),
      (3600, null),
      (3800, null),
      (4096, null),
      (5600, null),
      (0, null),
      (null, null),
    ]) {
      expect(recommendedVoicePack(ramMb), expected, reason: '$ramMb MB');
    }
  });

  for (final pack in VoicePack.values) {
    test('gói ${pack.name}: số giọng dự phòng khớp số giọng đọc được', () {
      final voices = ttsVoices.where((voice) => voice.pack == pack);
      expect(pack.voiceCount, voices.length);
    });
  }

  test('các file nghe mẫu có thật và tổng không quá 300 KB', () {
    final sizes = [
      for (final pack in VoicePack.values) File(pack.sampleAsset).lengthSync(),
    ];
    expect(sizes, everyElement(greaterThan(0)));
    expect(sizes.reduce((a, b) => a + b), lessThanOrEqualTo(300 * 1024));
  });
}
