import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/device/network.dart';

void main() {
  test('đọc loại mạng, kể cả khi bật VPN', () {
    for (final (results, expected) in [
      ([ConnectivityResult.wifi], NetworkType.wifi),
      ([ConnectivityResult.ethernet], NetworkType.wifi),
      ([ConnectivityResult.mobile], NetworkType.mobile),
      ([ConnectivityResult.mobile, ConnectivityResult.vpn], NetworkType.mobile),
      ([ConnectivityResult.wifi, ConnectivityResult.mobile], NetworkType.wifi),
      ([ConnectivityResult.none], NetworkType.offline),
      ([ConnectivityResult.vpn], NetworkType.unknown),
    ]) {
      expect(NetworkType.from(results), expected, reason: '$results');
    }
  });
}
