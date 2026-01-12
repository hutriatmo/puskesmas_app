import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:obatku/services/api_service.dart';

const String channelId = 'puskesmas_channel';
const String channelName = 'Puskesmas Notifications';
const String channelDesc = 'Notifikasi kesehatan dari server';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print('Background Message ID: ${message.messageId}');
}

class FcmService {
  static final FcmService _instance = FcmService._internal();
  factory FcmService() => _instance;
  FcmService._internal();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  GlobalKey<NavigatorState>? _navigatorKey;

  // Variable private untuk token
  String? _fcmToken;

  // GETTER: Ini yang dicari oleh api_service.dart
  String? get fcmToken => _fcmToken;

  final ValueNotifier<int> unseenCount = ValueNotifier<int>(0);

  void setNavigatorKey(GlobalKey<NavigatorState> key) {
    _navigatorKey = key;
  }

  void resetUnseen() {
    unseenCount.value = 0;
  }

  Future<void> initialize() async {
    NotificationSettings settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    print('🔔 FCM Permission status: ${settings.authorizationStatus}');

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      await _setupLocalNotificationChannel();
      await _syncToken();
      _setupListeners();
    } else {
      print('🔔 FCM Permission denied');
    }
  }

  Future<void> _setupLocalNotificationChannel() async {
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      channelId,
      channelName,
      description: channelDesc,
      importance: Importance.max,
      playSound: true,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  }

  Future<void> _syncToken() async {
    try {
      String? token = await _messaging.getToken();
      print('🔔 FCM Token obtained: ${token?.substring(0, 20)}...');
      _fcmToken = token;
      await _storage.write(key: 'fcm_token', value: token);
      try {
        await ApiService().updateFcmToken(token!);
        print('🔔 FCM Token updated to server');
      } catch (e) {
        print('🔔 Failed to update token to server: $e');
      }

      _messaging.onTokenRefresh.listen((newToken) async {
        _fcmToken = newToken;
        await _storage.write(key: 'fcm_token', value: newToken);
        try {
          await ApiService().updateFcmToken(newToken);
        } catch (e) {
          print('Gagal update refresh token: $e');
        }
      });
    } catch (e) {
      print('Error getting FCM token: $e');
    }
  }

  void _setupListeners() {
    // Ketika Aplikasi dibuka / Foreground
    // PERBAIKAN SESUAI PDF: "kalau didalam aplikasi hanya pop up seperti digambar"
    // Kita tidak memanggil _showLocalNotification di sini agar tidak muncul di tray.
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      print(
          '🔔 FCM onMessage received: ${message.notification?.title} - ${message.notification?.body}');
      print('🔔 FCM data: ${message.data}');

      // PERBAIKAN SESUAI PDF: "pop up apps ini buat muncul ketika sudah login saja"
      // Check if user is logged in before showing in-app popup
      final apiService = ApiService();
      final token = await apiService.getToken();

      if (token != null && token.isNotEmpty) {
        // Hanya tampilkan Pop Up Apps
        _showInAppPopup(message);
      } else {
        print('🔔 User not logged in, skipping in-app popup');
      }

      unseenCount.value++;
    });

    // Ketika notifikasi diklik dari background (App minimized)
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _handleNavigation(message.data);
    });

    // Ketika notifikasi diklik dari terminated (App mati total)
    _messaging.getInitialMessage().then((RemoteMessage? message) {
      if (message != null) {
        _handleNavigation(message.data);
      }
    });
  }

  void _showInAppPopup(RemoteMessage message) async {
    // Double check login status sebelum render UI
    final apiService = ApiService();
    final token = await apiService.getToken();

    if (token == null || token.isEmpty) {
      print('🔔 User not logged in, skipping in-app popup completely');
      return;
    }

    print('🔔 Showing in-app popup for: ${message.notification?.title}');
    print('🔔 Message has notification: ${message.notification != null}');
    print(
        '🔔 Navigator context available: ${_navigatorKey?.currentContext != null}');

    if (message.notification != null && _navigatorKey?.currentContext != null) {
      final type = message.data['type'] ?? '';
      String title = message.notification!.title ?? 'Info';
      String body = message.notification!.body ?? '';

      // Custom title dan body sesuai kebutuhan
      if (type == 'gejala_confirmed' || type == 'konfirmasi_gejala') {
        title = 'Formulir Gejala';
        body = 'Data gejalamu sudah dikonfirmasi petugas!';
      }

      if (type == 'resep_baru') {
        body =
            '${message.notification!.body ?? ''}\n\nSilahkan buka halaman beranda dan tekan gambar obat untuk melihat obat.';
      }

      final isPeringatanTerakhir = title == 'Peringatan Terakhir';
      final isKonfirmasiGejala = type == 'gejala_confirmed';
      final isResepBaru = type == 'resep_baru';
      bool canDismiss =
          !isPeringatanTerakhir && !isKonfirmasiGejala && !isResepBaru;
      bool hasHandledDetail = false;

      showDialog(
        context: _navigatorKey!.currentContext!,
        barrierDismissible:
            canDismiss, // Tidak bisa dismiss dengan tap luar jika peringatan terakhir
        builder: (context) => StatefulBuilder(
          builder: (context, setState) {
            if (isPeringatanTerakhir && hasHandledDetail) {
              Future.delayed(const Duration(minutes: 1), () {
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                }
              });
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15)),
              title: Row(
                children: [
                  const Icon(Icons.notifications_active,
                      color: Color(0xFF138A72)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(title)),
                ],
              ),
              content: Text(
                body,
                style: const TextStyle(fontSize: 14),
              ),
              actions: [
                if (isKonfirmasiGejala || isResepBaru)
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF138A72),
                        foregroundColor: Colors.white),
                    onPressed: () => Navigator.pop(context),
                    child: const Text("OK"),
                  )
                else if (!isPeringatanTerakhir)
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text("Tutup",
                        style: TextStyle(color: Colors.grey)),
                  ),
                if (!isKonfirmasiGejala && !isResepBaru)
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF138A72),
                        foregroundColor: Colors.white),
                    onPressed: hasHandledDetail
                        ? null
                        : () {
                            // Navigasi ke detail
                            if (isPeringatanTerakhir) {
                              setState(() => hasHandledDetail = true);
                              Future.delayed(const Duration(minutes: 1), () {
                                if (Navigator.canPop(context)) {
                                  Navigator.pop(context);
                                }
                              });
                            } else {
                              Navigator.pop(context);
                              _handleNavigation(message.data);
                            }
                          },
                    child:
                        Text(hasHandledDetail ? "Menunggu..." : "Lihat Detail"),
                  ),
              ],
            );
          },
        ),
      );
    }
  }

  // Fungsi ini dipanggil secara otomatis oleh OS saat app di background/terminated
  // Tidak perlu dipanggil manual di onMessage (foreground)
  Future<void> _showLocalNotification(RemoteMessage message) async {
    RemoteNotification? notification = message.notification;
    AndroidNotification? android = message.notification?.android;

    if (notification != null && android != null) {
      await _localNotifications.show(
        notification.hashCode,
        notification.title,
        notification.body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDesc,
            icon: '@mipmap/ic_launcher',
            color: const Color(0xFF138A72),
            importance: Importance.max,
            priority: Priority.high,
            playSound: true,
          ),
        ),
        payload: jsonEncode(message.data),
      );
    }
  }

  void _handleNavigation(Map<String, dynamic> data) {
    print('🔔 Handling navigation for type: ${data['type']}');
    if (_navigatorKey == null) return;

    final type = data['type'] ?? '';

    switch (type) {
      // Gejala: Masuk ke Riwayat Tab Gejala (Index 2, Tab 0)
      case 'gejala_update':
      case 'gejala_confirmed':
      case 'gejala_rejected':
      case 'gejala':
      case 'konfirmasi_gejala':
        print('🔔 Navigating to riwayat tab gejala');
        _navigatorKey!.currentState?.pushNamedAndRemoveUntil(
            '/home', (route) => false,
            arguments: {'initialIndex': 2, 'initialRiwayatTab': 0});
        break;

      // Diagnosa: Masuk ke Riwayat Tab Diagnosa (Index 2, Tab 2)
      case 'update_diagnosa':
      case 'diagnosa':
      case 'diagnosa_baru':
        print('🔔 Navigating to riwayat tab diagnosa');
        _navigatorKey!.currentState?.pushNamedAndRemoveUntil(
            '/home', (route) => false,
            arguments: {'initialIndex': 2, 'initialRiwayatTab': 2});
        break;

      // Monitoring & Reminder Obat: Masuk ke Beranda (Index 0)
      case 'monitoring_update':
      case 'reminder_obat':
        _navigatorKey!.currentState?.pushNamedAndRemoveUntil(
            '/home', (route) => false,
            arguments: {'initialIndex': 0});
        break;

      // Jadwal: Masuk ke Halaman Jadwal (Index 3)
      case 'jadwal_dokter':
      case 'jadwal_baru':
        _navigatorKey!.currentState?.pushNamedAndRemoveUntil(
            '/home', (route) => false,
            arguments: {'initialIndex': 3});
        break;

      // Keluhan/Efek Samping: Masuk ke Riwayat Tab Keluhan (Index 2, Tab 1)
      case 'cek_efek_samping':
      case 'catatan_keluhan':
        _navigatorKey!.currentState?.pushNamedAndRemoveUntil(
            '/home', (route) => false,
            arguments: {'initialIndex': 2, 'initialRiwayatTab': 1});
        break;

      // Resep Baru: Masuk ke Beranda (Index 0) untuk akses menu obat
      case 'resep_baru':
        _navigatorKey!.currentState?.pushNamedAndRemoveUntil(
            '/home', (route) => false,
            arguments: {'initialIndex': 0});
        break;

      default:
        _navigatorKey!.currentState
            ?.pushNamedAndRemoveUntil('/home', (route) => false);
        break;
    }
  }

  // Public method to refresh FCM token
  Future<void> refreshFcmToken() async {
    print('🔄 Refreshing FCM token...');
    try {
      String? token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        print('✅ New FCM token obtained: ${token.substring(0, 20)}...');
        await _storage.write(key: 'fcm_token', value: token);

        // Update to server
        final apiService = ApiService();
        await apiService.updateFcmToken(token);

        print('✅ FCM token updated to server');
      } else {
        print('❌ Failed to get FCM token');
      }
    } catch (e) {
      print('❌ Error refreshing FCM token: $e');
    }
  }

  void testModalDialog() {
    print('🧪 Showing test modal dialog...');
    if (_navigatorKey?.currentContext != null) {
      showDialog(
        context: _navigatorKey!.currentContext!,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          title: Row(
            children: [
              const Icon(Icons.notifications_active, color: Color(0xFF138A72)),
              const SizedBox(width: 10),
              const Expanded(child: Text('Test Modal Dialog')),
            ],
          ),
          content: const Text(
            'Ini adalah test modal dialog untuk memastikan fitur bekerja dengan benar.',
            style: TextStyle(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Tutup", style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF138A72),
                  foregroundColor: Colors.white),
              onPressed: () {
                Navigator.pop(context);
                _navigatorKey!.currentState?.pushNamedAndRemoveUntil(
                    '/home', (route) => false,
                    arguments: {'initialIndex': 2, 'initialRiwayatTab': 0});
              },
              child: const Text("Lihat Detail"),
            ),
          ],
        ),
      );
    } else {
      print('❌ Navigator context not available for test modal');
    }
  }

  // METHOD CLEAR TOKEN: Ini yang dicari oleh api_service.dart saat logout
  Future<void> clearToken() async {
    await _storage.delete(key: 'fcm_token');
    _fcmToken = null;
  }

  // Method to get stored FCM token from secure storage
  Future<String?> getStoredToken() async {
    return await _storage.read(key: 'fcm_token');
  }
}
