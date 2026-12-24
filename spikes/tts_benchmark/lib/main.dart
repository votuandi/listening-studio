import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'src/g2p_page.dart';
import 'src/g2p_speech.dart';
import 'src/model_store.dart';
import 'src/models.dart';
import 'src/result.dart';
import 'src/runner.dart';
import 'src/samples.dart';

void main() => runApp(
  MaterialApp(
    title: 'TTS benchmark',
    theme: ThemeData(colorSchemeSeed: Colors.teal),
    home: const BenchmarkPage(),
  ),
);

/// App thử nghiệm, bỏ đi sau Gate 1 nên chuỗi viết thẳng, không qua l10n.
class BenchmarkPage extends StatefulWidget {
  const BenchmarkPage({super.key});

  @override
  State<BenchmarkPage> createState() => _BenchmarkPageState();
}

class _BenchmarkPageState extends State<BenchmarkPage> {
  final _player = AudioPlayer();
  late final Directory _docs;
  ModelStore? _store;
  DeviceReport? _report;
  List<TtsModelSpec> _models = [];
  final _selected = <TtsModelSpec>{};
  var _threads = 4;
  String? _running;
  String? _error;

  File get _file => File('${_docs.path}/benchmark.json');

  @override
  void initState() {
    super.initState();
    unawaited(_prepare());
  }

  @override
  void dispose() {
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _prepare() async {
    try {
      _docs = await getApplicationDocumentsDirectory();
      final support = await getApplicationSupportDirectory();
      final store = ModelStore(Directory('${support.path}/models'), rootBundle);
      final models = await store.prepare();
      final report = await _describeDevice();
      if (_file.existsSync()) {
        final saved = DeviceReport.fromJson(
          jsonDecode(await _file.readAsString()) as Map<String, dynamic>,
        );
        report.results.addAll(saved.results);
      }
      if (!mounted) return;
      setState(() {
        _store = store;
        _models = models;
        _selected.addAll(models);
        _report = report;
      });
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<DeviceReport> _describeDevice() async {
    final info = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      final a = await info.androidInfo;
      return DeviceReport(
        device: '${a.manufacturer} ${a.model}',
        os: 'Android ${a.version.release}',
        ramMb: a.physicalRamSize,
        physical: a.isPhysicalDevice,
        releaseBuild: kReleaseMode,
        results: [],
      );
    }
    final i = await info.iosInfo;
    return DeviceReport(
      device: i.utsname.machine,
      os: '${i.systemName} ${i.systemVersion}',
      ramMb: i.physicalRamSize,
      physical: i.isPhysicalDevice,
      releaseBuild: kReleaseMode,
      results: [],
    );
  }

  void _save() => _file.writeAsStringSync(
    const JsonEncoder.withIndent(' ').convert(_report!.toJson()),
    flush: true,
  );

  Future<void> _benchmark() async {
    final report = _report!;
    try {
      for (final spec in _models.where(_selected.contains).toList()) {
        setState(() => _running = spec.label);
        report.results.removeWhere(
          (r) =>
              r.modelId == spec.id &&
              r.threads == _threads &&
              r.releaseBuild == kReleaseMode,
        );
        ModelResult? current;
        await runBenchmark(
          spec,
          modelDir: _store!.dirOf(spec),
          outDir: '${_docs.path}/audio/${spec.id}',
          threads: _threads,
          releaseBuild: kReleaseMode,
          onUpdate: (r) {
            if (current == null) report.results.add(current = r);
            _save(); // Còn số liệu nếu hệ điều hành dừng app giữa chừng.
            if (mounted) setState(() {});
          },
        );
      }
    } on Object catch (e) {
      _error = '$e';
    } finally {
      if (mounted) setState(() => _running = null);
    }
  }

  Future<void> _play(String path) async {
    try {
      await _player.setFilePath(path);
      await _player.play();
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _share() => SharePlus.instance.share(
    ShareParams(files: [XFile(_file.path)], subject: 'US-01 benchmark'),
  );

  void _openG2p() => unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => G2pPage(
          modelDir: _models.contains(kokoro) ? _store!.dirOf(kokoro) : null,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final busy = _running != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('TTS benchmark'),
        actions: [
          IconButton(
            tooltip: 'Thử phát âm',
            onPressed: busy ? null : _openG2p,
            icon: const Icon(Icons.spellcheck),
          ),
          IconButton(
            tooltip: 'Chia sẻ số liệu JSON',
            onPressed: busy || (report?.results.isEmpty ?? true)
                ? null
                : _share,
            icon: const Icon(Icons.share),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_error case final error?)
            Text(
              'Lỗi: $error',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (report == null && _error == null) ...[
            const Text('Đang chép model ra bộ nhớ máy (chỉ lần mở đầu)…'),
            const LinearProgressIndicator(),
          ],
          if (report != null) ...[
            Text('${report.device} · ${report.os} · RAM ${report.ramMb} MB'),
            if (!report.countsForGate)
              const Text('Máy ảo hoặc bản debug: số đo không dùng cho Gate 1.'),
            if (_models.isEmpty)
              const Text(
                'Bản cài chưa có model. Chạy tool/fetch_models.py rồi build lại.',
              ),
            for (final m in _models)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(m.label),
                value: _selected.contains(m),
                onChanged: busy
                    ? null
                    : (on) => setState(
                        () => on! ? _selected.add(m) : _selected.remove(m),
                      ),
              ),
            Row(
              children: [
                const Text('Số luồng'),
                const SizedBox(width: 12),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 2, label: Text('2')),
                    ButtonSegment(value: 4, label: Text('4')),
                  ],
                  selected: {_threads},
                  onSelectionChanged: busy
                      ? null
                      : (v) => setState(() => _threads = v.single),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: busy || _selected.isEmpty ? null : _benchmark,
              child: const Text('Benchmark'),
            ),
            if (_running case final label?) ...[
              const SizedBox(height: 12),
              Text('Đang đo $label'),
              const LinearProgressIndicator(),
            ],
            for (final r in report.results.reversed)
              ResultCard(result: r, active: busy, onPlay: _play),
          ],
        ],
      ),
    );
  }
}

class ResultCard extends StatelessWidget {
  const ResultCard({
    required this.result,
    required this.active,
    required this.onPlay,
    super.key,
  });

  final ModelResult result;

  /// Đang có phép đo chạy: `running` là bình thường và không cho phát, để
  /// việc phát âm thanh không làm sai số đo.
  final bool active;
  final void Function(String path) onPlay;

  @override
  Widget build(BuildContext context) {
    final r = result;
    final mb = r.peakRss ~/ (1024 * 1024);
    return Card(
      margin: const EdgeInsets.only(top: 16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${r.modelId} · ${r.threads} luồng'
              '${r.releaseBuild ? '' : ' · bản debug'}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              'Load ${r.loadMs.round()} ms · '
              'RTF ${r.rtf?.toStringAsFixed(2) ?? '…'} · '
              'RAM peak $mb MB · UI trễ ${r.maxUiGapMs} ms',
            ),
            if (r.error case final error?) Text('Lỗi: $error'),
            if (r.status == RunStatus.running && !active)
              const Text('App bị dừng giữa chừng, có thể do hết RAM.'),
            for (final s in [...r.passages, ...r.samples])
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(_title(s.id)),
                subtitle: Text(
                  '${s.voice} · RTF ${s.rtf.toStringAsFixed(2)} · '
                  '${(s.audioMs / 1000).toStringAsFixed(1)} giây',
                ),
                trailing: s.file == null
                    ? null
                    : IconButton(
                        tooltip: 'Nghe ${s.id}',
                        onPressed: active ? null : () => onPlay(s.file!),
                        icon: const Icon(Icons.play_arrow),
                      ),
              ),
          ],
        ),
      ),
    );
  }

  static String _title(String id) {
    for (final s in samples) {
      if (s.id == id) return s.display;
    }
    return 'Đoạn 100 từ ($id)';
  }
}
