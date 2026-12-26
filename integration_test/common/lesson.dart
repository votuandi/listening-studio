import 'dart:math';
import 'dart:typed_data';

import 'package:audio_mix/audio_mix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:listening_studio/core/render/project_audio_store.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';

const _rate = 24000;

/// Tạo đoạn văn [title] cùng bài nghe thật trên đĩa gồm [count] câu, không cần
/// model: mỗi câu là một tiếng bíp dài [sentence]. Trả về id của bài.
Future<int> addToneLesson(
  ProviderContainer container, {
  required String title,
  required int count,
  required Duration sentence,
}) async {
  final project = await container
      .read(segmentRepositoryProvider)
      .createPassage(
        title: title,
        accent: ProjectAccent.uk,
        text: [for (var i = 1; i <= count; i++) 'Line $i.'].join(' '),
      );
  final audios = container.read(projectAudioRepositoryProvider);
  final script = (await audios.readScript(project.id, VoicePack.standard))!;
  final samples = sentence.inMilliseconds * _rate ~/ 1000;
  final tone = Float32List.fromList([
    for (var i = 0; i < samples; i++) 0.3 * sin(2 * pi * 440 * i / _rate),
  ]);
  final store = await container.read(projectAudioStoreProvider.future);
  final draft = await store.create(project.id);
  final timeline = TimelineBuilder(sampleRate: _rate);
  for (var i = 1; i <= count; i++) {
    final silence = timeline.add(
      segmentId: script.lines.first.segmentId,
      text: 'Line $i.',
      sampleCount: samples,
    );
    await draft.append(silence, tone);
  }
  final built = timeline.build();
  await audios.save(
    script,
    directory: await draft.finish(built),
    duration: built.duration,
  );
  return project.id;
}
