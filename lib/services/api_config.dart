import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:device_info_plus/device_info_plus.dart';

class ApiConfig {
  // Port server web lokal (Default XAMPP: 80)
  static const String serverPort = '80'; 

  // IP lokal laptop jika testing di HP fisik via Wi-Fi
  static const String customLaptopIp = '192.168.1.8'; 

  static bool _isRunningOnEmulator = false;
  static bool _initialized = false;

  /// Panggil sekali di main() sebelum runApp
  static Future<void> init() async {
    if (!_initialized) {
      if (!kIsWeb && Platform.isAndroid) {
        final info = await DeviceInfoPlugin().androidInfo;
        _isRunningOnEmulator = !info.isPhysicalDevice;
      }
      _initialized = true;
      debugPrint('📱 ApiConfig: ${_isRunningOnEmulator ? "EMULATOR" : "HP FISIK"}');
    }
  }

  static String get baseUrl {
    if (kIsWeb) {
      return 'http://localhost/pam-mobile';
    } else if (Platform.isAndroid) {
      // Jika emulator: 10.0.2.2 (alias ke localhost PC)
      // Jika HP Fisik: menggunakan customLaptopIp (bisa 127.0.0.1 untuk adb reverse atau IP Wi-Fi)
      final ip = _isRunningOnEmulator ? '10.0.2.2' : customLaptopIp;
      final portSuffix = serverPort == '80' ? '' : ':$serverPort';
      return 'http://$ip$portSuffix/pam-mobile';
    } else {
      return 'http://localhost/pam-mobile';
    }
  }

  static String get apiUrl => '$baseUrl/api';
}
