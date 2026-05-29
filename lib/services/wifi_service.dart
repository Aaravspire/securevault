import 'package:network_info_plus/network_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import 'storage_service.dart';

class WifiCheckResult {
  final String? currentWifi;
  final String? trustedWifi;
  final bool permissionGranted;

  const WifiCheckResult({
    required this.currentWifi,
    required this.trustedWifi,
    required this.permissionGranted,
  });

  bool get hasTrustedWifiSet {
    return trustedWifi != null && trustedWifi!.isNotEmpty;
  }

  bool get isOnTrustedWifi {
    if (!hasTrustedWifiSet || currentWifi == null) {
      return false;
    }

    return currentWifi == trustedWifi;
  }

  String get message {
    if (!permissionGranted) {
      return 'Wi-Fi permission not granted. Master key is still required.';
    }

    if (currentWifi == null) {
      return 'Wi-Fi not detected. Master key is still required.';
    }

    if (!hasTrustedWifiSet) {
      return 'Connected to $currentWifi. No trusted Wi-Fi set yet.';
    }

    if (isOnTrustedWifi) {
      return 'Connected to trusted Wi-Fi: $currentWifi';
    }

    return 'Connected to $currentWifi. This is not your trusted Wi-Fi.';
  }
}

class WifiService {
  WifiService._privateConstructor();

  static final WifiService instance = WifiService._privateConstructor();

  final NetworkInfo _networkInfo = NetworkInfo();

  Future<bool> requestWifiPermission() async {
    var status = await Permission.location.status;

    if (status.isGranted) {
      return true;
    }

    status = await Permission.location.request();

    return status.isGranted;
  }

  Future<String?> getCurrentWifiName() async {
    final permissionGranted = await requestWifiPermission();

    if (!permissionGranted) {
      return null;
    }

    final wifiName = await _networkInfo.getWifiName();

    return _cleanSsid(wifiName);
  }

  Future<void> setTrustedWifi(String wifiName) async {
    final cleaned = _cleanSsid(wifiName) ?? wifiName.trim();

    await StorageService.setString(
      StorageService.keyTrustedWifi,
      cleaned,
    );
  }

  Future<void> setCurrentWifiAsTrusted() async {
    final currentWifi = await getCurrentWifiName();

    if (currentWifi == null || currentWifi.isEmpty) {
      throw StateError('No Wi-Fi network detected.');
    }

    await setTrustedWifi(currentWifi);
  }

  Future<String?> getTrustedWifi() async {
    final trustedWifi = await StorageService.getString(
      StorageService.keyTrustedWifi,
      def: '',
    );

    if (trustedWifi.trim().isEmpty) {
      return null;
    }

    return trustedWifi;
  }

  Future<void> clearTrustedWifi() async {
    await StorageService.remove(StorageService.keyTrustedWifi);
  }

  Future<WifiCheckResult> checkTrustedWifi() async {
    final permissionGranted = await requestWifiPermission();
    final trustedWifi = await getTrustedWifi();

    if (!permissionGranted) {
      return WifiCheckResult(
        currentWifi: null,
        trustedWifi: trustedWifi,
        permissionGranted: false,
      );
    }

    final currentWifi = await getCurrentWifiName();

    return WifiCheckResult(
      currentWifi: currentWifi,
      trustedWifi: trustedWifi,
      permissionGranted: true,
    );
  }

  String? _cleanSsid(String? ssid) {
    if (ssid == null) {
      return null;
    }

    final cleaned = ssid.replaceAll('"', '').trim();

    if (cleaned.isEmpty || cleaned == '<unknown ssid>') {
      return null;
    }

    return cleaned;
  }
}