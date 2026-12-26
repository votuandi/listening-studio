import 'package:unorm_dart/unorm_dart.dart' as unorm;

final _notAscii = RegExp(r'[^\x00-\x7F]');
final _marks = RegExp(r'\p{M}+', unicode: true);

/// Bỏ dấu của chữ viết thường: "nguyễn" thành "nguyen".
String foldMarks(String lower) => _notAscii.hasMatch(lower)
    ? unorm
          .nfd(lower)
          .replaceAll(_marks, '')
          .replaceAllMapped(
            RegExp('[đðøłıæœß]'),
            (m) => const {
              'đ': 'd', 'ð': 'd', 'ø': 'o', 'ł': 'l', 'ı': 'i', 'æ': 'ae', //
              'œ': 'oe', 'ß': 'ss',
            }[m[0]]!,
          )
    : lower;
