import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/fcm_service.dart';
import 'obat.dart';

class NotifikasiPage extends StatefulWidget {
  const NotifikasiPage({super.key});

  @override
  State<NotifikasiPage> createState() => _NotifikasiPageState();
}

class _NotifikasiPageState extends State<NotifikasiPage> {
  final ApiService _api = ApiService();
  List<dynamic> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _api.getNotifications();
      List<dynamic> parsed = [];

      final data = res['data'];
      if (data is Map) {
        final inner = data['data']; // daftar notifikasi
        if (inner is List) parsed = List<dynamic>.from(inner);
      }
    
      setState(() => _items = parsed);
      
      // Update badge count
      final unreadCount = parsed.where((item) => item['is_read'] == false).length;
      FcmService().unseenCount.value = unreadCount;
    } catch (_) {
      setState(() => _items = []);
    }

    if (mounted) setState(() => _loading = false);
  }

  String _formatDate(dynamic raw) {
    if (raw == null) return '-';
    try {
      final dt = DateTime.tryParse(raw.toString());
      if (dt != null)
        return '${dt.day.toString().padLeft(2, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
      return raw.toString();
    } catch (_) {
      return raw.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_today),
            onPressed: () {
              Navigator.pushNamed(context, '/home', arguments: {'initialIndex': 3});
            },
            tooltip: 'Lihat Jadwal',
          ),
          IconButton(
            icon: const Icon(Icons.medical_services),
            onPressed: () {
              Navigator.pushNamed(context, '/home', arguments: {'initialIndex': 2, 'initialRiwayatTab': 2});
            },
            tooltip: 'Lihat Resep',
          ),
          // Hapus Semua (red text)
          TextButton(
            onPressed: _items.isEmpty
                ? null
                : () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Hapus Semua'),
                        content: const Text(
                            'Yakin ingin menghapus semua notifikasi?'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Batal')),
                          TextButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Hapus',
                                  style: TextStyle(color: Colors.red))),
                        ],
                      ),
                    );
                    if (ok == true) await _deleteAll();
                  },
            child:
                const Text('Hapus Semua', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _items.isEmpty
                ? const Center(child: Text('Belum ada notifikasi'))
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _items.length,
                      itemBuilder: (context, i) {
                        final it = _items[i] as Map<String, dynamic>;

                        print(it);
                        final title = it['title'] ??
                            it['judul'] ??
                            it['notification_title'] ??
                            'Notifikasi';
                        final body = it['body'] ??
                            it['message'] ??
                            it['notification_body'] ??
                            '';

                        final time = it['created_at'] ??
                            it['date'] ??
                            it['tanggal'] ??
                            '';

                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Stack(
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(title.toString(),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16)),
                                    const SizedBox(height: 6),
                                    Text(body.toString()),
                                    const SizedBox(height: 8),
                                    Text(_formatDate(time),
                                        style: const TextStyle(
                                            color: Colors.grey, fontSize: 12)),
                                  ],
                                ),
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // Navigation button based on notification type
                                      IconButton(
                                        onPressed: () {
                                          final type = it['type'] ?? '';
                                          print('DEBUG: Notification type = "$type"'); // DEBUG
                                          switch (type) {
                                            case 'gejala_update':
                                            case 'gejala_confirmed':
                                            case 'gejala_rejected':
                                            case 'gejala':
                                              print('DEBUG: Navigating to RiwayatPage tab Gejala for $type'); // DEBUG
                                              Navigator.pushNamed(context, '/home', arguments: {'initialIndex': 2, 'initialRiwayatTab': 0});
                                              break;
                                            case 'diagnosa':
                                              Navigator.pushNamed(context, '/home', arguments: {'initialIndex': 2, 'initialRiwayatTab': 2});
                                              break;
                                            case 'diagnosa_baru':
                                              Navigator.pushNamed(context, '/home', arguments: {'initialIndex': 2, 'initialRiwayatTab': 2});
                                              break;
                                            case 'keluhan':
                                            case 'cek_efek_samping':
                                            case 'catatan_keluhan':
                                              Navigator.pushNamed(context, '/home', arguments: {'initialIndex': 2, 'initialRiwayatTab': 1});
                                              break;
                                            case 'resep_baru':
                                              print('DEBUG: Navigating to ObatPage for resep_baru'); // DEBUG
                                              Navigator.push(context, MaterialPageRoute(builder: (context) => const ObatPage()));
                                              break;
                                            case 'jadwal_dokter':
                                            case 'jadwal_baru':
                                              Navigator.pushNamed(context, '/home', arguments: {'initialIndex': 3});
                                              break;
                                            default:
                                              print('DEBUG: Default navigation - type "$type" not recognized'); // DEBUG
                                              // Default to home
                                              Navigator.pushNamed(context, '/home');
                                              break;
                                          }
                                        },
                                        icon: const Icon(Icons.visibility, color: Colors.blue),
                                        tooltip: 'Lihat Detail',
                                      ),
                                      IconButton(
                                        onPressed: () async {
                                          final confirm = await showDialog<bool>(
                                            context: context,
                                            builder: (ctx) => AlertDialog(
                                              title: const Text('Hapus Notifikasi'),
                                              content: const Text(
                                                  'Yakin ingin menghapus notifikasi ini?'),
                                              actions: [
                                                TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(ctx, false),
                                                    child: const Text('Batal')),
                                                TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(ctx, true),
                                                    child: const Text('Hapus',
                                                        style: TextStyle(
                                                            color: Colors.red))),
                                              ],
                                            ),
                                          );
                                          if (confirm == true)
                                            await _deleteSingle(i);
                                        },
                                        icon: const Icon(Icons.delete,
                                            color: Colors.red),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
      ),
    );
  }

  Future<void> _deleteAll() async {
    // Try server-side mark all as read if available, then clear local list
    try {
      final res = await _api.markAllAsRead();
      // ignore server response details for now
    } catch (_) {}
    if (mounted) {
      setState(() => _items = []);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Semua notifikasi dihapus')));
    }
  }

  Future<void> _deleteSingle(int index) async {
    if (index < 0 || index >= _items.length) return;
    final it = _items[index] as Map<String, dynamic>;
    // Attempt to mark as read on server if id is available
    try {
      final id = it['id'] ?? it['notification_id'] ?? it['id_notifikasi'];
      if (id != null) {
        final nid = int.tryParse(id.toString());
        if (nid != null) await _api.markAsRead(nid);
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _items.removeAt(index);
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Notifikasi dihapus')));
    }
  }
}
