// RiwayatPage with left-aligned labels and no TabBar underline
import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/notification_helper.dart';

class RiwayatPage extends StatefulWidget {
  final int initialTabIndex;

  const RiwayatPage({super.key, required this.initialTabIndex});

  @override
  State<RiwayatPage> createState() => _RiwayatPageState();
}

class _RiwayatPageState extends State<RiwayatPage> {
  final Color backgroundColor = const Color(0xFFE9F8F5);
  final Color cardColor = const Color(0xFF138A72);
  final TextStyle whiteText = const TextStyle(color: Colors.white);
  // Width used to align labels and their trailing colon vertically
  // increased so labels align visually like the design
  final double labelWidth = 160;

  List<dynamic> _dataGejala = [];
  List<dynamic> _dataDiagnosa = [];
  List<dynamic> _dataKeluhan = [];
  List<dynamic> _dataKepatuhan = [];

  bool _loadingGejala = true;
  bool _loadingDiagnosa = true;
  bool _loadingKeluhan = true;
  bool _loadingKepatuhan = true;

  final ApiService _api = ApiService();
  Map<String, dynamic>? _currentUser;
  int? _idPasien;
  bool _isPetugas = false;

  @override
  void initState() {
    super.initState();
    _checkLogin();
    _loadAll();
  }

  Future<void> _checkLogin() async {
    final token = await _api.storage.read(key: 'token');
    if (token == null && mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Login Diperlukan'),
          content:
              const Text('Anda harus login untuk mengakses halaman riwayat.'),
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

  Future<void> _loadAll() async {
    // mark all tabs as loading so each tab shows progress indicator while refreshing
    if (mounted) {
      setState(() {
        _loadingGejala = true;
        _loadingKeluhan = true;
        _loadingDiagnosa = true;
        _loadingKepatuhan = true;
        _isPetugas = false;
      });
    }

    try {
      final userRes = await _api.getUser();
      if (userRes['success'] == true && userRes['data'] != null) {
        _currentUser = userRes['data'];
        // Determine user role
        if (_currentUser!['role'] == 'petugas' ||
            _currentUser!['role'] == 'dokter') {
          _isPetugas = true;
        } else {
          _idPasien = _currentUser!['id_pasien'] is int
              ? _currentUser!['id_pasien']
              : int.tryParse(_currentUser!['id_pasien'].toString());
        }
      }
    } catch (_) {
      _currentUser = null;
      _isPetugas = false;
    }

    await Future.wait([
      _fetchGejala(),
      _fetchKeluhan(),
      _fetchDiagnosa(),
      _fetchKepatuhan(),
    ]);
  }

// --- FUNGSI BARU ---
  Future<void> _fetchKepatuhan() async {
    try {
      // === PERUBAHAN DISINI ===
      // DULU: final res = await _api.getMonitoringForMe();
      // SEKARANG: Panggil fungsi history yang baru kita buat
      final res = await _api.getHistoryMonitoring();
      // ========================

      final list = _ensureList(res['data'] ?? res);

      if (mounted) {
        setState(() {
          _dataKepatuhan = list;
          _loadingKepatuhan = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingKepatuhan = false);
    }
  }

  Future<void> _fetchGejala() async {
    try {
      // If petugas, get all gejala, otherwise get by patient ID
      final res = _isPetugas
          ? await _api.getGejalaRiwayatFixed()
          : await _api.getGejalaRiwayatFixed(idPasien: _idPasien);

      final list = _ensureList(res['data'] ?? res);
      if (mounted) {
        setState(() {
          _dataGejala = list;
          _loadingGejala = false;
        });
        // This client-side check is being replaced by server-side push notifications
        // _checkAndShowGejalaNotification(list);
      }
    } catch (_) {
      if (mounted) setState(() => _loadingGejala = false);
    }
  }

  Future<void> _fetchKeluhan() async {
    try {
      final res = await _api.getKeluhanHistory(idPasien: _idPasien);
      final list = _ensureList(res['data'] ?? res);
      if (mounted) {
        setState(() {
          _dataKeluhan = list;
          _loadingKeluhan = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingKeluhan = false);
    }
  }

  Future<void> _fetchDiagnosa() async {
    try {
      final res = await _api.getDiagnosaForMyPatients();
      final list = _ensureList(res['data'] ?? res);

      if (mounted) {
        setState(() {
          _dataDiagnosa = list;
          _loadingDiagnosa = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingDiagnosa = false);
    }
  }

  List<dynamic> _ensureList(dynamic data) {
    if (data is List) return data;
    if (data is Map && data.containsKey('data')) {
      final d = data['data'];
      if (d is List) return d;
    }
    return [];
  }

  String _formatDate(dynamic raw) {
    if (raw == null) return '-';
    try {
      final dt = DateTime.tryParse(raw.toString());
      if (dt != null) {
        return '${dt.day.toString().padLeft(2, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.year}';
      }
      return raw.toString();
    } catch (_) {
      return raw.toString();
    }
  }

  // Show dialog for Petugas to confirm or reject gejala and add notes
  Future<void> _showConfirmationDialog(Map<String, dynamic> gejalaItem,
      {required bool isConfirm}) async {
    final catatanController = TextEditingController();
    final gejalaId = gejalaItem['id'];

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(isConfirm ? 'Konfirmasi Gejala' : 'Tolak Gejala'),
          content: TextField(
            controller: catatanController,
            decoration: InputDecoration(
              hintText: 'Masukkan catatan untuk pasien...',
              labelText: 'Catatan Petugas',
            ),
            autofocus: true,
            maxLines: 3,
          ),
          actions: [
            TextButton(
              child: const Text('Batal'),
              onPressed: () => Navigator.of(context).pop(),
            ),
            ElevatedButton(
              child: Text(isConfirm ? 'Kirim Konfirmasi' : 'Kirim Penolakan'),
              onPressed: () async {
                final catatan = catatanController.text;
                if (catatan.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Catatan tidak boleh kosong.')),
                  );
                  return;
                }

                // Call API
                final res = isConfirm
                    ? await _api.confirmGejala(gejalaId, catatan)
                    : await _api.rejectGejala(gejalaId, catatan);

                if (!mounted) return;

                Navigator.of(context).pop(); // Close dialog

                if (res['success'] == true) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(isConfirm
                          ? 'Konfirmasi berhasil dikirim! Notifikasi akan dikirim ke pasien.'
                          : 'Penolakan berhasil dikirim! Notifikasi akan dikirim ke pasien.'),
                      backgroundColor: Colors.green,
                    ),
                  );
                  // Show in-app notification popup
                  _showInAppNotification(
                      isConfirm ? 'Gejala Dikonfirmasi' : 'Gejala Ditolak',
                      isConfirm
                          ? 'Gejala pasien telah dikonfirmasi.'
                          : 'Gejala pasien telah ditolak.');

                  // Show local notification
                  NotificationHelper.showNotification(
                    isConfirm ? 'Gejala Dikonfirmasi' : 'Gejala Ditolak',
                    isConfirm
                        ? 'Gejala pasien telah dikonfirmasi oleh petugas.'
                        : 'Gejala pasien telah ditolak oleh petugas.',
                  );
                  // Refresh data
                  _fetchGejala();
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Gagal mengirim: ${res['message']}'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
            ),
          ],
        );
      },
    );
  }

  // Show in-app notification popup
  void _showInAppNotification(String title, String body) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.notifications_active,
                  color: Color(0xFF138A72), size: 60),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  color: Colors.black87,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                body,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF138A72),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text('OK'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      initialIndex: widget.initialTabIndex,
      child: Scaffold(
        backgroundColor: backgroundColor,
        floatingActionButton: FloatingActionButton(
          onPressed: () async {
            await _loadAll();
          },
          tooltip: 'Refresh',
          // match the active tab pill color when pressed
          backgroundColor: const Color(0xFF1DBF92),
          child: const Icon(Icons.refresh),
        ),
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Container(
                height: 45,
                decoration: BoxDecoration(
                  color: const Color(0xFF138A72),
                  borderRadius: BorderRadius.circular(25),
                ),
                child: TabBar(
                  indicator: BoxDecoration(
                    color: const Color(
                        0xFF1DBF92), // active pill color as requested
                    borderRadius: BorderRadius.circular(25),
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  // selected label should be white on the green pill
                  labelColor: Colors.white,
                  // unselected labels remain white but slightly faded for contrast
                  unselectedLabelColor: Colors.white70,
                  overlayColor: WidgetStateProperty.all(Colors.transparent),
                  dividerColor: Colors.transparent,
                  tabs: const [
                    Tab(text: 'Gejala'),
                    Tab(text: 'Keluhan'),
                    Tab(text: 'Diagnosa'),
                    Tab(text: 'Kepatuhan'),
                  ],
                ),
              ),
            ),
          ),
        ),
        body: TabBarView(
          children: [
            _buildGejala(),
            _buildKeluhan(),
            _buildDiagnosa(),
            _buildKepatuhan(),
          ],
        ),
      ),
    );
  }

  // =============================================================
  // CARD TEMPLATE (LEFT-ALIGNED LABELS)
  // =============================================================
  Widget _buildDetailCard(
    List<Map<String, dynamic>> details, {
    Widget? customAction, // Added for the confirmation button
  }) {
    return Card(
      color: cardColor,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      margin: const EdgeInsets.only(bottom: 18),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 18),
        child: Column(
          children: [
            ...details.map(
              (row) => _detail(
                row["label"],
                row["value"],
                colored: row["colored"] ?? false,
              ),
            ),
            if (customAction != null) ...[
              const SizedBox(height: 15),
              customAction,
            ],
          ],
        ),
      ),
    );
  }

  Widget _detail(String label, String value, {bool colored = false}) {
    final TextStyle valueStyle = colored
        ? const TextStyle(
            color: Colors.redAccent,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          )
        : whiteText.copyWith(fontSize: 16);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // LABEL — RATA KIRI
          Expanded(
            flex: 3,
            child: Text(
              label,
              style: whiteText.copyWith(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),

          // TITIK DUA
          const Text(
            ":",
            style: TextStyle(color: Colors.white, fontSize: 16),
          ),

          const SizedBox(width: 10),

          // VALUE — RATA KIRI (dengan Expand biar panjang)
          Expanded(
            flex: 5,
            child: Text(
              value,
              style: valueStyle,
            ),
          ),
        ],
      ),
    );
  }

  // =============================================================
  // TAB: GEJALA
  // =============================================================
  Widget _buildGejala() {
    if (_loadingGejala) return const Center(child: CircularProgressIndicator());
    if (_dataGejala.isEmpty) {
      return Center(
          child: Text(_isPetugas
              ? "Tidak ada gejala yang dilaporkan oleh pasien."
              : "Belum ada riwayat gejala"));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _dataGejala.length,
      itemBuilder: (context, i) {
        final item = _dataGejala[i];
        final p = item["pasien"] ?? {};
        final status =
            (item["status_gejala"] ?? 'Diajukan').toString().toLowerCase();
        String idLabel = (p["kk"] != null) ? "KK" : "NIK";
        String idValue =
            (p["kk"] != null) ? (p["kk"] ?? "-") : (p["nik"] ?? "-");

        Widget? confirmationButton;
        // Show buttons if user is petugas and status is not yet confirmed/verified
        if (_isPetugas &&
            !status.contains('konfirmasi') &&
            !status.contains('verified') &&
            !status.contains('ditolak')) {
          confirmationButton = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => _showConfirmationDialog(item, isConfirm: true),
                child: const Text('Konfirmasi'),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                onPressed: () =>
                    _showConfirmationDialog(item, isConfirm: false),
                child: const Text('Tolak'),
              ),
            ],
          );
        }

        return _buildDetailCard(
          [
            {"label": "Nama Pasien", "value": p["nama_pasien"] ?? "-"},
            {"label": idLabel, "value": idValue},
            {
              "label": "Tanggal Lahir",
              "value": _formatDate(p["tanggal_lahir"])
            },
            {"label": "Alamat", "value": p["alamat"] ?? "-"},
            {
              "label": "Jenis Kelamin",
              "value": p["jenis_kelamin"]?.toString() ?? "-"
            },
            {"label": "Gejala", "value": item["gejala"]?.toString() ?? "-"},
            {
              "label": "Status",
              "value": item["status_gejala"]?.toString() ?? "Diajukan",
              "colored": true
            },
            {
              "label": "Catatan Petugas",
              "value": item["catatan"] ?? item["catatan_petugas"] ?? "-"
            },
          ],
          customAction: confirmationButton,
        );
      },
    );
  }

  // =============================================================
  // TAB: KELUHAN
  // =============================================================
  Widget _buildKeluhan() {
    if (_loadingKeluhan)
      return const Center(child: CircularProgressIndicator());
    if (_dataKeluhan.isEmpty) {
      return const Center(child: Text("Belum ada riwayat keluhan"));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _dataKeluhan.length,
      itemBuilder: (context, i) {
        final item = _dataKeluhan[i];

        return _buildDetailCard([
          {"label": "Nama Pasien", "value": item["nama_pasien"] ?? "-"},
          {"label": "Keluhan", "value": item["keluhan"] ?? "-"},
          {"label": "Catatan", "value": item["catatan"] ?? "-"},
        ]);
      },
    );
  }

  // =============================================================
  // TAB: DIAGNOSA
  // =============================================================
  Widget _buildDiagnosa() {
    if (_loadingDiagnosa)
      return const Center(child: CircularProgressIndicator());
    if (_dataDiagnosa.isEmpty) {
      return const Center(child: Text("Belum ada riwayat diagnosa"));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _dataDiagnosa.length,
      itemBuilder: (context, i) {
        final item = _dataDiagnosa[i];

        return _buildDetailCard([
          {"label": "Nama Pasien", "value": item["nama_pasien"] ?? "-"},
          {"label": "Jenis Penyakit", "value": item["jenis_penyakit"] ?? "-"},
          {
            "label": "Tanggal Diagnosa",
            "value": _formatDate(
              item["tanggal_diagnosa"] ??
                  item["tanggal_diagnosa_iso"] ??
                  item["tanggal"] ??
                  item["created_at"],
            ),
          },
          {"label": "Catatan", "value": item["catatan"] ?? "-"},
        ]);
      },
    );
  }

  // =============================================================
  // TAB: KEPATUHAN
  // =============================================================
  Widget _buildKepatuhan() {
    if (_loadingKepatuhan)
      return const Center(child: CircularProgressIndicator());
    if (_dataKepatuhan.isEmpty) {
      return const Center(child: Text("Belum ada riwayat kepatuhan"));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _dataKepatuhan.length,
      itemBuilder: (context, i) {
        final item = _dataKepatuhan[i];
        final namaPasien = item['nama_pasien'] ?? '-';
        final namaObat = item['nama_obat'] ?? '-';
        final waktu = item['waktu_notif'] ?? '-';
        final status = (item['status_kepatuhan'] ?? 'belum minum').toString();

        // Logika Warna Card:
        // Patuh (Sudah Minum) -> Card Hijau Full
        // Tidak Patuh (Telat Minum/Tidak Minum) -> Card Merah Full
        // Belum Minum -> Card Orange Full
        bool isPatuh = status.toLowerCase() == 'sudah minum' ||
            status.toLowerCase() == 'patuh';
        bool isTelat = status.toLowerCase() == 'telat minum' ||
            status.toLowerCase() == 'tidak patuh' ||
            status.toLowerCase() == 'tidak minum';

        String statusText = status.toUpperCase();
        if (isPatuh) {
          statusText = "PATUH";
        } else if (isTelat) {
          statusText = "TIDAK PATUH";
        } else {
          statusText = "BELUM MINUM";
        }

        Color cardBackgroundColor;
        if (isPatuh) {
          cardBackgroundColor = Colors.green;
        } else if (isTelat) {
          cardBackgroundColor = Colors.red;
        } else {
          cardBackgroundColor = Colors.orange;
        }

        return Card(
          color: cardBackgroundColor,
          elevation: 2,
          margin: const EdgeInsets.only(bottom: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  namaPasien,
                  style: const TextStyle(
                      fontSize: 14,
                      color: Colors.white,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  namaObat,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.white),
                ),
              ],
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: Text("Jadwal: $waktu",
                  style: const TextStyle(color: Colors.white)),
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white),
              ),
              child: Text(
                statusText,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
