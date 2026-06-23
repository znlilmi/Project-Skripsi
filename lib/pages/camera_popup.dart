import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../services/api_config.dart';

class CameraPopup extends StatefulWidget {
  final String nip;
  final double latitude;
  final double longitude;
  final double jarakMeter;
  final bool diluarRadius; // Tambahkan parameter diluarRadius

  const CameraPopup({
    super.key,
    required this.nip,
    required this.latitude,
    required this.longitude,
    required this.jarakMeter,
    this.diluarRadius = false, // Default false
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
        // Cari kamera depan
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
        if (mounted) {
          setState(() {
            _isCameraInitialized = true;
          });
        }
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

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    // Popup mengisi hampir seluruh layar dengan padding
    final popupWidth = screenSize.width - 40; // 20 padding kiri + kanan
    final popupHeight = screenSize.height * 0.75; // 75% tinggi layar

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
              // Header
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF0062FF), Color(0xFF00C3FF)],
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Ambil Foto Selfie",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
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

              // Frame Kamera - Expanded agar mengisi sisa ruang
              Expanded(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Kamera Preview dengan aspect ratio asli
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

                    // Overlay Frame KTP (Face cutout) - ukuran relatif
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final ovalWidth = constraints.maxWidth * 0.55;
                        final ovalHeight = ovalWidth * 1.27; // Rasio oval wajah
                        return ColorFiltered(
                          colorFilter: ColorFilter.mode(
                            Colors.black.withOpacity(0.6),
                            BlendMode.srcOut,
                          ),
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Colors.transparent,
                            ),
                            child: Align(
                              alignment: Alignment.center,
                              child: Container(
                                width: ovalWidth,
                                height: ovalHeight,
                                decoration: BoxDecoration(
                                  color: Colors.black,
                                  borderRadius: BorderRadius.circular(ovalWidth / 2),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),

                    // Garis Petunjuk (Border oval) - ukuran relatif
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

                    // Teks instruksi di bawah oval
                    const Positioned(
                      bottom: 20,
                      child: Text(
                        "Posisikan wajah Anda di dalam area oval",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          shadows: [
                            Shadow(color: Colors.black54, blurRadius: 4),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Tombol Ambil Gambar
              Container(
                padding: const EdgeInsets.all(16),
                color: Colors.white,
                child: Center(
                  child: GestureDetector(
                    onTap: () async {
                      if (_isCameraInitialized && _controller != null && !_isUploading) {
                        try {
                          setState(() {
                            _isUploading = true;
                          });

                          final XFile image = await _controller!.takePicture();
                          
                          // Kirim ke API PHP
                          var request = http.MultipartRequest('POST', Uri.parse('${ApiConfig.apiUrl}/api_absen.php'));
                          request.fields['nip'] = widget.nip;
                          request.fields['latitude'] = widget.latitude.toString();
                          request.fields['longitude'] = widget.longitude.toString();
                          request.fields['jarak_meter'] = widget.jarakMeter.toString();
                          request.fields['diluar_radius'] = widget.diluarRadius ? '1' : '0';
                          request.files.add(await http.MultipartFile.fromPath('foto', image.path));
                          
                          var streamedResponse = await request.send().timeout(const Duration(seconds: 15));
                          var response = await http.Response.fromStream(streamedResponse).timeout(const Duration(seconds: 15));
                          
                          if (mounted) {
                            setState(() {
                              _isUploading = false;
                            });
                            
                            if (response.statusCode == 200) {
                              var resData = jsonDecode(response.body);
                              if (resData['status'] == 'success') {
                                Navigator.pop(context);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(resData['message']),
                                    backgroundColor: Colors.green,
                                  ),
                                );
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(resData['message']),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("Gagal terhubung ke server."),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          }
                        } catch (e) {
                          if (mounted) {
                            setState(() {
                              _isUploading = false;
                            });
                          }
                          debugPrint("Gagal mengambil/mengirim gambar: $e");
                        }
                      }
                    },
                    child: Container(
                      width: 65,
                      height: 65,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF0062FF),
                          width: 4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.camera_alt,
                          color: Color(0xFF0062FF),
                          size: 30,
                        ),
                      ),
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
