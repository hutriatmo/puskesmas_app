import 'package:flutter/material.dart';

class TtgAplikasi extends StatelessWidget {
  const TtgAplikasi({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF138A72),
        title: const Text(
          "Tentang Aplikasi",
          style: TextStyle(color: Colors.white), // judul putih
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white), // tombol back putih
          onPressed: () {
            Navigator.pop(context);
          },
        ),
      ),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: Text(
            "Aplikasi ini dibuat untuk membantu pengguna mengingat jadwal obat "
            "dan mempermudah layanan di Puskesmas.",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16),
          ),
        ),
      ),
    );
  }
}
