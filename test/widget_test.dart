import 'package:flutter_test/flutter_test.dart';
import 'package:absensi_pam/main.dart';

void main() {
  testWidgets('Splash screen smoke test', (WidgetTester tester) async {
    // Build our app.
    await tester.pumpWidget(const AbsensiBandarmasih());

    // Gunakan pump() untuk memicu pergantian frame animasi
    await tester.pump();

    // Cari widget teks judul aplikasi
    final titleFinder = find.text('PT. Air Minum Bandarmasih');

    // Cek apakah ditemukan
    expect(titleFinder, findsOneWidget);
  });
}
