import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'dart:convert';
import '../services/api_config.dart';

class CameraPopup extends StatefulWidget {
  final String nip;
  final double latitude;
  final double longitude;
  final double jarakMeter;
  final bool diluarRadius;
  final int? idSuratTugas;
  final bool isTugasLapangan;

  const CameraPopup({
    super.key,
    required this.nip,
    required this.latitude,
    required this.longitude,
    required this.jarakMeter,
    this.diluarRadius = false,
    this.idSuratTugas,
    this.isTugasLapangan = false,
  });

  @override
  State<CameraPopup> createState() => _CameraPopupState();
}

class _CameraPopupState extends State<CameraPopup> {
  CameraController? _controller;
  List<CameraDescription>? _cameras;
  bool _isCameraInitialized = false;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras != null && _cameras!.isNotEmpty) {
        CameraDescription frontCamera = _cameras!.firstWhere(
          (camera) => camera.lensDirection == CameraLensDirection.front,
          orElse: () => _cameras!.first,
        );
        _controller = CameraController(
          frontCamera,
          ResolutionPreset.medium,
          enableAudio: false,
        );
        await _controller!.initialize();
        if (mounted) setState(() => _isCameraInitialized = true);
      }
    } catch (e) {
      debugPrint("Error inisialisasi kamera: $e");
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _submitAbsen(String filePath) async {
    setState(() => _isUploading = true);
    if (widget.nip == 'GUEST') {
      await Future.delayed(const Duration(milliseconds: 1500));
      if (mounted) {
        setState(() => _isUploading = false);
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Absensi berhasil dicatat (Simulasi Mode Guest)"),
            backgroundColor: Colors.green,
          ),
        );
      }
      return;
    }
    try {
      var request = http.MultipartRequest('POST', Uri.parse('${ApiConfig.apiUrl}/api_absen.php'));
      request.fields['nip'] = widget.nip;
      request.fields['latitude'] = widget.latitude.toString();
      request.fields['longitude'] = widget.longitude.toString();
      request.fields['jarak_meter'] = widget.jarakMeter.toString();
      request.fields['diluar_radius'] = widget.diluarRadius ? '1' : '0';
      if (widget.idSuratTugas != null && widget.idSuratTugas! > 0) {
        request.fields['id_surat_tugas'] = widget.idSuratTugas.toString();
      }
      request.files.add(await http.MultipartFile.fromPath('foto', filePath));
      var streamedResponse = await request.send().timeout(const Duration(seconds: 15));
      var response = await http.Response.fromStream(streamedResponse).timeout(const Duration(seconds: 15));
      if (mounted) {
        setState(() => _isUploading = false);
        if (response.statusCode == 200) {
          var resData = jsonDecode(response.body);
          if (resData['status'] == 'success') {
            Navigator.pop(context, true);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(resData['message']), backgroundColor: Colors.green),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(resData['message']), backgroundColor: Colors.red),
            );
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Gagal terhubung ke server."), backgroundColor: Colors.red),
          );
        }
      }
    } catch (e) {
      if (mounted) setState(() => _isUploading = false);
      debugPrint("Gagal mengirim absensi: $e");
    }
  }

  Future<void> _takeSelfie() async {
    if (!_isCameraInitialized || _controller == null || _isUploading) return;
    try {
      final XFile image = await _controller!.takePicture();
      await _submitAbsen(image.path);
    } catch (e) {
      if (mounted) setState(() => _isUploading = false);
      debugPrint("Gagal mengambil gambar: $e");
    }
  }

  Future<void> _pickFromGallery() async {
    if (_isUploading) return;
    final ImagePicker picker = ImagePicker();
    final XFile? picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked == null) return;
    await _submitAbsen(picked.path);
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final popupWidth = screenSize.width - 40;
    final popupHeight = screenSize.height * 0.75;
    final bool isTugas = widget.isTugasLapangan;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          color: Colors.white,
          width: popupWidth,
          height: popupHeight,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isTugas
                        ? [const Color(0xFF00A878), const Color(0xFF00D4AA)]
                        : [const Color(0xFF0062FF), const Color(0xFF00C3FF)],
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(isTugas ? Icons.assignment_turned_in : Icons.camera_alt, color: Colors.white, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          isTugas ? "Absen Tugas Lapangan" : "Ambil Foto Selfie",
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (_isCameraInitialized && _controller != null)
                      SizedBox.expand(
                        child: FittedBox(
                          fit: BoxFit.cover,
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox(
                            width: _controller!.value.previewSize!.height,
                            height: _controller!.value.previewSize!.width,
                            child: CameraPreview(_controller!),
                          ),
                        ),
                      )
                    else
                      const Center(child: CircularProgressIndicator()),
                    if (_isUploading)
                      Container(
                        color: Colors.black54,
                        child: const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(color: Colors.white),
                              SizedBox(height: 10),
                              Text("Mengirim Data Absensi...", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final ovalWidth = constraints.maxWidth * 0.55;
                        final ovalHeight = ovalWidth * 1.27;
                        return ColorFiltered(
                          colorFilter: ColorFilter.mode(Colors.black.withOpacity(0.6), BlendMode.srcOut),
                          child: Container(
                            decoration: const BoxDecoration(color: Colors.transparent),
                            child: Align(
                              alignment: Alignment.center,
                              child: Container(
                                width: ovalWidth,
                                height: ovalHeight,
                                decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(ovalWidth / 2)),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final ovalWidth = constraints.maxWidth * 0.55;
                        final ovalHeight = ovalWidth * 1.27;
                        return Align(
                          alignment: Alignment.center,
                          child: Container(
                            width: ovalWidth,
                            height: ovalHeight,
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.white, width: 2),
                              borderRadius: BorderRadius.circular(ovalWidth / 2),
                            ),
                          ),
                        );
                      },
                    ),
                    Positioned(
                      bottom: 20,
                      child: Text(
                        isTugas ? "Selfie atau upload foto bukti kerja" : "Posisikan wajah Anda di dalam area oval",
                        style: const TextStyle(
                          color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500,
                          shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                color: Colors.white,
                child: isTugas
                    ? Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF00A878),
                                side: const BorderSide(color: Color(0xFF00A878), width: 1.5),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              onPressed: _isUploading ? null : _pickFromGallery,
                              icon: const Icon(Icons.photo_library_outlined, size: 20),
                              label: const Text("Upload Galeri", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            ),
                          ),
                          const SizedBox(width: 14),
                          GestureDetector(
                            onTap: _isUploading ? null : _takeSelfie,
                            child: Container(
                              width: 62, height: 62,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(color: const Color(0xFF0062FF), width: 4),
                                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 4))],
                              ),
                              child: const Center(child: Icon(Icons.camera_alt, color: Color(0xFF0062FF), size: 28)),
                            ),
                          ),
                        ],
                      )
                    : Center(
                        child: GestureDetector(
                          onTap: _isUploading ? null : _takeSelfie,
                          child: Container(
                            width: 65, height: 65,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFF0062FF), width: 4),
                              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 4))],
                            ),
                            child: const Center(child: Icon(Icons.camera_alt, color: Color(0xFF0062FF), size: 30)),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
