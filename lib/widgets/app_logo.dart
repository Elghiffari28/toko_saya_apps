import 'package:flutter/material.dart';

/// Logo aplikasi dari assets/images/logo.png.
/// Jika file belum terdaftar di pubspec / tidak ada, tampil ikon toko sebagai cadangan.
class AppLogo extends StatelessWidget {
  final double size;
  final double radius;
  const AppLogo({super.key, this.size = 48, this.radius = 12});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.asset(
        'assets/images/logo.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Container(
          width: size,
          height: size,
          color: cs.primary,
          child: Icon(Icons.storefront, size: size * 0.55, color: cs.onPrimary),
        ),
      ),
    );
  }
}
