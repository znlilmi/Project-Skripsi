import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:device_info_plus/device_info_plus.dart';

class ApiConfig {
  // =====================================================
  // KONFIGURASI SERVER (Sesuaikan di sini jika tidak bisa konek)
  // =====================================================
  
  // 1. Port server web Laptop/PC Anda (Default XAMPP/Laragon biasanya 80)
  static const String serverPort = '80'; 

  // 2. IP Laptop Anda untuk HP Fisik via Wi-Fi (jika tidak menggunakan kabel USB + adb reverse)
  //    Cari IP laptop Anda dengan mengetik 'ipconfig' di Command Prompt PC/Laptop
  static const String customLaptopIp = '192.168.1.8'; // IP laptop lokal Anda (IPv4: 192.168.1.8)

  // =====================================================
  // CARA PAKAI PADA HP FISIK:
  //
  // CARA A: Lewat Kabel USB (Rekomendasi - Instan & Tanpa ubah IP)
  // Jalankan perintah ini di CMD/PowerShell laptop Anda SEBELUM 'flutter run':
  //    adb reverse tcp:80 tcp:80
  //    (Sesuaikan port jika server port Anda bukan 80, misal: adb reverse tcp:8080 tcp:8080)
  //
  // CARA B: Lewat Wi-Fi yang Sama (Tanpa Kabel USB)
  // 1. Pastikan HP dan Laptop terhubung ke Wi-Fi yang sama.
  // 2. Ganti 'customLaptopIp' di atas dengan IP lokal laptop Anda (misal: '192.168.1.15').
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
