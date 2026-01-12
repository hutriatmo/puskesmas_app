import 'package:flutter/material.dart';
import 'obat.dart';
import 'notifikasi.dart';
import '../services/fcm_service.dart';
import '../services/api_service.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final Color primaryColor = const Color(0xFF138A72);
  final Color backgroundColor = const Color(0xFFE9F8F5);
  final ApiService _api = ApiService();

  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  final double _labelWidth = 140;

  @override
  void initState() {
    super.initState();
    _loadMonitoring();
  }

  // Fungsi ini memanggil API Backend yang sudah kita filter tadi
  // Jadi otomatis hanya menampilkan yang 'belum minum'
  Future<void> _loadMonitoring() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final res = await _api.getMonitoringForMe();
    if (res is Map && res['success'] == true && res['data'] != null) {
      try {
        final list = List<Map<String, dynamic>>.from(res['data']);
        if (mounted) setState(() => _items = list);
      } catch (_) {
        if (mounted) setState(() => _items = []);
      }
    } else {
      if (mounted) setState(() => _items = []);
    }
    if (mounted) setState(() => _loading = false);
  }

  Widget _labelValueRow(String label, String value) {
    const labelStyle = TextStyle(
        color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600);
    const valueStyle = TextStyle(color: Colors.white, fontSize: 16);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: _labelWidth,
            padding: const EdgeInsets.only(right: 8),
            child: Text('$label :',
                textAlign: TextAlign.right, style: labelStyle),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(value, style: valueStyle)),
        ],
      ),
    );
  }

  Future<void> _markTaken(int id) async {
    // Panggil API markTaken (Laravel akan update DB & kirim notif ke Web Admin)
    final res = await _api.markMonitoringTaken(id);
    
    if (res is Map && res['success'] == true) {
      // Refresh list -> Data yang baru diminum akan hilang dari list karena difilter backend
      await _loadMonitoring();
      
      // Feedback UI kecil (Opsional)
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Berhasil konfirmasi minum obat')),
        );
      }
    } else {
      // Show error
      final msg = (res is Map && res['message'] != null)
          ? res['message']
          : 'Gagal memperbarui status';
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Hari ini",
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: primaryColor),
                  ),
                  // Icons: obat (medicines)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (context) => ObatPage()));
                        },
                        child: Image.asset('assets/obat.png', height: 40),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Content
              _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _items.isEmpty
                      ? const Expanded(
                          child: Center(
                              child: Text('Belum ada jadwal obat..',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.grey))))
                      : Expanded(
                          child: ListView.builder(
                            padding: const EdgeInsets.only(bottom: 24),
                            itemCount: _items.length,
                            itemBuilder: (context, i) {
                              final item = _items[i];
                              
                              final namaPasien =
                                  (item['nama_pasien'] ?? '-')?.toString() ??
                                      '-';
                              final namaObat =
                                  (item['nama_obat'] ?? '-')?.toString() ?? '-';
                              final waktu = item['waktu_notif'] ?? '';
                              
                              // Logic tombol
                              // can_mark diambil dari API backend yang baru
                              final canMark = item['can_mark'] == true;
                              
                              // Tombol Kuning (Standar)
                              Color btnColor = Colors.yellow.shade700;
                              bool enabled = canMark;

                              return Card(
                                color: const Color(0xFF138A72),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                                margin: const EdgeInsets.only(bottom: 12),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Stack(
                                    children: [
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          _labelValueRow(
                                              'Nama Pasien', namaPasien),
                                          _labelValueRow('Nama Obat', namaObat),
                                          _labelValueRow(
                                              'Jam Minum', waktu ?? '-'),
                                        ],
                                      ),
                                      Positioned(
                                        right: 0,
                                        bottom: 0,
                                        child: ElevatedButton(
                                          onPressed: enabled
                                              ? () async {
                                                  // Gunakan id_monitoring sesuai JSON baru
                                                  await _markTaken(
                                                      item['id_monitoring'] ??
                                                          item['id']);
                                                }
                                              : null,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: btnColor,
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8)),
                                          ),
                                          child: const Text(
                                            'Minum',
                                            style: TextStyle(
                                                color: Colors.white),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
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