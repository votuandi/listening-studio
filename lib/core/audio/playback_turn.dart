/// Mỗi lúc chỉ một trình phát trong app được kêu: nghe thử giọng, nghe thử câu,
/// câu mẫu của gói và bài nghe. Hệ điều hành chỉ phân xử giữa các app, không
/// phân xử giữa các trình phát trong cùng một app.
class PlaybackTurn {
  Future<void> Function()? _stop;

  /// Gọi ngay trước khi phát. Dừng trình phát đang giữ lượt bằng hàm nó đã đưa;
  /// [stop] sẽ được gọi khi trình phát khác cần kêu.
  Future<void> take(Future<void> Function() stop) async {
    final last = _stop;
    if (last == stop) return;
    _stop = stop;
    await last?.call();
  }
}

/// Dùng chung cho cả tiến trình, như loa của máy.
final playbackTurn = PlaybackTurn();
