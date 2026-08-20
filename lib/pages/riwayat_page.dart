import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../services/api_config.dart';

// ---------------------------------------------------------------------------
// Model dari API
// ---------------------------------------------------------------------------
class _RiwayatAbsensi {
  final String tanggal;
  final String? jamMasuk;
  final String? jamKeluar;
  final String? statusKehadiran;
  final String? fotoMasuk;
  final String? fotoKeluar;
  final double? jarakMasuk;
  final double? jarakKeluar;
  final String? lokasiMasukNama;
  final String? lokasiKeluarNama;

  const _RiwayatAbsensi({
    required this.tanggal,
    this.jamMasuk,
    this.jamKeluar,
    this.statusKehadiran,
    this.fotoMasuk,
    this.fotoKeluar,
    this.jarakMasuk,
    this.jarakKeluar,
    this.lokasiMasukNama,
    this.lokasiKeluarNama,
  });

  factory _RiwayatAbsensi.fromJson(Map<String, dynamic> json) {
    return _RiwayatAbsensi(
      tanggal: json['tanggal'],
      jamMasuk: json['jam_masuk'],
      jamKeluar: json['jam_keluar'],
      statusKehadiran: json['status_kehadiran'],
      fotoMasuk: json['foto_masuk'],
      fotoKeluar: json['foto_keluar'],
      jarakMasuk: json['jarak_masuk_meter'] != null
          ? double.tryParse(json['jarak_masuk_meter'].toString())
          : null,
      jarakKeluar: json['jarak_keluar_meter'] != null
          ? double.tryParse(json['jarak_keluar_meter'].toString())
          : null,
      lokasiMasukNama: json['lokasi_masuk_nama'],
      lokasiKeluarNama: json['lokasi_keluar_nama'],
    );
  }

  String get hariLabel {
    final dt = DateTime.tryParse(tanggal);
    if (dt == null) return '';
    return DateFormat('EEEE', 'id_ID').format(dt);
  }

  String get periodeLabel {
    final dt = DateTime.tryParse(tanggal);
    if (dt == null) return tanggal;
    return DateFormat('dd MMM yyyy', 'id_ID').format(dt);
  }

  String get tanggalAngka {
    final dt = DateTime.tryParse(tanggal);
    if (dt == null) return '--';
    return DateFormat('dd').format(dt);
  }

  String get bulanSingkat {
    final dt = DateTime.tryParse(tanggal);
    if (dt == null) return '--';
    return DateFormat('MMM', 'id_ID').format(dt);
  }
}

// ---------------------------------------------------------------------------
// Page
// ---------------------------------------------------------------------------
class RiwayatPage extends StatefulWidget {
  final String nip;
  const RiwayatPage({super.key, required this.nip});

  @override
  State<RiwayatPage> createState() => _RiwayatPageState();
}

class _RiwayatPageState extends State<RiwayatPage> {
  DateTime _selectedMonth = DateTime.now();
  String? _filterStatus; // null = semua, 'Hadir', 'Terlambat'

  List<_RiwayatAbsensi> _semua = [];
  bool _isLoading = true;
  String _errorMsg = '';

  final DateFormat _monthFmt = DateFormat('MMMM yyyy', 'id_ID');
  final String _baseUrl = ApiConfig.apiUrl;

  @override
  void initState() {
    super.initState();
    _fetchRiwayat();
  }

  Future<void> _fetchRiwayat() async {
    setState(() {
      _isLoading = true;
      _errorMsg = '';
    });

    if (widget.nip == 'GUEST') {
      setState(() {
        _semua = [
          const _RiwayatAbsensi(
            tanggal: '2026-07-10',
            jamMasuk: '07:25:12',
            jamKeluar: '16:35:45',
            statusKehadiran: 'Hadir',
            fotoMasuk: '',
            fotoKeluar: '',
            jarakMasuk: 12.5,
            jarakKeluar: 15.1,
            lokasiMasukNama: 'Kantor Pusat (Demo)',
            lokasiKeluarNama: 'Kantor Pusat (Demo)',
          ),
          const _RiwayatAbsensi(
            tanggal: '2026-07-09',
            jamMasuk: '07:45:00',
            jamKeluar: '16:31:10',
            statusKehadiran: 'Terlambat',
            fotoMasuk: '',
            fotoKeluar: '',
            jarakMasuk: 45.2,
            jarakKeluar: 22.0,
            lokasiMasukNama: 'Kantor Pusat (Demo)',
            lokasiKeluarNama: 'Kantor Pusat (Demo)',
          ),
          const _RiwayatAbsensi(
            tanggal: '2026-07-08',
            jamMasuk: '07:12:30',
            jamKeluar: '16:40:22',
            statusKehadiran: 'Hadir',
            fotoMasuk: '',
            fotoKeluar: '',
            jarakMasuk: 8.9,
            jarakKeluar: 10.2,
            lokasiMasukNama: 'Kantor Pusat (Demo)',
            lokasiKeluarNama: 'Kantor Pusat (Demo)',
          ),
        ];
        _isLoading = false;
      });
      return;
    }

    try {
      final bulan = _selectedMonth.month.toString().padLeft(2, '0');
      final tahun = _selectedMonth.year.toString();
      final url = Uri.parse(
        '$_baseUrl/api_riwayat_absen.php?nip=${widget.nip}&bulan=$bulan&tahun=$tahun',
      );
      final response = await http.get(url).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final resData = jsonDecode(response.body);
        if (resData['status'] == 'success') {
          final List list = resData['data'];
          if (mounted) {
            setState(() {
              _semua = list.map((e) => _RiwayatAbsensi.fromJson(e)).toList();
              _isLoading = false;
            });
          }
        } else {
          _setError('Gagal memuat data.');
        }
      } else {
        _setError('Server error: ${response.statusCode}');
      }
    } catch (e) {
      _setError('Tidak dapat terhubung ke server.');
    }
  }

  void _setError(String msg) {
    if (mounted) {
      setState(() {
        _errorMsg = msg;
        _isLoading = false;
      });
    }
  }

  List<_RiwayatAbsensi> get _filtered {
    if (_filterStatus == null) return _semua;
    return _semua.where((r) => r.statusKehadiran == _filterStatus).toList();
  }

  Future<void> _pickMonth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(_selectedMonth.year, _selectedMonth.month, 1),
      firstDate: DateTime(now.year - 2, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      helpText: 'Pilih Bulan',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked != null) {
      setState(() {
        _selectedMonth = DateTime(picked.year, picked.month);
      });
      _fetchRiwayat();
    }
  }

  void _showFilterSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Filter Status',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              _filterTile(ctx, null, 'Semua'),
              _filterTile(ctx, 'Hadir', 'Tepat Waktu'),
              _filterTile(ctx, 'Terlambat', 'Terlambat'),
              _filterTile(ctx, 'Diluar Radius', 'Diluar Radius'),
              _filterTile(ctx, 'Diluar Radius & Terlambat', 'Diluar Radius & Terlambat'),
              _filterTile(ctx, 'Alpa', 'Alpa / Mangkir'),
              _filterTile(ctx, 'Tugas Lapangan', 'Tugas Lapangan'),
            ],
          ),
        );
      },
    );
  }

  Widget _filterTile(BuildContext ctx, String? val, String label) {
    final selected = _filterStatus == val;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        color: selected ? const Color(0xFF0062FF) : Colors.grey,
      ),
      title: Text(label, style: const TextStyle(fontSize: 13)),
      onTap: () {
        setState(() => _filterStatus = val);
        Navigator.of(ctx).pop();
      },
    );
  }

  void _showImagePreview(String url, String label) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.9),
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                panEnabled: true,
                boundaryMargin: const EdgeInsets.all(20),
                minScale: 0.5,
                maxScale: 4,
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    );
                  },
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: CircleAvatar(
                backgroundColor: Colors.white.withOpacity(0.2),
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
            Positioned(
              bottom: 40,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDetailDialog(_RiwayatAbsensi row) {
    final isHadir = row.statusKehadiran == 'Hadir';
    final isTugasLapangan = row.statusKehadiran == 'Tugas Lapangan';
    final isDiluarRadiusTerlambat = row.statusKehadiran == 'Diluar Radius & Terlambat';
    final isAlpa = row.statusKehadiran == 'Alpa';
    final isSakit = row.statusKehadiran == 'Sakit';
    final isIzin = row.statusKehadiran == 'Izin';

    final Color statusColor;
    final Color statusBg;
    if (isHadir) {
      statusColor = const Color(0xFF16A34A);
      statusBg = const Color(0xFFDCFCE7);
    } else if (isTugasLapangan) {
      statusColor = const Color(0xFF0369A1);
      statusBg = const Color(0xFFE0F2FE);
    } else if (isDiluarRadiusTerlambat || isAlpa) {
      statusColor = const Color(0xFFDC2626);
      statusBg = const Color(0xFFFEE2E2);
    } else if (isSakit) {
      statusColor = const Color(0xFF6B21A8);
      statusBg = const Color(0xFFF3E8FF);
    } else if (isIzin) {
      statusColor = const Color(0xFF1D4ED8);
      statusBg = const Color(0xFFDBEAFE);
    } else {
      statusColor = const Color(0xFFD97706);
      statusBg = const Color(0xFFFFF3CD);
    }

    final statusLabel = isHadir ? 'Tepat Waktu' : (row.statusKehadiran ?? '-');

    showDialog(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withOpacity(0.4),
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          insetPadding: const EdgeInsets.symmetric(horizontal: 20),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: const BoxDecoration(
                        color: Color(0xFF0062FF),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.history_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Detail – ${row.periodeLabel}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => Navigator.of(context).pop(),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Hari
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 14,
                      color: Color(0xFF0062FF),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${row.hariLabel}, ${row.periodeLabel}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Jam masuk & pulang
                Row(
                  children: [
                    Expanded(
                      child: _jamBox(
                        'Jam Masuk',
                        row.jamMasuk,
                        const Color(0xFF16A34A),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _jamBox(
                        'Jam Pulang',
                        row.jamKeluar,
                        const Color(0xFF2563EB),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Foto masuk & pulang
                Row(
                  children: [
                    Expanded(
                      child: _fotoBox(
                        label: 'Foto Masuk',
                        namaFile: row.fotoMasuk,
                        iconColor: const Color(0xFF16A34A),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _fotoBox(
                        label: 'Foto Pulang',
                        namaFile: row.fotoKeluar,
                        iconColor: const Color(0xFF2563EB),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Lokasi Absen / Penugasan
                if (isTugasLapangan ||
                    row.lokasiMasukNama != null ||
                    row.lokasiKeluarNama != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0062FF).withOpacity(0.05),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF0062FF).withOpacity(0.15),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              isTugasLapangan
                                  ? Icons.assignment_turned_in
                                  : Icons.place,
                              size: 14,
                              color: const Color(0xFF0062FF),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isTugasLapangan
                                  ? 'Lokasi Penugasan'
                                  : 'Lokasi Absen',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0062FF),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (isTugasLapangan || row.lokasiMasukNama != null)
                          Padding(
                            padding: const EdgeInsets.only(left: 20),
                            child: Row(
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF16A34A),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    isTugasLapangan
                                        ? 'Masuk: Sesuai Surat Tugas (Luar Radius)'
                                        : 'Masuk: ${row.lokasiMasukNama}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if ((isTugasLapangan && row.jamKeluar != null) ||
                            (row.lokasiMasukNama != null &&
                                row.lokasiKeluarNama != null))
                          const SizedBox(height: 4),
                        if (isTugasLapangan
                            ? (row.jamKeluar != null)
                            : (row.lokasiKeluarNama != null))
                          Padding(
                            padding: const EdgeInsets.only(left: 20),
                            child: Row(
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF2563EB),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    isTugasLapangan
                                        ? 'Pulang: Sesuai Surat Tugas (Luar Radius)'
                                        : 'Pulang: ${row.lokasiKeluarNama}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                if (isTugasLapangan ||
                    row.lokasiMasukNama != null ||
                    row.lokasiKeluarNama != null)
                  const SizedBox(height: 10),

                // Jarak
                if (isTugasLapangan)
                  Row(
                    children: [
                      const Icon(
                        Icons.public,
                        size: 14,
                        color: Color(0xFF0062FF),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Bebas Radius (Tugas Lapangan)',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),
                    ],
                  )
                else if (row.jarakMasuk != null || row.jarakKeluar != null)
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 14,
                        color: Color(0xFF0062FF),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          [
                            if (row.jarakMasuk != null)
                              'Masuk: ${row.jarakMasuk!.toStringAsFixed(1)} m',
                            if (row.jarakKeluar != null)
                              'Pulang: ${row.jarakKeluar!.toStringAsFixed(1)} m',
                          ].join('  •  '),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),
                    ],
                  ),
                if (isTugasLapangan ||
                    row.jarakMasuk != null ||
                    row.jarakKeluar != null)
                  const SizedBox(height: 10),

                // Status badge
                Row(
                  children: [
                    Text(
                      'Status: ',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade500,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                SizedBox(
                  width: double.infinity,
                  height: 42,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.grey.shade300),
                      foregroundColor: Colors.grey.shade800,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Tutup',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _jamBox(String label, String? jam, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: Colors.grey.shade500,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            jam != null ? jam.substring(0, 5) : '--:--',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _fotoBox({
    required String label,
    required String? namaFile,
    required Color iconColor,
  }) {
    final hasFoto = namaFile != null && namaFile.isNotEmpty;
    final fotoUrl = '${ApiConfig.baseUrl}/uploads/absensi/$namaFile';

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          GestureDetector(
            onTap: hasFoto ? () => _showImagePreview(fotoUrl, label) : null,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: hasFoto
                  ? Hero(
                      tag: fotoUrl,
                      child: Image.network(
                        fotoUrl,
                        width: double.infinity,
                        height: 80,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            _fotoPlaceholder(iconColor, 'Gagal\nMemuat'),
                      ),
                    )
                  : _fotoPlaceholder(Colors.grey, 'Belum\nAda'),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: Color(0xFF374151),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fotoPlaceholder(Color color, String text) {
    return Container(
      width: double.infinity,
      height: 80,
      color: color.withOpacity(0.08),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.image_not_supported_outlined,
            size: 26,
            color: color.withOpacity(0.5),
          ),
          const SizedBox(height: 4),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 9, color: color.withOpacity(0.6)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = _filtered;

    return Scaffold(
      backgroundColor: const Color(0xFFF2F4F8),
      body: Column(
        children: [
          // Header gradient dengan tombol back + filter
          Container(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0062FF), Color(0xFF00C3FF)],
              ),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Tombol back
                  Align(
                    alignment: Alignment.centerLeft,
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.arrow_back, color: Colors.white, size: 20),
                          SizedBox(width: 6),
                          Text(
                            'Beranda',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Riwayat Kehadiran',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Kontrol bulan + filter
                  Row(
                    children: [
                      // Pilih bulan
                      Expanded(
                        child: InkWell(
                          onTap: _pickMonth,
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.calendar_month_outlined,
                                  size: 16,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _monthFmt.format(_selectedMonth),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const Icon(
                                  Icons.expand_more,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Filter
                      InkWell(
                        onTap: _showFilterSheet,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: _filterStatus != null
                                ? Colors.white
                                : Colors.white.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.filter_alt_rounded,
                                size: 16,
                                color: _filterStatus != null
                                    ? const Color(0xFF0062FF)
                                    : Colors.white,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Filter',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: _filterStatus != null
                                      ? const Color(0xFF0062FF)
                                      : Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Konten list riwayat
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF0062FF)),
                  )
                : _errorMsg.isNotEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.wifi_off_rounded,
                          size: 48,
                          color: Colors.grey.shade300,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _errorMsg,
                          style: TextStyle(color: Colors.grey.shade400),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: _fetchRiwayat,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0062FF),
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  )
                : ScrollConfiguration(
                    behavior: const _NoOverscrollBehavior(),
                    child: RefreshIndicator(
                      color: const Color(0xFF0062FF),
                      onRefresh: _fetchRiwayat,
                      child: ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                        itemCount: rows.isEmpty ? 1 : rows.length,
                        itemBuilder: (context, i) {
                          if (rows.isEmpty) {
                            return Container(
                              margin: const EdgeInsets.only(top: 40),
                              padding: const EdgeInsets.all(32),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.history_toggle_off_rounded,
                                    size: 56,
                                    color: Colors.grey.shade300,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Tidak ada data kehadiran\npada bulan ini.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.grey.shade400,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }
                          return _AbsensiCard(
                            row: rows[i],
                            onTap: () => _showDetailDialog(rows[i]),
                          );
                        },
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Card per item riwayat
// ---------------------------------------------------------------------------
class _AbsensiCard extends StatelessWidget {
  final _RiwayatAbsensi row;
  final VoidCallback onTap;

  const _AbsensiCard({required this.row, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isHadir = row.statusKehadiran == 'Hadir';
    final isTugasLapangan = row.statusKehadiran == 'Tugas Lapangan';
    final isDiluarRadiusTerlambat = row.statusKehadiran == 'Diluar Radius & Terlambat';
    final isAlpa = row.statusKehadiran == 'Alpa';
    final isSakit = row.statusKehadiran == 'Sakit';
    final isIzin = row.statusKehadiran == 'Izin';

    final Color statusColor;
    final Color statusBg;
    if (isHadir) {
      statusColor = const Color(0xFF16A34A);
      statusBg = const Color(0xFFDCFCE7);
    } else if (isTugasLapangan) {
      statusColor = const Color(0xFF0369A1);
      statusBg = const Color(0xFFE0F2FE);
    } else if (isDiluarRadiusTerlambat || isAlpa) {
      statusColor = const Color(0xFFDC2626);
      statusBg = const Color(0xFFFEE2E2);
    } else if (isSakit) {
      statusColor = const Color(0xFF6B21A8);
      statusBg = const Color(0xFFF3E8FF);
    } else if (isIzin) {
      statusColor = const Color(0xFF1D4ED8);
      statusBg = const Color(0xFFDBEAFE);
    } else {
      statusColor = const Color(0xFFD97706);
      statusBg = const Color(0xFFFFF3CD);
    }

    final statusLabel = isHadir ? 'Tepat Waktu' : (row.statusKehadiran ?? '-');

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Tanggal block
            Container(
              width: 46,
              height: 52,
              decoration: BoxDecoration(
                color: const Color(0xFF0062FF).withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    row.tanggalAngka,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF0062FF),
                      height: 1.1,
                    ),
                  ),
                  Text(
                    row.bulanSingkat,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),

            // Info tengah
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.hariLabel,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      _timeChip(
                        icon: Icons.login_rounded,
                        time: row.jamMasuk,
                        color: const Color(0xFF16A34A),
                        label: 'Masuk',
                      ),
                      const SizedBox(width: 10),
                      _timeChip(
                        icon: Icons.logout_rounded,
                        time: row.jamKeluar,
                        color: const Color(0xFF2563EB),
                        label: 'Pulang',
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Badge status
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: statusBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                statusLabel,
                style: TextStyle(
                  color: statusColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _timeChip({
    required IconData icon,
    required String? time,
    required Color color,
    required String label,
  }) {
    final display = time != null ? time.substring(0, 5) : '--:--';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 3),
        Text(
          display,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Behavior tanpa overscroll glow
// ---------------------------------------------------------------------------
class _NoOverscrollBehavior extends ScrollBehavior {
  const _NoOverscrollBehavior();
  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
