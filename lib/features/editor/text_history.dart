import 'package:flutter/widgets.dart';

/// Lịch sử hoàn tác của khung soạn. `UndoHistoryController` của Flutter ghi trễ
/// nửa giây nên hoàn tác ngay sau khi gõ sẽ mất hẳn chữ vừa gõ; ở đây bước cuối
/// luôn là chữ đang có trên màn hình nên làm lại được.
class TextHistory {
  TextHistory(TextEditingValue initial, {this._clock = DateTime.now})
    : _steps = [_step(initial)];

  static const groupDuration = Duration(milliseconds: 500);
  static const maxSteps = 200;

  final DateTime Function() _clock;
  final List<TextEditingValue> _steps;
  int _index = 0;

  /// Lúc bắt đầu bước đang gộp; null thì lần gõ sau mở bước mới.
  DateTime? _groupStart;
  bool _groupDeletes = false;

  bool get canUndo => _index > 0;
  bool get canRedo => _index < _steps.length - 1;

  /// Ghi lại [value] khi chữ đã đổi. Các lần gõ sát nhau gộp thành một bước;
  /// xoá không gộp với gõ, để chữ vừa gõ rồi xoá vẫn lấy lại được.
  void record(TextEditingValue value) {
    final last = _steps[_index].text;
    if (value.text == last) return;
    final now = _clock();
    final deletes = value.text.length < last.length;
    final start = _groupStart;
    final step = _step(value);
    if (start != null &&
        deletes == _groupDeletes &&
        now.difference(start).abs() < groupDuration) {
      _steps[_index] = step;
      return;
    }
    _steps
      ..removeRange(_index + 1, _steps.length)
      ..add(step);
    if (_steps.length > maxSteps) _steps.removeAt(0);
    _index = _steps.length - 1;
    _groupStart = now;
    _groupDeletes = deletes;
  }

  /// Lần đổi chữ kế tiếp là một bước riêng, không gộp với lần gõ trước.
  void startStep() => _groupStart = null;

  TextEditingValue undo() => _move(canUndo ? -1 : 0);

  TextEditingValue redo() => _move(canRedo ? 1 : 0);

  TextEditingValue _move(int offset) {
    _groupStart = null;
    return _steps[_index += offset];
  }

  /// Bỏ phần đang soạn của bàn phím. Con trỏ chưa đặt thì để ở cuối, vì trả lại
  /// vị trí không hợp lệ sẽ làm mất con trỏ.
  static TextEditingValue _step(TextEditingValue value) => value.copyWith(
    composing: TextRange.empty,
    selection: value.selection.isValid
        ? null
        : TextSelection.collapsed(offset: value.text.length),
  );
}
