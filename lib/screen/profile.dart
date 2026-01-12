import 'package:flutter/material.dart';
// image_picker not required for predefined avatar choices
import '../services/api_service.dart';
import 'ttgaplikasi.dart';
import 'login.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final ApiService _api = ApiService();
  // ImagePicker instance removed because we only use predefined avatars here.

  Map<String, dynamic>? _user;
  bool _loading = true;
  bool _uploading = false;
  String? _lastChoice; // Simpan pilihan terakhir

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    setState(() => _loading = true);
    final res = await _api.getUser();
    if (res['success'] == true && res['data'] != null) {
      setState(() {
        _user = res['data'];
        _loading = false;
        // Derive the current avatar choice from the returned avatar path so
        // the UI can hide the already-selected option.
        final avatar = _user?['avatar'] as String?;
        if (avatar == null || avatar.trim().isEmpty) {
          _lastChoice = 'default';
        } else if (avatar.contains('perempuan')) {
          _lastChoice = 'perempuan';
        } else if (avatar.contains('laki')) {
          _lastChoice = 'laki';
        } else {
          // Unknown remote avatar — don't hide any options
          _lastChoice = null;
        }
      });
    } else if (res['name'] != null || res['nama_pengguna'] != null) {
      setState(() {
        _user = res;
        _loading = false;
      });
    } else {
      setState(() => _loading = false);
    }
  }

  Future<void> _showPopup({
    required bool success,
    required String message,
  }) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        elevation: 6,
        backgroundColor: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                success ? Icons.check_circle_rounded : Icons.cancel_rounded,
                color: success ? const Color(0xFF22BFA4) : Colors.redAccent,
                size: 64,
              ),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: success ? const Color(0xFF138A72) : Colors.redAccent,
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
    await Future.delayed(const Duration(milliseconds: 1500));
    if (context.mounted) Navigator.pop(context);
  }

  Future<void> _chooseAvatar() async {
    final allChoices = {
      'default': 'Gunakan default',
      'laki': 'Laki-laki',
      'perempuan': 'Perempuan',
    };

    // Determine current avatar choice from loaded user if available. This
    // ensures we don't show the option that is already in use.
    String? currentChoice = _lastChoice;
    try {
      final avatar = _user?['avatar'] as String?;
      if (avatar == null || avatar.trim().isEmpty) {
        currentChoice = 'default';
      } else if (avatar.contains('perempuan')) {
        currentChoice = 'perempuan';
      } else if (avatar.contains('laki')) {
        currentChoice = 'laki';
      }
    } catch (_) {
      // ignore and fallback to _lastChoice
    }

    final availableChoices = Map.of(allChoices);
    if (currentChoice != null) availableChoices.remove(currentChoice);

    final choice = await showDialog<String?>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Pilih Foto Profil'),
        children: [
          ...availableChoices.entries.map(
            (entry) => SimpleDialogOption(
              onPressed: () => Navigator.pop(context, entry.key),
              child: Text(entry.value),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, null),
            child: const Text('Batal'),
          ),
        ],
      ),
    );

    if (choice == null) return;

    setState(() => _uploading = true);
    final res = await _api.setProfileAvatarChoice(choice);
    setState(() => _uploading = false);

    if (res['success'] == true) {
      _lastChoice = choice;
      await _loadUser();
      await _showPopup(success: true, message: 'Foto profil berhasil diupdate');
    } else {
      await _showPopup(
        success: false,
        message: 'Gagal update avatar: ${res['message'] ?? 'Terjadi kesalahan'}',
      );
    }
  }

  Future<void> _editName() async {
    final TextEditingController ctrl = TextEditingController(
        text: _user?['nama_pengguna'] ?? _user?['name'] ?? '');
    final val = await showDialog<String?>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ubah Nama'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: 'Nama'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, ctrl.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (val == null || val.isEmpty) return;
    final res = await _api.updateProfile({'nama_pengguna': val});
    if (res['success'] == true) {
      await _showPopup(success: true, message: 'Nama berhasil diperbarui');
      await _loadUser();
    } else {
      await _showPopup(
        success: false,
        message: 'Gagal memperbarui nama: ${res['message'] ?? 'Terjadi kesalahan'}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color backgroundColor = Color(0xFFE9F8F5);

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF138A72), Color(0xFF22BFA4)],
          ),
        ),
        child: Column(   // <── SAFEAREA DIHAPUS & DIGANTI INI
          children: [
            const SizedBox(height: 30),
            _loading
                ? const CircularProgressIndicator(color: Colors.white)
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          CircleAvatar(
                            radius: 55,
                            backgroundColor: Colors.white,
                            child: ClipOval(
                              child: _user != null &&
                                      _user!['avatar'] != null &&
                                      (_user!['avatar'] as String)
                                          .trim()
                                          .isNotEmpty
                                  ? Image.network(
                                      _api.getFullUrl(_user!['avatar']),
                                      width: 110,
                                      height: 110,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) =>
                                          Image.asset(
                                        'assets/profile.png',
                                        width: 110,
                                        height: 110,
                                        fit: BoxFit.cover,
                                      ),
                                    )
                                  : Image.asset(
                                      'assets/profile.png',
                                      width: 110,
                                      height: 110,
                                      fit: BoxFit.cover,
                                    ),
                            ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: InkWell(
                              onTap: _uploading ? null : _chooseAvatar,
                              child: CircleAvatar(
                                radius: 18,
                                backgroundColor: Colors.white,
                                child: _uploading
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child:
                                            CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(Icons.camera_alt,
                                        size: 18, color: Color(0xFF138A72)),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _user?['nama_pengguna'] ?? _user?['name'] ?? '-',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: _editName,
                            child: const Icon(Icons.edit,
                                color: Colors.white, size: 18),
                          ),
                        ],
                      ),
                      Text(
                        _user?['email'] ?? '',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
            const SizedBox(height: 30),
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(40),
                    topRight: Radius.circular(40),
                  ),
                ),
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                  children: [
                    _buildMenuItem(Icons.info_outline, "Tentang Aplikasi", () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const TtgAplikasi()),
                      );
                    }),
                    _buildMenuItem(Icons.logout, "Keluar", () {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (context) => const LoginPage()),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem(IconData icon, String title, VoidCallback onTap) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      margin: const EdgeInsets.symmetric(vertical: 8),
      elevation: 3,
      child: ListTile(
        leading: Icon(icon, color: const Color(0xFF138A72)),
        title: Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        ),
        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
        onTap: onTap,
      ),
    );
  }
}