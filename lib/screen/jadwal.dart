import 'package:flutter/material.dart';
import '../services/api_service.dart';

class JadwalPage extends StatefulWidget {
  const JadwalPage({super.key});

  @override
  State<JadwalPage> createState() => _JadwalPageState();
}

class _JadwalPageState extends State<JadwalPage> {
  static const Color primaryColor = Color(0xFF138A72);
  final ApiService _api = ApiService();

  List<Map<String, dynamic>> _jadwalList = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _checkLogin();
    _loadJadwal();
  }

  Future<void> _createJadwal() async {
    // TODO: Implement jadwal creation dialog/form
    // For now, show a message and refresh data
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Fitur buat jadwal akan segera hadir!'),
          backgroundColor: Colors.blue,
        ),
      );
    }
    // Refresh data anyway
    await _loadJadwal();
  }

  Future<void> _checkLogin() async {
    final token = await _api.storage.read(key: 'token');
    if (token == null && mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Login Diperlukan'),
          content: const Text('Anda harus login untuk mengakses halaman jadwal.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(), // Close dialog
              child: const Text('OK'),
            ),
          ],
        ),
      ).then((_) {
        if (mounted) Navigator.of(context).pop(); // Close page
      });
    }
  }

  Future<void> _loadJadwal() async {
    setState(() {
      _loading = true;
    });

    try {
      final userString = await _api.storage.read(key: 'user');
      print('🟢 [LOAD JADWAL] User: $userString');
      final data = await _api.getJadwalDokterAllCreated();
      print('🟢 [LOAD JADWAL] Data: $data');
      setState(() {
        _jadwalList = data;
        _loading = false;
      });
    } catch (e) {
      print('🔴 [LOAD JADWAL ERROR] $e');
      setState(() {
        _jadwalList = [];
        _loading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE9F8F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFFE9F8F5),
        elevation: 0,
        title: const Text(
          'Jadwal Konsultasi',
          style: TextStyle(
            color: Color(0xFF138A72),
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _jadwalList.isEmpty
              ? const Center(
                  child: Text(
                    'Belum ada jadwal konsultasi',
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadJadwal,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _jadwalList.length,
                    itemBuilder: (context, index) {
                      final jadwal = _jadwalList[index];
                      return Card(
                        color: const Color(0xFF138A72),
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildInfoRow(
                                  'Nama Pasien', jadwal['nama_pasien'] ?? '-'),
                              const SizedBox(height: 8),
                              _buildInfoRow(
                                  'Nama Dokter', jadwal['nama_dokter'] ?? '-'),
                              const SizedBox(height: 8),
                              _buildInfoRow('Tanggal Konsultasi',
                                  jadwal['tanggal_konsultasi'] ?? '-'),
                              const SizedBox(height: 8),
                              _buildInfoRow('Jam Konsultasi',
                                  jadwal['jam_konsultasi'] ?? '-'),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }

  // ⬇️ HARUS DI LUAR build()
  Widget _buildInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 140,
          child: Text(
            '$label:',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(color: Colors.white),
          ),
        ),
      ],
    );
  }
}
