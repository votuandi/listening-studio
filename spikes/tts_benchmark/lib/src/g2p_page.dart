import 'dart:async';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'g2p.dart';
import 'g2p_check.dart';
import 'g2p_speech.dart';
import 'models.dart';

/// Màn thử G2P của US-02: nhập danh sách từ, xem từ đọc sai, nghe từng từ.
class G2pPage extends StatefulWidget {
  const G2pPage({this.modelDir, this.bundle, super.key});

  /// Thư mục Kokoro trên đĩa; null thì chỉ xem phiên âm, không nghe được.
  final String? modelDir;
  final AssetBundle? bundle;

  @override
  State<G2pPage> createState() => _G2pPageState();
}

class _G2pPageState extends State<G2pPage> {
  final _words = TextEditingController();
  final _player = AudioPlayer();
  G2p? _g2p;
  G2pReport? _report;
  String? _error;
  var _speaking = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _words.dispose();
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _load() async {
    final bundle = widget.bundle ?? rootBundle;
    try {
      final list = await bundle.loadString('assets/g2p/exam_words.tsv');
      final dict = await bundle.loadString(
        'assets/g2p/cmudict.dict',
        cache: false,
      );
      final g2p = await _parse(dict);
      if (!mounted) return;
      setState(() {
        _words.text = list
            .split('\n')
            .where((l) => l.isNotEmpty && !l.startsWith('#'))
            .join('\n');
        _g2p = g2p;
      });
    } on FlutterError {
      if (!mounted) return;
      setState(
        () => _error =
            'Bản cài thiếu CMUdict. Chạy tool/fetch_g2p.py rồi '
            'build lại.',
      );
    }
  }

  // Hàm tĩnh: closure gửi sang isolate không được kéo theo State.
  static Future<G2p> _parse(String dict) => Isolate.run(() => G2p.parse(dict));

  void _check() {
    FocusScope.of(context).unfocus();
    setState(() => _report = G2pReport.run(_g2p!, parseWordList(_words.text)));
  }

  Future<void> _speak(String phonemes, Accent accent) async {
    setState(() {
      _speaking = true;
      _error = null;
    });
    try {
      final file = '${(await getTemporaryDirectory()).path}/g2p.wav';
      await speakOnce(
        modelDir: widget.modelDir!,
        phonemes: phonemes,
        accent: accent,
        file: file,
      );
      await _player.setFilePath(file);
      unawaited(_player.play());
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _speaking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    // Từ sai lên đầu để người nghe kiểm trước.
    final rows = [...?report?.rows]
      ..sort((a, b) => _rank(a).compareTo(_rank(b)));
    return Scaffold(
      appBar: AppBar(title: const Text('Thử phát âm (US-02)')),
      body: Column(
        children: [
          // Ghim ở trên: người dùng bấm nghe khi đang cuộn giữa danh sách.
          if (_speaking) const LinearProgressIndicator(),
          if (_error case final error?)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Lỗi: $error',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.all(16),
                  sliver: SliverList.list(
                    children: [
                      TextField(
                        controller: _words,
                        minLines: 4,
                        maxLines: 8,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          labelText: 'Mỗi dòng một từ',
                          helperText: 'Thêm phiên âm Mỹ và Anh sau phím Tab để đối chiếu.',
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _g2p == null ? null : _check,
                        child: const Text('Kiểm phát âm'),
                      ),
                      if (report != null) ...[
                        const SizedBox(height: 16),
                        for (final a in Accent.values)
                          Text(_summary(report, a)),
                        Text(
                          report.passes ? 'Đạt ngưỡng 2%' : 'Vượt ngưỡng 2%',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ],
                  ),
                ),
                SliverList.builder(
                  itemCount: rows.length,
                  itemBuilder: (context, i) => _WordTile(
                    rows[i],
                    onSpeak: widget.modelDir == null || _speaking
                        ? null
                        : _speak,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static int _rank(WordResult r) => Accent.values
      .map(
        (a) => switch (r.verdict(a)) {
          Verdict.unreadable => 0,
          Verdict.wrong => 1,
          Verdict.noReference => 2,
          Verdict.correct => 3,
        },
      )
      .reduce((a, b) => a < b ? a : b);

  static String _summary(G2pReport r, Accent a) {
    final missing = r.rows.length - r.checked(a);
    return '${_name(a)}: sai ${r.wrong(a).length}/${r.checked(a)} từ '
        '(${(r.errorRate(a) * 100).toStringAsFixed(1)}%)'
        '${missing == 0 ? '' : ', $missing từ chưa có phiên âm đối chiếu'}';
  }
}

String _name(Accent a) => a == Accent.us ? 'Anh-Mỹ' : 'Anh-Anh';

class _WordTile extends StatelessWidget {
  const _WordTile(this.result, {required this.onSpeak});
  final WordResult result;
  final void Function(String phonemes, Accent accent)? onSpeak;

  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    title: Text(result.entry.word),
    subtitle: Text(Accent.values.map(_line).join('\n')),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final a in Accent.values)
          IconButton(
            tooltip: 'Nghe ${result.entry.word} ${_name(a)}',
            onPressed: onSpeak == null || result.spoken(a) == null
                ? null
                : () => onSpeak!(result.spoken(a)!.phonemes, a),
            icon: Text(a == Accent.us ? 'US' : 'UK'),
          ),
      ],
    ),
  );

  String _line(Accent a) {
    final said = result.spoken(a)?.phonemes;
    return switch (result.verdict(a)) {
      Verdict.correct => '${_name(a)}: $said',
      Verdict.noReference => '${_name(a)}: $said (chưa đối chiếu)',
      Verdict.unreadable => '${_name(a)}: không đọc được',
      Verdict.wrong =>
        '${_name(a)}: sai, đọc $said, đúng là ${result.entry.reference(a)}',
    };
  }
}
