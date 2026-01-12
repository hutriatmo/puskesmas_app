import 'package:flutter/material.dart';
import '../services/api_service.dart';

class LupaSandiPage extends StatefulWidget {
  const LupaSandiPage({super.key});

  @override
  State<LupaSandiPage> createState() => _LupaSandiPageState();
}

class _LupaSandiPageState extends State<LupaSandiPage> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _oldPasswordController = TextEditingController();
  final TextEditingController _passwordBaruController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _obscurePasswordBaru = true;
  bool _obscureConfirmPassword = true;
  bool _obscureOldPassword = true;
  bool _isLoading = false;

  final ApiService _api = ApiService();

  Future<void> _changePassword() async {
    final username = _usernameController.text.trim();
    final oldPassword = _oldPasswordController.text.trim();
    final passwordBaru = _passwordBaruController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    if (username.isEmpty || oldPassword.isEmpty || passwordBaru.isEmpty || confirmPassword.isEmpty) {
      _showSnackBar("Semua field wajib diisi", Colors.red);
      return;
    }

    if (passwordBaru != confirmPassword) {
      _showSnackBar("Kata sandi baru tidak cocok", Colors.red);
      return;
    }

    if (passwordBaru.length < 6) {
      _showSnackBar("Kata sandi minimal 6 karakter", Colors.red);
      return;
    }

    // verify old password via login API
    setState(() => _isLoading = true);
    try {
      final loginRes = await _api.login(username, oldPassword);
      if (loginRes['success'] != true) {
        _showSnackBar('Kata sandi lama tidak sesuai', Colors.red);
        setState(() => _isLoading = false);
        return;
      }
    } catch (e) {
      _showSnackBar('Gagal memverifikasi kata sandi lama: $e', Colors.red);
      setState(() => _isLoading = false);
      return;
    }

    try {
      final res = await _api.resetPassword(username, passwordBaru);

      if (res['success'] == true) {
        _showSnackBar("Kata sandi berhasil direset", Colors.green);
        Future.delayed(const Duration(milliseconds: 1500), () {
          if (!mounted) return;
          Navigator.pop(context);
        });
      } else {
        _showSnackBar(
          res['message'] ?? 'Gagal mereset kata sandi',
          Colors.red
        );
      }
    } catch (e) {
      _showSnackBar("Gagal koneksi ke server: $e", Colors.red);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: color,
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF138A72);
    const backgroundColor = Color(0xFFE9F8F5);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: primaryColor,
  title: const Text('Lupa Kata Sandi'),
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              
              // Username Field (input)
              const Text(
                'Nama Pengguna',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: primaryColor,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _usernameController,
                decoration: InputDecoration(
                  hintText: 'Masukkan nama pengguna',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.grey),
                  ),
                  prefixIcon: const Icon(Icons.person, color: primaryColor),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
              const SizedBox(height: 24),

              // Kata Sandi Lama
              const Text(
                'Kata Sandi Lama',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: primaryColor,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _oldPasswordController,
                obscureText: _obscureOldPassword,
                decoration: InputDecoration(
                  hintText: 'Masukkan kata sandi lama',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.grey),
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureOldPassword ? Icons.visibility_off : Icons.visibility,
                      color: primaryColor,
                    ),
                    onPressed: () {
                      setState(() => _obscureOldPassword = !_obscureOldPassword);
                    },
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
              const SizedBox(height: 24),

              // Kata Sandi Baru
              const Text(
                'Kata Sandi Baru',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: primaryColor,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _passwordBaruController,
                obscureText: _obscurePasswordBaru,
                decoration: InputDecoration(
                  hintText: 'Masukkan kata sandi baru',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.grey),
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePasswordBaru ? Icons.visibility_off : Icons.visibility,
                      color: primaryColor,
                    ),
                    onPressed: () {
                      setState(() => _obscurePasswordBaru = !_obscurePasswordBaru);
                    },
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
              const SizedBox(height: 20),

              // Konfirmasi Kata Sandi Baru
              const Text(
                'Konfirmasi Kata Sandi Baru',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: primaryColor,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _confirmPasswordController,
                obscureText: _obscureConfirmPassword,
                decoration: InputDecoration(
                  hintText: 'Ulangi kata sandi baru',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.grey),
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureConfirmPassword ? Icons.visibility_off : Icons.visibility,
                      color: primaryColor,
                    ),
                    onPressed: () {
                      setState(() => _obscureConfirmPassword = !_obscureConfirmPassword);
                    },
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
              const SizedBox(height: 32),

              // Tombol Ubah Sandi
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _changePassword,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    disabledBackgroundColor: Colors.grey,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Ubah Kata Sandi',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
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

  @override
  void dispose() {
    _usernameController.dispose();
    _oldPasswordController.dispose();
    _passwordBaruController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }
}
