import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/notification_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ObatPage — shows resep created by the current logged-in user.
/// Uses ApiService.getResepSimple(idPengguna: ...) to fetch data which includes
/// obat.satuan (unit) returned from server.
class ObatPage extends StatefulWidget {
  const ObatPage({super.key});

  @override
  State<ObatPage> createState() => _ObatPageState();
}

class _ObatPageState extends State<ObatPage> {
  final ApiService _api = ApiService();
  // no search field per request
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  Map<String, dynamic>? _currentUser;
  // fixed label width so colon aligns vertically across rows
  final double _labelWidth = 140;

  @override
  void initState() {
    super.initState();
    _loadForCurrentUser();
  }

  Future<void> _loadForCurrentUser() async {
    setState(() => _loading = true);

    try {
      // 🔹 Step 1: Get id_pengguna from SharedPreferences (user login)
      final prefs = await SharedPreferences.getInstance();
      final idPengguna = prefs.getInt('id_pengguna');

      

      // 🔹 Step 2: Request to endpoint: /api/resep/by-user/{id_pengguna}
      // Returns resep based on relation: pasien.id_pengguna = id_pengguna
      // Then get resep with id_pasien from those pasien
      final list = await _api.getResepByUser();

      // 🔹 Step 3: Parse response
      final List<Map<String, dynamic>> parsed = [];
      try {
        for (var it in list) {
          if (it is Map) parsed.add(Map<String, dynamic>.from(it));
        }
            } catch (_) {
        // ignore parsing errors
      }

      print('[OBAT] loaded ${parsed.length} items for user $idPengguna');

      // 🔹 Step 4: Trigger notifikasi jika ada resep baru
      if (parsed.isNotEmpty) {
        await _checkAndShowResepNotification(parsed);
      }

      setState(() => _items = parsed);
    } catch (e) {
      print('🔴 [OBAT] Error loading resep: $e');
      setState(() => _items = []);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Check dan show notif jika ada resep/obat baru (belum di-notify)
  Future<void> _checkAndShowResepNotification(List<Map<String, dynamic>> resepList) async {
    if (resepList.isEmpty) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final lastNotifiedResepId = prefs.getInt('last_notified_resep_id') ?? 0;

      for (var resep in resepList) {
        final resepId = resep['id'] is int ? resep['id'] : int.tryParse(resep['id']?.toString() ?? '0') ?? 0;
        final namaMedicine = resep['nama_obat']?.toString() ?? resep['nama']?.toString() ?? 'Obat Baru';

        // Jika ID resep lebih besar dari terakhir di-notify, show notif
        if (resepId > lastNotifiedResepId) {
          // await NotificationHelper().showResepReadyNotification(
          //   resepId: resepId,
          //   namaMedicine: namaMedicine,
          // );
          // Update tracking ID
          await prefs.setInt('last_notified_resep_id', resepId);
        }
      }
    } catch (e) {
      print('⚠️ Error checking resep notification: $e');
    }
  }

  Widget _labelValueRow(String label, String value) {
    const labelStyle = TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600);
    const valueStyle = TextStyle(color: Colors.white, fontSize: 16);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: _labelWidth,
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              '$label :',
              textAlign: TextAlign.right,
              style: labelStyle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(value, style: valueStyle)),
        ],
      ),
    );
  }

  String _formatDurasi(dynamic dur, [Map<String, dynamic>? item]) {
    if (dur == null) return '-';
    final s = dur.toString().trim();
    if (s.isEmpty) return '-';

    // Prefer explicit fields if present on the item
    if (item != null) {
      if (item.containsKey('durasi_hari') && item['durasi_hari'] != null) return '${item['durasi_hari']} hari';
      if (item.containsKey('durasi_bulan') && item['durasi_bulan'] != null) return '${item['durasi_bulan']} bulan';
      if (item.containsKey('durasi') && item['durasi'] != null) {
        final raw = item['durasi'];
        final r = raw?.toString() ?? '';
        if (RegExp(r'^\d+$').hasMatch(r)) {
          final n = int.tryParse(r) ?? 0;
          if (n > 0 && n <= 31) return '$n hari';
          return '$n bulan';
        }
        return r;
      }
    }

    // Fallback: if the provided value looks numeric
    if (RegExp(r'^\d+$').hasMatch(s)) {
      final n = int.tryParse(s) ?? 0;
      if (n > 0 && n <= 31) return '$n hari';
      return '$n bulan';
    }

    return s;
  }

  String _formatJumlahWithSatuan(dynamic jumlah, dynamic satuan) {
    final j = (jumlah == null) ? '-' : jumlah.toString();
    final s = (satuan == null || satuan.toString().trim().isEmpty) ? '' : ' ${satuan.toString()}';
    if (j == '-') return '-';
    return '$j$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Resep Saya'),
        backgroundColor: const Color(0xFF138A72),
        actions: [
          IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () => _loadForCurrentUser(),
            )
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  // search removed per request
                  Expanded(
                    child: (() {
                      // Server returns only items for logged-in user
                      if (_items.isEmpty) {
                        return const Center(
                          child: Text('Belum ada resep', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: Colors.grey)),
                        );
                      }

                      return ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _items.length,
                        itemBuilder: (context, i) {
                          final item = _items[i];

                          // resilient extraction with fallbacks for different API shapes
                          final namaPasien = (item['nama_pasien'] ??
                                  ((item['pasien'] is Map) ? (item['pasien']['nama'] ?? item['pasien']['nama_pasien']) : null) ??
                                  item['nama'] ??
                                  '-')
                              .toString();

                          final hasilDiagnosa = (item['diagnosa'] ?? item['hasil_diagnosa'] ??
                                  ((item['diagnosa'] is Map) ? (item['diagnosa']['hasil'] ?? item['diagnosa']['keterangan'] ?? item['diagnosa']['nama']) : null) ??
                                  '-')
                              .toString();

                          final namaObat = (item['nama_obat'] ??
                                  ((item['obat'] is Map) ? (item['obat']['nama'] ?? item['obat']['nama_obat']) : null) ??
                                  '-')
                              .toString();

                          final dosis = (item['dosis'] ?? item['aturan_dosis'] ?? '-')?.toString() ?? '-';

                          final jumlah = item['jumlah'] ?? item['jumlah_per_dosis'] ?? item['qty'] ?? '-';
                          final satuan = item['satuan'] ?? ((item['obat'] is Map) ? item['obat']['satuan'] : null) ?? item['satuan_obat'] ?? '';

                          final durasiRaw = item['durasi'] ?? item['durasi_bulan'] ?? item['durasi_hari'] ?? '-';

                          final durasiText = _formatDurasi(durasiRaw, item);
                          final jumlahWithSatuan = _formatJumlahWithSatuan(jumlah, satuan);

                          return InkWell(
                            onTap: () async {
                              // Try navigate to edit route if available, otherwise show message
                              try {
                                await Navigator.of(context).pushNamed('/resep/edit', arguments: item);
                                // refresh after possible edit
                                await _loadForCurrentUser();
                              } catch (e) {
                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Halaman edit belum tersedia')));
                              }
                            },
                            child: Card(
                              color: const Color(0xFF138A72),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              margin: const EdgeInsets.only(bottom: 12),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Labeled rows with aligned colons
                                    _labelValueRow('Nama Pasien', namaPasien),
                                    _labelValueRow('Nama Obat', namaObat),
                                    _labelValueRow('Dosis', dosis),
                                    _labelValueRow('Jumlah', jumlahWithSatuan),
                                    _labelValueRow('Aturan Minum', (item['frekuensi'] != null) ? '${item['frekuensi'].toString()}x sehari' : (item['aturan_minum'] ?? '-').toString()),
                                    _labelValueRow('Durasi', durasiText),
                                    _labelValueRow('Keterangan', (item['keterangan'] ?? item['catatan'] ?? '-').toString()),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    })(),
                  ),
                ],
              ),
      ),
    );
  }
}

