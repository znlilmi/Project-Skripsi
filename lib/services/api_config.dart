import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:device_info_plus/device_info_plus.dart';

class ApiConfig {
  // =====================================================
  // CARA PAKAI:
  // 1. Emulator Android  → langsung jalan, tidak perlu setting apa-apa.
  // 2. HP Fisik via USB   → jalankan perintah ini di CMD SEKALI sebelum flutter run:
  //       adb reverse tcp:80 tcp:80
  //    Setelah itu app otomatis bisa akses server laptop.
  //    Tidak perlu ubah IP meskipun ganti jaringan/Wi-Fi!
  // =====================================================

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
      debugPrint('📱 ApiConfig: ${_isRunningOnEmulator ? "EMULATOR" : "HP FISIK (pastikan adb reverse tcp:80 tcp:80)"}');
    }
  }

  static String get baseUrl {
    if (kIsWeb) {
      return 'http://localhost/pam-mobile';
    } else if (Platform.isAndroid) {
      // Emulator: 10.0.2.2 = alias ke localhost PC
      // HP Fisik: 127.0.0.1 = localhost via adb reverse (USB forwarding)
      final ip = _isRunningOnEmulator ? '10.0.2.2' : '127.0.0.1';
      return 'http://$ip/pam-mobile';
    } else {
      return 'http://localhost/pam-mobile';
    }
  }

  static String get apiUrl => '$baseUrl/api';
}
