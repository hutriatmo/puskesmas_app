import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/notification_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FormPage extends StatelessWidget {
  const FormPage({super.key});

  @override
  Widget build(BuildContext context) {
    const Color backgroundColor = Color(0xFFE9F8F5);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: backgroundColor,
        appBar: AppBar(
          backgroundColor: backgroundColor,
          elevation: 0,
          automaticallyImplyLeading: false,
          title: Container(
            height: 42,
            decoration: BoxDecoration(
              color: const Color(
                  0xFF138A72), // changed background to requested color
              borderRadius: BorderRadius.circular(30),
            ),
            child: TabBar(
              indicator: BoxDecoration(
                color:
                    const Color(0xFF1DBF92), // active pill color as requested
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
              ],
            ),
          ),
          centerTitle: true,
        ),
        body: const TabBarView(
          children: [FormGejala(), FormKeluhan()],
        ),
      ),
    );
  }
}

class FormGejala extends StatefulWidget {
  const FormGejala({super.key});

  @override
  State<FormGejala> createState() => _FormGejalaState();
}

class _FormGejalaState extends State<FormGejala> {
  final ApiService _api = ApiService();

  final TextEditingController _namaCtrl = TextEditingController();
  final TextEditingController _nikCtrl = TextEditingController();
  final TextEditingController _kkCtrl = TextEditingController();
  final TextEditingController _tglLahirCtrl = TextEditingController();
  final TextEditingController _alamatCtrl = TextEditingController();
  final TextEditingController _gejalaCtrl = TextEditingController();

  String? _jenisKelamin;
  bool? _statusHamil;
  String? _statusPengguna;

  bool _isLoading = false;

  void _showErrorSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  void _showSuccessDialog(String msg) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle,
                  color: Color(0xFF22BFA4), size: 60),
              const SizedBox(height: 16),
              Text(
                msg,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  color: Colors.black87,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    Future.delayed(const Duration(seconds: 1), () {
      Navigator.pop(context);
      // Navigate back to the main scaffold and select the Riwayat tab so the
      // bottom navigation bar remains visible. Also pass the inner Riwayat
      // tab index (0 = Gejala) so the page opens on the Gejala tab.
      Navigator.pushReplacementNamed(
        context,
        '/home',
        arguments: {'initialIndex': 2, 'initialRiwayatTab': 0},
      );
    });
  }

  @override
  void dispose() {
    _namaCtrl.dispose();
    _nikCtrl.dispose();
    _kkCtrl.dispose();
    _tglLahirCtrl.dispose();
    _alamatCtrl.dispose();
    _gejalaCtrl.dispose();
    super.dispose();
  }

  Future<void> _pilihTanggal(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().subtract(const Duration(days: 365 * 20)),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: Color(0xFF138A72)),
        ),
        child: child!,
      ),
    );

    if (picked != null) {
      setState(() {
        _tglLahirCtrl.text =
            "${picked.day.toString().padLeft(2, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.year}";
      });
    }
  }

  Future<void> _simpanData() async {
    if (_namaCtrl.text.isEmpty ||
        _tglLahirCtrl.text.isEmpty ||
        _jenisKelamin == null ||
        _statusPengguna == null ||
        _alamatCtrl.text.isEmpty ||
        _gejalaCtrl.text.isEmpty ||
        (_statusPengguna != 'Kontak Erat' && _nikCtrl.text.isEmpty) ||
        (_statusPengguna == 'Kontak Erat' && _kkCtrl.text.isEmpty)) {
      _showErrorSnack('Lengkapi semua field terlebih dahulu');
      return;
    }

    final payload = <String, dynamic>{
      'nama_pasien': _namaCtrl.text,
      'tanggal_lahir': _tglLahirCtrl.text,
      'jenis_kelamin': _jenisKelamin,
      'status_hamil':
          _jenisKelamin == 'P' ? (_statusHamil == true ? 'ya' : 'tidak') : null,
      'status_pengguna':
          _statusPengguna == 'Kontak Erat' ? 'kontak_erat' : 'pasien',
      'gejala': _gejalaCtrl.text,
      'status_gejala': 'Belum diverifikasi',
      'alamat': _alamatCtrl.text,
    };

    if (_statusPengguna == 'Kontak Erat') {
      payload['nomor_kk'] = _kkCtrl.text;
    } else {
      payload['nik'] = _nikCtrl.text;
    }

    final token = await _api.getToken();
    if (token == null) {
      _showErrorSnack(
          'Silakan masuk terlebih dahulu agar data terkait ke akun Anda');
      Navigator.pushNamed(context, '/login');
      return;
    }

    setState(() => _isLoading = true);
    try {
      final res = await _api.savePasien(payload);
      setState(() => _isLoading = false);

      if (res['success'] == true) {
        final idPasien = res['data']?['id_pasien'];
        if (idPasien != null && _gejalaCtrl.text.isNotEmpty) {
          setState(() => _isLoading = true);
          final gejalaPayload = {
            'id_pasien': idPasien,
            'jenis': 'gejala',
            'catatan': _gejalaCtrl.text,
          };
          final gejalaRes = await _api.submitGejala(gejalaPayload);
          setState(() => _isLoading = false);

          if (gejalaRes['status'] != true) {
            final msg = gejalaRes['message'] ?? gejalaRes.toString();
            _showErrorSnack('Gejala gagal disimpan: $msg');
            return;
          }

          // Simpan ID gejala terakhir untuk tracking notif
          final gejalaId = gejalaRes['data']?['id'] ?? gejalaRes['id'];
          if (gejalaId != null) {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setInt('last_submitted_gejala_id', gejalaId);
          }
        }

        _namaCtrl.clear();
        _nikCtrl.clear();
        _kkCtrl.clear();
        _tglLahirCtrl.clear();
        _alamatCtrl.clear();
        _gejalaCtrl.clear();
        setState(() {
          _jenisKelamin = null;
          _statusHamil = null;
          _statusPengguna = null;
        });

        _showSuccessDialog('Data anda berhasil disimpan!');
      } else {
        final msg = res['message'] ?? res.toString();
        _showErrorSnack('Gagal menyimpan: $msg');
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showErrorSnack('Error koneksi: $e');
    }
  }

  Widget _buildTextField(String label, TextEditingController ctrl,
      {Widget? suffixIcon, int maxLines = 1}) {
    const Color primaryColor = Color(0xFF138A72);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: ctrl,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          suffixIcon: suffixIcon,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide:
                BorderSide(color: primaryColor.withOpacity(0.5), width: 1),
          ),
          focusedBorder: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
            borderSide: BorderSide(color: primaryColor, width: 1.5),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryColor = Color(0xFF138A72);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Form Gejala',
              style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: primaryColor)),
          const SizedBox(height: 8),
          const Text('Status Pengguna'),
          Row(
            children: [
              Radio<String>(
                value: 'Pasien',
                groupValue: _statusPengguna,
                onChanged: (val) => setState(() => _statusPengguna = val),
              ),
              const Text('Pasien'),
              Radio<String>(
                value: 'Kontak Erat',
                groupValue: _statusPengguna,
                onChanged: (val) => setState(() => _statusPengguna = val),
              ),
              const Text('Kontak Erat'),
            ],
          ),
          _buildTextField('Nama', _namaCtrl),
          if (_statusPengguna != null) ...[
            if (_statusPengguna == 'Kontak Erat')
              _buildTextField('Nomor KK', _kkCtrl)
            else
              _buildTextField('NIK', _nikCtrl),
          ],
          GestureDetector(
            onTap: () => _pilihTanggal(context),
            child: AbsorbPointer(
              child: _buildTextField('Tanggal Lahir', _tglLahirCtrl,
                  suffixIcon: const Icon(Icons.calendar_today)),
            ),
          ),
          _buildTextField('Alamat', _alamatCtrl),
          const SizedBox(height: 8),
          const Text('Jenis Kelamin'),
          Row(
            children: [
              Radio<String>(
                value: 'L',
                groupValue: _jenisKelamin,
                onChanged: (val) {
                  setState(() {
                    _jenisKelamin = val;
                    _statusHamil = null;
                  });
                },
              ),
              const Text('Laki-laki'),
              Radio<String>(
                value: 'P',
                groupValue: _jenisKelamin,
                onChanged: (val) {
                  setState(() {
                    _jenisKelamin = val;
                  });
                },
              ),
              const Text('Perempuan'),
            ],
          ),
          if (_jenisKelamin == 'P') ...[
            const Text('Status Hamil'),
            Row(
              children: [
                Radio<bool>(
                  value: true,
                  groupValue: _statusHamil,
                  onChanged: (val) => setState(() => _statusHamil = val),
                ),
                const Text('Ya'),
                Radio<bool>(
                  value: false,
                  groupValue: _statusHamil,
                  onChanged: (val) => setState(() => _statusHamil = val),
                ),
                const Text('Tidak'),
              ],
            ),
          ],
          const SizedBox(height: 8),
          _buildTextField('Gejala yang dialami', _gejalaCtrl, maxLines: 3),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _isLoading ? null : _simpanData,
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: _isLoading
                ? const CircularProgressIndicator(color: Colors.white)
                : const Text('Simpan', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

class FormKeluhan extends StatefulWidget {
  const FormKeluhan({super.key});

  @override
  State<FormKeluhan> createState() => _FormKeluhanState();
}

class _FormKeluhanState extends State<FormKeluhan> {
  final ApiService _api = ApiService();
  final TextEditingController _keluhanCtrl = TextEditingController();
  bool _isLoading = false;
  List<dynamic> _pasiens = [];
  int? _selectedPasienId;
  bool _loadingPasiens = true;

  List<dynamic> _reseps = [];
  bool _loadingReseps = true;
  int? _selectedResepId;

  @override
  void initState() {
    super.initState();
    _loadPasiens();
    _loadReseps();
  }

  void _showErrorSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  void _showSuccessDialog(String msg) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle,
                  color: Color(0xFF22BFA4), size: 60),
              const SizedBox(height: 16),
              Text(
                msg,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  color: Colors.black87,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    Future.delayed(const Duration(seconds: 1), () {
      Navigator.pop(context);
      // Navigate back to MainPage and open Riwayat -> Keluhan (tab index 1)
      Navigator.pushReplacementNamed(context, '/home',
          arguments: {'initialIndex': 2, 'initialRiwayatTab': 1});
    });
  }

  @override
  void dispose() {
    _keluhanCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPasiens() async {
    setState(() => _loadingPasiens = true);
    try {
      final res = await _api.getPasienList();
      if (res['success'] == true && res['data'] is List) {
        setState(() => _pasiens = List<dynamic>.from(res['data']));
      }
    } catch (_) {}
    setState(() => _loadingPasiens = false);
  }

  Future<void> _loadReseps() async {
    setState(() => _loadingReseps = true);
    try {
      final res = await _api.getMyResep();
      setState(() => _reseps = List<dynamic>.from(res['data']));
    } catch (_) {}
    setState(() => _loadingReseps = false);
  }

  Future<void> _simpanKeluhan() async {
    final text = _keluhanCtrl.text.trim();
    if (_selectedResepId == null) {
      _showErrorSnack('Pilih pasien dan resep terlebih dahulu');
      return;
    }
    if (text.isEmpty) {
      _showErrorSnack('Isi keluhan terlebih dahulu');
      return;
    }

    setState(() => _isLoading = true);
    final payload = <String, dynamic>{
      'keluhan': text,
      'id_pasien': _selectedPasienId,
      'id_resep': _selectedResepId,
    };
    try {
      

      final res = await _api.saveKeluhan(payload);
      setState(() => _isLoading = false);

      if (res['success'] == true) {
        _showSuccessDialog('Keluhan berhasil disimpan');
        _keluhanCtrl.clear();
      } else {
        final msg = res['message'] ?? res.toString();
        _showErrorSnack('Gagal menyimpan keluhan: $msg');
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showErrorSnack('Error saat menyimpan: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryColor = Color(0xFF138A72);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Form Keluhan',
              style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: primaryColor)),
          const SizedBox(height: 8),
          // Dropdown: pilih pasien + resep (item berasal dari resep milik pengguna)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _loadingReseps
                ? const SizedBox(
                    height: 60,
                    child: Center(child: CircularProgressIndicator()))
                : DropdownButtonFormField<int>(
                    isExpanded: true,
                    value: _selectedResepId,
                    decoration: InputDecoration(
                      labelText: 'Pilih Pasien — Obat',
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                          vertical: 14, horizontal: 16),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                            color: primaryColor.withOpacity(0.5), width: 1),
                      ),
                      focusedBorder: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                        borderSide: BorderSide(color: primaryColor, width: 1.5),
                      ),
                    ),
                    items: _reseps.map<DropdownMenuItem<int>>((r) {
                      final idResep = r['id_resep'];
                      final namaPasien = r['nama_pasien'] ?? '-';
                      final namaObat = r['nama_obat'] ?? '-';

                      return DropdownMenuItem<int>(
                        value: idResep,
                        child: Text('$namaPasien — $namaObat'),
                      );
                    }).toList(),
                    onChanged: (val) {
                      setState(() {
                        _selectedResepId = val;

                        final match = _reseps.firstWhere(
                          (r) => r['id_resep'].toString() == val.toString(),
                          orElse: () => null,
                        );

                        if (match != null) {
                          _selectedPasienId = match['id_pasien'];
                        }
                      });
                    },
                  ),
          ),

          const SizedBox.shrink(),

          const SizedBox.shrink(),
          TextField(
            controller: _keluhanCtrl,
            maxLines: 6,
            decoration: InputDecoration(
              hintText: 'Tulis efek samping atau keluhan di sini...',
              filled: true,
              fillColor: Colors.white,
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide:
                    BorderSide(color: primaryColor.withOpacity(0.5), width: 1),
              ),
              focusedBorder: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
                borderSide: BorderSide(color: primaryColor, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _isLoading ? null : _simpanKeluhan,
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: _isLoading
                ? const CircularProgressIndicator(color: Colors.white)
                : const Text('Simpan', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
