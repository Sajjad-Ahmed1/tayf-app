import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:network_info_plus/network_info_plus.dart';

class NetworkInfoData {
  final String? ssid; // current Wi‑Fi name (needs location permission)
  final String? gatewayIp; // router IP
  final String? ipAddress;
  final bool onWifi;
  final bool online; // any connection type
  const NetworkInfoData({this.ssid, this.gatewayIp, this.ipAddress, required this.onWifi, required this.online});
}

/// Current connection info. SSID requires location permission on both
/// platforms; on iOS it also requires the "Access WiFi Information" entitlement.
class NetworkService {
  final _info = NetworkInfo();

  Stream<bool> get onWifiStream =>
      Connectivity().onConnectivityChanged.map((r) => r.contains(ConnectivityResult.wifi)).distinct();

  Future<NetworkInfoData> current() async {
    final r = await Connectivity().checkConnectivity();
    final wifi = r.contains(ConnectivityResult.wifi);
    final online = r.any((e) => e != ConnectivityResult.none);
    String? ssid, gw, ip;
    if (wifi) {
      try {
        ssid = _cleanSsid(await _info.getWifiName());
        gw = await _info.getWifiGatewayIP();
        ip = await _info.getWifiIP();
      } catch (_) {}
    }
    if (gw == '0.0.0.0') gw = null;
    return NetworkInfoData(ssid: ssid, gatewayIp: gw, ipAddress: ip, onWifi: wifi, online: online);
  }

  /// Android wraps the name in quotes and returns `<unknown ssid>` without permission.
  static String? _cleanSsid(String? s) {
    if (s == null) return null;
    final v = s.replaceAll('"', '').trim();
    if (v.isEmpty || v == '<unknown ssid>' || v == '0x') return null;
    return v;
  }
}
