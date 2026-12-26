import 'package:text_prep/text_prep.dart';

import 'vietnamese_text.dart';

/// Từ điển ngắn hơn chừng này thì xếp ngay trên main isolate.
const maxInstantRules = 200;

/// Các mục của từ điển phát âm, xếp theo bảng chữ cái tiếng Việt và tính sẵn mọi
/// thứ để tìm, nên gõ một phím chỉ phải lướt qua danh sách.
class DictionaryIndex {
  factory DictionaryIndex(List<ReadingRule> rules) {
    final sorted = [
      for (final rule in rules)
        (
          rule: rule,
          order: vietnameseSortKey(rule.word),
          search: foldVietnamese('${rule.word}\n${rule.reading}'),
        ),
    ]..sort((a, b) => compareSortKeys(a.order, b.order));
    final byKey = <String, List<ReadingRule>>{};
    for (final rule in rules) {
      (byKey[dictionaryKey(rule.word)] ??= []).add(rule);
    }
    return DictionaryIndex._(
      [for (final entry in sorted) entry.rule],
      [for (final entry in sorted) entry.search],
      byKey,
    );
  }

  const DictionaryIndex._(this.rules, this._search, this._byKey);

  /// Đã xếp thứ tự.
  final List<ReadingRule> rules;
  final List<String> _search;
  final Map<String, List<ReadingRule>> _byKey;

  /// Các mục có [query] trong từ gốc hoặc cách đọc, không phân biệt hoa thường.
  List<ReadingRule> find(String query) {
    final wanted = foldVietnamese(query.trim());
    if (wanted.isEmpty) return rules;
    return [
      for (final (i, text) in _search.indexed)
        if (text.contains(wanted)) rules[i],
    ];
  }

  /// Các mục trùng từ gốc với [rule], xem [sameWord].
  Iterable<ReadingRule> sameAs(ReadingRule rule) =>
      _byKey[dictionaryKey(rule.word)]?.where(
        (other) => sameWord(other, rule),
      ) ??
      const [];
}
