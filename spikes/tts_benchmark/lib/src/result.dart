/// Số liệu benchmark, đọc ghi JSON và bảng Markdown cho báo cáo.
library;

const _mb = 1024 * 1024;

class Synthesis {
  const Synthesis({
    required this.id,
    required this.voice,
    required this.elapsedMs,
    required this.audioMs,
    this.file,
  });

  Synthesis.fromJson(Map<String, dynamic> j)
    : this(
        id: j['id'] as String,
        voice: j['voice'] as String,
        elapsedMs: (j['elapsed_ms'] as num).toDouble(),
        audioMs: (j['audio_ms'] as num).toDouble(),
        file: j['file'] as String?,
      );

  final String id;
  final String voice;
  final double elapsedMs;
  final double audioMs;
  final String? file;

  /// Thời gian sinh / thời lượng audio; dưới 1 là nhanh hơn thời gian thực.
  /// Không có audio là lỗi, không phải nhanh vô hạn.
  double get rtf => audioMs > 0 ? elapsedMs / audioMs : double.infinity;

  Map<String, dynamic> toJson() => {
    'id': id,
    'voice': voice,
    'elapsed_ms': elapsedMs,
    'audio_ms': audioMs,
    if (file != null) 'file': file,
  };
}

enum RunStatus { running, done, failed }

class ModelResult {
  ModelResult({
    required this.modelId,
    required this.threads,
    required this.modelBytes,
    required this.releaseBuild,
    this.status = RunStatus.running,
    this.error,
    this.loadMs = 0,
    this.baselineRss = 0,
    this.peakRss = 0,
    this.maxUiGapMs = 0,
    List<Synthesis>? passages,
    List<Synthesis>? samples,
  }) : passages = passages ?? [],
       samples = samples ?? [];

  /// Tệp cũ không có cờ theo kết quả thì dùng [reportRelease] của cả báo cáo.
  ModelResult.fromJson(Map<String, dynamic> j, {required bool reportRelease})
    : this(
        modelId: j['model'] as String,
        threads: j['threads'] as int,
        modelBytes: j['model_bytes'] as int,
        releaseBuild: j['release_build'] as bool? ?? reportRelease,
        status: RunStatus.values.byName(j['status'] as String),
        error: j['error'] as String?,
        loadMs: (j['load_ms'] as num).toDouble(),
        baselineRss: j['baseline_rss'] as int,
        peakRss: j['peak_rss'] as int,
        maxUiGapMs: j['max_ui_gap_ms'] as int,
        passages: _list(j['passages']),
        samples: _list(j['samples']),
      );

  static List<Synthesis> _list(Object? json) => [
    for (final s in json! as List)
      Synthesis.fromJson(s as Map<String, dynamic>),
  ];

  final String modelId;
  final int threads;
  final int modelBytes;

  /// Loại build lúc đo, không phải bản đang mở: cài đè bản release giữ lại
  /// kết quả đo bằng bản debug.
  final bool releaseBuild;

  /// `running` còn trong tệp sau khi mở lại app nghĩa là hệ điều hành đã dừng
  /// app giữa chừng, thường vì hết RAM.
  RunStatus status;
  String? error;
  double loadMs;
  int baselineRss;
  int peakRss;

  /// Lần main isolate bị trễ lâu nhất trong lúc đo.
  int maxUiGapMs;
  final List<Synthesis> passages;
  final List<Synthesis> samples;

  /// Trung vị RTF của các lần đọc đoạn 100 từ.
  double? get rtf {
    if (passages.isEmpty) return null;
    final sorted = [for (final p in passages) p.rtf]..sort();
    final mid = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[mid]
        : (sorted[mid - 1] + sorted[mid]) / 2;
  }

  Map<String, dynamic> toJson() => {
    'model': modelId,
    'threads': threads,
    'model_bytes': modelBytes,
    'release_build': releaseBuild,
    'status': status.name,
    if (error != null) 'error': error,
    'load_ms': loadMs,
    'baseline_rss': baselineRss,
    'peak_rss': peakRss,
    'max_ui_gap_ms': maxUiGapMs,
    'passages': [for (final p in passages) p.toJson()],
    'samples': [for (final s in samples) s.toJson()],
  };
}

class DeviceReport {
  DeviceReport({
    required this.device,
    required this.os,
    required this.ramMb,
    required this.physical,
    required this.releaseBuild,
    required this.results,
  });

  DeviceReport.fromJson(Map<String, dynamic> j)
    : this(
        device: j['device'] as String,
        os: j['os'] as String,
        ramMb: j['ram_mb'] as int,
        physical: j['physical'] as bool,
        releaseBuild: j['release_build'] as bool,
        results: [
          for (final r in j['results'] as List)
            ModelResult.fromJson(
              r as Map<String, dynamic>,
              reportRelease: j['release_build'] as bool,
            ),
        ],
      );

  final String device;
  final String os;
  final int ramMb;
  final bool physical;

  /// Loại build đang mở; mỗi kết quả giữ cờ riêng.
  final bool releaseBuild;
  final List<ModelResult> results;

  /// Chỉ số liệu máy thật với bản không phải debug mới dùng được cho Gate 1.
  bool get countsForGate => physical && releaseBuild;

  bool resultCountsForGate(ModelResult r) => physical && r.releaseBuild;

  Map<String, dynamic> toJson() => {
    'device': device,
    'os': os,
    'ram_mb': ramMb,
    'physical': physical,
    'release_build': releaseBuild,
    'results': [for (final r in results) r.toJson()],
  };
}

String markdownTable(Iterable<DeviceReport> reports) {
  final out = StringBuffer(
    '| Máy | HĐH | RAM (MB) | Model | Luồng | Load (ms) | RTF 100 từ | '
    'RAM nền → peak (MB) | Model (MB) | UI trễ tối đa (ms) | Dùng cho Gate 1 |\n'
    '| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |\n',
  );
  for (final d in reports) {
    for (final r in d.results) {
      final done = r.status == RunStatus.done;
      final rtf = done
          ? r.rtf?.toStringAsFixed(2) ?? '—'
          : (r.status == RunStatus.failed ? 'lỗi' : 'bị dừng giữa chừng');
      out.writeln(
        '| ${d.device} | ${d.os} | ${d.ramMb} | ${r.modelId} | ${r.threads} | '
        '${r.loadMs.round()} | $rtf | '
        '${r.baselineRss ~/ _mb} → ${r.peakRss ~/ _mb} | '
        '${(r.modelBytes / _mb).toStringAsFixed(0)} | ${r.maxUiGapMs} | '
        '${d.resultCountsForGate(r) ? 'có' : 'không'} |',
      );
    }
  }
  return out.toString();
}
