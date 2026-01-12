import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

// IMPORT WAJIB
import 'firebase_options.dart';
import 'screen/form.dart';
import 'screen/home.dart';
import 'screen/jadwal.dart';
import 'screen/login.dart';
import 'screen/lupaSandi.dart';
// IMPORT SCREENS
import 'screen/onboarding.dart';
import 'screen/profile.dart';
import 'screen/register.dart';
import 'screen/riwayat.dart';
import 'services/fcm_service.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));

  try {
    // 1. Init Firebase dengan Options (PENTING)
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // 2. Register Background Handler
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // 3. Init FCM Service
    FcmService().setNavigatorKey(navigatorKey);
    await FcmService().initialize();
  } catch (e) {
    print("❌ Error initializing app: $e");
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'ObatKu',
      theme: ThemeData(
        primaryColor: const Color(0xFF138A72),
        scaffoldBackgroundColor: const Color(0xFFE9F8F5),
        fontFamily: 'Poppins',
        visualDensity: VisualDensity.adaptivePlatformDensity,
        colorScheme: ColorScheme.fromSwatch().copyWith(
          primary: const Color(0xFF138A72),
          secondary: const Color(0xFF138A72),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF138A72),
          foregroundColor: Colors.white,
          elevation: 0,
        ),
      ),
      home: const StartupDecider(),
      // DAFTAR ROUTES (JALUR NAVIGASI)
      routes: {
        '/onboarding': (context) => const OnboardingPage(),
        '/login': (context) => const LoginPage(),
        '/lupaSandi': (context) => const LupaSandiPage(),
        '/register': (context) => const RegisterPage(),
        '/home': (context) {
          final args = ModalRoute.of(context)?.settings.arguments;
          int initialIndex = 0;
          int initialRiwayatTab = 0;

          if (args is int) {
            initialIndex = args;
          } else if (args is Map) {
            initialIndex = args['initialIndex'] ?? 0;
            initialRiwayatTab = args['initialRiwayatTab'] ?? 0;
          }

          return MainPage(
              initialIndex: initialIndex, initialRiwayatTab: initialRiwayatTab);
        },
      },
    );
  }
}

class StartupDecider extends StatefulWidget {
  const StartupDecider({super.key});

  @override
  State<StartupDecider> createState() => _StartupDeciderState();
}

class _StartupDeciderState extends State<StartupDecider> {
  @override
  void initState() {
    super.initState();
    _checkStatus();
  }

  Future<void> _checkStatus() async {
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;

    final prefs = await SharedPreferences.getInstance();
    final seenOnboarding = prefs.getBool('seenOnboarding') ?? false;

    if (seenOnboarding) {
      Navigator.pushReplacementNamed(context, '/login');
    } else {
      Navigator.pushReplacementNamed(context, '/onboarding');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE9F8F5),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/logo.png',
              width: 180,
            ),
            const SizedBox(height: 20),
            const CircularProgressIndicator(color: Color(0xFF138A72)),
          ],
        ),
      ),
    );
  }
}

class MainPage extends StatefulWidget {
  final int initialIndex;
  final int initialRiwayatTab;

  const MainPage(
      {super.key, this.initialIndex = 0, this.initialRiwayatTab = 0});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  Widget _getPage(int index) {
    switch (index) {
      case 0:
        return const HomePage();
      case 1:
        return const FormPage();
      case 2:
        return RiwayatPage(initialTabIndex: widget.initialRiwayatTab);
      case 3:
        return const JadwalPage();
      case 4:
        return const ProfilePage();
      default:
        return const HomePage();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(child: _getPage(_currentIndex)),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Colors.white,
        unselectedItemColor: Colors.white60,
        backgroundColor: const Color(0xFF138A72),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Beranda'),
          BottomNavigationBarItem(
              icon: Icon(Icons.assignment), label: 'Formulir'),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: 'Riwayat'),
          BottomNavigationBarItem(
              icon: Icon(Icons.calendar_today), label: 'Jadwal'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profil'),
        ],
      ),
    );
  }
}
