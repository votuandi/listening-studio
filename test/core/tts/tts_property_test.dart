@Tags(['property'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/tts/g2p.dart';
import 'package:listening_studio/core/tts/sherpa_backend.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/core/tts/tts_config.dart';
import 'package:listening_studio/core/tts/tts_engine.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';

import '../../support/fake_tts_backend.dart';

void main() {
  test('2.000 câu ngẫu nhiên: đọc đủ mọi từ, hoặc báo lỗi rõ', () {
    final g2p = G2p.parse(
      utf8.decode(
        gzip.decode(File('assets/g2p/cmudict.dict.gz').readAsBytesSync()),
      ),
    );
    const words = [
      'the', 'a', 'A', 'water', 'students', 'home', 'colour', 'opened', //
      'café', "don't", 'I', 'schedule', 'sunflower', 'Anna', 'xqzv', 'Huệ',
      '9', '&', '🙂',
    ];
    const unreadable = {'xqzv', 'Huệ', '9', '&', '🙂'};
    const marks = ['', '', '', ',', '.', '?', '!'];
    final random = Random(8);
    var read = 0;
    var tooLong = 0;
    for (var i = 0; i < 2000; i++) {
      final voice = ttsVoices[random.nextInt(ttsVoices.length)];
      // Phần lớn câu chỉ có từ đọc được, để cả ba nhánh đều được kiểm.
      final pool = random.nextInt(4) == 0
          ? words
          : words.where((w) => !unreadable.contains(w)).toList();
      final length = 1 + random.nextInt(random.nextInt(5) == 0 ? 200 : 20);
      final picked = [
        for (var j = 0; j < length; j++) pool[random.nextInt(pool.length)],
      ];
      final text = [
        for (final word in picked)
          '$word${marks[random.nextInt(marks.length)]}',
      ].join(' ');
      final bad = picked.where(unreadable.contains).toList();
      try {
        final phonemes = phonemesFor(g2p, text, voice);
        read++;
        expect(bad, isEmpty, reason: text);
        expect(phonemes.length, inInclusiveRange(1, ttsMaxPhonemes));
        expect(
          String.fromCharCodes(phonemes).split(' '),
          hasLength(picked.length),
          reason: text,
        );
        expect(phonemesFor(g2p, text, voice), phonemes);
      } on TtsUnreadableWordsException catch (error) {
        expect(error.words, bad, reason: text);
      } on TtsTextTooLongException {
        tooLong++;
        expect(bad, isEmpty);
        expect(picked.length, greaterThan(40));
      }
    }
    expect(read, greaterThan(1000));
    expect(tooLong, greaterThan(50));
  });

  test('1.000 yêu cầu gửi và huỷ ngẫu nhiên: không câu nào mất, lẫn hay bị '
      'cắt', () async {
    final port = ReceivePort();
    final started = <String>[];
    port.listen((event) {
      if (event case final String e when e.startsWith('start ')) {
        started.add(e.substring(6));
      }
    });
    final engine = TtsEngine(
      (_) async =>
          FakeTtsBackendSpec(port.sendPort, sentenceTime: Duration.zero),
    );
    final random = Random(8);
    final outcomes = <String, String>{};
    final cancelled = <String>{};
    final afterCancel = <String>{};
    final pending = <Future<void>>[];
    for (var i = 0; i < 1000; i++) {
      final job = 'job${random.nextInt(60)}';
      final text = 'S$i${'x' * random.nextInt(40)}';
      if (cancelled.contains(job)) afterCancel.add(text);
      pending.add(
        engine
            .synthesize(
              text,
              voiceId: 'v',
              jobId: job,
              priority: TtsPriority.values[random.nextInt(2)],
            )
            .then(
              (audio) {
                expect(outcomes, isNot(contains(text)));
                expect(audio.samples, fakeAudio(text).samples);
                outcomes[text] = 'read';
              },
              onError: (Object error) {
                expect(error, isA<TtsCancelledException>());
                expect(cancelled, contains(job));
                outcomes[text] = 'cancelled';
              },
            ),
      );
      if (random.nextInt(40) == 0) {
        engine.cancel(job);
        cancelled.add(job);
      }
      // Nhường lượt để engine kịp đọc xen kẽ với việc gửi.
      if (random.nextInt(4) == 0) {
        await Future<void>.delayed(Duration.zero);
      }
    }
    await Future.wait(pending);
    await engine.close();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    port.close();

    final read = {
      for (final MapEntry(:key, :value) in outcomes.entries)
        if (value == 'read') key,
    };
    expect(outcomes, hasLength(1000));
    expect(started, hasLength(started.toSet().length));
    expect(started.toSet(), read);
    expect(read.intersection(afterCancel), isEmpty);
    expect(cancelled.length, greaterThan(5));
    expect(read.length, greaterThan(200));
  });
}
