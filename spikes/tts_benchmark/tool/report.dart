// Gộp các tệp JSON chia sẻ từ app thành bảng Markdown cho báo cáo.
//
//   dart run tool/report.dart may1.json may2.json ...
import 'dart:convert';
import 'dart:io';

import 'package:tts_benchmark/src/result.dart';

void main(List<String> files) {
  stdout.write(
    markdownTable([
      for (final f in files)
        DeviceReport.fromJson(
          jsonDecode(File(f).readAsStringSync()) as Map<String, dynamic>,
        ),
    ]),
  );
}
