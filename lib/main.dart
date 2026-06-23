import 'dart:async';
import 'dart:ui' as dart_ui;
import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:geolocator/geolocator.dart';
import 'pages/cuti_page.dart';
import 'pages/lembur_page.dart';
import 'pages/riwayat_page.dart';
import 'pages/feedback_page.dart';
import 'pages/profile_page.dart';
import 'pages/camera_popup.dart';
import 'services/api_config.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Wajib untuk penggunaan DateFormat lokal (mis. MMMM yyyy 'id_ID')
  await initializeDateFormatting('id_ID', null);
  await initializeDateFormatting('en_US', null);
  // Deteksi otomatis apakah running di emulator atau device fisik
  await ApiConfig.init();
  // Set status bar transparan agar splash lebih immersive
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
        fontFamily: 'Roboto', // Gunakan font standar yang bersih
      ),
      home: const SplashScreen(),
    );
  }
}

// --- REUSABLE WIDGET: INPUT FIELD ---
class CustomTextField extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isPassword;
  final bool? isObscure;
  final VoidCallback? onToggle;
  final TextEditingController? controller;

  const CustomTextField({
    super.key,
    required this.label,
    required this.icon,
    this.isPassword = false,
    this.isObscure,
    this.onToggle,
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: isObscure ?? false,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFF0062FF)),
        suffixIcon: isPassword
            ? IconButton(
                icon: Icon(
                  isObscure! ? Icons.visibility : Icons.visibility_off,
                ),
                onPressed: onToggle,
              )
            : null,
        filled: true,
        fillColor: Colors.grey[100],
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF0062FF), width: 1),
        ),
      ),
    );
  }
}

// --- 1. SPLASH SCREEN (PREMIUM ANIMATED) ---
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _logoController;
  late AnimationController _textController;
  late AnimationController _dotController;

  late Animation<double> _logoFade;
  late Animation<double> _logoScale;
  late Animation<double> _textFade;
  late Animation<Offset> _textSlide;

  @override
  void initState() {
    super.initState();

    // Animasi Logo: fade + scale dari kecil ke besar
    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _logoFade = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _logoController, curve: Curves.easeOut));
    _logoScale = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.elasticOut),
    );

    // Animasi Teks: slide dari bawah + fade
    _textController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _textFade = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _textController, curve: Curves.easeIn));
    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.4),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _textController, curve: Curves.easeOut));

    // Animasi dot loading (repeat)
    _dotController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    // Jalankan animasi secara berurutan
    _logoController.forward().then((_) {
      _textController.forward();
    });

    // Navigasi ke LoginPage setelah 3.5 detik
    Timer(const Duration(milliseconds: 3500), () {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          PageRouteBuilder(
            transitionDuration: const Duration(milliseconds: 600),
            pageBuilder: (_, __, ___) => const LoginPage(),
            transitionsBuilder: (_, anim, __, child) =>
                FadeTransition(opacity: anim, child: child),
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _logoController.dispose();
    _textController.dispose();
    _dotController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0062FF),
              Color(0xFF00C3FF),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 2),

              // --- LOGO dengan animasi ---
              ScaleTransition(
                scale: _logoScale,
                child: FadeTransition(
                  opacity: _logoFade,
                  child: Container(
                    width: 160,
                    height: 160,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 30,
                          spreadRadius: 5,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Image.asset(
                        'assets/logo.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 40),

              // --- Nama & Tagline dengan animasi slide ---
              FadeTransition(
                opacity: _textFade,
                child: SlideTransition(
                  position: _textSlide,
                  child: Column(
                    children: [
                      const Text(
                        'PT. Air Minum Bandarmasih',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: 2,
                        width: 60,
                        decoration: BoxDecoration(
                          color: Colors.white54,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Sistem Presensi Mobile',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const Spacer(flex: 3),

              // --- Loading Dots Animasi ---
              Padding(
                padding: const EdgeInsets.only(bottom: 50),
                child: AnimatedBuilder(
                  animation: _dotController,
                  builder: (_, __) {
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(3, (i) {
                        // Setiap dot punya delay berbeda agar bergelombang
                        final delay = i * 0.3;
                        final rawVal = (_dotController.value - delay) % 1.0;
                        final size = (rawVal < 0.5)
                            ? 8.0 + rawVal * 12
                            : 8.0 + (1.0 - rawVal) * 12;
                        final opacity = (rawVal < 0.5)
                            ? 0.4 + rawVal * 1.2
                            : 1.0 - (rawVal - 0.5) * 1.2;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: Container(
                            width: size.clamp(8.0, 14.0),
                            height: size.clamp(8.0, 14.0),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(
                                opacity.clamp(0.4, 1.0),
                              ),
                              shape: BoxShape.circle,
                            ),
                          ),
                        );
                      }),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- 2. HALAMAN LOGIN ---
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _isObscure = true;
  bool _isLoading = false;
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  Future<void> _login() async {
    setState(() {
      _isLoading = true;
    });

    final String username = _usernameController.text;
    final String password = _passwordController.text;

    try {
      // PERHATIAN: Sesuaikan URL ini dengan nama file PHP Anda
      // Menggunakan ApiConfig untuk base URL
      final url = Uri.parse('${ApiConfig.apiUrl}/api_login.php');

      final response = await http.post(
        url,
        body: {
          'nip': username, // Diubah menjadi 'nip' agar sesuai dengan PHP Anda
          'password': password,
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        // Menerima response JSON dari PHP
        final data = jsonDecode(response.body);

        // Asumsi format JSON PHP: {"status": "success", "message": "Login berhasil"}
        if (data['status'] == 'success') {
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => DashboardPage(
                  userData:
                      data['data'] ?? {}, // Kirim data pegawai ke Dashboard
                ),
              ),
            );
          }
        } else {
          // Jika status bukan success (misal username/password salah)
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(data['message'] ?? 'Login gagal')),
            );
          }
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Error Server (${response.statusCode}):\n${response.body.length > 100 ? response.body.substring(0, 100) + '...' : response.body}',
              ),
              duration: const Duration(seconds: 5),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error jaringan: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              const SizedBox(height: 40),
              Hero(
                tag: 'logo',
                child: Image.asset('assets/logo.png', height: 100),
              ),
              const SizedBox(height: 24),
              const Text(
                "Selamat Datang",
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                "Silakan login untuk mulai presensi",
                style: TextStyle(color: Colors.grey, fontSize: 14),
              ),
              const SizedBox(height: 32),
              CustomTextField(
                label: "NIK / Username",
                icon: Icons.badge_outlined,
                controller: _usernameController,
              ),
              const SizedBox(height: 16),
              CustomTextField(
                label: "Password",
                icon: Icons.lock_outline,
                isPassword: true,
                isObscure: _isObscure,
                controller: _passwordController,
                onToggle: () => setState(() => _isObscure = !_isObscure),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const DashboardPage(
                          userData: {
                            'nama_lengkap': 'Guest',
                            'jabatan': 'Tamu',
                          },
                        ),
                      ),
                    );
                  },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    "Lupa Password?",
                    style: TextStyle(
                      color: Color(0xFF0062FF),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0062FF),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 2,
                  ),
                  onPressed: _isLoading ? null : _login,
                  child: _isLoading
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          "MASUK",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    "Belum punya akun? ",
                    style: TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                  GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const RegisterPage(),
                        ),
                      );
                    },
                    child: const Text(
                      "Daftar Sekarang",
                      style: TextStyle(
                        color: Color(0xFF0062FF),
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

// --- HALAMAN DAFTAR (REGISTER) ---
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  bool _isObscure = true;
  final _nikController = TextEditingController();
  final _namaController = TextEditingController();
  final _jabatanController = TextEditingController();
  final _passwordController = TextEditingController();

  List<dynamic> _divisions = [];
  String? _selectedDivisionId;
  bool _isLoadingDivisions = true;
  bool _isRegistering = false;

  @override
  void initState() {
    super.initState();
    _fetchDivisi();
  }

  @override
  void dispose() {
    _nikController.dispose();
    _namaController.dispose();
    _jabatanController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _fetchDivisi() async {
    try {
      final url = Uri.parse('${ApiConfig.apiUrl}/api_get_divisi.php');
      final response = await http.get(url).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final resData = jsonDecode(response.body);
        if (resData['status'] == 'success') {
          setState(() {
            _divisions = resData['data'];
            _isLoadingDivisions = false;
          });
        } else {
          setState(() {
            _isLoadingDivisions = false;
          });
        }
      } else {
        setState(() {
          _isLoadingDivisions = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetch divisi: $e");
      setState(() {
        _isLoadingDivisions = false;
      });
    }
  }

  Future<void> _prosesRegister() async {
    final nip = _nikController.text.trim();
    final nama = _namaController.text.trim();
    final jabatan = _jabatanController.text.trim();
    final password = _passwordController.text.trim();
    final idDivisi = _selectedDivisionId;

    if (nip.isEmpty || nama.isEmpty || jabatan.isEmpty || password.isEmpty || idDivisi == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Harap lengkapi semua data, termasuk divisi!"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isRegistering = true;
    });

    try {
      final url = Uri.parse('${ApiConfig.apiUrl}/api_register.php');
      final response = await http.post(url, body: {
        'nip': nip,
        'nama': nama,
        'jabatan': jabatan,
        'id_divisi': idDivisi,
        'password': password,
      }).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final resData = jsonDecode(response.body);
        if (resData['status'] == 'success') {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(resData['message'] ?? "Registrasi Berhasil!"),
                backgroundColor: Colors.green,
              ),
            );
            Navigator.pop(context); // Balik ke halaman Login
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(resData['message'] ?? "Registrasi Gagal!"),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Terjadi kesalahan server. Coba lagi."),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Gagal terhubung ke server: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isRegistering = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF0062FF)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Column(
            children: [
              Hero(
                tag: 'logo',
                child: Image.asset('assets/logo.png', height: 80),
              ),
              const SizedBox(height: 16),
              const Text(
                "Daftar Akun Baru",
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                "Lengkapi data diri sesuai data kepegawaian",
                style: TextStyle(color: Colors.grey, fontSize: 14),
              ),
              const SizedBox(height: 32),

              // Input fields
              CustomTextField(
                label: "NIK",
                icon: Icons.badge_outlined,
                controller: _nikController,
              ),
              const SizedBox(height: 16),

              CustomTextField(
                label: "Nama Lengkap",
                icon: Icons.person_outline,
                controller: _namaController,
              ),
              const SizedBox(height: 16),

              CustomTextField(
                label: "Jabatan",
                icon: Icons.work_outline,
                controller: _jabatanController,
              ),
              const SizedBox(height: 16),

              // Dropdown Divisi / Bagian
              DropdownButtonFormField<String>(
                value: _selectedDivisionId,
                hint: Text(_isLoadingDivisions ? "Memuat divisi..." : "Pilih Divisi / Bagian"),
                decoration: InputDecoration(
                  labelText: "Divisi / Bagian",
                  prefixIcon: const Icon(Icons.business, color: Color(0xFF0062FF)),
                  filled: true,
                  fillColor: Colors.grey[100],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFF0062FF), width: 1),
                  ),
                ),
                icon: _isLoadingDivisions 
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0062FF)),
                    )
                  : const Icon(Icons.arrow_drop_down, color: Color(0xFF0062FF)),
                dropdownColor: Colors.white,
                style: const TextStyle(color: Colors.black87, fontSize: 16),
                items: _isLoadingDivisions
                  ? []
                  : _divisions.map<DropdownMenuItem<String>>((division) {
                      return DropdownMenuItem<String>(
                        value: division['id_divisi'].toString(),
                        child: Text(
                          division['nama_divisi'] ?? '',
                          style: const TextStyle(color: Colors.black87, fontSize: 16),
                        ),
                      );
                    }).toList(),
                onChanged: _isLoadingDivisions
                  ? null
                  : (String? newValue) {
                      setState(() {
                        _selectedDivisionId = newValue;
                      });
                    },
              ),
              const SizedBox(height: 16),

              CustomTextField(
                label: "Password",
                icon: Icons.lock_outline,
                isPassword: true,
                isObscure: _isObscure,
                controller: _passwordController,
                onToggle: () => setState(() => _isObscure = !_isObscure),
              ),

              const SizedBox(height: 24),

              // Tombol Daftar
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0062FF),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 2,
                  ),
                  onPressed: _isRegistering ? null : _prosesRegister,
                  child: _isRegistering
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          "DAFTAR SEKARANG",
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                ),
              ),

              const SizedBox(height: 12),

              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    "Sudah punya akun? ",
                    style: TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: const Text(
                      "Login di Sini",
                      style: TextStyle(
                        color: Color(0xFF0062FF),
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

// --- MODEL LOKASI KANTOR ---
class OfficeLocation {
  final int id;
  final String namaLokasi;
  final double latitude;
  final double longitude;
  final double radius;
  final bool isPrimary;

  OfficeLocation({
    required this.id,
    required this.namaLokasi,
    required this.latitude,
    required this.longitude,
    required this.radius,
    required this.isPrimary,
  });

  factory OfficeLocation.fromJson(Map<String, dynamic> json) {
    return OfficeLocation(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      namaLokasi: json['nama_lokasi'] ?? '',
      latitude: json['latitude'] is double ? json['latitude'] : double.parse(json['latitude'].toString()),
      longitude: json['longitude'] is double ? json['longitude'] : double.parse(json['longitude'].toString()),
      radius: json['radius'] is double ? json['radius'] : double.parse(json['radius'].toString()),
      isPrimary: json['is_primary'] ?? false,
    );
  }
}

// --- HALAMAN UTAMA (DASHBOARD) ---
class DashboardPage extends StatefulWidget {
  final Map<String, dynamic>
  userData; // Tambahkan variabel untuk menampung data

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

  // Variabel Absensi Hari Ini
  String _jamMasuk = "--:--";
  String _jamKeluar = "--:--";
  bool _sudahAbsenPulang = false;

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
  bool _loadingNotif = false;

  // Helper Perhitungan Haversine
  double _calculateHaversineDistance(double lat1, double lon1, double lat2, double lon2) {
    const double r = 6371000; // Radius bumi dalam meter
    double dLat = _degToRad(lat2 - lat1);
    double dLon = _degToRad(lon2 - lon1);
    double a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) * math.cos(_degToRad(lat2)) *
        math.sin(dLon / 2) * math.sin(dLon / 2);
    double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  double _degToRad(double deg) {
    return deg * (math.pi / 180.0);
  }

  Set<Marker> _buildMapMarkers() {
    Set<Marker> markers = {};
    for (var office in _officeLocations) {
      markers.add(
        Marker(
          markerId: MarkerId('lokasi_kantor_${office.id}'),
          position: LatLng(office.latitude, office.longitude),
          icon: _officeIcon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          infoWindow: InfoWindow(
            title: office.namaLokasi,
            snippet: office.isPrimary ? 'Kantor Utama (Default)' : 'Kantor Cabang',
          ),
        ),
      );
    }
    
    if (_userPosition != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('lokasi_user'),
          position: LatLng(
            _userPosition!.latitude,
            _userPosition!.longitude,
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueBlue,
          ),
          infoWindow: const InfoWindow(
            title: 'Lokasi Anda Saat Ini',
          ),
        ),
      );
    }
    
    return markers;
  }

  Set<Circle> _buildMapCircles() {
    Set<Circle> circles = {};
    for (var office in _officeLocations) {
      // Highlight kantor terdekat yang aktif saat ini dengan warna biru, kantor lainnya abu-abu
      bool isActive = _lokasiKantor != null && 
                       _lokasiKantor!.latitude == office.latitude && 
                       _lokasiKantor!.longitude == office.longitude;
      
      circles.add(
        Circle(
          circleId: CircleId('radius_kantor_${office.id}'),
          center: LatLng(office.latitude, office.longitude),
          radius: office.radius,
          fillColor: isActive
              ? const Color(0xFF0062FF).withOpacity(0.2)
              : Colors.grey.withOpacity(0.15),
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
          content: Text("Gagal mendapatkan koordinat lokasi. Coba refresh GPS Anda."),
        ),
      );
      return;
    }
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => CameraPopup(
        nip: widget.userData['nip'],
        latitude: _userPosition!.latitude,
        longitude: _userPosition!.longitude,
        jarakMeter: diluarRadius ? _jarakDariBatas : _jarakUser,
        diluarRadius: diluarRadius,
      ),
    ).then((_) {
      // Refresh jam absen setelah dialog kamera ditutup
      _fetchAbsenHariIni();
    });
  }

  void _lanjutkanAbsen({bool diluarRadius = false}) {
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
              Icon(
                Icons.check_circle,
                color: Colors.green,
                size: 28,
              ),
              SizedBox(width: 10),
              Text(
                "Absensi Selesai",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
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

    // Cek jika absen pulang awal (Early Out)
    bool isAbsenPulang = _jamMasuk != "--:--" && !_sudahAbsenPulang;
    if (isAbsenPulang) {
      final now = DateTime.now();
      final weekday = now.weekday;
      bool isEarly = false;
      String requiredTime = "";

      if (weekday >= 1 && weekday <= 4) {
        // Batas jam pulang 16:30 - peringatan muncul jika sebelum jam 16:30
        final batasPulang = DateTime(now.year, now.month, now.day, 16, 30);
        if (now.isBefore(batasPulang)) {
          isEarly = true;
          requiredTime = "16:30";
        }
      } else if (weekday == 5) {
        // Batas jam pulang Jumat 11:00 - peringatan muncul jika sebelum jam 11:00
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
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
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
                  Navigator.pop(context); // Tutup warning dialog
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
  void initState() {
    super.initState();
    namaUser = widget.userData['nama_lengkap'] ?? "Nama Tidak Diketahui";
    jabatan = widget.userData['jabatan'] ?? "Jabatan Tidak Diketahui";

    // Cek kelengkapan profil segera saat halaman dimuat
    _cekKelengkapanProfil();

    // Menunda inisialisasi berat untuk mencegah lag/stuck (ANR) saat transisi halaman login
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
      if (nip.isEmpty) return;
      final url = Uri.parse('${ApiConfig.apiUrl}/api_notifikasi.php?nip=$nip');
      final response = await http.get(url).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final resData = jsonDecode(response.body);
        if (resData['status'] == 'success' && mounted) {
          setState(() {
            _cutiPending   = resData['cuti_pending'] ?? 0;
            _lemburPending = resData['lembur_pending'] ?? 0;
            _cutiDiproses  = List<Map<String, dynamic>>.from(resData['cuti_diproses'] ?? []);
            _lemburDiproses = List<Map<String, dynamic>>.from(resData['lembur_diproses'] ?? []);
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
        val == null || val.toString().trim().isEmpty || val.toString().trim() == '-';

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
                  Colors.white.withOpacity(0.18),
                  Colors.white.withOpacity(0.06),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.2),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: iconColor.withOpacity(0.3),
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
                        style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12),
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
      if (nip.isEmpty) return;
      final url = Uri.parse(
        '${ApiConfig.apiUrl}/api_absen_hari_ini.php?nip=$nip',
      );
      final response = await http.get(url).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final resData = jsonDecode(response.body);
        if (resData['status'] == 'success') {
          final data = resData['data'];
          if (mounted) {
            setState(() {
              _jamMasuk = data['jam_masuk'] != null
                  ? data['jam_masuk'].substring(0, 5)
                  : "--:--";
              _jamKeluar = data['jam_keluar'] != null
                  ? data['jam_keluar'].substring(0, 5)
                  : "--:--";
              _sudahAbsenPulang = data['jam_keluar'] != null;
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

    // Background circle
    final Paint paint = Paint()..color = const Color(0xFF0062FF);
    canvas.drawCircle(const Offset(size / 2, size / 2), size / 2, paint);

    // Draw Icon (Building)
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
          _officeIcon = BitmapDescriptor.fromBytes(
            byteData.buffer.asUint8List(),
          );
        });
      }
    }
  }

  Future<void> _fetchLokasiDanJarak() async {
    try {
      // 1. Ambil data lokasi dari API PHP berdasarkan NIP pegawai
      final nip = widget.userData['nip'] ?? '';
      final url = Uri.parse(
        '${ApiConfig.apiUrl}/api_get_lokasi.php?nip=$nip',
      );
      final response = await http.get(url).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final resData = jsonDecode(response.body);
        if (resData['status'] == 'success') {
          final List<dynamic> rawList = resData['data'];
          _officeLocations = rawList.map((item) => OfficeLocation.fromJson(item)).toList();
        } else {
          _namaLokasiKantor = "Gagal memuat lokasi";
          _officeLocations = [];
        }
      }

      // 2. Cek Izin Lokasi User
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

      // 3. Ambil Lokasi User Saat Ini (tambahkan timeout agar tidak stuck di emulator)
      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 10),
        );
      } catch (e) {
        // Jika timeout, gunakan getLastKnownPosition sebagai cadangan terakhir
        position = await Geolocator.getLastKnownPosition();
        if (position == null) rethrow;
      }

      _userPosition = position;

      // 4. Hitung Jarak Terdekat ke Seluruh Kantor (Menggunakan Logika Haversine)
      if (_officeLocations.isNotEmpty && position != null) {
        OfficeLocation? activeOffice;
        double minDistance = double.infinity;
        bool foundWithinRadius = false;

        // Simpan jarak dari user ke masing-masing kantor
        Map<int, double> distances = {};
        for (var office in _officeLocations) {
          // Gunakan logika Haversine manual
          double dist = _calculateHaversineDistance(
            position.latitude,
            position.longitude,
            office.latitude,
            office.longitude,
          );
          distances[office.id] = dist;

          // Cek jika user berada di dalam radius kantor ini
          if (dist <= office.radius) {
            // Jika ada beberapa kantor yang radiusnya mencakup posisi user, pilih yang paling dekat
            if (!foundWithinRadius || dist < minDistance) {
              activeOffice = office;
              minDistance = dist;
              foundWithinRadius = true;
            }
          }
        }

        // Jika tidak ada satu pun kantor yang radiusnya mencakup posisi user,
        // tentukan kantor terdekat secara absolut dari posisi user saat ini.
        if (!foundWithinRadius) {
          for (var office in _officeLocations) {
            double dist = distances[office.id]!;
            if (dist < minDistance) {
              activeOffice = office;
              minDistance = dist;
            }
          }
        }

        // Jika karena suatu hal activeOffice masih null, fallback ke kantor utama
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
        // Hitung jarak dari batas/tepi radius (bukan dari titik tengah)
        _jarakDariBatas = _isWithinRadius ? 0 : (_jarakUser - _radiusKantor);
      }
    } catch (e) {
      debugPrint("Error lokasi: $e");
      _namaLokasiKantor = "Gagal mendeteksi lokasi";
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingLokasi = false;
        });

        // Animasi peta ke posisi user (jika ada), jika tidak ada ke lokasi kantor terdekat
        LatLng? centerLatLng;
        if (_userPosition != null) {
          centerLatLng = LatLng(_userPosition!.latitude, _userPosition!.longitude);
        } else if (_lokasiKantor != null) {
          centerLatLng = _lokasiKantor;
        }

        if (centerLatLng != null && _mapController != null) {
          _mapController!.animateCamera(CameraUpdate.newLatLng(centerLatLng));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // 1. Header Gradient Terintegrasi (Menggantikan AppBar & Header Profil lama)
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
                          Builder(builder: (context) {
                            // Hitung total notifikasi aktif
                            final weekday = DateTime.now().weekday;
                            final isWeekend = weekday == 6 || weekday == 7;
                            final belumAbsenMasuk = !isWeekend && _jamMasuk == "--:--";
                            final belumAbsenPulang = !isWeekend && _jamMasuk != "--:--" && _jamKeluar == "--:--";
                            int totalBadge = 0;
                            if (belumAbsenMasuk) totalBadge++;
                            if (belumAbsenPulang) totalBadge++;
                            if (_isProfilTidakLengkap) totalBadge++;
                            if (_cutiPending > 0) totalBadge++;
                            if (_lemburPending > 0) totalBadge++;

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
                                    // Hitung ulang di dalam konteks ini
                                    final wd = DateTime.now().weekday;
                                    final isWknd = wd == 6 || wd == 7;
                                    final noMasuk = !isWknd && _jamMasuk == "--:--";
                                    final noPulang = !isWknd && _jamMasuk != "--:--" && _jamKeluar == "--:--";

                                    showDialog(
                                      context: context,
                                      barrierColor: Colors.black.withOpacity(0.4),
                                      builder: (context) {
                                        return Dialog(
                                          backgroundColor: Colors.transparent,
                                          elevation: 0,
                                          insetPadding: const EdgeInsets.symmetric(horizontal: 20),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(28),
                                            child: BackdropFilter(
                                              filter: dart_ui.ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                                              child: Container(
                                                constraints: BoxConstraints(
                                                  maxHeight: MediaQuery.of(context).size.height * 0.75,
                                                ),
                                                padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                                                decoration: BoxDecoration(
                                                  gradient: LinearGradient(
                                                    begin: Alignment.topLeft,
                                                    end: Alignment.bottomRight,
                                                    colors: [
                                                      const Color(0xFF1A5CFF).withOpacity(0.45),
                                                      const Color(0xFF0040C8).withOpacity(0.35),
                                                      const Color(0xFF002A8A).withOpacity(0.50),
                                                    ],
                                                    stops: const [0.0, 0.5, 1.0],
                                                  ),
                                                  borderRadius: BorderRadius.circular(28),
                                                  border: Border.all(
                                                    color: Colors.white.withOpacity(0.35),
                                                    width: 1.2,
                                                  ),
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: Colors.black.withOpacity(0.2),
                                                      blurRadius: 30,
                                                      spreadRadius: -5,
                                                      offset: const Offset(0, 10),
                                                    ),
                                                    BoxShadow(
                                                      color: const Color(0xFF0062FF).withOpacity(0.15),
                                                      blurRadius: 40,
                                                      spreadRadius: -10,
                                                    ),
                                                  ],
                                                ),
                                                child: Column(
                                                  mainAxisSize: MainAxisSize.min,
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    // Header popup
                                                    Row(
                                                      children: [
                                                        const Icon(Icons.notifications_active, color: Colors.white, size: 22),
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
                                                            child: CircularProgressIndicator(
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
                                                            Colors.white.withOpacity(0.0),
                                                            Colors.white.withOpacity(0.3),
                                                            Colors.white.withOpacity(0.0),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 8),

                                                    // Daftar notifikasi dalam ScrollView
                                                    Flexible(
                                                      child: SingleChildScrollView(
                                                        child: Column(
                                                          mainAxisSize: MainAxisSize.min,
                                                          children: [
                                                            // === Notifikasi Absensi ===
                                                            if (noMasuk)
                                                              _notifCard(
                                                                icon: Icons.login,
                                                                iconColor: Colors.orangeAccent,
                                                                bgColor: Colors.orange.withOpacity(0.2),
                                                                title: "Belum Absen Masuk",
                                                                subtitle: "Anda belum melakukan absen masuk hari ini.",
                                                              ),
                                                            if (noPulang)
                                                              _notifCard(
                                                                icon: Icons.logout,
                                                                iconColor: Colors.lightBlueAccent,
                                                                bgColor: Colors.lightBlue.withOpacity(0.2),
                                                                title: "Belum Absen Pulang",
                                                                subtitle: "Jangan lupa absen pulang sebelum meninggalkan kantor.",
                                                              ),

                                                            // === Profil Tidak Lengkap ===
                                                            if (_isProfilTidakLengkap)
                                                              _notifCard(
                                                                icon: Icons.account_circle_outlined,
                                                                iconColor: Colors.amber,
                                                                bgColor: Colors.amber.withOpacity(0.15),
                                                                title: "Profil Belum Lengkap",
                                                                subtitle: "Data belum diisi: ${_fieldKosong.join(', ')}.",
                                                                actionLabel: "Lengkapi",
                                                                onAction: () {
                                                                   Navigator.pop(context);
                                                                   Navigator.push(
                                                                     context,
                                                                     MaterialPageRoute(
                                                                       builder: (_) => ProfilePage(userData: widget.userData),
                                                                     ),
                                                                   ).then((_) {
                                                                     setState(() {
                                                                       _cekKelengkapanProfil();
                                                                     });
                                                                   });
                                                                 },
                                                              ),

                                                            // === Pengajuan Cuti Pending ===
                                                            if (_cutiPending > 0)
                                                              _notifCard(
                                                                icon: Icons.beach_access_outlined,
                                                                iconColor: Colors.greenAccent,
                                                                bgColor: Colors.green.withOpacity(0.15),
                                                                title: "Pengajuan Cuti Menunggu",
                                                                subtitle: "$_cutiPending pengajuan cuti Anda sedang menunggu persetujuan admin.",
                                                                actionLabel: "Lihat",
                                                                onAction: () {
                                                                  Navigator.pop(context);
                                                                  Navigator.push(
                                                                    context,
                                                                    MaterialPageRoute(
                                                                      builder: (_) => CutiPage(nip: widget.userData['nip'] ?? ''),
                                                                    ),
                                                                  );
                                                                },
                                                              ),

                                                            // === Pengajuan Lembur Pending ===
                                                            if (_lemburPending > 0)
                                                              _notifCard(
                                                                icon: Icons.more_time,
                                                                iconColor: Colors.purpleAccent,
                                                                bgColor: Colors.purple.withOpacity(0.15),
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

                                                            // === Cuti Diproses (7 hari terakhir) ===
                                                            ..._cutiDiproses.map((c) => _notifCard(
                                                              icon: c['status_cuti'] == 'Disetujui'
                                                                  ? Icons.check_circle_outline
                                                                  : Icons.cancel_outlined,
                                                              iconColor: c['status_cuti'] == 'Disetujui'
                                                                  ? Colors.greenAccent
                                                                  : Colors.redAccent,
                                                              bgColor: c['status_cuti'] == 'Disetujui'
                                                                  ? Colors.green.withOpacity(0.15)
                                                                  : Colors.red.withOpacity(0.15),
                                                              title: "Cuti ${c['status_cuti']}",
                                                              subtitle: "Cuti \"${c['alasan']}\" (${c['tgl_mulai']} s/d ${c['tgl_selesai']}) telah ${c['status_cuti'].toString().toLowerCase()} oleh admin.",
                                                            )),

                                                            // === Lembur Diproses (7 hari terakhir) ===
                                                            ..._lemburDiproses.map((l) => _notifCard(
                                                              icon: l['status'] == 'Disetujui'
                                                                  ? Icons.check_circle_outline
                                                                  : Icons.cancel_outlined,
                                                              iconColor: l['status'] == 'Disetujui'
                                                                  ? Colors.greenAccent
                                                                  : Colors.redAccent,
                                                              bgColor: l['status'] == 'Disetujui'
                                                                  ? Colors.green.withOpacity(0.15)
                                                                  : Colors.red.withOpacity(0.15),
                                                              title: "Lembur ${l['status']}",
                                                              subtitle: "Lembur tanggal ${l['tanggal_lembur']} (${l['jam_mulai']}-${l['jam_selesai']}) telah ${l['status'].toString().toLowerCase()} oleh admin.",
                                                            )),

                                                            // === Kosong jika tidak ada notifikasi ===
                                                            if (!noMasuk && !noPulang && !_isProfilTidakLengkap && _cutiPending == 0 && _lemburPending == 0 && _cutiDiproses.isEmpty && _lemburDiproses.isEmpty)
                                                              Padding(
                                                                padding: const EdgeInsets.symmetric(vertical: 40),
                                                                child: Center(
                                                                  child: Column(
                                                                    mainAxisAlignment: MainAxisAlignment.center,
                                                                    children: [
                                                                      Container(
                                                                        padding: const EdgeInsets.all(18),
                                                                        decoration: BoxDecoration(
                                                                          color: Colors.white.withOpacity(0.1),
                                                                          shape: BoxShape.circle,
                                                                        ),
                                                                        child: Icon(
                                                                          Icons.notifications_off_outlined,
                                                                          color: Colors.white.withOpacity(0.4),
                                                                          size: 48,
                                                                        ),
                                                                      ),
                                                                      const SizedBox(height: 16),
                                                                      const Text(
                                                                        "Tidak Ada Notifikasi",
                                                                        style: TextStyle(
                                                                          color: Colors.white,
                                                                          fontSize: 16,
                                                                          fontWeight: FontWeight.w600,
                                                                        ),
                                                                      ),
                                                                      const SizedBox(height: 6),
                                                                      Text(
                                                                        "Semua aktivitas Anda sudah up-to-date.",
                                                                        style: TextStyle(
                                                                          color: Colors.white.withOpacity(0.45),
                                                                          fontSize: 13,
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

                                                    const SizedBox(height: 14),
                                                    // Tombol tutup (Liquid Glass Style)
                                                    ClipRRect(
                                                      borderRadius: BorderRadius.circular(14),
                                                      child: BackdropFilter(
                                                        filter: dart_ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                                                        child: SizedBox(
                                                          width: double.infinity,
                                                          child: ElevatedButton(
                                                            style: ElevatedButton.styleFrom(
                                                              backgroundColor: Colors.white.withOpacity(0.15),
                                                              foregroundColor: Colors.white,
                                                              elevation: 0,
                                                              shape: RoundedRectangleBorder(
                                                                borderRadius: BorderRadius.circular(14),
                                                                side: BorderSide(
                                                                  color: Colors.white.withOpacity(0.25),
                                                                  width: 1,
                                                                ),
                                                              ),
                                                              padding: const EdgeInsets.symmetric(vertical: 12),
                                                            ),
                                                            onPressed: () => Navigator.pop(context),
                                                            child: const Text("Tutup", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                                          ),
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
                                // Badge jumlah notifikasi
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
                                      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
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
                          }),
                          IconButton(
                            icon: const Icon(Icons.logout, color: Colors.white),
                            onPressed: () => Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(builder: (context) => const LoginPage()),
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
                        backgroundImage: (widget.userData['foto'] != null && widget.userData['foto'].toString().trim().isNotEmpty)
                            ? NetworkImage('${ApiConfig.baseUrl}/uploads/profil/${widget.userData['foto']}')
                            : null,
                        child: (widget.userData['foto'] == null || widget.userData['foto'].toString().trim().isEmpty)
                            ? const Icon(Icons.person, size: 36, color: Colors.white)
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
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.schedule, size: 14, color: Colors.white),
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
                              builder: (context) => ProfilePage(userData: widget.userData),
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
                      height: 320, // Diperbesar lagi sesuai permintaan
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
                                      target: _lokasiKantor ?? const LatLng(0, 0),
                                      zoom: 16,
                                    ),
                                    markers: _buildMapMarkers(),
                                    circles: _buildMapCircles(),
                                    scrollGesturesEnabled: true,
                                    zoomGesturesEnabled: true,
                                    myLocationButtonEnabled: true,
                                    myLocationEnabled: true,
                                    padding: const EdgeInsets.only(top: 8, right: 8, bottom: 50),
                                  ),
                            // Label Alamat & Jarak Floating (Diletakkan di bagian bawah peta)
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
                                    color: Colors.white.withOpacity(0.95),
                                    borderRadius: BorderRadius.circular(8),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.1),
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
                                          crossAxisAlignment: CrossAxisAlignment.start,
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
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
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

                  // 2c. Grid Menu Fitur
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: GridView.count(
                      crossAxisCount: 4,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        _buildMenuItem(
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
                        _buildMenuItem(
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
                        _buildMenuItem(
                          Icons.history,
                          "Riwayat",
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    RiwayatPage(nip: widget.userData['nip'] ?? ''),
                              ),
                            );
                          },
                        ),
                        _buildMenuItem(
                          Icons.feedback_outlined,
                          "Feedback",
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    FeedbackPage(nip: widget.userData['nip'] ?? ''),
                              ),
                            );
                          },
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
                  color: Colors.black.withOpacity(0.05),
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
                  // Cek jika hari ini adalah libur akhir pekan (Sabtu atau Minggu)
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
                            Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 28),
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
                          "Anda berada di luar radius absen kantor.\n\nJarak dari batas radius: ${_jarakDariBatas.toStringAsFixed(1)} meter\n(Jarak dari kantor: ${_jarakUser.toStringAsFixed(1)} m, Radius: ${_radiusKantor.toInt()} m)\n\nAnda tetap dapat melanjutkan absen, namun status Anda akan dicatat sebagai 'Diluar Radius' dan email peringatan akan dikirimkan ke email Anda (${widget.userData['email'] ?? '-'}). Apakah Anda yakin ingin melanjutkan?",
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text("Batal", style: TextStyle(color: Colors.grey)),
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
                              Navigator.pop(context); // Tutup warning dialog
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

  // --- Widget Helper (Tetap Sama) ---
  Widget _buildCompactInfoCard(
    String label,
    String time,
    IconData icon,
    Color color,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 5),
            Text(
              label,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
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
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF0062FF).withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: const Color(0xFF0062FF)),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
