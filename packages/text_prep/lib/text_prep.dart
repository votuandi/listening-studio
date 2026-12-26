/// Chuẩn bị văn bản cho TTS: tách đoạn, tách câu, chuẩn hoá và đổi thành âm vị.
///
/// Thuần Dart, không import Flutter. Chữ hiển thị là kết quả của
/// [splitSentences] (transcript thì qua [transcriptText]); chữ đưa vào TTS là
/// các phần của [readSentence], đã tách tag và chuẩn hoá, rồi qua [G2p].
library;

import 'src/g2p.dart';
import 'src/sentence.dart';
import 'src/split.dart';
import 'src/tags.dart';

export 'src/dictionary.dart' hide DictionaryPass;
export 'src/g2p.dart';
export 'src/normalize.dart';
export 'src/sentence.dart';
export 'src/split.dart' hide letterLabels, splitLong;
export 'src/tags.dart' hide scanTags;
