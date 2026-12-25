import 'dart:io';
import 'dart:math';

/// App ở nền quá lâu thì giải phóng model.
const ttsReleaseAfter = Duration(minutes: 5);

/// Số âm vị tối đa cho một lần đọc. Kitten làm sập cả app khi vượt khoảng 505
/// (đo với bản int8), Kokoro giới hạn 510.
const ttsMaxPhonemes = 500;

/// Số luồng tính toán. Giá trị tạm cho đến khi đo trên máy thật (US-01): dùng
/// tối đa nửa số nhân để giao diện còn chỗ chạy.
int ttsThreadCount() => min(4, max(1, Platform.numberOfProcessors ~/ 2));
