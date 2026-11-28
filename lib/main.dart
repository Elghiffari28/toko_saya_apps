import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'screens/auth_gate.dart';
import 'utils/app_state.dart';
import 'utils/errors.dart';

DateTime _lastErrorShown = DateTime.fromMillisecondsSinceEpoch(0);

/// Tampilkan error yang tidak tertangkap sebagai pesan singkat (maks. 1 per 3 detik).
void _reportError(Object error) {
  final now = DateTime.now();
  if (now.difference(_lastErrorShown).inSeconds < 3) return;
  _lastErrorShown = now;
  messengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(friendlyError(error)),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 4),
    ));
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');

  final prefs = await SharedPreferences.getInstance();
  themeMode.value = (prefs.getBool('dark') ?? false) ? ThemeMode.dark : ThemeMode.light;

  if (!supabaseConfigured) {
    runApp(const _ConfigMissingApp());
    return;
  }

  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);

  // Error dari panggilan jaringan yang tidak tertangkap → pesan ramah, bukan diam.
  PlatformDispatcher.instance.onError = (error, stack) {
    _reportError(error);
    return true;
  };

  runApp(const TokoSayaApp());
}

class TokoSayaApp extends StatelessWidget {
  const TokoSayaApp({super.key});

  ThemeData _theme(Brightness b) => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal, brightness: b),
        appBarTheme: const AppBarTheme(centerTitle: false),
        // ripple klasik: efek "sparkle" bawaan M3 sering patah-patah di HP kelas menengah
        splashFactory: InkRipple.splashFactory,
        // transisi halaman geser halus
        pageTransitionsTheme: const PageTransitionsTheme(builders: {
          TargetPlatform.android: _SmoothTransitions(),
          TargetPlatform.iOS: _SmoothTransitions(),
          TargetPlatform.windows: _SmoothTransitions(),
          TargetPlatform.linux: _SmoothTransitions(),
          TargetPlatform.macOS: _SmoothTransitions(),
        }),
      );

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeMode,
      builder: (_, mode, __) => MaterialApp(
        title: 'Toko Saya',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: messengerKey,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        themeMode: mode,
        themeAnimationDuration: const Duration(milliseconds: 350),
        themeAnimationCurve: Curves.easeInOut,
        home: const AuthGate(),
      ),
    );
  }
}

/// Ditampilkan jika lib/config.dart belum diisi.
class _ConfigMissingApp extends StatelessWidget {
  const _ConfigMissingApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(mainAxisSize: MainAxisSize.min, children: const [
                Icon(Icons.settings_suggest, size: 56),
                SizedBox(height: 16),
                Text('Supabase belum disambungkan',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                SizedBox(height: 8),
                Text(
                  'Buka lib/config.dart lalu isi supabaseUrl dan supabaseAnonKey '
                  'dari Supabase → Project Settings → API. Setelah itu jalankan ulang aplikasi.',
                  textAlign: TextAlign.center,
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Transisi halaman buatan sendiri: fade + geser halus dari kanan.
class _SmoothTransitions extends PageTransitionsBuilder {
  const _SmoothTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final fade = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    final slide = animation.drive(
      Tween<Offset>(begin: const Offset(0.06, 0), end: Offset.zero)
          .chain(CurveTween(curve: Curves.easeOutCubic)),
    );
    return FadeTransition(opacity: fade, child: SlideTransition(position: slide, child: child));
  }
}
