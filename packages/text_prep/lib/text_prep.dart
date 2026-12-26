/// Chuẩn bị văn bản cho TTS: tách đoạn, tách câu, chuẩn hoá và đổi thành âm vị.
///
/// Thuần Dart, không import Flutter. Chữ hiển thị là kết quả của
/// [splitSentences]; chữ đưa vào TTS là [explain] của từng câu, rồi qua [G2p].
library;

import 'src/g2p.dart';
import 'src/normalize.dart';
import 'src/split.dart';

export 'src/g2p.dart';
export 'src/normalize.dart';
export 'src/split.dart' hide letterLabels, splitLong;
