import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/tts/clock_times.dart';
import 'package:listening_studio/core/tts/g2p.dart';
import 'package:listening_studio/domain/project.dart';

void main() {
  for (final (input, spoken) in [
    ('The train leaves at 7:45.', 'The train leaves at seven forty-five.'),
    ('It is 9:05 now.', 'It is nine oh five now.'),
    ('Meet me at 7:00.', "Meet me at seven o'clock."),
    ('From 6:30pm to 11:20 a.m.', 'From six thirty p.m to eleven twenty a.m.'),
    ('At 8:00 PM', 'At eight p.m'),
    (
      'The 13:00 bus, the 21:10 train', //
      'The thirteen hundred bus, the twenty-one ten train',
    ),
    // Không phải giờ thì giữ nguyên để engine báo là chưa đọc được.
    ('Score 3:75, code 7:45:10, 123:45', 'Score 3:75, code 7:45:10, 123:45'),
    ('Room 9', 'Room 9'),
    ("Hello, I'm Emma.", "Hello, I'm Emma."),
  ]) {
    test('"$input"', () => expect(spokenClockTimes(input), spoken));
  }

  test('mọi phút trong ngày đều thành chữ mà G2P đọc được', () {
    final g2p = G2p.parse(
      utf8.decode(
        gzip.decode(File('assets/g2p/cmudict.dict.gz').readAsBytesSync()),
      ),
    );
    for (var hour = 0; hour < 24; hour++) {
      for (var minute = 0; minute < 60; minute++) {
        for (final period in ['', ' am', ' p.m.']) {
          final time = '$hour:${'$minute'.padLeft(2, '0')}$period';
          final spoken = spokenClockTimes(time);
          expect(
            g2p.sentence(spoken, Accent.uk).unknown,
            isEmpty,
            reason: '$time -> $spoken',
          );
        }
      }
    }
  });
}
