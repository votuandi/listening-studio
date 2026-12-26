/// Hạn của một lần chờ việc thật (isolate, tệp) trong test. Test luôn chờ đúng
/// điều kiện; hạn này chỉ để báo lỗi rõ trước khi test hết giờ (30 giây). Đừng
/// đặt ngắn hơn: lúc đĩa bận, một lần ghi có `flush` từng đứng 12 giây.
class Patience {
  final _watch = Stopwatch()..start();

  bool get isOver => _watch.elapsed.inSeconds >= 25;
}
