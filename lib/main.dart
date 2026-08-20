import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'pages/splash_page.dart';
import 'services/api_config.dart';
import 'services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // Inisialisasi format tanggal lokal (Indonesia & US)
    await initializeDateFormatting('id_ID', null);
    await initializeDateFormatting('en_US', null);
  } catch (e) {
    debugPrint('Error init date formatting: $e');
  }

  try {
    // Deteksi otomatis environment emulator vs HP fisik
    await ApiConfig.init();
  } catch (e) {
    debugPrint('Error init ApiConfig: $e');
  }

  try {
    // Inisialisasi local notifications service
    await NotificationService.init();
  } catch (e) {
    debugPrint('Error init NotificationService: $e');
  }

  // Set status bar transparan
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  runApp(const AbsensiBandarmasih());
}

class AbsensiBandarmasih extends StatelessWidget {
  const AbsensiBandarmasih({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Absensi Bandarmasih',
      theme: ThemeData(
        primaryColor: const Color(0xFF0062FF),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0062FF)),
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      home: const SplashScreen(),
    );
  }
}
