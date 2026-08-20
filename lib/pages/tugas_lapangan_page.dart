import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import '../services/api_config.dart';
import 'camera_popup.dart';
import 'package:url_launcher/url_launcher.dart';

class TugasLapanganPage extends StatefulWidget {
  final String nip;
  const TugasLapanganPage({super.key, required this.nip});

  @override
  State<TugasLapanganPage> createState() => _TugasLapanganPageState();
}

class _TugasLapanganPageState extends State<TugasLapanganPage> {
  bool _isLoading = true;
  bool _hasSuratTugas = false;
  Map<String, dynamic>? _suratTugasData;

  String _jamMasuk = "--:--";
  String _jamKeluar = "--:--";
  bool _sudahAbsenPulang = false;

  Position? _currentPosition;
  bool _isLoadingGPS = false;
  String _gpsStatus = "Mendeteksi GPS...";
  Timer? _pollingTimer;

  // State untuk Riwayat Surat Tugas Per Bulan
  DateTime _selectedMonth = DateTime.now();
  List<Map<String, dynamic>> _riwayatSuratTugas = [];
  bool _isLoadingRiwayat = false;

  @override
  void initState() {
    super.initState();
    _fetchStatusHariIni();
    _fetchRiwayatSuratTugas();
    _pollingTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      _fetchStatusHariIni(silent: true);
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchStatusHariIni({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
      });
    }

    if (widget.nip == 'GUEST') {
      if (!silent) {
        setState(() {
          _hasSuratTugas = true;
          _suratTugasData = {
            'id_surat_tugas': 101,
            'nomor_surat': '001/ST/PAM/07/26',
            'keterangan': 'Penanganan Pipa Bocor Jalan Pramuka',
          };
          _jamMasuk = "--:--";
          _jamKeluar = "--:--";
          _sudahAbsenPulang = false;
          _isLoading = false;
        });
      }
      return;
    }

    try {
      final url = Uri.parse('${ApiConfig.apiUrl}/api_absen_hari_ini.php?nip=${widget.nip}');
      final response = await http.get(url).timeout(const Duration(seconds: 7));
      if (response.statusCode == 200) {
        final resData = jsonDecode(response.body);
        if (resData['status'] == 'success') {
          final data = resData['data'];
          if (mounted) {
            setState(() {
              _hasSuratTugas = resData['has_surat_tugas'] ?? false;
              _suratTugasData = resData['surat_tugas'];
              _jamMasuk = data['jam_masuk'] != null ? data['jam_masuk'].substring(0, 5) : "--:--";
              _jamKeluar = data['jam_keluar'] != null ? data['jam_keluar'].substring(0, 5) : "--:--";
              _sudahAbsenPulang = data['jam_keluar'] != null;
            });
          }
        }
      }
    } catch (e) {
      debugPrint("Error fetch status tugas: $e");
      if (mounted && !silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Gagal menghubungi server.")),
        );
      }
    } finally {
      if (mounted && !silent) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _fetchRiwayatSuratTugas() async {
    setState(() => _isLoadingRiwayat = true);
    final bulan = _selectedMonth.month.toString().padLeft(2, '0');
    final tahun = _selectedMonth.year.toString();

    if (widget.nip == 'GUEST') {
      setState(() {
        _riwayatSuratTugas = [
          {
            'id_surat_tugas': 101,
            'nomor_surat': '001/ST/PAM/07/26',
            'tanggal_tugas': '2026-07-20',
            'keterangan': 'Penanganan Pipa Bocor Jalan Pramuka',
            'status': 'Aktif',
          },
          {
            'id_surat_tugas': 98,
            'nomor_surat': '015/ST/PAM/07/26',
            'tanggal_tugas': '2026-07-12',
            'keterangan': 'Inspeksi berkala instalasi pengolahan air IPA II Pramuka.',
            'status': 'Selesai',
          },
          {
            'id_surat_tugas': 92,
            'nomor_surat': '004/ST/PAM/07/26',
            'tanggal_tugas': '2026-07-03',
            'keterangan': 'Perawatan dan pemeliharaan genset darurat di IPA I Kaswari.',
            'status': 'Selesai',
          },
        ];
        _isLoadingRiwayat = false;
      });
      return;
    }

    try {
      final url = Uri.parse('${ApiConfig.apiUrl}/api_riwayat_surat_tugas.php?nip=${widget.nip}&bulan=$bulan&tahun=$tahun');
      final response = await http.get(url).timeout(const Duration(seconds: 7));
      if (response.statusCode == 200) {
        final resData = jsonDecode(response.body);
        if (resData['status'] == 'success' && resData['data'] != null) {
          if (mounted) {
            setState(() {
              _riwayatSuratTugas = List<Map<String, dynamic>>.from(resData['data']);
            });
          }
        } else {
          _fetchFallbackNotifSuratTugas();
        }
      } else {
        _fetchFallbackNotifSuratTugas();
      }
    } catch (e) {
      debugPrint("Error fetch riwayat ST: $e");
      _fetchFallbackNotifSuratTugas();
    } finally {
      if (mounted) {
        setState(() => _isLoadingRiwayat = false);
      }
    }
  }

  Future<void> _fetchFallbackNotifSuratTugas() async {
    try {
      final url = Uri.parse('${ApiConfig.apiUrl}/api_notifikasi.php?nip=${widget.nip}');
      final response = await http.get(url).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final resData = jsonDecode(response.body);
        if (resData['status'] == 'success' && resData['surat_tugas'] != null) {
          if (mounted) {
            setState(() {
              _riwayatSuratTugas = List<Map<String, dynamic>>.from(resData['surat_tugas']);
            });
          }
          return;
        }
      }
    } catch (_) {}
    if (mounted) {
      setState(() {
        _riwayatSuratTugas = [];
      });
    }
  }

  Future<void> _pickMonth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(_selectedMonth.year, _selectedMonth.month, 1),
      firstDate: DateTime(now.year - 2, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      helpText: 'Pilih Bulan Riwayat',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked != null) {
      setState(() {
        _selectedMonth = DateTime(picked.year, picked.month);
      });
      _fetchRiwayatSuratTugas();
    }
  }

  DateTime? _parseFlexibleDate(dynamic dateVal) {
    if (dateVal == null) return null;
    String str = dateVal.toString().trim();
    if (str.isEmpty || str == '-') return null;

    // 1. Try ISO-8601 (e.g. 2026-07-20 or 2026-07-20T...)
    DateTime? dt = DateTime.tryParse(str);
    if (dt != null) {
      return DateTime(dt.year, dt.month, dt.day);
    }

    // 2. Try dd/MM/yyyy, dd-MM-yyyy, yyyy/MM/dd
    try {
      if (str.contains('/') || str.contains('-')) {
        List<String> parts = str.contains('/') ? str.split('/') : str.split('-');
        if (parts.length >= 3) {
          if (parts[0].length == 4) {
            return DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2].substring(0, 2)));
          } else if (parts[2].length >= 4) {
            return DateTime(int.parse(parts[2].substring(0, 4)), int.parse(parts[1]), int.parse(parts[0]));
          }
        }
      }
    } catch (_) {}

    // 3. Try DateFormat dd MMM yyyy
    try {
      final d = DateFormat('dd MMM yyyy', 'id_ID').parse(str);
      return DateTime(d.year, d.month, d.day);
    } catch (_) {}
    try {
      final d = DateFormat('dd MMM yyyy', 'en_US').parse(str);
      return DateTime(d.year, d.month, d.day);
    } catch (_) {}

    return null;
  }

  Future<bool> _acquireLocation() async {
    setState(() {
      _isLoadingGPS = true;
      _gpsStatus = "Mengaktifkan GPS...";
    });

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _setGpsError("Layanan GPS tidak aktif.");
        return false;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _setGpsError("Izin lokasi ditolak.");
          return false;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        _setGpsError("Izin lokasi ditolak permanen.");
        return false;
      }

      setState(() {
        _gpsStatus = "Membaca koordinat...";
      });

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 5),
      );

      setState(() {
        _currentPosition = position;
        _isLoadingGPS = false;
        _gpsStatus = "GPS Siap";
      });
      return true;
    } catch (e) {
      _setGpsError("Gagal membaca GPS: $e");
      return false;
    }
  }

  void _setGpsError(String err) {
    setState(() {
      _isLoadingGPS = false;
      _gpsStatus = err;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(err), backgroundColor: Colors.red),
    );
  }

  void _bukaKameraAbsen() async {
    final success = await _acquireLocation();
    if (!success || _currentPosition == null) return;

    if (!mounted) return;

    final idSuratTugas = _suratTugasData != null ? _suratTugasData!['id_surat_tugas'] : null;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => CameraPopup(
        nip: widget.nip,
        latitude: _currentPosition!.latitude,
        longitude: _currentPosition!.longitude,
        jarakMeter: 0.0, // Absen tugas lapangan mengabaikan jarak/radius
        diluarRadius: false, // Tidak dicatat sebagai pelanggaran radius
        idSuratTugas: idSuratTugas != null ? int.tryParse(idSuratTugas.toString()) : null,
        isTugasLapangan: true, // Aktifkan opsi upload galeri
      ),
    ).then((result) {
      if (widget.nip == 'GUEST' && result == true) {
        final now = DateTime.now();
        final hour = now.hour.toString().padLeft(2, '0');
        final minute = now.minute.toString().padLeft(2, '0');
        setState(() {
          if (_jamMasuk == "--:--") {
            _jamMasuk = "$hour:$minute";
          } else if (_jamKeluar == "--:--") {
            _jamKeluar = "$hour:$minute";
            _sudahAbsenPulang = true;
          }
        });
      } else {
        _fetchStatusHariIni();
      }
    });
  }

  Future<void> _launchUrl(String urlString) async {
    try {
      final Uri url = Uri.parse(urlString);
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Gagal membuka link cetak surat tugas.")),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Eror membuka browser: $e")),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      appBar: AppBar(
        title: const Text(
          'Absen Tugas Lapangan',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: true,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0062FF), Color(0xFF00C3FF)],
            ),
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF0062FF)))
          : RefreshIndicator(
              onRefresh: () async {
                await _fetchStatusHariIni();
                await _fetchRiwayatSuratTugas();
              },
              color: const Color(0xFF0062FF),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                children: [
                  if (!_hasSuratTugas) _buildNoLetterState() else _buildLetterActiveState(),
                  const SizedBox(height: 24),
                  _buildRiwayatSection(),
                ],
              ),
            ),
    );
  }

  Widget _buildNoLetterState() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.assignment_late_outlined,
                size: 60,
                color: Colors.red.shade400,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              "Tidak Ada Surat Tugas Aktif",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
            ),
            const SizedBox(height: 12),
            Text(
              "Anda tidak dapat melakukan absensi khusus melalui menu ini karena hari ini Anda tidak terdaftar memiliki Surat Tugas (ST) lapangan yang aktif.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, height: 1.5, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
            Text(
              "Silakan lakukan absensi reguler di halaman utama jika Anda berada di lingkungan kantor, atau hubungi atasan Anda jika terdapat kekeliruan penerbitan surat tugas.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, height: 1.4, color: Colors.grey.shade400, fontStyle: FontStyle.italic),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLetterActiveState() {
    final bool isDone = _sudahAbsenPulang;
    final bool isMasukDone = _jamMasuk != "--:--";

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Card Surat Tugas
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0062FF).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.assignment_turned_in, color: Color(0xFF0062FF), size: 22),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        "Surat Tugas Lapangan Aktif",
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.print, color: Color(0xFF0062FF)),
                      tooltip: "Cetak Surat Tugas",
                      onPressed: () {
                        final id = _suratTugasData?['id_surat_tugas'];
                        if (id != null) {
                          final url = '${ApiConfig.baseUrl}/api/cetak_surat_tugas.php?id=$id&nip=${widget.nip}';
                          _launchUrl(url);
                        }
                      },
                    ),
                  ],
                ),
                const Divider(height: 24, color: Color(0xFFE2E8F0)),
                const Text(
                  "NOMOR SURAT",
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey),
                ),
                const SizedBox(height: 4),
                Text(
                  _suratTugasData?['nomor_surat'] ?? '-',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
                ),
                const SizedBox(height: 16),
                const Text(
                  "KETERANGAN / TUGAS",
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey),
                ),
                const SizedBox(height: 4),
                Text(
                  _suratTugasData?['keterangan'] ?? '-',
                  style: const TextStyle(fontSize: 13, height: 1.4, color: Color(0xFF334155)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Info Jam Absen Hari ini
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Absensi Tugas Lapangan Hari Ini",
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _buildTimeBox("Jam Masuk", _jamMasuk, Colors.green)),
                    const SizedBox(width: 12),
                    Expanded(child: _buildTimeBox("Jam Pulang", _jamKeluar, const Color(0xFF0062FF))),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),

        // GPS Status indicator
        if (_isLoadingGPS)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0062FF)),
                ),
                const SizedBox(width: 10),
                Text(_gpsStatus, style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          ),

        // Action Button
        if (isDone)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.green.shade200),
            ),
            child: const Column(
              children: [
                Icon(Icons.check_circle, color: Colors.green, size: 40),
                SizedBox(height: 10),
                Text(
                  "Absensi Selesai",
                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green, fontSize: 15),
                ),
                SizedBox(height: 4),
                Text(
                  "Anda sudah absen masuk & pulang untuk tugas lapangan hari ini.",
                  style: TextStyle(color: Colors.green, fontSize: 11),
                ),
              ],
            ),
          )
        else
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: isMasukDone ? const Color(0xFF0062FF) : Colors.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 2,
            ),
            icon: Icon(isMasukDone ? Icons.logout_rounded : Icons.login_rounded, size: 24),
            label: Text(
              isMasukDone ? "ABSEN PULANG TUGAS LAPANGAN" : "ABSEN MASUK TUGAS LAPANGAN",
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 0.5),
            ),
            onPressed: _isLoadingGPS ? null : _bukaKameraAbsen,
          ),
      ],
    );
  }

  Widget _buildTimeBox(String label, String time, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: Colors.grey.shade500, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(
            time,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildRiwayatSection() {
    final monthLabel = DateFormat('MMMM yyyy', 'id_ID').format(_selectedMonth);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Row(
              children: [
                Icon(Icons.history_edu, color: Color(0xFF0062FF), size: 22),
                SizedBox(width: 8),
                Text(
                  "Riwayat Surat Tugas",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ],
            ),
            InkWell(
              onTap: _pickMonth,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF0062FF).withOpacity(0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF0062FF).withOpacity(0.2)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_month, size: 14, color: Color(0xFF0062FF)),
                    const SizedBox(width: 6),
                    Text(
                      monthLabel,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0062FF),
                      ),
                    ),
                    const Icon(Icons.arrow_drop_down, size: 16, color: Color(0xFF0062FF)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_isLoadingRiwayat)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 30),
            child: Center(
              child: CircularProgressIndicator(color: Color(0xFF0062FF), strokeWidth: 2),
            ),
          )
        else if (_riwayatSuratTugas.isEmpty)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.folder_off_outlined, color: Colors.grey.shade400, size: 36),
                    const SizedBox(height: 8),
                    Text(
                      "Tidak ada Surat Tugas pada bulan $monthLabel",
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          Column(
            children: _riwayatSuratTugas.map((st) {
              final id = st['id_surat_tugas'];
              final nomor = st['nomor_surat'] ?? '-';
              dynamic dateRaw = st['tanggal_tugas'] ?? st['tgl_tugas'] ?? st['tanggal'] ?? st['tgl_selesai'] ?? st['tgl_mulai'];
              DateTime? parsedDate = _parseFlexibleDate(dateRaw);
              final tgl = parsedDate != null
                  ? DateFormat('dd MMM yyyy', 'id_ID').format(parsedDate)
                  : (dateRaw?.toString() ?? '-');
              final ket = st['keterangan'] ?? '-';

              final now = DateTime.now();
              final today = DateTime(now.year, now.month, now.day);
              bool isPast = parsedDate != null && parsedDate.isBefore(today);

              String rawStatus = st['status']?.toString() ?? 'Aktif';
              String status = isPast ? 'Selesai' : rawStatus;
              bool isAktif = status.toLowerCase() == 'aktif';

              return Card(
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: isAktif
                                  ? Colors.blue.shade50
                                  : Colors.green.shade50,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              status,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isAktif ? Colors.blue.shade700 : Colors.green.shade700,
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              Icon(Icons.event, size: 14, color: Colors.grey.shade500),
                              const SizedBox(width: 4),
                              Text(
                                tgl,
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        nomor,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        ket,
                        style: TextStyle(fontSize: 12.5, height: 1.4, color: Colors.grey.shade700),
                      ),
                      if (id != null) ...[
                        const Divider(height: 20, color: Color(0xFFF1F5F9)),
                        Align(
                          alignment: Alignment.centerRight,
                          child: InkWell(
                            onTap: () {
                              final url = '${ApiConfig.baseUrl}/api/cetak_surat_tugas.php?id=$id&nip=${widget.nip}';
                              _launchUrl(url);
                            },
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.print_outlined, size: 16, color: Color(0xFF0062FF)),
                                SizedBox(width: 4),
                                Text(
                                  "Cetak Surat",
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF0062FF),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}
