import 'package:supabase_flutter/supabase_flutter.dart';

/// Ubah error teknis menjadi pesan yang mudah dipahami.
String friendlyError(Object e) {
  if (e is PostgrestException) {
    final m = e.message;
    if (m.contains('row-level security')) return 'Akun ini tidak punya izin untuk tindakan itu.';
    return m;
  }
  if (e is AuthException) return authMessage(e.message);
  final s = '$e';
  if (s.contains('SocketException') ||
      s.contains('ClientException') ||
      s.contains('Failed host lookup') ||
      s.contains('TimeoutException') ||
      s.contains('Connection')) {
    return 'Tidak ada koneksi internet. Coba lagi.';
  }
  return 'Terjadi kesalahan: $s';
}

String authMessage(String m) {
  final l = m.toLowerCase();
  if (l.contains('invalid login credentials')) return 'Email atau password salah.';
  if (l.contains('already registered') || l.contains('already been registered')) {
    return 'Email ini sudah terdaftar. Silakan masuk.';
  }
  if (l.contains('password should be at least')) return 'Password minimal 6 karakter.';
  if (l.contains('email not confirmed')) return 'Email belum dikonfirmasi.';
  if (l.contains('rate limit') || l.contains('too many')) {
    return 'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.';
  }
  if (l.contains('unable to validate email') || l.contains('invalid format')) {
    return 'Format email tidak valid.';
  }
  return m;
}
