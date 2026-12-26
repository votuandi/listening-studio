import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/audio/playback_turn.dart';

void main() {
  test(
    'trình phát sau dừng trình phát trước, không tự dừng chính nó',
    () async {
      final turn = PlaybackTurn();
      final stopped = <String>[];
      Future<void> stopLesson() async => stopped.add('lesson');
      Future<void> stopVoice() async => stopped.add('voice');
      await turn.take(stopLesson);
      await turn.take(stopLesson);
      expect(stopped, isEmpty);
      await turn.take(stopVoice);
      expect(stopped, ['lesson']);
      await turn.take(stopLesson);
      expect(stopped, ['lesson', 'voice']);
    },
  );
}
