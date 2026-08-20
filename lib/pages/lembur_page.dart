import 'dart:async';
import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../services/api_config.dart';
import '../services/notification_service.dart';
import 'package:url_launcher/url_launcher.dart';

class LemburPage extends StatefulWidget {
  final String nip;
  final String nama;
  const LemburPage({super.key, required this.nip, required this.nama});

  @override
  State<LemburPage> createState() => _LemburPageState();
}

class _RiwayatLembur {
  final String id;
  final String tanggal;
  final String jam;
  final String keterangan;
  final String status;

  _RiwayatLembur({
    required this.id,
    required this.tanggal,
    required this.jam,
    required this.keterangan,
    required this.status,
  });
}

class _LemburPageState extends State<LemburPage> {
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _startTimeController = TextEditingController();
  final TextEditingController _endTimeController = TextEditingController();
  final TextEditingController _taskController = TextEditingController();

  List<_RiwayatLembur> _riwayat = [];
  bool _isLoading = true;
  Timer? _pollingTimer;
  final Map<String, String> _knownStatusMap = {};
  bool _isFirstLoad = true;

  final String _baseUrl = ApiConfig.apiUrl;

  @override
  void initState() {
    super.initState();
    _fetchRiwayat();
    _pollingTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      _fetchRiwayat(silent: true);
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _dateController.dispose();
    _startTimeController.dispose();
    _endTimeController.dispose();
    _taskController.dispose();
    super.dispose();
  }

  Future<void> _fetchRiwayat({bool silent = false}) async {
    if (!silent) {
      setState(() => _isLoading = true);
    }
    if (widget.nip == 'GUEST') {
      if (!silent) {
        setState(() {
          _riwayat = [
            _RiwayatLembur(
              id: '1',
              tanggal: '08 Jul 2026',
              jam: '17:00 - 18:30',
              keterangan: 'Menyelesaikan laporan bulanan divisi IT',
              status: 'Disetujui',
            ),
            _RiwayatLembur(
              id: '2',
              tanggal: '10 Jul 2026',
              jam: '17:00 - 19:00',
              keterangan: 'Maintenance server production',
              status: 'Pending',
            ),
          ];
          _isLoading = false;
        });
      }
      return;
    }
    try {
      final response = await http.get(Uri.parse('$_baseUrl/api_lembur.php?nip=${widget.nip}')).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          final List list = data['data'];

          // Deteksi perubahan status untuk notifikasi (termasuk SPKL)
          for (var item in list) {
            final String itemKey = (item['id_lembur'] ?? item['id'] ?? "${item['tanggal_lembur']}_${item['jam_mulai']}").toString();
            final String currentStatus = (item['status'] ?? 'pending').toString().toLowerCase();

            if (!_isFirstLoad && _knownStatusMap.containsKey(itemKey)) {
              final String oldStatus = _knownStatusMap[itemKey]!;
              if (oldStatus != currentStatus) {
                final notifId = DateTime.now().millisecondsSinceEpoch % 100000;
                final tgl = DateFormat('dd MMM yyyy', 'id_ID').format(DateTime.parse(item['tanggal_lembur']));
                final jam = "${item['jam_mulai'].toString().substring(0, 5)} - ${item['jam_selesai'].toString().substring(0, 5)}";

                if (currentStatus == 'disetujui') {
                  // Notifikasi 1: Status Lembur Disetujui
                  NotificationService.showNotification(
                    id: notifId,
                    title: "Pengajuan Lembur Disetujui! ✅",
                    body: "Pengajuan lembur Anda tanggal $tgl ($jam) telah disetujui.",
                  );

                  // Notifikasi 2: Khusus Surat Perintah Kerja Lembur (SPKL)
                  Future.delayed(const Duration(milliseconds: 1500), () {
                    NotificationService.showNotification(
                      id: notifId + 1,
                      title: "Surat Perintah Lembur (SPKL) Diterbitkan 📄",
                      body: "Surat Perintah Kerja Lembur (SPKL) telah diterbitkan dan siap diunduh/dicetak di menu Lembur.",
                    );
                  });
                } else if (currentStatus == 'ditolak') {
                  NotificationService.showNotification(
                    id: notifId,
                    title: "Pengajuan Lembur Ditolak ❌",
                    body: "Pengajuan lembur Anda tanggal $tgl ditolak oleh Admin.",
                  );
                } else {
                  NotificationService.showNotification(
                    id: notifId,
                    title: "Status Lembur Diperbarui ℹ️",
                    body: "Status lembur Anda tanggal $tgl diubah menjadi $currentStatus.",
                  );
                }
              }
            }
            _knownStatusMap[itemKey] = currentStatus;
          }
          _isFirstLoad = false;

          if (mounted) {
            setState(() {
              _riwayat = list.map((e) {
                final tgl = DateFormat('dd MMM yyyy', 'id_ID').format(DateTime.parse(e['tanggal_lembur']));
                final jam = "${e['jam_mulai'].substring(0, 5)} - ${e['jam_selesai'].substring(0, 5)}";
                return _RiwayatLembur(
                  id: e['id_lembur'].toString(),
                  tanggal: tgl,
                  jam: jam,
                  keterangan: e['keterangan'],
                  status: e['status'],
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

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 7)),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null) {
      _dateController.text = DateFormat('yyyy-MM-dd').format(picked);
    }
  }

  Future<void> _pickTime(TextEditingController controller) async {
    int initialHour = 17;
    int initialMinute = 0;
    if (controller.text.isNotEmpty) {
      final parts = controller.text.split(':');
      if (parts.length == 2) {
        initialHour = int.tryParse(parts[0]) ?? 17;
        initialMinute = int.tryParse(parts[1]) ?? 0;
      }
    }

    DateTime tempTime = DateTime(2026, 1, 1, initialHour, initialMinute);

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) {
        return Container(
          height: 300,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      'Batal',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Text(
                    'Pilih Jam',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1F2937),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      final hour = tempTime.hour.toString().padLeft(2, '0');
                      final minute = tempTime.minute.toString().padLeft(2, '0');
                      controller.text = "$hour:$minute";
                      Navigator.pop(context);
                    },
                    child: const Text(
                      'Selesai',
                      style: TextStyle(
                        color: Color(0xFF0062FF),
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(height: 20),
              Expanded(
                child: CupertinoTheme(
                  data: const CupertinoThemeData(
                    brightness: Brightness.light,
                  ),
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.time,
                    use24hFormat: true,
                    initialDateTime: tempTime,
                    onDateTimeChanged: (DateTime newDate) {
                      tempTime = newDate;
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _submitLembur() async {
    if (_dateController.text.isEmpty || _startTimeController.text.isEmpty || 
        _endTimeController.text.isEmpty || _taskController.text.isEmpty) {
      _showSnack('Mohon lengkapi semua data', Colors.redAccent);
      return;
    }

    final startStr = _startTimeController.text;
    final endStr = _endTimeController.text;

    try {
      final startParts = startStr.split(':');
      final endParts = endStr.split(':');
      
      final startMinutes = int.parse(startParts[0]) * 60 + int.parse(startParts[1]);
      var endMinutes = int.parse(endParts[0]) * 60 + int.parse(endParts[1]);
      
      if (endMinutes < startMinutes) {
        // Melintasi tengah malam
        endMinutes += 24 * 60;
      }
      
      final durationMinutes = endMinutes - startMinutes;
      if (durationMinutes <= 0) {
        _showSnack('Jam selesai tidak boleh sama dengan jam mulai', Colors.redAccent);
        return;
      }
      if (durationMinutes > 120) {
        _showSnack('Durasi lembur tidak boleh melebihi batas maksimal 2 jam (120 menit)', Colors.redAccent);
        return;
      }
    } catch (e) {
      _showSnack('Format jam tidak valid', Colors.redAccent);
      return;
    }

    setState(() => _isLoading = true);
    if (widget.nip == 'GUEST') {
      _showSnack('Pengajuan lembur berhasil dikirim (Simulasi Mode Guest)', Colors.green);
      final dateStr = _dateController.text;
      final startStr = _startTimeController.text;
      final endStr = _endTimeController.text;
      final taskStr = _taskController.text;
      _dateController.clear();
      _startTimeController.clear();
      _endTimeController.clear();
      _taskController.clear();
      setState(() {
        _riwayat.insert(0, _RiwayatLembur(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          tanggal: DateFormat('dd MMM yyyy', 'id_ID').format(DateTime.parse(dateStr)),
          jam: '$startStr - $endStr',
          keterangan: taskStr,
          status: 'Pending',
        ));
        _isLoading = false;
      });
      return;
    }
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api_lembur.php'),
        body: {
          'nip': widget.nip,
          'tanggal_lembur': _dateController.text,
          'jam_mulai': _startTimeController.text,
          'jam_selesai': _endTimeController.text,
          'keterangan': _taskController.text,
        },
      ).timeout(const Duration(seconds: 10));

      final res = jsonDecode(response.body);
      if (res['status'] == 'success') {
        _showSnack('Pengajuan lembur berhasil dikirim', Colors.green);
        _dateController.clear();
        _startTimeController.clear();
        _endTimeController.clear();
        _taskController.clear();
        
        // Delay sedikit agar DB sinkron
        await Future.delayed(const Duration(milliseconds: 500));
        await _fetchRiwayat();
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

  void _showDetailDialog(_RiwayatLembur data) {
    Color statusColor;
    switch (data.status.toLowerCase()) {
      case 'disetujui': statusColor = const Color(0xFF10B981); break;
      case 'ditolak': statusColor = const Color(0xFFEF4444); break;
      default: statusColor = const Color(0xFFF59E0B);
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
                  const Text('Detail Lembur', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                ],
              ),
              const Divider(),
              const SizedBox(height: 12),
              _detailRow(Icons.calendar_month, 'Tanggal', data.tanggal),
              const SizedBox(height: 12),
              _detailRow(Icons.access_time, 'Waktu', data.jam),
              const SizedBox(height: 12),
              _detailRow(Icons.assignment_outlined, 'Pekerjaan', data.keterangan),
              const SizedBox(height: 12),
              _detailRow(Icons.stars_rounded, 'Status', data.status, color: statusColor),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (data.status.trim().toLowerCase() == 'disetujui') ...[
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        final url = '$_baseUrl/cetak_lembur.php?id=${data.id}&nip=${widget.nip}';
                        _launchUrl(url);
                      },
                      icon: const Icon(Icons.print, size: 18, color: Colors.white),
                      label: const Text('Cetak SPKL', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0062FF),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.grey.shade700,
                      backgroundColor: Colors.grey.shade100,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Tutup', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _launchUrl(String urlString) async {
    try {
      final Uri url = Uri.parse(urlString);
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        _showSnack('Gagal membuka link cetak lembur', Colors.redAccent);
      }
    } catch (e) {
      _showSnack('Eror membuka browser: $e', Colors.redAccent);
    }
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
      backgroundColor: const Color(0xFFF5F7FB),
      body: Column(
        children: [
          // Header Gradient Terintegrasi
          Container(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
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
                  const Text('Pengajuan Lembur Online',
                      style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(40),
                      border: Border.all(color: Colors.white.withOpacity(0.25)),
                    ),
                    child: Text("${widget.nama} - ${widget.nip}",
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)),
                  ),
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
                  padding: const EdgeInsets.all(24),
                  children: [
                    _buildFormCard(),
                    const SizedBox(height: 30),
                    const Text('Riwayat Lembur',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1F2937))),
                    const SizedBox(height: 16),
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
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, color: Color(0xFF1D4ED8), size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Catatan: Maksimal durasi lembur adalah 2 jam sehari.',
                    style: TextStyle(
                      color: Color(0xFF1E40AF),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildInputField('Tanggal Lembur', _dateController, icon: Icons.calendar_today, onTap: _pickDate),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildInputField('Jam Mulai', _startTimeController, icon: Icons.access_time, onTap: () => _pickTime(_startTimeController))),
              const SizedBox(width: 16),
              Expanded(child: _buildInputField('Jam Selesai', _endTimeController, icon: Icons.access_time, onTap: () => _pickTime(_endTimeController))),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Keterangan Pekerjaan', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF4B5563))),
          const SizedBox(height: 8),
          TextField(
            controller: _taskController,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'Tulis detail pekerjaan lembur...',
              filled: true,
              fillColor: const Color(0xFFF9FAFB),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              onPressed: _submitLembur,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0062FF),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              child: const Text('Kirim Pengajuan', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputField(String label, TextEditingController controller, {required IconData icon, required VoidCallback onTap}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF4B5563))),
        const SizedBox(height: 8),
        InkWell(
          onTap: onTap,
          child: IgnorePointer(
            child: TextField(
              controller: controller,
              decoration: InputDecoration(
                prefixIcon: Icon(icon, size: 18, color: const Color(0xFF0062FF)),
                filled: true,
                fillColor: const Color(0xFFF9FAFB),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRiwayatCard(_RiwayatLembur data) {
    Color statusColor;
    switch (data.status.toLowerCase()) {
      case 'disetujui': statusColor = const Color(0xFF10B981); break;
      case 'ditolak': statusColor = const Color(0xFFEF4444); break;
      default: statusColor = const Color(0xFFF59E0B);
    }

    return GestureDetector(
      onTap: () => _showDetailDialog(data),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFF3F4F6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(data.tanggal, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
                  child: Text(data.status, style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.access_time, size: 14, color: Colors.grey),
                const SizedBox(width: 4),
                Text(data.jam, style: const TextStyle(color: Colors.grey, fontSize: 12)),
              ],
            ),
            const SizedBox(height: 8),
            Text(data.keterangan, style: const TextStyle(color: Color(0xFF374151), fontSize: 13)),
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
