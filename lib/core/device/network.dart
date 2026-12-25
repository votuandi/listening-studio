import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum NetworkType {
  /// Wi-Fi hoặc mạng dây.
  wifi,
  mobile,
  offline,

  /// Có mạng nhưng hệ điều hành không cho biết loại, ví dụ VPN trên iOS.
  unknown;

  static NetworkType from(List<ConnectivityResult> results) {
    if (results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet)) {
      return wifi;
    }
    if (results.contains(ConnectivityResult.mobile)) return mobile;
    if (results.contains(ConnectivityResult.none)) return offline;
    return unknown;
  }
}

abstract interface class NetworkMonitor {
  Future<NetworkType> current();
  Stream<NetworkType> get changes;
}

class _DeviceNetworkMonitor implements NetworkMonitor {
  final _connectivity = Connectivity();

  @override
  Future<NetworkType> current() async {
    try {
      return NetworkType.from(await _connectivity.checkConnectivity());
    } on Exception {
      return NetworkType.unknown;
    }
  }

  @override
  Stream<NetworkType> get changes =>
      _connectivity.onConnectivityChanged.map(NetworkType.from);
}

final networkMonitorProvider = Provider<NetworkMonitor>(
  (ref) => _DeviceNetworkMonitor(),
);

/// Loại mạng để hiển thị, cập nhật khi mạng đổi. Trước khi tải phải hỏi lại
/// [NetworkMonitor.current].
final networkTypeProvider = StreamProvider.autoDispose<NetworkType>((
  ref,
) async* {
  final monitor = ref.watch(networkMonitorProvider);
  yield await monitor.current();
  yield* monitor.changes;
});
