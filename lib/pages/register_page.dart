import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../services/api_config.dart';
import '../widgets/custom_text_field.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  bool _isObscure = true;
  final _nikController = TextEditingController();
  final _namaController = TextEditingController();
  String? _selectedJabatan;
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
          if (mounted) {
            setState(() {
              _divisions = resData['data'];
              _isLoadingDivisions = false;
            });
          }
        } else {
          if (mounted) {
            setState(() {
              _isLoadingDivisions = false;
            });
          }
        }
      } else {
        if (mounted) {
          setState(() {
            _isLoadingDivisions = false;
          });
        }
      }
    } catch (e) {
      debugPrint("Error fetch divisi: $e");
      if (mounted) {
        setState(() {
          _isLoadingDivisions = false;
        });
      }
    }
  }

  Future<void> _prosesRegister() async {
    final nip = _nikController.text.trim();
    final nama = _namaController.text.trim();
    final jabatan = _selectedJabatan;
    final password = _passwordController.text.trim();
    final idDivisi = _selectedDivisionId;

    if (nip.isEmpty ||
        nama.isEmpty ||
        jabatan == null ||
        jabatan.isEmpty ||
        password.isEmpty ||
        idDivisi == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Harap lengkapi semua data, termasuk jabatan dan divisi!",
          ),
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
      final response = await http
          .post(
            url,
            body: {
              'nip': nip,
              'nama': nama,
              'jabatan': jabatan,
              'id_divisi': idDivisi,
              'password': password,
            },
          )
          .timeout(const Duration(seconds: 10));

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

              DropdownButtonFormField<String>(
                initialValue: _selectedJabatan,
                hint: const Text("Pilih Jabatan"),
                decoration: InputDecoration(
                  labelText: "Jabatan",
                  prefixIcon: const Icon(
                    Icons.work_outline,
                    color: Color(0xFF0062FF),
                  ),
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
                    borderSide: const BorderSide(
                      color: Color(0xFF0062FF),
                      width: 1,
                    ),
                  ),
                ),
                icon: const Icon(
                  Icons.arrow_drop_down,
                  color: Color(0xFF0062FF),
                ),
                dropdownColor: Colors.white,
                style: const TextStyle(color: Colors.black87, fontSize: 16),
                items:
                    [
                      'Direktur',
                      'Manager',
                      'Supervisor',
                      'Staff',
                      'Operator',
                    ].map<DropdownMenuItem<String>>((String value) {
                      return DropdownMenuItem<String>(
                        value: value,
                        child: Text(
                          value,
                          style: const TextStyle(
                            color: Colors.black87,
                            fontSize: 16,
                          ),
                        ),
                      );
                    }).toList(),
                onChanged: (String? newValue) {
                  setState(() {
                    _selectedJabatan = newValue;
                  });
                },
              ),
              const SizedBox(height: 16),

              // Dropdown Divisi / Bagian
              DropdownButtonFormField<String>(
                initialValue: _selectedDivisionId,
                hint: Text(
                  _isLoadingDivisions
                      ? "Memuat divisi..."
                      : "Pilih Divisi / Bagian",
                ),
                decoration: InputDecoration(
                  labelText: "Divisi / Bagian",
                  prefixIcon: const Icon(
                    Icons.business,
                    color: Color(0xFF0062FF),
                  ),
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
                    borderSide: const BorderSide(
                      color: Color(0xFF0062FF),
                      width: 1,
                    ),
                  ),
                ),
                icon: _isLoadingDivisions
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF0062FF),
                        ),
                      )
                    : const Icon(
                        Icons.arrow_drop_down,
                        color: Color(0xFF0062FF),
                      ),
                dropdownColor: Colors.white,
                style: const TextStyle(color: Colors.black87, fontSize: 16),
                items: _isLoadingDivisions
                    ? []
                    : _divisions.map<DropdownMenuItem<String>>((division) {
                        return DropdownMenuItem<String>(
                          value: division['id_divisi'].toString(),
                          child: Text(
                            division['nama_divisi'] ?? '',
                            style: const TextStyle(
                              color: Colors.black87,
                              fontSize: 16,
                            ),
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
