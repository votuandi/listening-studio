/// Chạy một model trong isolate riêng và lấy mẫu RAM từ isolate gọi.
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart';

import 'models.dart';
import 'result.dart';
import 'samples.dart';

const passageRuns = 3;
const _sampleEvery = Duration(milliseconds: 50);

sealed class _Message {}

class _Loaded extends _Message {
  _Loaded(this.ms);
  final double ms;
}

class _Passage extends _Message {
  _Passage(this.value);
  final Synthesis value;
}

class _SampleDone extends _Message {
  _SampleDone(this.value);
  final Synthesis value;
}

class _Job {
  _Job(this.port, this.modelId, this.modelDir, this.outDir, this.threads);
  final SendPort port;
  final String modelId;
  final String modelDir;
  final String outDir;
  final int threads;
}

int directoryBytes(String dir) =>
    Directory(dir)
        .listSync(recursive: true)
        .whereType<File>()
        .fold(0, (sum, f) => sum + f.lengthSync());

/// Đo [spec]; gọi [onUpdate] sau mỗi câu với kết quả đang cập nhật.
///
/// RAM peak lấy bằng cách đọc RSS của tiến trình mỗi 50 ms. Đo nhiều model
/// trong một lần mở app thì model sau có thể tính cả phần bộ nhớ model trước
/// chưa trả lại; vì vậy số RAM chính thức đo một model cho mỗi lần mở app.
Future<ModelResult> runBenchmark(
  TtsModelSpec spec, {
  required String modelDir,
  required String outDir,
  required int threads,
  required bool releaseBuild,
  void Function(ModelResult)? onUpdate,
}) async {
  final result = ModelResult(
    modelId: spec.id,
    threads: threads,
    modelBytes: directoryBytes(modelDir),
    releaseBuild: releaseBuild,
    baselineRss: ProcessInfo.currentRss,
  )..peakRss = ProcessInfo.currentRss;
  onUpdate?.call(result);

  final watch = Stopwatch()..start();
  var last = 0;
  final sampler = Timer.periodic(_sampleEvery, (_) {
    final now = watch.elapsedMilliseconds;
    result
      ..maxUiGapMs = max(
        result.maxUiGapMs,
        now - last - _sampleEvery.inMilliseconds,
      )
      ..peakRss = max(result.peakRss, ProcessInfo.currentRss);
    last = now;
  });

  final port = ReceivePort();
  try {
    await Isolate.spawn(
      _work,
      _Job(port.sendPort, spec.id, modelDir, outDir, threads),
      onError: port.sendPort,
      onExit: port.sendPort,
    );
    await for (final message in port) {
      if (message == null) break; // onExit
      switch (message) {
        case _Loaded(:final ms):
          result.loadMs = ms;
        case _Passage(:final value):
          result.passages.add(value);
        case _SampleDone(:final value):
          result.samples.add(value);
        case [final Object error, ...]:
          result.error = '$error';
      }
      onUpdate?.call(result);
    }
  } finally {
    sampler.cancel();
    port.close();
  }
  final complete =
      result.error == null &&
      result.passages.length == passageRuns &&
      result.samples.length == samples.length;
  result.status = complete ? RunStatus.done : RunStatus.failed;
  onUpdate?.call(result);
  return result;
}

void _work(_Job job) {
  initBindings();
  final spec = benchmarkModels.firstWhere((m) => m.id == job.modelId);
  Directory(job.outDir).createSync(recursive: true);

  final watch = Stopwatch()..start();
  var accent = Accent.us;
  var tts = spec.create(job.modelDir, accent: accent, threads: job.threads);
  job.port.send(_Loaded(watch.elapsedMicroseconds / 1000));
  try {
    // Lần chạy đầu của ONNX Runtime còn cấp phát bộ nhớ, không tính vào RTF.
    _speak(tts, 'warmup', const [
      'Please listen carefully.',
    ], spec.voices[accent]!);
    for (var i = 1; i <= passageRuns; i++) {
      final file = i == 1 ? '${job.outDir}/00-passage.wav' : null;
      job.port.send(
        _Passage(
          _speak(
            tts,
            'passage-$i',
            passageSentences,
            spec.voices[accent]!,
            file,
          ),
        ),
      );
    }
    for (final s in samples) {
      if (s.accent != accent) {
        accent = s.accent;
        // Từ điển gắn với engine: đổi giọng vùng phải nạp lại model.
        if (spec.lexicons.containsKey(accent)) {
          tts.free();
          tts = spec.create(job.modelDir, accent: accent, threads: job.threads);
        }
      }
      final file = '${job.outDir}/${s.id}.wav';
      job.port.send(
        _SampleDone(_speak(tts, s.id, [s.spoken], spec.voices[accent]!, file)),
      );
    }
  } finally {
    tts.free();
  }
}

Synthesis _speak(
  OfflineTts tts,
  String id,
  List<String> sentences,
  VoiceSpec voice, [
  String? file,
]) {
  final parts = <Float32List>[];
  var sampleRate = 0;
  var length = 0;
  final watch = Stopwatch()..start();
  for (final sentence in sentences) {
    final audio = tts.generateWithConfig(
      text: sentence,
      config: OfflineTtsGenerationConfig(sid: voice.sid),
    );
    if (audio.samples.isEmpty) {
      throw StateError('Model không sinh audio cho $id');
    }
    // Không giữ audio không cần ghi: RAM của app đo tính vào RAM peak.
    if (file != null) parts.add(audio.samples);
    length += audio.samples.length;
    sampleRate = audio.sampleRate;
  }
  final elapsed = watch.elapsedMicroseconds / 1000;
  if (file != null &&
      !writeWave(
        filename: file,
        samples: joinPcm(parts),
        sampleRate: sampleRate,
      )) {
    throw FileSystemException('Không ghi được', file);
  }
  return Synthesis(
    id: id,
    voice: voice.name,
    elapsedMs: elapsed,
    audioMs: length * 1000 / sampleRate,
    file: file,
  );
}

/// Cấp đúng một mảng: danh sách double đóng hộp thổi phồng RAM peak đang đo.
Float32List joinPcm(List<Float32List> parts) {
  final all = Float32List(parts.fold(0, (n, p) => n + p.length));
  var at = 0;
  for (final p in parts) {
    all.setAll(at, p);
    at += p.length;
  }
  return all;
}
