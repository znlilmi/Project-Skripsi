import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../services/api_config.dart';
import '../services/notification_service.dart';

class CutiPage extends StatefulWidget {
  final String nip;
  const CutiPage({super.key, required this.nip});

  @override
  State<CutiPage> createState() => _CutiPageState();
}

enum _StatusCuti { pending, disetujui, ditolak }

class _RiwayatCuti {
  final String periode;
  final String alasan;
  final _StatusCuti status;

  _RiwayatCuti({
    required this.periode,
    required this.alasan,
    required this.status,
  });
}

class _CutiPageState extends State<CutiPage> {
  final TextEditingController _startDateController = TextEditingController();
  final TextEditingController _endDateController = TextEditingController();
  final TextEditingController _reasonController = TextEditingController();

  final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');
  final DateFormat _dbFormat = DateFormat('yyyy-MM-dd');

  List<_RiwayatCuti> _riwayat = [];
  int _sisaCuti = 0;
  int _terpakai = 0;
  bool _isLoading = true;
  Timer? _pollingTimer;
  final Map<String, String> _knownStatusMap = {};
  bool _isFirstLoad = true;

  final String _baseUrl = ApiConfig.apiUrl;

  @override
  void initState() {
    super.initState();
    _fetchData();
    // Polling data secara berkala setiap 10 detik
    _pollingTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      _fetchData(silent: true);
    });
  }

  Future<void> _fetchData({bool silent = false}) async {
    if (!silent) {
      setState(() => _isLoading = true);
    }
    if (widget.nip == 'GUEST') {
      if (!silent) {
        setState(() {
          _sisaCuti = 12;
          _terpakai = 3;
          _riwayat = [
            _RiwayatCuti(
              periode: '05 Jan 2026 - 07 Jan 2026',
              alasan: 'Acara Keluarga',
              status: _StatusCuti.disetujui,
            ),
            _RiwayatCuti(
              periode: '12 Feb 2026 - 13 Feb 2026',
              alasan: 'Sakit (Surat Dokter)',
              status: _StatusCuti.disetujui,
            ),
            _RiwayatCuti(
              periode: '01 Jul 2026 - 03 Jul 2026',
              alasan: 'Liburan Akhir Tahun',
              status: _StatusCuti.pending,
            ),
          ];
          _isLoading = false;
        });
      }
      return;
    }
    try {
      final response = await http.get(Uri.parse('$_baseUrl/api_cuti.php?nip=${widget.nip}')).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          final List rawRiwayat = data['data'];

          // Deteksi perubahan status untuk notifikasi
          for (var item in rawRiwayat) {
            final String itemKey = (item['id_cuti'] ?? item['id'] ?? "${item['tgl_mulai']}_${item['alasan']}").toString();
            final String currentStatus = (item['status_cuti'] ?? item['status'] ?? 'pending').toString().toLowerCase();

            if (!_isFirstLoad && _knownStatusMap.containsKey(itemKey)) {
              final String oldStatus = _knownStatusMap[itemKey]!;
              if (oldStatus != currentStatus) {
                final notifId = DateTime.now().millisecondsSinceEpoch % 100000;
                final start = DateFormat('dd MMM yyyy', 'id_ID').format(DateTime.parse(item['tgl_mulai']));
                final end = DateFormat('dd MMM yyyy', 'id_ID').format(DateTime.parse(item['tgl_selesai']));
                final periodeStr = "$start - $end";

                if (currentStatus == 'disetujui') {
                  NotificationService.showNotification(
                    id: notifId,
                    title: "Pengajuan Cuti Disetujui! ✅",
                    body: "Pengajuan cuti Anda untuk periode $periodeStr telah disetujui.",
                  );
                } else if (currentStatus == 'ditolak') {
                  NotificationService.showNotification(
                    id: notifId,
                    title: "Pengajuan Cuti Ditolak ❌",
                    body: "Pengajuan cuti Anda untuk periode $periodeStr ditolak oleh Admin.",
                  );
                } else {
                  NotificationService.showNotification(
                    id: notifId,
                    title: "Status Cuti Diperbarui ℹ️",
                    body: "Status pengajuan cuti Anda ($periodeStr) diubah menjadi $currentStatus.",
                  );
                }
              }
            }
            _knownStatusMap[itemKey] = currentStatus;
          }
          _isFirstLoad = false;

          if (mounted) {
            setState(() {
              _sisaCuti = data['sisa_cuti'] ?? 0;
              _terpakai = data['terpakai'] ?? 0;
              _riwayat = rawRiwayat.map((e) {
                final start = DateFormat('dd MMM yyyy', 'id_ID').format(DateTime.parse(e['tgl_mulai']));
                final end = DateFormat('dd MMM yyyy', 'id_ID').format(DateTime.parse(e['tgl_selesai']));
                
                _StatusCuti status;
                switch (e['status_cuti'].toString().toLowerCase()) {
                  case 'disetujui': status = _StatusCuti.disetujui; break;
                  case 'ditolak': status = _StatusCuti.ditolak; break;
                  default: status = _StatusCuti.pending;
                }

                return _RiwayatCuti(
                  periode: '$start - $end',
                  alasan: e['alasan'],
                  status: status,
                );
              }).toList();
              _isLoading = false;
            });
          }
        }
      }
    } catch (e) {
      if (mounted && !silent) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _startDateController.dispose();
    _endDateController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required TextEditingController controller}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 1),
    );

    if (picked != null) {
      controller.text = _dateFormat.format(picked);
    }
  }

  Future<void> _submitPengajuan() async {
    if (_startDateController.text.isEmpty ||
        _endDateController.text.isEmpty ||
        _reasonController.text.isEmpty) {
      _showSnack('Lengkapi semua kolom terlebih dahulu', Colors.redAccent);
      return;
    }

    // Validasi Tanggal: Tanggal Selesai tidak boleh lebih awal dari Tanggal Mulai
    final DateTime parsedStart;
    final DateTime parsedEnd;
    try {
      parsedStart = _dateFormat.parse(_startDateController.text);
      parsedEnd = _dateFormat.parse(_endDateController.text);
    } catch (_) {
      _showSnack('Format tanggal tidak valid', Colors.redAccent);
      return;
    }

    if (parsedEnd.isBefore(parsedStart)) {
      _showSnack(
        'Tanggal selesai tidak boleh sebelum tanggal mulai!',
        Colors.redAccent,
      );
      return;
    }

    setState(() => _isLoading = true);
    if (widget.nip == 'GUEST') {
      _showSnack('Pengajuan cuti berhasil dikirim (Simulasi Mode Guest)', Colors.green);
      final start = _startDateController.text;
      final end = _endDateController.text;
      final reason = _reasonController.text;
      _startDateController.clear();
      _endDateController.clear();
      _reasonController.clear();
      setState(() {
        _riwayat.insert(0, _RiwayatCuti(
          periode: '$start - $end',
          alasan: reason,
          status: _StatusCuti.pending,
        ));
        _isLoading = false;
      });
      return;
    }
    try {
      final tglMulai = _dbFormat.format(parsedStart);
      final tglSelesai = _dbFormat.format(parsedEnd);

      final response = await http.post(
        Uri.parse('$_baseUrl/api_cuti.php'),
        body: {
          'nip': widget.nip,
          'tgl_mulai': tglMulai,
          'tgl_selesai': tglSelesai,
          'alasan': _reasonController.text,
        },
      ).timeout(const Duration(seconds: 10));

      final res = jsonDecode(response.body);
      if (res['status'] == 'success') {
        _showSnack('Pengajuan cuti berhasil dikirim', Colors.green);
        _startDateController.clear();
        _endDateController.clear();
        _reasonController.clear();
        
        // Kasih delay sedikit supaya database sinkron sebelum fetch ulang
        await Future.delayed(const Duration(milliseconds: 500));
        await _fetchData();
      } else {
        _showSnack(res['message'], Colors.redAccent);
        setState(() => _isLoading = false);
      }
    } catch (e) {
      _showSnack('Gagal terhubung ke server', Colors.redAccent);
      setState(() => _isLoading = false);
    }
  }

  void _showSnack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: color));
  }

  void _showDetailDialog(_RiwayatCuti data) {
    Color statusColor;
    String statusText;
    switch (data.status) {
      case _StatusCuti.disetujui: statusColor = const Color(0xFF16A34A); statusText = 'Disetujui'; break;
      case _StatusCuti.ditolak: statusColor = const Color(0xFFDC2626); statusText = 'Ditolak'; break;
      case _StatusCuti.pending: statusColor = const Color(0xFFD97706); statusText = 'Menunggu'; break;
    }

    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Detail Pengajuan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                ],
              ),
              const Divider(),
              const SizedBox(height: 12),
              _detailRow(Icons.calendar_month, 'Periode', data.periode),
              const SizedBox(height: 12),
              _detailRow(Icons.info_outline, 'Alasan', data.alasan),
              const SizedBox(height: 12),
              _detailRow(Icons.stars_rounded, 'Status', statusText, color: statusColor),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0062FF),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Tutup', style: TextStyle(color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value, {Color? color}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: const Color(0xFF0062FF)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade500, fontWeight: FontWeight.w600)),
              Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color ?? Colors.black)),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F4F8),
      body: Column(
        children: [
          // Header Gradient Terintegrasi
          Container(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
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
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.arrow_back, color: Colors.white, size: 20),
                          SizedBox(width: 8),
                          Text('Beranda', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('Pengajuan Cuti Online',
                      style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text('Sisa hak cuti: $_sisaCuti hari',
                      style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          ),

          Expanded(
            child: _isLoading 
            ? const Center(child: CircularProgressIndicator())
            : ScrollConfiguration(
                behavior: const _NoOverscrollBehavior(),
                child: ListView(
                  physics: const ClampingScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  children: [
                    _buildFormCard(),
                    const SizedBox(height: 24),
                    const Text('Riwayat Pengajuan',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF111827))),
                    const SizedBox(height: 12),
                    ..._riwayat.map((r) => _buildRiwayatCard(r)),
                  ],
                ),
              ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 15, offset: const Offset(0, 5))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildDateField('Tanggal Mulai', _startDateController),
          const SizedBox(height: 16),
          _buildDateField('Tanggal Selesai', _endDateController),
          const SizedBox(height: 16),
          const Text('Alasan Cuti', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF374151))),
          const SizedBox(height: 8),
          TextField(
            controller: _reasonController,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'Contoh: Urusan Keluarga',
              filled: true,
              fillColor: const Color(0xFFF9FAFB),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _submitPengajuan,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0062FF),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              child: const Text('Kirim Pengajuan', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateField(String label, TextEditingController controller) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF374151))),
        const SizedBox(height: 8),
        InkWell(
          onTap: () => _pickDate(controller: controller),
          child: IgnorePointer(
            child: TextField(
              controller: controller,
              decoration: InputDecoration(
                hintText: 'Pilih Tanggal',
                prefixIcon: const Icon(Icons.calendar_today, size: 18),
                filled: true,
                fillColor: const Color(0xFFF9FAFB),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRiwayatCard(_RiwayatCuti data) {
    Color statusColor;
    String statusText;
    IconData statusIcon;

    switch (data.status) {
      case _StatusCuti.disetujui:
        statusColor = const Color(0xFF16A34A);
        statusText = 'Disetujui';
        statusIcon = Icons.check_circle;
        break;
      case _StatusCuti.ditolak:
        statusColor = const Color(0xFFDC2626);
        statusText = 'Ditolak';
        statusIcon = Icons.cancel;
        break;
      case _StatusCuti.pending:
        statusColor = const Color(0xFFD97706);
        statusText = 'Menunggu';
        statusIcon = Icons.access_time_filled;
        break;
    }

    return GestureDetector(
      onTap: () => _showDetailDialog(data),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(data.periode, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 4),
                  Text(data.alasan, style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
              child: Row(
                children: [
                  Icon(statusIcon, size: 14, color: statusColor),
                  const SizedBox(width: 4),
                  Text(statusText, style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Behavior tanpa overscroll elastis
// ---------------------------------------------------------------------------
class _NoOverscrollBehavior extends ScrollBehavior {
  const _NoOverscrollBehavior();
  @override
  Widget buildOverscrollIndicator(
      BuildContext context, Widget child, ScrollableDetails details) {
    return child;
  }
}
