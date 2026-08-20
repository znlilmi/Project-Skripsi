import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_config.dart';

class ProfilePage extends StatefulWidget {
  final Map<String, dynamic>? userData;

  const ProfilePage({super.key, this.userData});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late String namaUser;
  late String jabatan;
  late String nip;
  late String tempatLahir;
  late String tanggalLahir;
  late String noHp;
  late String email;
  late String alamat;

  @override
  void initState() {
    super.initState();
    namaUser = widget.userData?['nama_lengkap'] ?? "Nama Tidak Diketahui";
    jabatan = widget.userData?['jabatan'] ?? "Jabatan Tidak Diketahui";
    nip = widget.userData?['nip'] ?? "Belum diatur";
    tempatLahir = widget.userData?['tempat_lahir'] ?? "Belum diatur";
    tanggalLahir = widget.userData?['tanggal_lahir'] ?? "Belum diatur";
    noHp = widget.userData?['no_hp'] ?? "Belum diatur";
    email = widget.userData?['email'] ?? "Belum diatur";
    alamat = widget.userData?['alamat'] ?? "Belum diatur";
  }

  Future<void> _pickAndUploadImage() async {
    final picker = ImagePicker();
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Pilih Foto Profil",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1F2937)),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFEFF6FF),
                  child: Icon(Icons.photo_library_outlined, color: Color(0xFF0062FF)),
                ),
                title: const Text("Pilih dari Galeri", style: TextStyle(fontWeight: FontWeight.w500)),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFEFF6FF),
                  child: Icon(Icons.camera_alt_outlined, color: Color(0xFF0062FF)),
                ),
                title: const Text("Ambil Foto (Kamera)", style: TextStyle(fontWeight: FontWeight.w500)),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
            ],
          ),
        );
      },
    );

    if (source == null) return;

    final pickedFile = await picker.pickImage(source: source, imageQuality: 70);
    if (pickedFile == null) return;

    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(color: Color(0xFF0062FF)),
      ),
    );

    try {
      final nipValue = widget.userData?['nip'] ?? '';
      if (nipValue == 'GUEST') {
        await Future.delayed(const Duration(seconds: 1));
        if (mounted) {
          Navigator.pop(context); // pop loading dialog
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Foto profil berhasil diperbarui! (Simulasi Mode Guest)'), backgroundColor: Colors.green),
          );
        }
        return;
      }
      final url = Uri.parse('${ApiConfig.apiUrl}/api_edit_profil.php');
      
      var request = http.MultipartRequest('POST', url);
      request.fields['nip'] = nipValue;
      request.fields['tempat_lahir'] = tempatLahir == "Belum diatur" ? "" : tempatLahir;
      request.fields['tanggal_lahir'] = tanggalLahir == "Belum diatur" ? "" : tanggalLahir;
      request.fields['no_hp'] = noHp == "Belum diatur" ? "" : noHp;
      request.fields['email'] = email == "Belum diatur" ? "" : email;
      request.fields['alamat'] = alamat == "Belum diatur" ? "" : alamat;

      request.files.add(await http.MultipartFile.fromPath('foto', pickedFile.path));

      var streamedResponse = await request.send().timeout(const Duration(seconds: 15));
      var response = await http.Response.fromStream(streamedResponse);

      if (mounted) Navigator.pop(context);

      if (response.statusCode == 200) {
        final resData = jsonDecode(response.body);
        if (resData['status'] == 'success') {
          final String newFoto = resData['foto'] ?? '';
          widget.userData?['foto'] = newFoto;
          
          setState(() {
            // Re-render local page
          });

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Foto profil berhasil diperbarui!'), backgroundColor: Colors.green),
            );
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(resData['message'] ?? 'Gagal memperbarui foto'), backgroundColor: Colors.red),
            );
          }
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Gagal terhubung ke server'), backgroundColor: Colors.red),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: ScrollConfiguration(
        behavior: const _NoOverscrollBehavior(),
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Column(
            children: [
              // Header Gradient Terintegrasi (Lebih Kompak)
              Container(
                width: double.infinity,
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
                              Text('Kembali', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: _pickAndUploadImage,
                        child: Stack(
                          children: [
                            CircleAvatar(
                              radius: 36,
                              backgroundColor: Colors.white24,
                              backgroundImage: (widget.userData?['foto'] != null && widget.userData!['foto'].toString().trim().isNotEmpty)
                                  ? NetworkImage('${ApiConfig.baseUrl}/uploads/profil/${widget.userData!['foto']}')
                                  : null,
                              child: (widget.userData?['foto'] == null || widget.userData!['foto'].toString().trim().isEmpty)
                                  ? const Icon(Icons.person, size: 42, color: Colors.white)
                                  : null,
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(
                                  color: Color(0xFF0062FF),
                                  shape: BoxShape.circle,
                                  border: Border.fromBorderSide(BorderSide(color: Colors.white, width: 1.5)),
                                ),
                                child: const Icon(Icons.camera_alt, size: 10, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        namaUser,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        jabatan,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Profile Form / Details
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Data Pribadi",
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.black87),
                    ),
                    const SizedBox(height: 10),
                    _buildProfileField("NIK / Username", nip, Icons.badge_outlined),
                    const SizedBox(height: 8),
                    _buildProfileField("Tempat Lahir", tempatLahir, Icons.location_city_outlined),
                    const SizedBox(height: 8),
                    _buildProfileField("Tanggal Lahir", tanggalLahir, Icons.calendar_today_outlined),
                    const SizedBox(height: 8),
                    _buildProfileField("No. Handphone", noHp, Icons.phone_android_outlined),
                    const SizedBox(height: 8),
                    _buildProfileField("Email", email, Icons.email_outlined),
                    const SizedBox(height: 8),
                    _buildProfileField("Alamat Lengkap", alamat, Icons.home_outlined),
                    const SizedBox(height: 16),
                    // Tombol Edit Profil
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0062FF),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          elevation: 0,
                        ),
                        onPressed: () => _showEditProfileDialog(
                          context, 
                          tempatLahir: tempatLahir, 
                          tanggalLahir: tanggalLahir, 
                          noHp: noHp, 
                          email: email, 
                          alamat: alamat
                        ),
                        icon: const Icon(Icons.edit_document, size: 18),
                        label: const Text("EDIT DATA PROFIL", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Tombol Ubah Password
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange.shade700,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          elevation: 0,
                        ),
                        onPressed: () => _showChangePasswordDialog(context),
                        icon: const Icon(Icons.lock_reset, size: 18),
                        label: const Text("UBAH PASSWORD", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileField(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF0062FF), size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showEditProfileDialog(BuildContext context, {
    required String tempatLahir,
    required String tanggalLahir,
    required String noHp,
    required String email,
    required String alamat,
  }) {
    final TextEditingController tempatCtrl = TextEditingController(text: tempatLahir == "Belum diatur" ? "" : tempatLahir);
    final TextEditingController tanggalCtrl = TextEditingController(text: tanggalLahir == "Belum diatur" ? "" : tanggalLahir);
    final TextEditingController noHpCtrl = TextEditingController(text: noHp == "Belum diatur" ? "" : noHp);
    final TextEditingController emailCtrl = TextEditingController(text: email == "Belum diatur" ? "" : email);
    final TextEditingController alamatCtrl = TextEditingController(text: alamat == "Belum diatur" ? "" : alamat);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        bool isLoading = false;
        
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text("Edit Profil", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(controller: tempatCtrl, decoration: const InputDecoration(labelText: "Tempat Lahir", prefixIcon: Icon(Icons.location_city))),
                    const SizedBox(height: 10),
                    TextField(controller: tanggalCtrl, decoration: const InputDecoration(labelText: "Tanggal Lahir (YYYY-MM-DD)", prefixIcon: Icon(Icons.calendar_today))),
                    const SizedBox(height: 10),
                    TextField(controller: noHpCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: "No. Handphone", prefixIcon: Icon(Icons.phone))),
                    const SizedBox(height: 10),
                    TextField(controller: emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: "Email", prefixIcon: Icon(Icons.email))),
                    const SizedBox(height: 10),
                    TextField(controller: alamatCtrl, maxLines: 2, decoration: const InputDecoration(labelText: "Alamat Lengkap", prefixIcon: Icon(Icons.home))),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isLoading ? null : () => Navigator.pop(context), 
                  child: const Text("Batal", style: TextStyle(color: Colors.grey))
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0062FF), foregroundColor: Colors.white),
                  onPressed: isLoading ? null : () async {
                    setState(() => isLoading = true);
                    try {
                      final url = Uri.parse('${ApiConfig.apiUrl}/api_edit_profil.php');
                      final nipValue = widget.userData?['nip'] ?? '';
                      if (nipValue == 'GUEST') {
                        await Future.delayed(const Duration(milliseconds: 500));
                        widget.userData?['tempat_lahir'] = tempatCtrl.text;
                        widget.userData?['tanggal_lahir'] = tanggalCtrl.text;
                        widget.userData?['no_hp'] = noHpCtrl.text;
                        widget.userData?['email'] = emailCtrl.text;
                        widget.userData?['alamat'] = alamatCtrl.text;

                        this.setState(() {
                          tempatLahir = tempatCtrl.text.isEmpty ? "Belum diatur" : tempatCtrl.text;
                          tanggalLahir = tanggalCtrl.text.isEmpty ? "Belum diatur" : tanggalCtrl.text;
                          noHp = noHpCtrl.text.isEmpty ? "Belum diatur" : noHpCtrl.text;
                          email = emailCtrl.text.isEmpty ? "Belum diatur" : emailCtrl.text;
                          alamat = alamatCtrl.text.isEmpty ? "Belum diatur" : alamatCtrl.text;
                        });
                        
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profil berhasil diperbarui! (Simulasi Mode Guest)'), backgroundColor: Colors.green));
                        setState(() => isLoading = false);
                        return;
                      }
                      final response = await http.post(
                        url,
                        body: {
                          'nip': nipValue,
                          'tempat_lahir': tempatCtrl.text,
                          'tanggal_lahir': tanggalCtrl.text,
                          'no_hp': noHpCtrl.text,
                          'email': emailCtrl.text,
                          'alamat': alamatCtrl.text,
                        },
                      ).timeout(const Duration(seconds: 10));
                      
                      if (response.statusCode == 200) {
                        final resData = jsonDecode(response.body);
                        if (resData['status'] == 'success') {
                          // Update Map data user secara langsung agar DashboardPage ter-sync
                          widget.userData?['tempat_lahir'] = tempatCtrl.text;
                          widget.userData?['tanggal_lahir'] = tanggalCtrl.text;
                          widget.userData?['no_hp'] = noHpCtrl.text;
                          widget.userData?['email'] = emailCtrl.text;
                          widget.userData?['alamat'] = alamatCtrl.text;

                          // Update UI langsung tanpa harus relogin
                          this.setState(() {
                            tempatLahir = tempatCtrl.text.isEmpty ? "Belum diatur" : tempatCtrl.text;
                            tanggalLahir = tanggalCtrl.text.isEmpty ? "Belum diatur" : tanggalCtrl.text;
                            noHp = noHpCtrl.text.isEmpty ? "Belum diatur" : noHpCtrl.text;
                            email = emailCtrl.text.isEmpty ? "Belum diatur" : emailCtrl.text;
                            alamat = alamatCtrl.text.isEmpty ? "Belum diatur" : alamatCtrl.text;
                          });
                          
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(resData['message']), backgroundColor: Colors.green));
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(resData['message']), backgroundColor: Colors.red));
                        }
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Gagal terhubung ke server")));
                      }
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
                    } finally {
                      setState(() => isLoading = false);
                    }
                  },
                  child: isLoading 
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text("SIMPAN"),
                ),
              ],
            );
          }
        );
      },
    );
  }

  void _showChangePasswordDialog(BuildContext context) {
    bool obscureLama = true;
    bool obscureBaru = true;
    final TextEditingController lamaCtrl = TextEditingController();
    final TextEditingController baruCtrl = TextEditingController();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        bool isLoading = false;
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text("Ubah Password", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: lamaCtrl,
                    obscureText: obscureLama,
                    decoration: InputDecoration(
                      labelText: "Password Lama",
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(obscureLama ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => obscureLama = !obscureLama),
                      ),
                    ),
                  ),
                  const SizedBox(height: 15),
                  TextField(
                    controller: baruCtrl,
                    obscureText: obscureBaru,
                    decoration: InputDecoration(
                      labelText: "Password Baru",
                      prefixIcon: const Icon(Icons.lock),
                      suffixIcon: IconButton(
                        icon: Icon(obscureBaru ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => obscureBaru = !obscureBaru),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isLoading ? null : () => Navigator.pop(context),
                  child: const Text("Batal", style: TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0062FF), 
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: isLoading ? null : () async {
                    setState(() => isLoading = true);
                    try {
                      final url = Uri.parse('${ApiConfig.apiUrl}/api_ubah_password.php');
                      final nipValue = widget.userData?['nip'] ?? '';
                      if (nipValue == 'GUEST') {
                        await Future.delayed(const Duration(milliseconds: 500));
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password berhasil diubah! (Simulasi Mode Guest)'), backgroundColor: Colors.green));
                        setState(() => isLoading = false);
                        return;
                      }
                      final response = await http.post(
                        url,
                        body: {
                          'nip': nipValue,
                          'password_lama': lamaCtrl.text,
                          'password_baru': baruCtrl.text,
                        },
                      ).timeout(const Duration(seconds: 10));
                      
                      if (response.statusCode == 200) {
                        final resData = jsonDecode(response.body);
                        if (resData['status'] == 'success') {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(resData['message']), backgroundColor: Colors.green));
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(resData['message']), backgroundColor: Colors.red));
                        }
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Gagal terhubung ke server")));
                      }
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
                    } finally {
                      setState(() => isLoading = false);
                    }
                  },
                  child: isLoading 
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text("SIMPAN"),
                ),
              ],
            );
          }
        );
      },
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
