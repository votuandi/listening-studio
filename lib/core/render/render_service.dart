import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/generated/app_localizations.dart';
import 'lesson_renderer.dart';

/// Giữ app chạy khi giáo viên rời app hoặc tắt màn hình trong lúc tạo bài. Mã
/// native: `RenderService.kt` và `AppDelegate.swift`. Hỏng thì việc tạo bài vẫn
/// chạy, chỉ là hệ điều hành có thể tạm dừng app ở nền.
abstract interface class RenderService {
  /// Được gọi khi hệ điều hành sắp tạm dừng app: iOS chỉ cho khoảng 30 giây.
  set onExpire(void Function()? callback);

  /// Bắt đầu, hoặc cập nhật nếu đã chạy.
  Future<void> show(String title, RenderProgress progress);

  /// Báo một bài đã xong hay hỏng khi app không ở trước mặt giáo viên.
  Future<void> announce(int projectId, String title, {required bool isDone});

  Future<void> stop();
}

class NativeRenderService implements RenderService {
  NativeRenderService(this._l10n) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'expired') _onExpire?.call();
    });
  }

  static const _channel = MethodChannel('listening_studio/render');

  final AppLocalizations _l10n;
  void Function()? _onExpire;

  @override
  set onExpire(void Function()? callback) => _onExpire = callback;

  @override
  Future<void> show(String title, RenderProgress progress) => _invoke('show', {
    'title': _l10n.renderNotification(title, progress.percent),
    'text': progress.total == 0
        ? _l10n.renderStagePreparing
        : _l10n.renderSentenceCount(progress.current, progress.total),
    'percent': progress.percent,
  });

  @override
  Future<void> announce(int projectId, String title, {required bool isDone}) =>
      _invoke('announce', {
        'id': projectId,
        'title': isDone
            ? _l10n.renderDoneNotice(title)
            : _l10n.renderFailedNotice(title),
      });

  @override
  Future<void> stop() => _invoke('stop');

  Future<void> _invoke(String method, [Object? arguments]) async {
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } on PlatformException {
      // Không có thông báo thì vẫn tạo bài.
    } on MissingPluginException {
      // Nền tảng không có phần native.
    }
  }
}

final renderServiceProvider = Provider<RenderService>(
  (ref) => NativeRenderService(
    lookupAppLocalizations(AppLocalizations.supportedLocales.first),
  ),
);
