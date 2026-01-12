// ignore: unnecessary_import
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../services/api_service.dart';
import 'lupaSandi.dart';
import 'dart:async';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  final ApiService api = ApiService();

  // <-- state untuk mengontrol visibilitas password
  bool _obscurePassword = true;

  Future<void> _loginManual() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text.trim();

    if (username.isEmpty || password.isEmpty) {
      _showSnackBar("Nama pengguna & kata sandi wajib diisi", Colors.red);
      return;
    }

    try {
      final data = await api.login(username, password);
      debugPrint("🟢 LOGIN RESPONSE: $data");

      if (data['success'] == true) {
        _showSnackBar("Login berhasil!", Colors.green, duration: const Duration(seconds: 2));
        await Future.delayed(const Duration(milliseconds: 800));

        if (!mounted) return;
        Navigator.pushReplacementNamed(context, '/home');
      } else {
        _showSnackBar(data['message'] ?? "Login gagal", Colors.red);
      }
    } on TimeoutException {
      _showSnackBar("Waktu koneksi habis. Coba lagi.", Colors.red);
    } catch (e) {
      _showSnackBar("Terjadi kesalahan: $e", Colors.red);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    // Use explicit GoogleSignIn instance — sign out any previous session first to avoid stale tokens.
    final GoogleSignIn googleSignIn =
        GoogleSignIn(scopes: ['email', 'profile']);
    try {
      try {
        await googleSignIn.signOut();
      } catch (_) {}

      final result = await googleSignIn.signIn();
      if (result != null) {
        final data = await api.googleLogin(
          result.displayName ?? "",
          result.email,
          result.id,
        );

        if (data['success'] == true) {
          _showSnackBar("Login Google berhasil!", Colors.green, duration: const Duration(seconds: 2));
          await Future.delayed(const Duration(seconds: 1));
          if (!mounted) return;
          Navigator.pushReplacementNamed(context, '/home');
        } else {
          _showSnackBar(data['message'] ?? "Login Google gagal", Colors.red);
        }
      }
    } catch (error) {
      final msg = error.toString();
      if (msg.contains('ApiException') && msg.contains('10')) {
        _showSnackBar(
            'Login Google gagal: konfigurasi SHA-1 / google-services.json mungkin belum terpasang. Periksa konfigurasi Google Sign-In di Firebase/Play Console.',
            Colors.red);
      } else {
        _showSnackBar("Login gagal: $error", Colors.red);
      }
    }
  }

  void _showSnackBar(String message, Color color, {Duration? duration}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color, duration: duration ?? const Duration(seconds: 4)),
    );
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF138A72);
    const backgroundColor = Color(0xFFE9F8F5);

    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        // ✅ biar aman dari notch/status bar
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 30, 20, 20), // jarak dari atas
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20), // jarak tambahan dari atas
              const Text(
                "Masuk",
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: primaryColor,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                "Hi, Selamat datang!",
                style: TextStyle(fontSize: 16, color: Colors.black54),
              ),
              const SizedBox(height: 40),
              TextField(
                controller: _usernameController,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.person, color: primaryColor),
                  labelText: "Nama Pengguna",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword, // <- gunakan state di sini
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.lock, color: primaryColor),
                  labelText: "Kata Sandi",
                  // Icon untuk toggle lihat/sembarui password
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off
                          : Icons.visibility,
                      color: Colors.grey[700],
                    ),
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const LupaSandiPage()),
                    );
                  },
                  child: const Text(
                    "Lupa Kata Sandi?",
                    style: TextStyle(color: primaryColor),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _loginManual,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    "Masuk",
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: _handleGoogleSignIn,
                  icon: Image.asset('assets/google_logo.png', height: 24),
                  label: const Text(
                    "Masuk dengan Google",
                    style: TextStyle(color: Colors.black87),
                  ),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    side: const BorderSide(color: Colors.grey),
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text("Belum punya akun? "),
                  GestureDetector(
                    onTap: () => Navigator.pushNamed(context, '/register'),
                    child: const Text(
                      "Daftar",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: primaryColor,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
