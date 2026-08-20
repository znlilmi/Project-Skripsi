import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../services/api_config.dart';
import '../services/notification_service.dart';

class FeedbackPage extends StatefulWidget {
  final String nip;
  const FeedbackPage({super.key, required this.nip});

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _RiwayatFeedback {
  final String id;
  final String kategori;
  final String pesan;
  final String tanggal;
  final String status;

  _RiwayatFeedback({
    required this.id,
    required this.kategori,
    required this.pesan,
    required this.tanggal,
    required this.status,
  });
}

class _FeedbackPageState extends State<FeedbackPage> {
  final TextEditingController _pesanController = TextEditingController();

  String? _selectedKategori;
  final List<String> _kategoriList = [
    'Saran Sistem Kerja',
    'Keluhan Fasilitas',
    'Kesejahteraan / SDM',
    'Lingkungan Kerja',
    'Lain-lain',
  ];

  List<_RiwayatFeedback> _riwayat = [];
  bool _isLoading = true;
  Timer? _pollingTimer;
  final Map<String, String> _knownStatusMap = {};
  bool _isFirstLoad = true;

  final String _baseUrl = ApiConfig.apiUrl;

  @override
  void initState() {
    super.initState();
    _fetchData();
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
          _riwayat = [
            _RiwayatFeedback(
              id: 'g1',
              kategori: 'Saran Sistem Kerja',
              pesan: 'Sistem absensi ini sangat memudahkan karyawan.',
              tanggal: '10 Jul 2026',
              status: 'Dibaca',
            ),
            _RiwayatFeedback(
              id: 'g2',
              kategori: 'Keluhan Fasilitas',
              pesan: 'AC ruangan IT 2 kurang dingin.',
              tanggal: '12 Jul 2026',
              status: 'Terkirim',
            ),
          ];
          _isLoading = false;
        });
      }
      return;
    }
    try {
      final response = await http
          .get(Uri.parse('$_baseUrl/api_feedback.php?nip=${widget.nip}'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          final List rawRiwayat = data['data'];

          // Deteksi perubahan status untuk notifikasi
          for (var item in rawRiwayat) {
            final String itemKey = (item['id_feedback'] ?? item['id'] ?? "${item['kategori']}_${item['tgl_feedback']}").toString();
            final String currentStatus = item['status'].toString();

            if (!_isFirstLoad && _knownStatusMap.containsKey(itemKey)) {
              final String oldStatus = _knownStatusMap[itemKey]!;
              if (oldStatus.toLowerCase() != currentStatus.toLowerCase()) {
                final String katName = item['kategori'] ?? 'Aspirasi';
                final notifId = DateTime.now().millisecondsSinceEpoch % 100000;
                
                if (currentStatus.toLowerCase() == 'dibaca') {
                  NotificationService.showNotification(
                    id: notifId,
                    title: "Feedback Dibaca Admin 📩",
                    body: "Feedback Anda mengenai '$katName' telah dibaca/ditanggapi oleh Admin.",
                  );
                } else {
                  NotificationService.showNotification(
                    id: notifId,
                    title: "Status Feedback Diperbarui ℹ️",
                    body: "Status feedback '$katName' Anda telah diubah menjadi $currentStatus.",
                  );
                }
              }
            }
            _knownStatusMap[itemKey] = currentStatus;
          }
          _isFirstLoad = false;

          if (mounted) {
            setState(() {
              _riwayat = rawRiwayat.map((e) {
                final tgl = DateFormat(
                  'dd MMM yyyy',
                  'id_ID',
                ).format(DateTime.parse(e['tgl_feedback']));
                return _RiwayatFeedback(
                  id: (e['id_feedback'] ?? e['id'] ?? '').toString(),
                  kategori: e['kategori'],
                  pesan: e['pesan'],
                  tanggal: tgl,
                  status: e['status'].toString(),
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
    _pesanController.dispose();
    super.dispose();
  }

  Future<void> _submitFeedback() async {
    if (_selectedKategori == null || _pesanController.text.isEmpty) {
      _showSnack('Lengkapi semua kolom terlebih dahulu', Colors.redAccent);
      return;
    }

    setState(() => _isLoading = true);
    if (widget.nip == 'GUEST') {
      _showSnack(
        'Feedback berhasil dikirim (Simulasi Mode Guest)',
        Colors.green,
      );
      final kat = _selectedKategori!;
      final psn = _pesanController.text;
      setState(() {
        _selectedKategori = null;
        _pesanController.clear();
        _riwayat.insert(
          0,
          _RiwayatFeedback(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            kategori: kat,
            pesan: psn,
            tanggal: DateFormat('dd MMM yyyy', 'id_ID').format(DateTime.now()),
            status: 'Terkirim',
          ),
        );
        _isLoading = false;
      });
      return;
    }
    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/api_feedback.php'),
            body: {
              'nip': widget.nip,
              'kategori': _selectedKategori!,
              'pesan': _pesanController.text,
            },
          )
          .timeout(const Duration(seconds: 10));

      final res = jsonDecode(response.body);
      if (res['status'] == 'success') {
        _showSnack('Feedback berhasil dikirim', Colors.green);
        setState(() {
          _selectedKategori = null;
          _pesanController.clear();
        });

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
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: color));
  }

  void _showDetailDialog(_RiwayatFeedback data) {
    Color statusColor;
    String statusText = data.status;
    switch (data.status.toLowerCase()) {
      case 'dibaca':
        statusColor = const Color(0xFF16A34A);
        break;
      case 'ditolak':
        statusColor = const Color(0xFFDC2626);
        break;
      default:
        statusColor = const Color(0xFFD97706);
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
                  const Text(
                    'Detail Feedback',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 12),
              _detailRow(Icons.category, 'Kategori', data.kategori),
              const SizedBox(height: 12),
              _detailRow(Icons.calendar_today, 'Tanggal', data.tanggal),
              const SizedBox(height: 12),
              _detailRow(Icons.message, 'Pesan', data.pesan),
              const SizedBox(height: 12),
              _detailRow(
                Icons.stars_rounded,
                'Status',
                statusText,
                color: statusColor,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0062FF),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Tutup',
                    style: TextStyle(color: Colors.white),
                  ),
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
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade500,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: color ?? Colors.black,
                ),
              ),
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
                  const SizedBox(height: 12),
                  const Text(
                    'Kirim Feedback',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Sampaikan aspirasi atau keluhan Anda',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),

          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : ScrollConfiguration(
                    behavior: const ScrollBehavior().copyWith(
                      overscroll: false,
                    ),
                    child: ListView(
                      physics: const ClampingScrollPhysics(),
                      padding: const EdgeInsets.all(20),
                      children: [
                        _buildFormCard(),
                        const SizedBox(height: 24),
                        const Text(
                          'Riwayat Feedback',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF111827),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_riwayat.isEmpty)
                          const Padding(
                            padding: EdgeInsets.only(top: 20),
                            child: Center(
                              child: Text('Belum ada riwayat feedback'),
                            ),
                          )
                        else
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
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Kategori',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF374151),
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _selectedKategori,
            decoration: InputDecoration(
              hintText: 'Pilih Kategori',
              prefixIcon: const Icon(Icons.category, size: 18),
              filled: true,
              fillColor: const Color(0xFFF9FAFB),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
            items: _kategoriList.map((String value) {
              return DropdownMenuItem<String>(value: value, child: Text(value));
            }).toList(),
            onChanged: (newValue) {
              setState(() {
                _selectedKategori = newValue;
              });
            },
          ),
          const SizedBox(height: 16),
          const Text(
            'Pesan',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF374151),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _pesanController,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: 'Tuliskan pesan, aspirasi, atau keluhan Anda...',
              filled: true,
              fillColor: const Color(0xFFF9FAFB),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _submitFeedback,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0062FF),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              child: const Text(
                'Kirim Feedback',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRiwayatCard(_RiwayatFeedback data) {
    Color statusColor;
    String statusText = data.status;
    IconData statusIcon;

    switch (data.status.toLowerCase()) {
      case 'dibaca':
        statusColor = const Color(0xFF16A34A);
        statusIcon = Icons.check_circle;
        break;
      case 'ditolak':
        statusColor = const Color(0xFFDC2626);
        statusIcon = Icons.cancel;
        break;
      default:
        statusColor = const Color(0xFFD97706);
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
                  Row(
                    children: [
                      const Icon(Icons.category, size: 14, color: Colors.grey),
                      const SizedBox(width: 4),
                      Text(
                        data.kategori,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    data.pesan,
                    style: const TextStyle(
                      color: Color(0xFF6B7280),
                      fontSize: 13,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    data.tanggal,
                    style: const TextStyle(color: Colors.grey, fontSize: 11),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Icon(statusIcon, size: 14, color: statusColor),
                  const SizedBox(width: 4),
                  Text(
                    statusText,
                    style: TextStyle(
                      color: statusColor,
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
    );
  }
}
