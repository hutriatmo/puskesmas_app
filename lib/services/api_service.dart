import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:obatku/services/fcm_service.dart';

// // const String BASE_API_URL = "http://192.168.100.33:8000/api";
// const String BASE_API_URL = "http://192.168.43.126:8000/api";
const String BASE_API_URL = "http://192.168.18.123:8000/api";

class ApiService {
  late final String baseUrl;
  final FlutterSecureStorage storage = const FlutterSecureStorage();
  final FcmService fcmService = FcmService();
  // Candidate base URLs used as fallbacks when network errors occur.
  // Order: primary BASE_API_URL, localhost (for adb reverse), emulator host.
  late final List<String> _candidateBases;

  ApiService() {
    if (kIsWeb) {
      baseUrl = BASE_API_URL; // web can use the same base; change if needed
    } else if (Platform.isAndroid) {
      baseUrl = BASE_API_URL;
    } else if (Platform.isIOS) {
      baseUrl = BASE_API_URL;
    } else {
      baseUrl = BASE_API_URL;
    }
    _candidateBases = [
      baseUrl,
      "http://127.0.0.1:8000/api",
      "http://10.0.2.2:8000/api"
    ];
  }

  // Helper: try GET against candidate base URLs when a SocketException occurs.
  Future<http.Response> _getWithFallback(String path,
      {Map<String, String>? headers}) async {
    SocketException? lastSocketEx;
    for (final b in _candidateBases) {
      final uri = Uri.parse(
          b.endsWith('/') ? b + path.replaceFirst('/', '') : b + path);
      try {
        final resp = await http.get(uri, headers: headers);
        return resp;
      } catch (e) {
        if (e is SocketException) {
          lastSocketEx = e;
          // try next candidate
          continue;
        }
        rethrow; // other errors should bubble up
      }
    }
    // if we reach here, all candidates failed with SocketException
    throw lastSocketEx ?? SocketException('No route to host');
  }

  // Helper: try POST against candidate base URLs when a SocketException occurs.
  Future<http.Response> _postWithFallback(String path,
      {Map<String, String>? headers, Object? body}) async {
    SocketException? lastSocketEx;
    for (final b in _candidateBases) {
      final uri = Uri.parse(
          b.endsWith('/') ? b + path.replaceFirst('/', '') : b + path);
      try {
        final resp = await http.post(uri, headers: headers, body: body);
        return resp;
      } catch (e) {
        if (e is SocketException) {
          lastSocketEx = e;
          continue;
        }
        rethrow;
      }
    }
    throw lastSocketEx ?? SocketException('No route to host');
  }

  /// Return base origin (without the /api suffix) so UI can build full URLs
  String get baseOrigin {
    if (baseUrl.endsWith('/api'))
      return baseUrl.substring(0, baseUrl.length - 4);
    return baseUrl;
  }

  /// Ensure a returned server path (like "/storage/avatars/...") becomes a full
  /// URL the client can use. If [path] already looks absolute, return as-is.
  String getFullUrl(String? path) {
    if (path == null) return '';
    final p = path.trim();
    if (p.startsWith('http://') || p.startsWith('https://')) return p;
    if (p.startsWith('/')) return baseOrigin + p;
    // fallback: assume relative to API origin
    return '$baseOrigin/$p';
  }

  /// ðŸ”¹ Login user
  Future<Map<String, dynamic>> login(String username, String password) async {
    try {
      // Get FCM token
      final fcmToken = fcmService.fcmToken ?? await fcmService.getStoredToken();

      // Send both 'identifier' and 'nama_pengguna' to maximize compatibility
      final response = await _postWithFallback(
        "/login",
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
        },
        body: jsonEncode({
          "identifier": username,
          "nama_pengguna": username,
          "kata_sandi": password,
          "fcm_token": fcmToken,
          "device_type": Platform.isAndroid ? "android" : "ios",
        }),
      );

      // Debug
      print('🟢 [LOGIN] status: ${response.statusCode}');
      print('🟢 [LOGIN] body: ${response.body}');

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        await storage.write(key: 'token', value: data['data']['token']);
        await storage.write(
            key: 'user', value: jsonEncode(data['data']['user']));
      }

      return data;
    } catch (e) {
      print('ðŸ”´ [LOGIN ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Login Google
  Future<Map<String, dynamic>> googleLogin(
      String name, String email, String googleId,
      {String? avatar}) async {
    try {
      // Get FCM token
      final fcmToken = fcmService.fcmToken ?? await fcmService.getStoredToken();

      final response = await _postWithFallback(
        "/google-login",
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
        },
        body: jsonEncode({
          "nama_pengguna": name,
          "email": email,
          "google_id": googleId,
          "avatar": avatar,
          "fcm_token": fcmToken,
          "device_type": Platform.isAndroid ? "android" : "ios",
        }),
      );

      print('🟢 [GOOGLE LOGIN] ${response.body}');
      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        await storage.write(key: 'token', value: data['data']['token']);
      }

      return data;
    } catch (e) {
      print('ðŸ”´ [GOOGLE LOGIN ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// Login with Google ID token (server-side verification)
  /// Sends POST to /auth/google/token with body { "token": idToken }
  /// Returns the server 'data' map (which should contain 'user' and 'token') on success.
  /// Throws an Exception if the request fails (status != 200) or server returns success=false.
  Future<Map<String, dynamic>> loginWithGoogle(String idToken) async {
    try {
      final uri = Uri.parse("$baseUrl/auth/google/token");
      final response = await http.post(
        uri,
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
        },
        body: jsonEncode({"token": idToken}),
      );

      // Debug
      print(
          '🟢 [LOGIN WITH GOOGLE] status=${response.statusCode} body=${response.body}');

      if (response.statusCode != 200) {
        throw Exception(
            'Google login failed: ${response.statusCode} ${response.body}');
      }

      final body = jsonDecode(response.body);
      if (body is Map && body['success'] == true && body['data'] != null) {
        // Persist token to secure storage
        try {
          final token = body['data']['token'];
          if (token != null) await storage.write(key: 'token', value: token);
        } catch (_) {}
        return Map<String, dynamic>.from(body['data']);
      }

      throw Exception('Google login failed: ${response.body}');
    } catch (e) {
      print('🔴 [LOGIN WITH GOOGLE ERROR] $e');
      rethrow;
    }
  }

  /// ðŸ”¹ Register user baru
  Future<Map<String, dynamic>> register(
      String username, String password, String role) async {
    try {
      // Many backends expect form-url-encoded registration payload.
      final response = await http.post(
        Uri.parse("$baseUrl/register"),
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/x-www-form-urlencoded",
        },
        body: {
          "nama_pengguna": username,
          "kata_sandi": password,
          "role": role,
        },
      );

      print('ðŸŸ¢ [REGISTER] status: ${response.statusCode}');
      print('ðŸŸ¢ [REGISTER] body: ${response.body}');

      return jsonDecode(response.body);
    } catch (e) {
      print('ðŸ”´ [REGISTER ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Logout user
  Future<void> logout() async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null) return;

      await http.post(
        Uri.parse("$baseUrl/logout"),
        headers: {
          "Accept": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      await storage.delete(key: 'token');
      await fcmService.clearToken();
    } catch (e) {
      print('ðŸ”´ [LOGOUT ERROR] $e');
    }
  }

  /// ðŸ”¹ Update FCM Token
  Future<Map<String, dynamic>> updateFcmToken(String fcmToken) async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null) {
        return {"success": false, "message": "Token tidak ditemukan"};
      }

      final response = await http.post(
        Uri.parse("$baseUrl/update-fcm-token"),
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "fcm_token": fcmToken,
          "device_type": Platform.isAndroid ? "android" : "ios",
        }),
      );

      print('ðŸŸ¢ [UPDATE FCM TOKEN] ${response.body}');
      return jsonDecode(response.body);
    } catch (e) {
      print('ðŸ”´ [UPDATE FCM TOKEN ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Test autentikasi dengan endpoint /user
  Future<Map<String, dynamic>> testAuth() async {
    try {
      print('🟢 [TEST AUTH] Testing authentication with /user endpoint');

      final token = await storage.read(key: 'token');
      if (token == null) {
        print('🔴 [TEST AUTH ERROR] No token found');
        return {"success": false, "message": "Token tidak ditemukan"};
      }

      final response = await _getWithFallback(
        "/user",
        headers: {
          "Authorization": "Bearer $token",
          "Accept": "application/json",
        },
      );

      print('🟢 [TEST AUTH] Status: ${response.statusCode}');
      print('🟢 [TEST AUTH] Response: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {"success": true, "data": data};
      } else {
        return {
          "success": false,
          "message": "Auth failed with status ${response.statusCode}"
        };
      }
    } catch (e) {
      print('🔴 [TEST AUTH ERROR] $e');
      return {"success": false, "message": "Error: $e"};
    }
  }

  /// ðŸ”¹ Get current user data
  Future<Map<String, dynamic>> getUser() async {
    try {
      print('🟢 [GET USER] Fetching current user data');

      final token = await storage.read(key: 'token');
      if (token == null) {
        print('🔴 [GET USER ERROR] No token found');
        return {"success": false, "message": "Token tidak ditemukan"};
      }

      final response = await _getWithFallback(
        "/user",
        headers: {
          "Authorization": "Bearer $token",
          "Accept": "application/json",
        },
      );

      print('🟢 [GET USER] Status: ${response.statusCode}');
      print('🟢 [GET USER] Response: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {"success": true, "data": data};
      } else {
        return {
          "success": false,
          "message": "Failed to get user with status ${response.statusCode}"
        };
      }
    } catch (e) {
      print('🔴 [GET USER ERROR] $e');
      return {"success": false, "message": "Error: $e"};
    }
  }

  /// Return raw token from secure storage (may be null). Useful for debugging.
  Future<String?> getToken() async {
    try {
      return await storage.read(key: 'token');
    } catch (e) {
      return null;
    }
  }

  // =================== NOTIFICATIONS API ===================

  /// ðŸ”¹ Get all notifications
  Future<Map<String, dynamic>> getNotifications() async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null) {
        return {"success": false, "message": "Token tidak ditemukan"};
      }

      final response = await http.get(
        Uri.parse("$baseUrl/notifications"),
        headers: {
          "Authorization": "Bearer $token",
          "Accept": "application/json",
        },
      );

      print('ðŸŸ¢ [GET NOTIFICATIONS] ${response.body}');
      return jsonDecode(response.body);
    } catch (e) {
      print('ðŸ”´ [GET NOTIFICATIONS ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Get unread notification count
  Future<Map<String, dynamic>> getUnreadCount() async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null) {
        return {"success": false, "message": "Token tidak ditemukan"};
      }

      final response = await http.get(
        Uri.parse("$baseUrl/notifications/unread-count"),
        headers: {
          "Authorization": "Bearer $token",
          "Accept": "application/json",
        },
      );

      return jsonDecode(response.body);
    } catch (e) {
      print('ðŸ”´ [GET UNREAD COUNT ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Mark notification as read
  Future<Map<String, dynamic>> markAsRead(int notificationId) async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null) {
        return {"success": false, "message": "Token tidak ditemukan"};
      }

      final response = await http.post(
        Uri.parse("$baseUrl/notifications/$notificationId/mark-as-read"),
        headers: {
          "Authorization": "Bearer $token",
          "Accept": "application/json",
        },
      );

      return jsonDecode(response.body);
    } catch (e) {
      print('ðŸ”´ [MARK AS READ ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Mark all notifications as read
  Future<Map<String, dynamic>> markAllAsRead() async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null) {
        return {"success": false, "message": "Token tidak ditemukan"};
      }

      final response = await http.post(
        Uri.parse("$baseUrl/notifications/mark-all-as-read"),
        headers: {
          "Authorization": "Bearer $token",
          "Accept": "application/json",
        },
      );

      return jsonDecode(response.body);
    } catch (e) {
      print('ðŸ”´ [MARK ALL AS READ ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  // =================== RESEP API ===================

  /// ðŸ”¹ Get my prescriptions
  Future<Map<String, dynamic>> getMyResep() async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null) {
        return {"success": false, "message": "Token tidak ditemukan"};
      }

      final response = await http.get(
        Uri.parse("$baseUrl/resep/my-resep"),
        headers: {
          "Authorization": "Bearer $token",
          "Accept": "application/json",
        },
      );

      print('ðŸŸ¢ [GET MY RESEP] ${response.body}');
      return jsonDecode(response.body);
    } catch (e) {
      print('ðŸ”´ [GET MY RESEP ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Get monitoring schedule for the logged-in pasien
  Future<Map<String, dynamic>> getMonitoringForMe() async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null)
        return {"success": false, "message": "Token tidak ditemukan"};

      final response = await http.get(
        Uri.parse("$baseUrl/monitoring/my"),
        headers: {
          "Authorization": "Bearer $token",
          "Accept": "application/json",
        },
      );

      print('ðŸŸ¢ [GET MONITORING] ${response.body}');
      return jsonDecode(response.body);
    } catch (e) {
      print('ðŸ”´ [GET MONITORING ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Mark a monitoring entry as taken (minum)
  Future<Map<String, dynamic>> markMonitoringTaken(int id) async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null)
        return {"success": false, "message": "Token tidak ditemukan"};

      final response = await http.post(
        Uri.parse("$baseUrl/monitoring/$id/mark-taken"),
        headers: {
          "Authorization": "Bearer $token",
          "Accept": "application/json",
        },
      );

      print(
          'ðŸŸ¢ [MARK MONITORING TAKEN] ${response.statusCode} ${response.body}');
      return jsonDecode(response.body);
    } catch (e) {
      print('ðŸ”´ [MARK MONITORING ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  // =================== HISTORY / PASIEN API ===================

  /// ðŸ”¹ Save pasien/form submission
  Future<Map<String, dynamic>> savePasien(Map<String, dynamic> payload) async {
    try {
      final token = await storage.read(key: 'token');

      final headers = {
        "Accept": "application/json",
        "Content-Type": "application/json",
      };

      String endpoint;
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
        // When authenticated, include id_pengguna in payload so server will associate pasien to this user
        try {
          final user = await getUser();
          // Handle both response formats: direct user data or wrapped in success/data
          Map<String, dynamic> userData;
          if (user['success'] == true && user['data'] is Map) {
            userData = user['data'] as Map<String, dynamic>;
          } else if (user['id_pengguna'] != null) {
            // Direct user data format
            userData = user;
          } else {
            userData = {};
          }

          final idPengguna = userData['id_pengguna'] is int
              ? userData['id_pengguna']
              : int.tryParse(userData['id_pengguna']?.toString() ?? '');
          if (idPengguna != null) {
            payload['id_pengguna'] = idPengguna;
            print('🟢 [SAVE PASIEN] Added id_pengguna: $idPengguna to payload');
          }
        } catch (e) {
          print('🔴 [SAVE PASIEN] Error getting user for id_pengguna: $e');
        }
        endpoint =
            "$baseUrl/pasien"; // use public pasien endpoint but include id_pengguna
      } else {
        endpoint = "$baseUrl/pasien"; // public path
      }

      // debug
      try {
        // ignore: avoid_print
        print(
            '🟢 [SAVE PASIEN] POST $endpoint headers=${headers.keys.toList()} payload=${payload.keys.toList()}');
      } catch (_) {}

      final response = await http.post(
        Uri.parse(endpoint),
        headers: headers,
        body: jsonEncode(payload),
      );

      // debug
      // ignore: avoid_print
      print(
          '🟢 [SAVE PASIEN] status: ${response.statusCode} body: ${response.body}');

      try {
        final data = jsonDecode(response.body);
        if (response.statusCode == 201 ||
            (data is Map && data['success'] == true)) {
          return {"success": true, "data": data['data'] ?? data};
        }
        return {"success": false, "message": data};
      } catch (_) {
        if (response.statusCode == 201) return {"success": true, "data": {}};
        return {"success": false, "message": response.body};
      }
    } catch (e) {
      print('ðŸ”´ [SAVE PASIEN ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Get pasien submission history
  Future<Map<String, dynamic>> getPasienHistory() async {
    try {
      final token = await storage.read(key: 'token');
      final headers = {"Accept": "application/json"};
      if (token != null) headers['Authorization'] = 'Bearer $token';

      // Prefer the authenticated gejala->riwayat endpoint which returns pasien items
      final response = await http.get(
        Uri.parse("$baseUrl/gejala/riwayat"),
        headers: headers,
      );

      print('📝 [GET PASIEN HISTORY] ${response.body}');
      if (response.statusCode == 200) {
        final parsed = jsonDecode(response.body);
        // API returns { status: true, message: '', data: [...] }
        final payload = (parsed is Map && parsed.containsKey('data'))
            ? parsed['data']
            : parsed;
        return {"success": true, "data": payload};
      }

      return {"success": false, "message": response.body};
    } catch (e) {
      print('ðŸ”´ [GET PASIEN HISTORY ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Get diagnosa history for a specific patient
  /// Calls: GET /api/diagnosa/riwayat?id_pasien=123
  Future<Map<String, dynamic>> getDiagnosaHistoryForPatient(
      int idPasien) async {
    try {
      final token = await storage.read(key: 'token');
      final headers = {"Accept": "application/json"};
      if (token != null) headers['Authorization'] = 'Bearer $token';

      final response = await http.get(
        Uri.parse("$baseUrl/diagnosa/riwayat?id_pasien=$idPasien"),
        headers: headers,
      );

      print('ðŸŸ¢ [GET DIAGNOSA HISTORY] ${response.body}');
      if (response.statusCode == 200) {
        return {"success": true, "data": jsonDecode(response.body)};
      }

      return {"success": false, "message": response.body};
    } catch (e) {
      print('ðŸ”´ [GET DIAGNOSA HISTORY ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  Future<Map<String, dynamic>> getKeluhanHistory(
      {int? idPasien, String? nik, String? nomorKk}) async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null) {
        return {"success": false, "message": "Token tidak ditemukan"};
      }

      final headers = {
        "Accept": "application/json",
        "Authorization": 'Bearer $token'
      };

      final query = <String>[];
      if (idPasien != null) query.add('id_pasien=$idPasien');
      if (nik != null) query.add('nik=$nik');
      if (nomorKk != null) query.add('nomor_kk=$nomorKk');
      final qs = query.isNotEmpty ? '?${query.join('&')}' : '';

      final response = await http.get(
        Uri.parse("$baseUrl/keluhan/riwayat$qs"),
        headers: headers,
      );

      print("$baseUrl/keluhan/riwayat$qs");

      print(
          'ðŸŸ¢ [GET KELUHAN HISTORY] ${response.statusCode} ${response.body}');
      return jsonDecode(response.body);
    } catch (e) {
      print('ðŸ”´ [GET KELUHAN HISTORY ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Get pasien list (for dropdowns)
  Future<Map<String, dynamic>> getPasienList(
      {bool submittedViaForm = true}) async {
    try {
      final token = await storage.read(key: 'token');
      final headers = {"Accept": "application/json"};
      if (token != null) headers['Authorization'] = 'Bearer $token';

      final response = await http.get(
        Uri.parse("$baseUrl/pasien"),
        headers: headers,
      );

      print('ðŸŸ¢ [GET PASIEN LIST] ${response.statusCode} ${response.body}');
      if (response.statusCode == 200) {
        final parsed = jsonDecode(response.body);
        final payload = (parsed is Map && parsed.containsKey('data'))
            ? parsed['data']
            : parsed;
        return {"success": true, "data": payload};
      }

      return {"success": false, "message": response.body};
    } catch (e) {
      print('ðŸ”´ [GET PASIEN LIST ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Save keluhan (from pasien app)
  /// Calls: POST /api/keluhan/submit
  Future<Map<String, dynamic>> saveKeluhan(Map<String, dynamic> payload) async {
    try {
      final token = await storage.read(key: 'token');
      final headers = {
        "Accept": "application/json",
        "Content-Type": "application/json",
      };
      if (token != null) headers['Authorization'] = 'Bearer $token';

      final response = await http.post(
        Uri.parse("$baseUrl/keluhan/submit"),
        headers: headers,
        body: jsonEncode(payload),
      );

      print('ðŸŸ¢ [SAVE KELUHAN] status: ${response.statusCode}');
      print('ðŸŸ¢ [SAVE KELUHAN] body: ${response.body}');

      if (response.statusCode == 201 || response.statusCode == 200) {
        return {"success": true, "data": jsonDecode(response.body)};
      }

      try {
        return {"success": false, "message": jsonDecode(response.body)};
      } catch (_) {
        return {"success": false, "message": response.body};
      }
    } catch (e) {
      print('ðŸ”´ [SAVE KELUHAN ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Submit gejala (from pasien app)
  /// Calls: POST /api/gejala/submit
  /// Payload: { id_pasien?: int, nik?: string, nomor_kk?: string, jenis: 'gejala'|'bukan_gejala', catatan?: string }
  Future<Map<String, dynamic>> submitGejala(
      Map<String, dynamic> payload) async {
    try {
      final token = await storage.read(key: 'token');
      final headers = {
        "Accept": "application/json",
        "Content-Type": "application/json"
      };
      if (token != null) headers['Authorization'] = 'Bearer $token';

      // Ensure payload contains required fields: jenis ('gejala'|'bukan_gejala') and catatan when jenis=gejala
      final response = await http.post(
        Uri.parse("$baseUrl/gejala/submit"),
        headers: headers,
        body: jsonEncode(payload),
      );

      print('ðŸŸ¢ [SUBMIT GEJALA] status: ${response.statusCode}');
      print('ðŸŸ¢ [SUBMIT GEJALA] body: ${response.body}');

      return jsonDecode(response.body);
    } catch (e) {
      print('ðŸ”´ [SUBMIT GEJALA ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Get gejala riwayat for a patient
  /// Calls: GET /api/gejala/riwayat?id_pasien=... or ?nik=... ?nomor_kk=...
  Future<Map<String, dynamic>> getGejalaRiwayat(
      {int? idPasien,
      String? nik,
      String? nomorKk,
      bool submittedViaForm = true}) async {
    try {
      final query = [];
      if (idPasien != null) query.add('id_pasien=$idPasien');
      if (nik != null) query.add('nik=$nik');
      if (nomorKk != null) query.add('nomor_kk=$nomorKk');
      // explicitly request only pasien submitted via form
      if (submittedViaForm) query.add('submitted_via_form=1');
      final qs = query.isNotEmpty ? '?${query.join('&')}' : '';
      final token = await storage.read(key: 'token');
      final headers = {"Accept": "application/json"};
      if (token != null) headers['Authorization'] = 'Bearer $token';

      // Call the dedicated gejala riwayat API
      final response = await http.get(
        Uri.parse("$baseUrl/gejala/riwayat$qs"),
        headers: headers,
      );

      print('ðŸŸ¢ [GET GEJALA RIWAYAT] ${response.body}');
      // The API returns JSON like { success: true, data: [...] }
      return jsonDecode(response.body);
    } catch (e) {
      print('ðŸ”´ [GET GEJALA RIWAYAT ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Get my diagnosa history (using authenticated pasien token)
  Future<Map<String, dynamic>> getMyDiagnosaHistory() async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null) {
        return {"success": false, "message": "Token tidak ditemukan"};
      }

      final response = await http.get(
        Uri.parse("$baseUrl/diagnosa/riwayat"),
        headers: {
          "Accept": "application/json",
          "Authorization": "Bearer $token"
        },
      );

      print('ðŸŸ¢ [GET MY DIAGNOSA HISTORY] ${response.body}');
      return jsonDecode(response.body);
    } catch (e) {
      print('ðŸ”´ [GET MY DIAGNOSA HISTORY ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Get diagnosa history (public/list)
  Future<Map<String, dynamic>> getDiagnosaHistory({int? idPasien}) async {
    try {
      final qs = idPasien != null ? '?id_pasien=$idPasien' : '';
      final response = await http.get(
        Uri.parse("$baseUrl/diagnosa/riwayat$qs"),
        headers: {"Accept": "application/json"},
      );

      print('ðŸŸ¢ [GET DIAGNOSA HISTORY] ${response.body}');
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }

      return {"success": false, "message": response.body};
    } catch (e) {
      print('ðŸ”´ [GET DIAGNOSA HISTORY ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Get diagnosa for patients owned by the authenticated pengguna
  /// Calls: GET /api/diagnosa/my-pasien
  Future<Map<String, dynamic>> getDiagnosaForMyPatients(
      {String? nama, String? nik}) async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null)
        return {"success": false, "message": "Token tidak ditemukan"};

      final qs = <String>[];
      if (nama != null && nama.isNotEmpty)
        qs.add('nama=${Uri.encodeComponent(nama)}');
      if (nik != null && nik.isNotEmpty)
        qs.add('nik=${Uri.encodeComponent(nik)}');
      final qstr = qs.isNotEmpty ? '?${qs.join('&')}' : '';

      final response = await http
          .get(Uri.parse('$baseUrl/diagnosa/my-pasien$qstr'), headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      });

      print(
          'ðŸŸ¢ [GET DIAGNOSA MY-PASIEN] ${response.statusCode} ${response.body}');
      return jsonDecode(response.body);
    } catch (e) {
      print('ðŸ”´ [GET DIAGNOSA MY-PASIEN ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ✅ Confirm gejala and add catatan (for petugas)
  /// Calls: POST /api/gejala/{id}/confirm
  Future<Map<String, dynamic>> confirmGejala(
      int gejalaId, String catatan) async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null) {
        return {
          "success": false,
          "message": "Token tidak ditemukan, silahkan login ulang."
        };
      }

      final response = await _postWithFallback(
        "/gejala/$gejalaId/confirm",
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({"catatan": catatan}),
      );

      print('🟢 [CONFIRM GEJALA] Status: ${response.statusCode}');
      print('🟢 [CONFIRM GEJALA] Body: ${response.body}');

      final data = jsonDecode(response.body);
      return data;
    } catch (e) {
      print('🔴 [CONFIRM GEJALA ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  Future<Map<String, dynamic>> rejectGejala(
      int gejalaId, String catatan) async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null) {
        return {
          "success": false,
          "message": "Token tidak ditemukan, silahkan login ulang."
        };
      }

      final response = await _postWithFallback(
        "/gejala/$gejalaId/reject",
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({"catatan": catatan}),
      );

      print('🟢 [REJECT GEJALA] Status: ${response.statusCode}');
      print('🟢 [REJECT GEJALA] Body: ${response.body}');

      final data = jsonDecode(response.body);
      return data;
    } catch (e) {
      print('🔴 [REJECT GEJALA ERROR] $e');
      return {"success": false, "message": "Error: $e"};
    }
  }

  // =================== PROFILE / USER UPDATES ===================

  /// ðŸ”¹ Update user profile (e.g., name, other fields)
  Future<Map<String, dynamic>> updateProfile(
      Map<String, dynamic> payload) async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null) {
        return {"success": false, "message": "Token tidak ditemukan"};
      }

      final response = await http.put(
        Uri.parse("$baseUrl/user/profile"),
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode(payload),
      );

      print('ðŸŸ¢ [UPDATE PROFILE] ${response.statusCode} ${response.body}');
      return jsonDecode(response.body);
    } catch (e) {
      print('ðŸ”´ [UPDATE PROFILE ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Upload profile photo
  Future<Map<String, dynamic>> uploadProfilePhoto(File file) async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null) {
        return {"success": false, "message": "Token tidak ditemukan"};
      }

      // Client-side safety: ensure file is not larger than 10MB before uploading
      try {
        final int bytes = await file.length();
        const int maxBytes = 10 * 1024 * 1024; // 10MB
        if (bytes > maxBytes) {
          return {
            "success": false,
            "message": "Ukuran file terlalu besar. Maksimum 10MB diperbolehkan."
          };
        }
      } catch (e) {
        // ignore length-check failure and proceed; server will also validate
      }

      final uri = Uri.parse("$baseUrl/user/photo");
      final request = http.MultipartRequest('POST', uri);
      request.headers['Authorization'] = 'Bearer $token';
      request.files.add(await http.MultipartFile.fromPath('photo', file.path));

      final streamed = await request.send();
      final respStr = await streamed.stream.bytesToString();

      print('ðŸŸ¢ [UPLOAD PHOTO] status=${streamed.statusCode} body=$respStr');

      if (streamed.statusCode == 200 || streamed.statusCode == 201) {
        return jsonDecode(respStr);
      }

      // try decode error
      try {
        return {"success": false, "message": jsonDecode(respStr)};
      } catch (_) {
        return {"success": false, "message": respStr};
      }
    } catch (e) {
      print('ðŸ”´ [UPLOAD PHOTO ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// ðŸ”¹ Set profile avatar to one of the predefined choices (e.g. 'laki.jpeg' or 'perempuan.jpeg' or 'default')
  /// This calls the same /user/photo endpoint but sends a JSON payload with avatar_choice.
  Future<Map<String, dynamic>> setProfileAvatarChoice(String choice) async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null) {
        return {"success": false, "message": "Token tidak ditemukan"};
      }

      final response = await http.post(
        Uri.parse("$baseUrl/user/photo"),
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({"avatar_choice": choice}),
      );

      print('ðŸŸ¢ [SET AVATAR CHOICE] ${response.statusCode} ${response.body}');
      return jsonDecode(response.body);
    } catch (e) {
      print('ðŸ”´ [SET AVATAR CHOICE ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// 🔹 Change password
  Future<Map<String, dynamic>> changePassword(
      String passwordLama, String passwordBaru) async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null) {
        return {"success": false, "message": "Token tidak ditemukan"};
      }

      final response = await http.post(
        Uri.parse("$baseUrl/user/change-password"),
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "password_lama": passwordLama,
          "password_baru": passwordBaru,
          "password_baru_confirmation": passwordBaru,
        }),
      );

      print('🟢 [CHANGE PASSWORD] ${response.statusCode} ${response.body}');
      return jsonDecode(response.body);
    } catch (e) {
      print('🔴 [CHANGE PASSWORD ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// 🔹 POST resep sederhana
  Future<Map<String, dynamic>> postResepSimple({
    required String namaPasien,
    required String namaObat,
    required String dosis,
    required String frekuensi,
    required String durasi,
  }) async {
    try {
      final response = await http.post(
        Uri.parse("$baseUrl/resep/simple"),
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
        },
        body: jsonEncode({
          "nama_pasien": namaPasien,
          "nama_obat": namaObat,
          "dosis": dosis,
          "frekuensi": frekuensi,
          "durasi": durasi,
        }),
      );
      print('🟢 [POST RESEP SIMPLE] ${response.statusCode} ${response.body}');
      return jsonDecode(response.body);
    } catch (e) {
      print('🔴 [POST RESEP SIMPLE ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// 🔹 Create simple resep (nama_pasien, nama_obat, dosis, frekuensi, durasi)
  Future<Map<String, dynamic>> createSimpleResep({
    required String namaPasien,
    required String namaObat,
    required String dosis,
    required String frekuensi,
    required String durasi,
  }) async {
    try {
      final response = await http.post(
        Uri.parse("$baseUrl/resep/simple"),
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
        },
        body: jsonEncode({
          "nama_pasien": namaPasien,
          "nama_obat": namaObat,
          "dosis": dosis,
          "frekuensi": frekuensi,
          "durasi": durasi,
        }),
      );
      print('🟢 [CREATE SIMPLE RESEP] ${response.statusCode} ${response.body}');
      return jsonDecode(response.body);
    } catch (e) {
      print('🔴 [CREATE SIMPLE RESEP ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// 🔹 Get list of simple resep
  Future<List<Map<String, dynamic>>> getSimpleResepList(
      {int? idPengguna, String? search}) async {
    try {
      final token = await storage.read(key: 'token');
      // If token exists, prefer calling the authenticated petugas endpoint so server uses its own id_pengguna mapping
      if (token != null) {
        final headers = {
          "Accept": "application/json",
          "Authorization": 'Bearer $token'
        };
        final qs = <String>[];
        if (search != null && search.isNotEmpty)
          qs.add('search=${Uri.encodeComponent(search)}');
        final uri = qs.isNotEmpty
            ? Uri.parse("$baseUrl/resep/petugas-simple?${qs.join('&')}")
            : Uri.parse("$baseUrl/resep/petugas-simple");
        final response = await http.get(uri, headers: headers);
        print(
            '🟢 [GET PETUGAS SIMPLE RESEP LIST] ${response.statusCode} ${response.body}');
        final data = jsonDecode(response.body);
        if (data["success"] == true && data["data"] is List) {
          return List<Map<String, dynamic>>.from(data["data"]);
        }
        return [];
      }

      // Fallback: anonymous/public call to simple endpoint (no auth) — uses id_pengguna param if provided
      final headers = {"Accept": "application/json"};
      final qs = <String>[];
      if (idPengguna != null) qs.add('id_pengguna=$idPengguna');
      if (search != null && search.isNotEmpty)
        qs.add('search=${Uri.encodeComponent(search)}');
      final uri = qs.isNotEmpty
          ? Uri.parse("$baseUrl/resep/simple?${qs.join('&')}")
          : Uri.parse("$baseUrl/resep/simple");

      final response = await http.get(uri, headers: headers);
      print(
          '🟢 [GET SIMPLE RESEP LIST (PUBLIC)] ${response.statusCode} ${response.body}');
      final data = jsonDecode(response.body);
      if (data["success"] == true && data["data"] is List) {
        return List<Map<String, dynamic>>.from(data["data"]);
      }
      return [];
    } catch (e) {
      print('🔴 [GET SIMPLE RESEP LIST ERROR] $e');
      return [];
    }
  }

  /// 🔹 GET resep sederhana
  Future<List<Map<String, dynamic>>> getResepSimple(
      {int? idPengguna, String? search}) async {
    try {
      final token = await storage.read(key: 'token');
      final headers = {"Accept": "application/json"};
      if (token != null) headers['Authorization'] = 'Bearer $token';

      final qs = [];
      if (idPengguna != null) qs.add('id_pengguna=$idPengguna');
      if (search != null && search.isNotEmpty)
        qs.add('search=${Uri.encodeComponent(search)}');
      final uri = qs.isNotEmpty
          ? Uri.parse("$baseUrl/resep/simple?${qs.join('&')}")
          : Uri.parse("$baseUrl/resep/simple");

      final response = await http.get(uri, headers: headers);
      print('🟢 [GET RESEP SIMPLE] ${response.statusCode} ${response.body}');
      final data = jsonDecode(response.body);
      if (data["success"] == true && data["data"] is List) {
        return List<Map<String, dynamic>>.from(data["data"]);
      }
      return [];
    } catch (e) {
      print('🔴 [GET RESEP SIMPLE ERROR] $e');
      return [];
    }
  }

  /// 🔹 DELETE resep sederhana (hapus dari database)
  /// 🔹 Get resep simple yang sudah di-filter berdasarkan role pengguna (pasien/petugas) yang login
  Future<List<Map<String, dynamic>>> getResepSimpleFiltered(
      {String? search}) async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null) {
        print('🔴 [GET RESEP FILTERED] No token found, user not authenticated');
        return [];
      }

      final headers = {
        "Accept": "application/json",
        "Authorization": "Bearer $token",
      };

      final qs = [];
      if (search != null && search.isNotEmpty)
        qs.add('search=${Uri.encodeComponent(search)}');
      final uri = qs.isNotEmpty
          ? Uri.parse("$baseUrl/resep/simple-filtered?${qs.join('&')}")
          : Uri.parse("$baseUrl/resep/simple-filtered");

      final response = await http.get(uri, headers: headers);
      print('🟢 [GET RESEP FILTERED] ${response.statusCode} ${response.body}');
      final data = jsonDecode(response.body);
      if (data["success"] == true && data["data"] is List) {
        return List<Map<String, dynamic>>.from(data["data"]);
      }
      return [];
    } catch (e) {
      print('🔴 [GET RESEP FILTERED ERROR] $e');
      return [];
    }
  }

  /// 🔹 Get resep by user ID (for Flutter app showing user's own prescriptions)
  /// Endpoint: GET /api/resep/by-user/{id_pengguna}
  /// Returns prescriptions where pasien.id_pengguna matches
  Future<List<Map<String, dynamic>>> getResepByUser() async {
    try {
      final token = await storage.read(key: 'token');

      final response = await http.get(
        Uri.parse("$baseUrl/resep/by-user"),
        headers: {
          "Accept": "application/json",
          'Authorization': "Bearer ${token}"
        },
      );

      print('🟢 [GET RESEP BY USER] Status: ${response.statusCode}');
      print('🟢 [GET RESEP BY USER] Response: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data["success"] == true && data["data"] is List) {
          return List<Map<String, dynamic>>.from(data["data"]);
        }
      }
      return [];
    } catch (e) {
      print('🔴 [GET RESEP BY USER ERROR] $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> deleteResep(int idResep) async {
    try {
      final token = await storage.read(key: 'token');
      final headers = {"Accept": "application/json"};
      if (token != null) headers['Authorization'] = 'Bearer $token';

      final response = await http.delete(
        Uri.parse("$baseUrl/resep/simple/$idResep"),
        headers: headers,
      );

      print('🟢 [DELETE RESEP] ${response.statusCode} ${response.body}');
      final data = jsonDecode(response.body);
      return data;
    } catch (e) {
      print('🔴 [DELETE RESEP ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// 🔹 Reset password (forgot password) - public endpoint
  /// Sends identifier (username or email) and new password with confirmation.
  Future<Map<String, dynamic>> resetPassword(
      String identifier, String password) async {
    try {
      final response = await http.post(
        Uri.parse("$baseUrl/user/reset-password"),
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
        },
        body: jsonEncode({
          "identifier": identifier,
          "kata_sandi": password,
          "kata_sandi_confirmation": password,
        }),
      );

      print('🟢 [RESET PASSWORD] ${response.statusCode} ${response.body}');
      return jsonDecode(response.body);
    } catch (e) {
      print('🔴 [RESET PASSWORD ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// 🔹 FIXED getGejalaRiwayat - prioritas auth token untuk filter by created_by
  /// Jika ada token: gunakan auth request (backend filter gejala by created_by)
  /// Jika no token: gunakan query params (id_pasien, nik, nomor_kk)
  Future<Map<String, dynamic>> getGejalaRiwayatFixed(
      {int? idPasien,
      String? nik,
      String? nomorKk,
      bool submittedViaForm = true}) async {
    try {
      final token = await storage.read(key: 'token');
      final headers = {"Accept": "application/json"};

      // PRIORITAS 1: Jika ada token, gunakan authenticated request (filter by created_by)
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
        print(
            '🟢 [GET GEJALA RIWAYAT] Using AUTH - token: ${token.substring(0, 20)}...');

        final response = await http.get(
          Uri.parse("$baseUrl/gejala/riwayat"),
          headers: headers,
        );

        print('🟢 [GET GEJALA RIWAYAT] Status: ${response.statusCode}');
        print('🟢 [GET GEJALA RIWAYAT] Response: ${response.body}');
        return jsonDecode(response.body);
      }

      // PRIORITAS 2: Jika no token, gunakan query parameters (backward compatible)
      final query = [];
      if (idPasien != null) query.add('id_pasien=$idPasien');
      if (nik != null) query.add('nik=$nik');
      if (nomorKk != null) query.add('nomor_kk=$nomorKk');
      if (submittedViaForm) query.add('submitted_via_form=1');
      final qs = query.isNotEmpty ? '?${query.join('&')}' : '';

      print('🟢 [GET GEJALA RIWAYAT] Using QUERY PARAMS: $qs');

      final response = await http.get(
        Uri.parse("$baseUrl/gejala/riwayat$qs"),
        headers: headers,
      );

      print('🟢 [GET GEJALA RIWAYAT] Status: ${response.statusCode}');
      print('🟢 [GET GEJALA RIWAYAT] Response: ${response.body}');
      return jsonDecode(response.body);
    } catch (e) {
      print('🔴 [GET GEJALA RIWAYAT ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// 🔹 Get all created jadwal dokter (for display in Flutter)
  /// Returns jadwal that have been assigned to patients by petugas
  /// Only returns jadwal for the authenticated user's pasien record
  Future<List<Map<String, dynamic>>> getJadwalDokterAllCreated() async {
    try {
      print(
          '🟢 [GET JADWAL DOKTER ALL CREATED] Fetching all created schedules for authenticated user');

      // Get stored token
      final token = await storage.read(key: 'token');
      if (token == null) {
        print(
            '🔴 [GET JADWAL DOKTER ALL CREATED ERROR] No authentication token found');
        return [];
      }

      final response = await http.get(
        Uri.parse("$baseUrl/jadwal-dokter/all-created"),
        headers: {
          "Accept": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      print(
          '🟢 [GET JADWAL DOKTER ALL CREATED] Status: ${response.statusCode}');
      print('🟢 [GET JADWAL DOKTER ALL CREATED] Response: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data["success"] == true && data["data"] is List) {
          return List<Map<String, dynamic>>.from(data["data"]);
        }
      } else if (response.statusCode == 401) {
        print(
            '🔴 [GET JADWAL DOKTER ALL CREATED ERROR] Unauthorized - token may be expired');
        // Clear invalid token
        await storage.delete(key: 'token');
      }
      return [];
    } catch (e) {
      print('🔴 [GET JADWAL DOKTER ALL CREATED ERROR] $e');
      return [];
    }
  }

  /// 🔹 Create new jadwal konsultasi for authenticated user
  /// POST /api/jadwal-dokter/create
  Future<Map<String, dynamic>> createJadwal({
    required int idPenggunaDokter,
    required String tanggal,
    required String jam,
    required String jenisKonsultasi,
    int? idPasien, // Optional, for petugas
  }) async {
    try {
      print('🟢 [CREATE JADWAL] Creating jadwal konsultasi');

      // Get stored token
      final token = await storage.read(key: 'token');
      if (token == null) {
        print('🔴 [CREATE JADWAL ERROR] No authentication token found');
        return {"success": false, "message": "Token tidak ditemukan"};
      }

      final response = await http.post(
        Uri.parse("$baseUrl/jadwal-dokter/create"),
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "id_pengguna_dokter": idPenggunaDokter,
          "tanggal": tanggal,
          "jam": jam,
          "jenis_konsultasi": jenisKonsultasi,
          if (idPasien != null) "id_pasien": idPasien,
        }),
      );

      print('🟢 [CREATE JADWAL] Status: ${response.statusCode}');
      print('🟢 [CREATE JADWAL] Response: ${response.body}');

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
        return data;
      } else {
        final data = jsonDecode(response.body);
        return {
          "success": false,
          "message": data["message"] ?? "Gagal membuat jadwal"
        };
      }
    } catch (e) {
      print('🔴 [CREATE JADWAL ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  /// 🔹 Get list of doctors
  Future<List<Map<String, dynamic>>> getDokterList() async {
    try {
      print('🟢 [GET DOKTER LIST] Fetching doctors list');

      final response = await http.get(
        Uri.parse("$baseUrl/dokter-list"),
        headers: {"Accept": "application/json"},
      );

      print('🟢 [GET DOKTER LIST] Status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data["success"] == true && data["data"] is List) {
          return List<Map<String, dynamic>>.from(data["data"]);
        }
      }
      return [];
    } catch (e) {
      print('🔴 [GET DOKTER LIST ERROR] $e');
      return [];
    }
  }

  /// 🔹 Get jadwal dokter by date
  Future<List<Map<String, dynamic>>> getJadwalDokterByDate(
      String tanggal) async {
    try {
      print('🟢 [GET JADWAL DOKTER] Fetching schedules for: $tanggal');

      final response = await http.get(
        Uri.parse("$baseUrl/jadwal-dokter/by-date?tanggal=$tanggal"),
        headers: {"Accept": "application/json"},
      );

      print('🟢 [GET JADWAL DOKTER] Status: ${response.statusCode}');
      print('🟢 [GET JADWAL DOKTER] Response: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data["success"] == true && data["data"] is List) {
          return List<Map<String, dynamic>>.from(data["data"]);
        }
      }
      return [];
    } catch (e) {
      print('🔴 [GET JADWAL DOKTER ERROR] $e');
      return [];
    }
  }

  /// 🔹 Get all doctor schedules (no date filter)
  Future<List<Map<String, dynamic>>> getJadwalDokterAll() async {
    try {
      print('🟢 [GET JADWAL DOKTER ALL] Fetching all schedules');

      final token = await storage.read(key: 'token');

      final response = await http.get(
        Uri.parse("$baseUrl/jadwal-dokter/all"),
        headers: {
          "Accept": "application/json",
          'Authorization': "Bearer $token"
        },
      );

      print('🟢 [GET JADWAL DOKTER ALL] Status: ${response.statusCode}');
      print('🟢 [GET JADWAL DOKTER ALL] Response: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data["success"] == true && data["data"] is List) {
          return List<Map<String, dynamic>>.from(data["data"]);
        }
      }
      return [];
    } catch (e) {
      print('🔴 [GET JADWAL DOKTER ALL ERROR] $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getJadwalDokterRiwayat() async {
    try {
      print('🟢 [GET JADWAL DOKTER ALL] Fetching all schedules');

      final token = await storage.read(key: 'token');

      final response = await http.get(
        Uri.parse("$baseUrl/jadwal-dokter/riwayat"),
        headers: {
          "Accept": "application/json",
          'Authorization': "Bearer $token"
        },
      );

      print('🟢 [GET JADWAL DOKTER riwayat] Status: ${response.statusCode}');
      print('🟢 [GET JADWAL DOKTER riwayat] Response: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data["success"] == true && data["data"] is List) {
          return List<Map<String, dynamic>>.from(data["data"]);
        }
      }
      return [];
    } catch (e) {
      print('🔴 [GET JADWAL DOKTER riwayat ERROR] $e');
      return [];
    }
  }

  /// 🔹 Book a jadwal (create booking)
  /// Payload should contain: { id_pasien: int, id_jadwal: int }
  Future<Map<String, dynamic>> bookJadwal(Map<String, dynamic> payload) async {
    try {
      final token = await storage.read(key: 'token');
      final headers = {
        "Accept": "application/json",
        "Content-Type": "application/json",
      };
      if (token != null) headers['Authorization'] = 'Bearer $token';

      final response = await http.post(
        Uri.parse("$baseUrl/jadwal-dokter/book"),
        headers: headers,
        body: jsonEncode(payload),
      );

      print(
          '🟢 [BOOK JADWAL] status: ${response.statusCode} body: ${response.body}');
      try {
        final data = jsonDecode(response.body);
        if (data is Map) return Map<String, dynamic>.from(data);
        return {"success": response.statusCode == 201, "data": data};
      } catch (_) {
        return {
          "success": response.statusCode == 201,
          "message": response.body
        };
      }
    } catch (e) {
      print('🔴 [BOOK JADWAL ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  Future<Map<String, dynamic>> getHistoryMonitoring() async {
    try {
      final token = await storage.read(key: 'token');
      if (token == null) {
        return {"success": false, "message": "Token tidak ditemukan"};
      }

      // Pastikan endpoint ini sesuai dengan route di Laravel
      final response = await http.get(
        Uri.parse("$baseUrl/monitoring/history"),
        headers: {
          "Accept": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      print('🟢 [GET HISTORY] Status: ${response.statusCode}');

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }

      return {"success": false, "message": response.body};
    } catch (e) {
      print('🔴 [GET HISTORY ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }

  // =================== TEST FCM ===================
  Future<Map<String, dynamic>> testFcm(String? token) async {
    try {
      final authToken = await storage.read(key: 'token');
      if (authToken == null) {
        return {
          "success": false,
          "message": "Token tidak ditemukan, silahkan login ulang."
        };
      }

      final response = await _postWithFallback(
        "/test-fcm",
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
          "Authorization": "Bearer $authToken",
        },
        body: jsonEncode({"token": token}),
      );

      print('🟢 [TEST FCM] Status: ${response.statusCode}');
      print('🟢 [TEST FCM] Body: ${response.body}');

      final data = jsonDecode(response.body);
      return data;
    } catch (e) {
      print('🔴 [TEST FCM ERROR] $e');
      return {"success": false, "message": "Terjadi kesalahan: $e"};
    }
  }
}
