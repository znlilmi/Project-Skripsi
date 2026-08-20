import 'dart:async';
import 'dart:ui' as dart_ui;
import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import '../models/office_location.dart';
import '../services/api_config.dart';
import '../services/notification_service.dart';
import 'cuti_page.dart';
import 'lembur_page.dart';
import 'riwayat_page.dart';
import 'feedback_page.dart';
import 'profile_page.dart';
import 'camera_popup.dart';
import 'tugas_lapangan_page.dart';
import 'login_page.dart';

// --- HALAMAN UTAMA (DASHBOARD) ---
class DashboardPage extends StatefulWidget {
  final Map<String, dynamic> userData;

  const DashboardPage({super.key, required this.userData});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late String namaUser;
  late String jabatan;

  // Variabel Lokasi
  List<OfficeLocation> _officeLocations = [];
  LatLng? _lokasiKantor;
  String _namaLokasiKantor = "Memuat lokasi...";
  double _radiusKantor = 0;
  double _jarakUser = 0;
  double _jarakDariBatas = 0; // Jarak dari tepi/batas radius (bukan dari titik tengah)
  bool _isLoadingLokasi = true;
  bool _isWithinRadius = false;
  GoogleMapController? _mapController;
  Position? _userPosition;
  BitmapDescriptor? _officeIcon;
  bool _hasNotifiedOutsideRadius = false;

  // Variabel Absensi Hari Ini
  String _jamMasuk = "--:--";
  String _jamKeluar = "--:--";
  bool _sudahAbsenPulang = false;
  bool _hasSuratTugasHariIni = false; // true jika pegawai punya surat tugas aktif hari ini

  // Variabel untuk mengontrol scroll vs map gesture
  bool _mapInteracting = false;

  // Variabel kelengkapan profil
  bool _isProfilTidakLengkap = false;
  List<String> _fieldKosong = [];

  // Variabel notifikasi dari API
  int _cutiPending = 0;
  int _lemburPending = 0;
  List<Map<String, dynamic>> _cutiDiproses = [];
  List<Map<String, dynamic>> _lemburDiproses = [];
  List<Map<String, dynamic>> _suratTugasList = [];
  bool _loadingNotif = false;

  String? _statusKehadiranHariIni;

  // ===========================================================================
  // [KODINGAN RUMUS HAVERSINE FORMULA]
  // ===========================================================================
  double _calculateHaversineDistance(double lat1, double lon1, double lat2, double lon2) {
    const double r = 6371000; // ## R = Jari-jari bumi (6.371.000 meter) ##

    double dLat = _degToRad(lat2 - lat1); // ## Δlat = Selisih latitude (diubah ke Radian) ##
    double dLon = _degToRad(lon2 - lon1); // ## Δlon = Selisih longitude (diubah ke Radian) ##

    // ## a = sin²(Δlat/2) + cos(lat1) * cos(lat2) * sin²(Δlon/2) ##
    double a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) * math.cos(_degToRad(lat2)) *
        math.sin(dLon / 2) * math.sin(dLon / 2);

    double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a)); // ## c = Sudut jarak busur lingkaran ##

    return r * c; // ## Jarak akhir = R * c (Hasil dalam satuan METER) ##
  }

  double _degToRad(double deg) {
    return deg * (math.pi / 180.0); // ## Rumus konversi Derajat ke Radian (derajat * π / 180) ##
  }

  Set<Marker> _buildMapMarkers() {
    Set<Marker> markers = {};
    for (var office in _officeLocations) {
      markers.add(
        Marker(
          markerId: MarkerId('lokasi_kantor_${office.id}'),
          position: LatLng(office.latitude, office.longitude),
          icon:
              _officeIcon ??
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          infoWindow: InfoWindow(
            title: office.namaLokasi,
            snippet: office.isPrimary
                ? 'Kantor Utama (Default)'
                : 'Kantor Cabang',
          ),
        ),
      );
    }

    if (_userPosition != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('lokasi_user'),
          position: LatLng(_userPosition!.latitude, _userPosition!.longitude),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
          infoWindow: const InfoWindow(title: 'Lokasi Anda Saat Ini'),
        ),
      );
    }

    return markers;
  }

  Set<Circle> _buildMapCircles() {
    Set<Circle> circles = {};
    for (var office in _officeLocations) {
      bool isActive =
          _lokasiKantor != null &&
          _lokasiKantor!.latitude == office.latitude &&
          _lokasiKantor!.longitude == office.longitude;

      circles.add(
        Circle(
          circleId: CircleId('radius_kantor_${office.id}'),
          center: LatLng(office.latitude, office.longitude),
          radius: office.radius,
          fillColor: isActive
              ? const Color(0xFF0062FF).withValues(alpha: 0.2)
              : Colors.grey.withValues(alpha: 0.15),
          strokeColor: isActive ? const Color(0xFF0062FF) : Colors.grey,
          strokeWidth: isActive ? 2 : 1,
        ),
      );
    }
    return circles;
  }

  String _getJadwalHariIni() {
    int weekday = DateTime.now().weekday; // 1 = Senin, 5 = Jumat, 6 = Sabtu, 7 = Minggu
    if (weekday == 5) {
      return "Jadwal Hari Ini: 07:00 - 11:00 WITA";
    } else if (weekday >= 1 && weekday <= 4) {
      return "Jadwal Hari Ini: 07:30 - 16:30 WITA";
    } else {
      return "Libur Akhir Pekan";
    }
  }

  void _bukaKameraAbsen({bool diluarRadius = false}) {
    if (_userPosition == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Gagal mendapatkan koordinat lokasi. Coba refresh GPS Anda.",
          ),
        ),
      );
      return;
    }
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => CameraPopup(
        nip: widget.userData['nip'] ?? '',
        latitude: _userPosition!.latitude,
        longitude: _userPosition!.longitude,
        jarakMeter: diluarRadius ? _jarakDariBatas : _jarakUser,
        diluarRadius: diluarRadius,
      ),
    ).then((result) {
      if (widget.userData['nip'] == 'GUEST' && result == true) {
        final now = DateTime.now();
        final hour = now.hour.toString().padLeft(2, '0');
        final minute = now.minute.toString().padLeft(2, '0');
        final nowStr = "$hour:$minute";
        setState(() {
          if (_jamMasuk == "--:--") {
            _jamMasuk = nowStr;
          } else if (_jamKeluar == "--:--") {
            _jamKeluar = nowStr;
            _sudahAbsenPulang = true;
          }
        });
      } else {
        // Refresh jam absen setelah dialog kamera ditutup
        _fetchAbsenHariIni();
      }
    });
  }

  void _lanjutkanAbsen({bool diluarRadius = false}) {
    bool isTugasLapanganDone =
        _statusKehadiranHariIni == 'Tugas Lapangan' ||
        (_hasSuratTugasHariIni && _sudahAbsenPulang);
    bool isTugasLapanganActive =
        _statusKehadiranHariIni == 'Tugas Lapangan' ||
        (_hasSuratTugasHariIni && _jamMasuk != "--:--");

    // 1. Cek jika pegawai sudah absen masuk & pulang via Tugas Lapangan
    if (isTugasLapanganDone) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.assignment_turned_in,
                color: Color(0xFF0062FF),
                size: 28,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  "Presensi Tugas Lapangan Selesai",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
          content: Text(
            "Anda sudah melakukan Absen Masuk ($_jamMasuk WITA) dan Absen Pulang ($_jamKeluar WITA) dengan status Tugas Lapangan hari ini.\n\nFitur presensi reguler di halaman utama di-nonaktifkan.",
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0062FF),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => Navigator.pop(context),
              child: const Text("OK"),
            ),
          ],
        ),
      );
      return;
    }

    // 2. Cek jika baru Absen Masuk via Tugas Lapangan (belum Absen Pulang)
    if (isTugasLapanganActive && !_sudahAbsenPulang) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.assignment_late_outlined,
                color: Colors.orange,
                size: 28,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  "Gunakan Menu Tugas",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
          content: Text(
            "Anda melakukan Absen Masuk dengan status Tugas Lapangan pukul $_jamMasuk WITA.\n\nHarap lakukan Absen Pulang melalui menu Tugas Lapangan.",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Batal", style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0062FF),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        TugasLapanganPage(nip: widget.userData['nip'] ?? ''),
                  ),
                );
              },
              child: const Text("Buka Menu Tugas"),
            ),
          ],
        ),
      );
      return;
    }

    // Cek jika sudah absen pulang hari ini
    if (_sudahAbsenPulang) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 28),
              SizedBox(width: 10),
              Text(
                "Absensi Selesai",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ],
          ),
          content: Text(
            "Anda sudah melakukan Absen Masuk pukul $_jamMasuk dan Absen Pulang pukul $_jamKeluar hari ini.\n\nSampai jumpa besok! 👋",
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0062FF),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => Navigator.pop(context),
              child: const Text("OK"),
            ),
          ],
        ),
      );
      return;
    }

    // Cek jika Absen Masuk dilakukan setelah melewati jam pulang kerja (Terlalu terlambat)
    bool isAbsenMasuk = _jamMasuk == "--:--";
    if (isAbsenMasuk) {
      final now = DateTime.now();
      final weekday = now.weekday;
      DateTime? batasPulang;
      String jamPulangStr = "";

      if (weekday >= 1 && weekday <= 4) {
        // Batas jam pulang Senin-Kamis: 16:30
        batasPulang = DateTime(now.year, now.month, now.day, 16, 30);
        jamPulangStr = "16:30";
      } else if (weekday == 5) {
        // Batas jam pulang Jumat: 11:00
        batasPulang = DateTime(now.year, now.month, now.day, 11, 0);
        jamPulangStr = "11:00";
      }

      if (batasPulang != null && now.isAfter(batasPulang)) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Row(
              children: [
                Icon(
                  Icons.access_time_filled_rounded,
                  color: Colors.red,
                  size: 28,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "Waktu Absen Masuk Berakhir",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ],
            ),
            content: Text(
              "Absen Masuk tidak dapat dilakukan karena waktu saat ini telah melewati jam pulang kerja yang ditentukan ($jamPulangStr WITA).\n\nSilakan melakukan absensi pada hari kerja berikutnya.",
            ),
            actions: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0062FF),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text("Mengerti"),
              ),
            ],
          ),
        );
        return;
      }
    }

    // Cek jika absen pulang awal (Early Out)
    bool isAbsenPulang = _jamMasuk != "--:--" && !_sudahAbsenPulang;
    if (isAbsenPulang) {
      final now = DateTime.now();
      final weekday = now.weekday;
      bool isEarly = false;
      String requiredTime = "";

      if (weekday >= 1 && weekday <= 4) {
        final batasPulang = DateTime(now.year, now.month, now.day, 16, 30);
        if (now.isBefore(batasPulang)) {
          isEarly = true;
          requiredTime = "16:30";
        }
      } else if (weekday == 5) {
        final batasPulang = DateTime(now.year, now.month, now.day, 11, 0);
        if (now.isBefore(batasPulang)) {
          isEarly = true;
          requiredTime = "11:00";
        }
      }

      if (isEarly) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: Colors.orange,
                  size: 28,
                ),
                SizedBox(width: 10),
                Text(
                  "Absen Pulang Awal",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ],
            ),
            content: Text(
              "Jam pulang kerja belum dimulai (wajib $requiredTime WITA).\n\nApakah Anda yakin ingin melakukan absensi pulang sekarang?",
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  "Batal",
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0062FF),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () {
                  Navigator.pop(context);
                  _bukaKameraAbsen(diluarRadius: diluarRadius);
                },
                child: const Text("Ya, Absen"),
              ),
            ],
          ),
        );
        return;
      }
    }

    _bukaKameraAbsen(diluarRadius: diluarRadius);
  }

  @override
  void dispose() {
    _mapController = null;
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    namaUser = widget.userData['nama_lengkap'] ?? "Nama Tidak Diketahui";
    jabatan = widget.userData['jabatan'] ?? "Jabatan Tidak Diketahui";

    _cekKelengkapanProfil();

    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) {
        _initCustomMarkers();
        _fetchLokasiDanJarak();
        _fetchAbsenHariIni();
        _fetchNotifikasi();
      }
    });
  }

  Future<void> _fetchNotifikasi() async {
    if (mounted) setState(() => _loadingNotif = true);
    try {
      final nip = widget.userData['nip'] ?? '';
      if (nip == 'GUEST') {
        if (mounted) {
          setState(() {
            _suratTugasList = [
              {
                'id_surat_tugas': 101,
                'nomor_surat': '001/ST/PAM/07/26',
                'tanggal_tugas': '2026-07-20',
                'keterangan': 'Penanganan Pipa Bocor Jalan Pramuka',
                'status': 'Aktif',
              },
            ];
          });
        }
        return;
      }
      if (nip.isEmpty) return;
      final url = Uri.parse('${ApiConfig.apiUrl}/api_notifikasi.php?nip=$nip');
      final response = await http.get(url).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final resData = jsonDecode(response.body);
        if (resData['status'] == 'success' && mounted) {
          setState(() {
            _cutiPending = resData['cuti_pending'] ?? 0;
            _lemburPending = resData['lembur_pending'] ?? 0;
            _cutiDiproses = List<Map<String, dynamic>>.from(
              resData['cuti_diproses'] ?? [],
            );
            _lemburDiproses = List<Map<String, dynamic>>.from(
              resData['lembur_diproses'] ?? [],
            );
            _suratTugasList = List<Map<String, dynamic>>.from(
              resData['surat_tugas'] ?? [],
            );
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetch notifikasi: $e');
    } finally {
      if (mounted) setState(() => _loadingNotif = false);
    }
  }

  void _cekKelengkapanProfil() {
    final data = widget.userData;
    final List<String> kosong = [];

    bool isEmpty(dynamic val) =>
        val == null ||
        val.toString().trim().isEmpty ||
        val.toString().trim() == '-';

    if (isEmpty(data['tempat_lahir'])) kosong.add('Tempat Lahir');
    if (isEmpty(data['tanggal_lahir'])) kosong.add('Tanggal Lahir');
    if (isEmpty(data['no_hp'])) kosong.add('Nomor Telepon');
    if (isEmpty(data['email'])) kosong.add('Email');
    if (isEmpty(data['alamat'])) kosong.add('Alamat');

    setState(() {
      _fieldKosong = kosong;
      _isProfilTidakLengkap = kosong.isNotEmpty;
    });
  }

  /// Helper: Card item notifikasi di dalam popup (Liquid Glass Style)
  Widget _notifCard({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String title,
    required String subtitle,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: dart_ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.18),
                  Colors.white.withValues(alpha: 0.06),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.3),
                width: 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: iconColor.withValues(alpha: 0.3),
                      width: 1,
                    ),
                  ),
                  child: Icon(icon, color: iconColor, size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 12,
                        ),
                      ),
                      if (actionLabel != null && onAction != null) ...[
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: onAction,
                          child: Text(
                            actionLabel,
                            style: TextStyle(
                              color: iconColor,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              decoration: TextDecoration.underline,
                              decorationColor: iconColor,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _fetchAbsenHariIni() async {
    try {
      final nip = widget.userData['nip'] ?? '';
      if (nip == 'GUEST') {
        if (mounted) {
          setState(() {
            _hasSuratTugasHariIni = true;
          });
        }
        return;
      }
      if (nip.isEmpty) return;
      final url = Uri.parse(
        '${ApiConfig.apiUrl}/api_absen_hari_ini.php?nip=$nip',
      );
      final response = await http.get(url).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final resData = jsonDecode(response.body);
        if (resData['status'] == 'success') {
          final data = resData['data'];
          final hasST = resData['has_surat_tugas'] == true;
          final stData = resData['surat_tugas'];
          if (mounted) {
            final masuk = data['jam_masuk'];
            final keluar = data['jam_keluar'];
            setState(() {
              _jamMasuk = (masuk != null && masuk.toString().length >= 5)
                  ? masuk.toString().substring(0, 5)
                  : (masuk?.toString() ?? "--:--");
              _jamKeluar = (keluar != null && keluar.toString().length >= 5)
                  ? keluar.toString().substring(0, 5)
                  : (keluar?.toString() ?? "--:--");
              _sudahAbsenPulang = data['jam_keluar'] != null;
              _hasSuratTugasHariIni = hasST;
              _statusKehadiranHariIni = data['status_kehadiran'];
              if (hasST && stData != null && _suratTugasList.isEmpty) {
                _suratTugasList = [Map<String, dynamic>.from(stData)];
              }
            });
          }
        }
      }
    } catch (e) {
      debugPrint("Error fetch absen: $e");
    }
  }

  Future<void> _initCustomMarkers() async {
    final dart_ui.PictureRecorder pictureRecorder = dart_ui.PictureRecorder();
    final Canvas canvas = Canvas(pictureRecorder);
    const double size = 100;

    final Paint paint = Paint()..color = const Color(0xFF0062FF);
    canvas.drawCircle(const Offset(size / 2, size / 2), size / 2, paint);

    TextPainter textPainter = TextPainter(textDirection: TextDirection.ltr);
    textPainter.text = TextSpan(
      text: String.fromCharCode(Icons.business.codePoint),
      style: TextStyle(
        fontSize: size * 0.6,
        fontFamily: Icons.business.fontFamily,
        package: Icons.business.fontPackage,
        color: Colors.white,
      ),
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset((size - textPainter.width) / 2, (size - textPainter.height) / 2),
    );

    final dart_ui.Image image = await pictureRecorder.endRecording().toImage(
      size.toInt(),
      size.toInt(),
    );
    final ByteData? byteData = await image.toByteData(
      format: dart_ui.ImageByteFormat.png,
    );
    if (byteData != null) {
      if (mounted) {
        setState(() {
          _officeIcon = BitmapDescriptor.bytes(
            byteData.buffer.asUint8List(),
          );
        });
      }
    }
  }

  Future<void> _fetchLokasiDanJarak() async {
    try {
      final nip = widget.userData['nip'] ?? '';
      final isGuest = nip == 'GUEST';

      if (isGuest) {
        _officeLocations = [
          OfficeLocation(
            id: 999,
            namaLokasi: "Kantor Pusat (Demo)",
            latitude: -6.175392,
            longitude: 106.827153,
            radius: 100.0,
            isPrimary: true,
          ),
          OfficeLocation(
            id: 998,
            namaLokasi: "Kantor Cabang (Demo)",
            latitude: -6.173392,
            longitude: 106.829153,
            radius: 50.0,
            isPrimary: false,
          ),
        ];
        _lokasiKantor = LatLng(
          _officeLocations[0].latitude,
          _officeLocations[0].longitude,
        );
        _namaLokasiKantor = _officeLocations[0].namaLokasi;
        _radiusKantor = _officeLocations[0].radius;
      } else {
        final url = Uri.parse(
          '${ApiConfig.apiUrl}/api_get_lokasi.php?nip=$nip',
        );
        final response = await http
            .get(url)
            .timeout(const Duration(seconds: 5));
        if (response.statusCode == 200) {
          final resData = jsonDecode(response.body);
          if (resData['status'] == 'success') {
            final List<dynamic> rawList = resData['data'];
            _officeLocations = rawList
                .map((item) => OfficeLocation.fromJson(item))
                .toList();
          } else {
            _namaLokasiKantor = "Gagal memuat lokasi";
            _officeLocations = [];
          }
        }
      }

      // Cek Izin Lokasi User
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception("Layanan GPS tidak aktif.");
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception("Izin lokasi ditolak.");
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception("Izin lokasi ditolak permanen.");
      }

      // Ambil Lokasi Terakhir (getLastKnownPosition)
      Position? position = await Geolocator.getLastKnownPosition();

      if (position != null) {
        _userPosition = position;
        if (isGuest) {
          _officeLocations = [
            OfficeLocation(
              id: 999,
              namaLokasi: "Kantor Pusat (Demo)",
              latitude: position.latitude,
              longitude: position.longitude,
              radius: 100.0,
              isPrimary: true,
            ),
            OfficeLocation(
              id: 998,
              namaLokasi: "Kantor Cabang (Demo)",
              latitude: position.latitude + 0.002,
              longitude: position.longitude + 0.002,
              radius: 50.0,
              isPrimary: false,
            ),
          ];
        }
        _updateJarakDanLokasi(position);
        if (mounted) {
          setState(() {
            _isLoadingLokasi = false;
          });
          _animateMapToPosition(position);
        }
      }

      // Ambil Lokasi Terkini di background dengan timeout aman
      try {
        Position activePosition = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 4),
          ),
        );
        _userPosition = activePosition;
        if (isGuest) {
          _officeLocations = [
            OfficeLocation(
              id: 999,
              namaLokasi: "Kantor Pusat (Demo)",
              latitude: activePosition.latitude,
              longitude: activePosition.longitude,
              radius: 100.0,
              isPrimary: true,
            ),
            OfficeLocation(
              id: 998,
              namaLokasi: "Kantor Cabang (Demo)",
              latitude: activePosition.latitude + 0.002,
              longitude: activePosition.longitude + 0.002,
              radius: 50.0,
              isPrimary: false,
            ),
          ];
        }
        _updateJarakDanLokasi(activePosition);
        if (mounted) {
          setState(() {
            _isLoadingLokasi = false;
          });
          _animateMapToPosition(activePosition);
        }
      } catch (e) {
        debugPrint("Gagal mengambil posisi aktif (getCurrentPosition): $e");
        if (_userPosition == null) {
          throw Exception("Gagal mendapatkan lokasi dari GPS.");
        }
      }
    } catch (e) {
      debugPrint("Error lokasi: $e");
      if (_userPosition == null) {
        _namaLokasiKantor = "Gagal mendeteksi lokasi";
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingLokasi = false;
        });
      }
    }
  }

  /// Memperbarui jarak dan status radius user terhadap titik-titik kantor
  /// menggunakan Algoritma Haversine Formula
  void _updateJarakDanLokasi(Position position) {
    if (_officeLocations.isEmpty) return;

    OfficeLocation? activeOffice;
    double minDistance = double.infinity;
    bool foundWithinRadius = false;

    // [Penerapan Algoritma Haversine]:
    // Hitung jarak dari koordinat GPS user ke setiap titik kantor yang terdaftar di database
    Map<int, double> distances = {};
    for (var office in _officeLocations) {
      double dist = _calculateHaversineDistance(
        position.latitude,
        position.longitude,
        office.latitude,
        office.longitude,
      );
      distances[office.id] = dist;

      // Cek apakah posisi user masuk ke dalam lingkaran radius aman kantor ini
      if (dist <= office.radius) {
        if (!foundWithinRadius || dist < minDistance) {
          activeOffice = office;
          minDistance = dist;
          foundWithinRadius = true;
        }
      }
    }

    if (!foundWithinRadius) {
      for (var office in _officeLocations) {
        double dist = distances[office.id]!;
        if (dist < minDistance) {
          activeOffice = office;
          minDistance = dist;
        }
      }
    }

    if (activeOffice == null) {
      activeOffice = _officeLocations.firstWhere(
        (o) => o.isPrimary,
        orElse: () => _officeLocations.first,
      );
      minDistance = distances[activeOffice.id] ?? 0.0;
    }

    _lokasiKantor = LatLng(activeOffice.latitude, activeOffice.longitude);
    _namaLokasiKantor = activeOffice.namaLokasi;
    _radiusKantor = activeOffice.radius;
    _jarakUser = minDistance;
    _isWithinRadius = _jarakUser <= _radiusKantor;
    _jarakDariBatas = _isWithinRadius ? 0 : (_jarakUser - _radiusKantor);

    if (!_isWithinRadius) {
      if (!_hasNotifiedOutsideRadius) {
        _hasNotifiedOutsideRadius = true;
        NotificationService.showNotification(
          id: 100,
          title: "Di Luar Radius Kantor 🚫",
          body:
              "Anda berjarak ${_jarakDariBatas.toStringAsFixed(1)} meter di luar radius aman $_namaLokasiKantor.",
        );
      }
    } else {
      _hasNotifiedOutsideRadius = false;
    }
  }

  void _animateMapToPosition(Position position) {
    if (_mapController != null && mounted) {
      try {
        _mapController!.animateCamera(
          CameraUpdate.newLatLng(LatLng(position.latitude, position.longitude)),
        );
      } catch (e) {
        debugPrint("Gagal menganimasi kamera peta: $e");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // 1. Header Gradient Terintegrasi
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0062FF), Color(0xFF00C3FF)],
              ),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(32),
                bottomRight: Radius.circular(32),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  // Baris Atas: Judul Aplikasi & Tombol Aksi (Notifikasi & Logout)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Presensi Mobile",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          fontSize: 20,
                        ),
                      ),
                      Row(
                        children: [
                          // Tombol Notifikasi dengan badge jumlah
                          Builder(
                            builder: (context) {
                              final weekday = DateTime.now().weekday;
                              final isWeekend = weekday == 6 || weekday == 7;
                              final belumAbsenMasuk =
                                  !isWeekend &&
                                  _jamMasuk == "--:--" &&
                                  !_hasSuratTugasHariIni;
                              final belumAbsenPulang =
                                  !isWeekend &&
                                  _jamMasuk != "--:--" &&
                                  _jamKeluar == "--:--" &&
                                  !_hasSuratTugasHariIni;
                              int totalBadge = 0;
                              if (belumAbsenMasuk) totalBadge++;
                              if (belumAbsenPulang) totalBadge++;
                              if (_isProfilTidakLengkap) totalBadge++;
                              if (_cutiPending > 0) totalBadge++;
                              if (_lemburPending > 0) totalBadge++;
                              if (_suratTugasList.isNotEmpty) {
                                totalBadge += _suratTugasList.length;
                              }

                              return Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  IconButton(
                                    icon: Icon(
                                      totalBadge > 0
                                          ? Icons.notifications_active
                                          : Icons.notifications_none,
                                      color: Colors.white,
                                    ),
                                    onPressed: () {
                                      final wd = DateTime.now().weekday;
                                      final isWknd = wd == 6 || wd == 7;
                                      final noMasuk =
                                          !isWknd &&
                                          _jamMasuk == "--:--" &&
                                          !_hasSuratTugasHariIni;
                                      final noPulang =
                                          !isWknd &&
                                          _jamMasuk != "--:--" &&
                                          _jamKeluar == "--:--" &&
                                          !_hasSuratTugasHariIni;

                                      showDialog(
                                        context: context,
                                        barrierColor: Colors.black.withValues(
                                          alpha: 0.4,
                                        ),
                                        builder: (context) {
                                          return Dialog(
                                            backgroundColor: Colors.transparent,
                                            elevation: 0,
                                            insetPadding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 20,
                                                ),
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(28),
                                              child: BackdropFilter(
                                                filter:
                                                    dart_ui.ImageFilter.blur(
                                                      sigmaX: 30,
                                                      sigmaY: 30,
                                                    ),
                                                child: Container(
                                                  constraints: BoxConstraints(
                                                    maxHeight:
                                                        MediaQuery.of(
                                                          context,
                                                        ).size.height *
                                                        0.75,
                                                  ),
                                                  padding:
                                                      const EdgeInsets.fromLTRB(
                                                        20,
                                                        20,
                                                        20,
                                                        16,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    gradient: LinearGradient(
                                                      begin: Alignment.topLeft,
                                                      end: Alignment.bottomRight,
                                                      colors: [
                                                        const Color(0xFF1A5CFF).withValues(alpha: 0.45),
                                                        const Color(0xFF0040C8).withValues(alpha: 0.35),
                                                        const Color(0xFF002A8A).withValues(alpha: 0.50),
                                                      ],
                                                      stops: const [
                                                        0.0,
                                                        0.5,
                                                        1.0,
                                                      ],
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(28),
                                                    border: Border.all(
                                                      color: Colors.white.withValues(alpha: 0.35),
                                                      width: 1.2,
                                                    ),
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: Colors.black.withValues(alpha: 0.2),
                                                        blurRadius: 30,
                                                        spreadRadius: -5,
                                                        offset: const Offset(0, 10),
                                                      ),
                                                      BoxShadow(
                                                        color: const Color(0xFF0062FF).withValues(alpha: 0.15),
                                                        blurRadius: 40,
                                                        spreadRadius: -10,
                                                      ),
                                                    ],
                                                  ),
                                                  child: Column(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    children: [
                                                      Row(
                                                        children: [
                                                          const Icon(
                                                            Icons.notifications_active,
                                                            color: Colors.white,
                                                            size: 22,
                                                          ),
                                                          const SizedBox(width: 10),
                                                          const Text(
                                                            "Notifikasi",
                                                            style: TextStyle(
                                                              fontSize: 18,
                                                              fontWeight: FontWeight.bold,
                                                              color: Colors.white,
                                                            ),
                                                          ),
                                                          const Spacer(),
                                                          if (_loadingNotif)
                                                            const SizedBox(
                                                              width: 16,
                                                              height: 16,
                                                              child:
                                                                  CircularProgressIndicator(
                                                                    color: Colors.white54,
                                                                    strokeWidth: 2,
                                                                  ),
                                                            ),
                                                        ],
                                                      ),
                                                      const SizedBox(height: 4),
                                                      Container(
                                                        height: 1,
                                                        decoration: BoxDecoration(
                                                          gradient: LinearGradient(
                                                            colors: [
                                                              Colors.white.withValues(alpha: 0.0),
                                                              Colors.white.withValues(alpha: 0.3),
                                                              Colors.white.withValues(alpha: 0.0),
                                                            ],
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(height: 8),

                                                      Flexible(
                                                        child: SingleChildScrollView(
                                                          child: Column(
                                                            mainAxisSize:
                                                                MainAxisSize.min,
                                                            children: [
                                                              if (noMasuk)
                                                                _notifCard(
                                                                  icon: Icons.login,
                                                                  iconColor: Colors.orangeAccent,
                                                                  bgColor: Colors.orange.withValues(alpha: 0.2),
                                                                  title: "Belum Absen Masuk",
                                                                  subtitle: "Anda belum melakukan absen masuk hari ini.",
                                                                ),
                                                              if (noPulang)
                                                                _notifCard(
                                                                  icon: Icons.logout,
                                                                  iconColor: Colors.lightBlueAccent,
                                                                  bgColor: Colors.lightBlue.withValues(alpha: 0.2),
                                                                  title: "Belum Absen Pulang",
                                                                  subtitle: "Jangan lupa absen pulang sebelum meninggalkan kantor.",
                                                                ),
                                                              if (_isProfilTidakLengkap)
                                                                _notifCard(
                                                                  icon: Icons.account_circle_outlined,
                                                                  iconColor: Colors.amber,
                                                                  bgColor: Colors.amber.withValues(alpha: 0.15),
                                                                  title: "Profil Belum Lengkap",
                                                                  subtitle: "Data belum diisi: ${_fieldKosong.join(', ')}.",
                                                                  actionLabel: "Lengkapi",
                                                                  onAction: () {
                                                                    Navigator.pop(context);
                                                                    Navigator.push(
                                                                      context,
                                                                      MaterialPageRoute(
                                                                        builder: (_) => ProfilePage(
                                                                          userData: widget.userData,
                                                                        ),
                                                                      ),
                                                                    ).then((_) {
                                                                      setState(() {
                                                                        _cekKelengkapanProfil();
                                                                      });
                                                                    });
                                                                  },
                                                                ),
                                                              if (_cutiPending > 0)
                                                                _notifCard(
                                                                  icon: Icons.beach_access_outlined,
                                                                  iconColor: Colors.greenAccent,
                                                                  bgColor: Colors.green.withValues(alpha: 0.15),
                                                                  title: "Pengajuan Cuti Menunggu",
                                                                  subtitle: "$_cutiPending pengajuan cuti Anda sedang menunggu persetujuan admin.",
                                                                  actionLabel: "Lihat",
                                                                  onAction: () {
                                                                    Navigator.pop(context);
                                                                    Navigator.push(
                                                                      context,
                                                                      MaterialPageRoute(
                                                                        builder: (_) => CutiPage(
                                                                          nip: widget.userData['nip'] ?? '',
                                                                        ),
                                                                      ),
                                                                    );
                                                                  },
                                                                ),
                                                              if (_lemburPending > 0)
                                                                _notifCard(
                                                                  icon: Icons.more_time,
                                                                  iconColor: Colors.purpleAccent,
                                                                  bgColor: Colors.purple.withValues(alpha: 0.15),
                                                                  title: "Pengajuan Lembur Menunggu",
                                                                  subtitle: "$_lemburPending pengajuan lembur Anda sedang menunggu persetujuan admin.",
                                                                  actionLabel: "Lihat",
                                                                  onAction: () {
                                                                    Navigator.pop(context);
                                                                    Navigator.push(
                                                                      context,
                                                                      MaterialPageRoute(
                                                                        builder: (_) => LemburPage(
                                                                          nip: widget.userData['nip'] ?? '',
                                                                          nama: widget.userData['nama_lengkap'] ?? '',
                                                                        ),
                                                                      ),
                                                                    );
                                                                  },
                                                                ),
                                                              ..._cutiDiproses.map(
                                                                (c) => _notifCard(
                                                                  icon: c['status_cuti'] == 'Disetujui'
                                                                      ? Icons.check_circle_outline
                                                                      : Icons.cancel_outlined,
                                                                  iconColor: c['status_cuti'] == 'Disetujui'
                                                                      ? Colors.greenAccent
                                                                      : Colors.redAccent,
                                                                  bgColor: c['status_cuti'] == 'Disetujui'
                                                                      ? Colors.green.withValues(alpha: 0.15)
                                                                      : Colors.red.withValues(alpha: 0.15),
                                                                  title: "Cuti ${c['status_cuti']}",
                                                                  subtitle: "Cuti \"${c['alasan']}\" (${c['tgl_mulai']} s/d ${c['tgl_selesai']}) telah ${c['status_cuti'].toString().toLowerCase()} oleh admin.",
                                                                ),
                                                              ),
                                                              ..._lemburDiproses.map(
                                                                (l) => _notifCard(
                                                                  icon: l['status'] == 'Disetujui'
                                                                      ? Icons.check_circle_outline
                                                                      : Icons.cancel_outlined,
                                                                  iconColor: l['status'] == 'Disetujui'
                                                                      ? Colors.greenAccent
                                                                      : Colors.redAccent,
                                                                  bgColor: l['status'] == 'Disetujui'
                                                                      ? Colors.green.withValues(alpha: 0.15)
                                                                      : Colors.red.withValues(alpha: 0.15),
                                                                  title: "Lembur ${l['status']}",
                                                                  subtitle: "Lembur tanggal ${l['tanggal_lembur']} (${l['jam_mulai']}-${l['jam_selesai']}) telah ${l['status'].toString().toLowerCase()} oleh admin.",
                                                                ),
                                                              ),
                                                              ..._suratTugasList.map(
                                                                (st) => _notifCard(
                                                                  icon: Icons.assignment_outlined,
                                                                  iconColor: Colors.cyanAccent,
                                                                  bgColor: Colors.cyan.withValues(alpha: 0.15),
                                                                  title: "Surat Tugas Aktif",
                                                                  subtitle: "No: ${st['nomor_surat'] ?? '-'}\n\"${st['keterangan'] ?? ''}\" (${st['tanggal_tugas'] ?? ''})",
                                                                  actionLabel: "Lihat",
                                                                  onAction: () {
                                                                    Navigator.pop(context);
                                                                    Navigator.push(
                                                                      context,
                                                                      MaterialPageRoute(
                                                                        builder: (_) => TugasLapanganPage(
                                                                          nip: widget.userData['nip'] ?? '',
                                                                        ),
                                                                      ),
                                                                    );
                                                                  },
                                                                ),
                                                              ),
                                                              if (!noMasuk &&
                                                                  !noPulang &&
                                                                  !_isProfilTidakLengkap &&
                                                                  _cutiPending == 0 &&
                                                                  _lemburPending == 0 &&
                                                                  _cutiDiproses.isEmpty &&
                                                                  _lemburDiproses.isEmpty &&
                                                                  _suratTugasList.isEmpty)
                                                                Padding(
                                                                  padding: const EdgeInsets.symmetric(vertical: 40),
                                                                  child: Center(
                                                                    child: Column(
                                                                      mainAxisAlignment: MainAxisAlignment.center,
                                                                      children: [
                                                                        Container(
                                                                          padding: const EdgeInsets.all(18),
                                                                          decoration: BoxDecoration(
                                                                            color: Colors.white.withValues(alpha: 0.1),
                                                                            shape: BoxShape.circle,
                                                                          ),
                                                                          child: Icon(
                                                                            Icons.notifications_off_outlined,
                                                                            color: Colors.white.withValues(alpha: 0.4),
                                                                            size: 48,
                                                                          ),
                                                                        ),
                                                                        const SizedBox(height: 16),
                                                                        const Text(
                                                                          "Tidak Ada Notifikasi",
                                                                          style: TextStyle(
                                                                            color: Colors.white,
                                                                            fontSize: 16,
                                                                            fontWeight: FontWeight.bold,
                                                                          ),
                                                                        ),
                                                                        const SizedBox(height: 6),
                                                                        Text(
                                                                          "Semua tugas & absensi Anda sudah teratur dengan baik.",
                                                                          textAlign: TextAlign.center,
                                                                          style: TextStyle(
                                                                            color: Colors.white.withValues(alpha: 0.6),
                                                                            fontSize: 12,
                                                                          ),
                                                                        ),
                                                                      ],
                                                                    ),
                                                                  ),
                                                                ),
                                                            ],
                                                          ),
                                                        ),
                                                      ),

                                                      const SizedBox(height: 12),
                                                      SizedBox(
                                                        width: double.infinity,
                                                        child: OutlinedButton(
                                                          style: OutlinedButton.styleFrom(
                                                            foregroundColor: Colors.white,
                                                            side: BorderSide(
                                                              color: Colors.white.withValues(alpha: 0.25),
                                                              width: 1,
                                                            ),
                                                            padding: const EdgeInsets.symmetric(vertical: 12),
                                                          ),
                                                          onPressed: () => Navigator.pop(context),
                                                          child: const Text(
                                                            "Tutup",
                                                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      );
                                    },
                                  ),
                                  if (totalBadge > 0)
                                    Positioned(
                                      right: 4,
                                      top: 4,
                                      child: Container(
                                        padding: const EdgeInsets.all(3),
                                        decoration: const BoxDecoration(
                                          color: Colors.red,
                                          shape: BoxShape.circle,
                                        ),
                                        constraints: const BoxConstraints(
                                          minWidth: 18,
                                          minHeight: 18,
                                        ),
                                        child: Text(
                                          totalBadge > 9 ? '9+' : '$totalBadge',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.logout, color: Colors.white),
                            onPressed: () => Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const LoginPage(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Baris Bawah: Profil Pegawai
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 32,
                        backgroundColor: Colors.white24,
                        backgroundImage:
                            (widget.userData['foto'] != null &&
                                widget.userData['foto']
                                    .toString()
                                    .trim()
                                    .isNotEmpty)
                            ? NetworkImage(
                                '${ApiConfig.baseUrl}/uploads/profil/${widget.userData['foto']}',
                              )
                            : null,
                        child:
                            (widget.userData['foto'] == null ||
                                widget.userData['foto']
                                    .toString()
                                    .trim()
                                    .isEmpty)
                            ? const Icon(
                                Icons.person,
                                size: 36,
                                color: Colors.white,
                              )
                            : null,
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              namaUser,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              jabatan,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.schedule,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _getJadwalHariIni(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.settings, color: Colors.white),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  ProfilePage(userData: widget.userData),
                            ),
                          ).then((_) {
                            setState(() {
                              _cekKelengkapanProfil();
                            });
                          });
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // 2. Scrollable content area (Map + Info Cards + Menu)
          Expanded(
            child: SingleChildScrollView(
              physics: _mapInteracting
                  ? const NeverScrollableScrollPhysics()
                  : const BouncingScrollPhysics(),
              child: Column(
                children: [
                  // 2a. Map Preview (Google Maps Asli)
                  Listener(
                    onPointerDown: (_) {
                      setState(() => _mapInteracting = true);
                    },
                    onPointerUp: (_) {
                      setState(() => _mapInteracting = false);
                    },
                    onPointerCancel: (_) {
                      setState(() => _mapInteracting = false);
                    },
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: Container(
                        height: 320,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Stack(
                            children: [
                              _isLoadingLokasi
                                  ? const Center(
                                      child: CircularProgressIndicator(
                                        color: Color(0xFF0062FF),
                                      ),
                                    )
                                  : GoogleMap(
                                      onMapCreated: (controller) =>
                                          _mapController = controller,
                                      mapType: MapType.hybrid,
                                      initialCameraPosition: CameraPosition(
                                        target:
                                            _lokasiKantor ?? const LatLng(0, 0),
                                        zoom: 16,
                                      ),
                                      markers: _buildMapMarkers(),
                                      circles: _buildMapCircles(),
                                      scrollGesturesEnabled: true,
                                      zoomGesturesEnabled: true,
                                      myLocationButtonEnabled: true,
                                      myLocationEnabled: true,
                                      padding: const EdgeInsets.only(
                                        top: 8,
                                        right: 8,
                                        bottom: 50,
                                      ),
                                    ),
                              // Label Alamat & Jarak Floating
                              if (!_isLoadingLokasi)
                                Positioned(
                                  bottom: 10,
                                  left: 10,
                                  right: 10,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.95),
                                      borderRadius: BorderRadius.circular(8),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.1),
                                          blurRadius: 4,
                                          offset: const Offset(0, 1),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.my_location,
                                          size: 14,
                                          color: _isWithinRadius
                                              ? Colors.green
                                              : Colors.red,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                _namaLokasiKantor,
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 1),
                                              Text(
                                                _lokasiKantor != null
                                                    ? (_isWithinRadius
                                                          ? "Jarak: ${_jarakUser.toStringAsFixed(1)} m (Max: ${_radiusKantor.toInt()} m)"
                                                          : "Diluar radius: ${_jarakDariBatas.toStringAsFixed(1)} m dari batas")
                                                    : "Gagal mendeteksi lokasi",
                                                style: TextStyle(
                                                  fontSize: 9,
                                                  color: _isWithinRadius
                                                      ? Colors.green[700]
                                                      : Colors.red,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        // Tombol Refresh Lokasi
                                        IconButton(
                                          icon: const Icon(
                                            Icons.refresh,
                                            color: Color(0xFF0062FF),
                                            size: 16,
                                          ),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          onPressed: () {
                                            setState(() {
                                              _isLoadingLokasi = true;
                                              _mapController = null;
                                            });
                                            _fetchLokasiDanJarak();
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // 2b. Info Card (Masuk & Pulang)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                    child: Row(
                      children: [
                        _buildCompactInfoCard(
                          "Masuk",
                          _jamMasuk,
                          Icons.login,
                          Colors.green,
                        ),
                        const SizedBox(width: 15),
                        _buildCompactInfoCard(
                          "Pulang",
                          _jamKeluar,
                          Icons.logout,
                          Colors.red,
                        ),
                      ],
                    ),
                  ),

                  // 2c. Menu Fitur
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: _buildMenuItem(
                            Icons.event_available,
                            "Cuti",
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      CutiPage(nip: widget.userData['nip'] ?? ''),
                                ),
                              );
                            },
                          ),
                        ),
                        Expanded(
                          child: _buildMenuItem(
                            Icons.more_time,
                            "Lembur",
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => LemburPage(
                                    nip: widget.userData['nip'] ?? '',
                                    nama: widget.userData['nama_lengkap'] ?? '',
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        Expanded(
                          child: _buildMenuItem(
                            Icons.assignment_outlined,
                            "Tugas",
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => TugasLapanganPage(
                                    nip: widget.userData['nip'] ?? '',
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        Expanded(
                          child: _buildMenuItem(
                            Icons.history,
                            "Riwayat",
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => RiwayatPage(
                                    nip: widget.userData['nip'] ?? '',
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        Expanded(
                          child: _buildMenuItem(
                            Icons.feedback_outlined,
                            "Feedback",
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => FeedbackPage(
                                    nip: widget.userData['nip'] ?? '',
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),

          // 5. Tombol Utama Absensi
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -5),
                ),
              ],
            ),
            child: SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0062FF),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 2,
                ),
                icon: const Icon(Icons.fingerprint, size: 28),
                label: const Text(
                  "KONFIRMASI KEHADIRAN",
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
                onPressed: () {
                  final weekday = DateTime.now().weekday;
                  if (weekday == 6 || weekday == 7) {
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        title: const Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              color: Color(0xFF0062FF),
                              size: 28,
                            ),
                            SizedBox(width: 10),
                            Text(
                              "Libur Akhir Pekan",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                        content: const Text(
                          "Hari ini adalah hari libur akhir pekan. Tidak ada jadwal absensi untuk hari ini.",
                        ),
                        actions: [
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0062FF),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () => Navigator.pop(context),
                            child: const Text("OK"),
                          ),
                        ],
                      ),
                    );
                    return;
                  }

                  if (_isLoadingLokasi) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Sedang memuat lokasi, harap tunggu..."),
                      ),
                    );
                    return;
                  }

                  if (!_isWithinRadius) {
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        title: const Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              color: Colors.orange,
                              size: 28,
                            ),
                            SizedBox(width: 8),
                            Text(
                              "Lokasi Tidak Sesuai",
                              style: TextStyle(
                                color: Colors.orange,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                        content: Text(
                          "Anda berada di luar radius absen kantor.\n\nJarak dari batas radius: ${_jarakDariBatas.toStringAsFixed(1)} meter\n(Jarak dari kantor: ${_jarakUser.toStringAsFixed(1)} m, Radius: ${_radiusKantor.toInt()} m)\n\nAnda tetap dapat melanjutkan absen, namun status Anda akan dicatat sebagai 'Diluar Radius'. Apakah Anda yakin ingin melanjutkan?",
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text(
                              "Batal",
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () {
                              Navigator.pop(context);
                              _lanjutkanAbsen(diluarRadius: true);
                            },
                            child: const Text("Ya, Lanjutkan"),
                          ),
                        ],
                      ),
                    );
                    return;
                  }

                  _lanjutkanAbsen(diluarRadius: false);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactInfoCard(
    String label,
    String time,
    IconData icon,
    Color color,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 2),
            Text(
              time,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem(IconData icon, String label, {VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF0062FF).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: const Color(0xFF0062FF)),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
