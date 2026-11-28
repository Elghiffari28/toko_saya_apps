import 'package:flutter/material.dart';

import '../widgets/app_logo.dart';

const kAppVersion = '2.1.0';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    Widget feature(IconData icon, String title, String desc) => ListTile(
          leading: CircleAvatar(
            backgroundColor: cs.primaryContainer,
            child: Icon(icon, color: cs.onPrimaryContainer, size: 20),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(desc),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Tentang Aplikasi')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const SizedBox(height: 16),
          Center(
            child: const AppLogo(size: 96, radius: 28),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text('Toko Saya',
                style: tt.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 4),
          Center(child: Text('Versi $kAppVersion', style: tt.bodyMedium)),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Kasir dan pembukuan untuk usaha kecil. Catat penjualan, keuangan, dan hitung HPP produk, tersinkron online untuk owner dan staff.',
              textAlign: TextAlign.center,
              style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
          ),
          const SizedBox(height: 24),
          Card(
            child: Column(children: [
              feature(Icons.point_of_sale, 'Kasir', 'Catat penjualan dengan cepat, stok otomatis berkurang'),
              feature(Icons.calculate, 'Hitung HPP', 'Kalkulator modal dari bahan dan takaran, terpisah dari laporan'),
              feature(Icons.account_balance_wallet, 'Keuangan', 'Pemasukan & pengeluaran (harga satuan × qty) dan biaya produksi per produk'),
              feature(Icons.bar_chart, 'Laporan Keuangan', 'Uang masuk, uang keluar, sisa kas, dan ekspor Excel'),
              feature(Icons.backup, 'Backup', 'Ekspor dan impor data kapan saja'),
            ]),
          ),
          const SizedBox(height: 8),
          Card(
            color: cs.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.lock_outline, color: cs.onSecondaryContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Data aman dan tersinkron',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, color: cs.onSecondaryContainer)),
                    const SizedBox(height: 4),
                    Text(
                      'Data tersimpan di server milik toko kamu (Supabase) dan hanya bisa diakses akun yang disetujui owner. Owner tetap disarankan mengekspor backup secara berkala.',
                      style: TextStyle(color: cs.onSecondaryContainer),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.description_outlined),
              title: const Text('Lisensi open source'),
              subtitle: const Text('Daftar pustaka yang dipakai aplikasi ini'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'Toko Saya',
                applicationVersion: kAppVersion,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text('Dibuat dengan Flutter & SQLite',
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          ),
        ],
      ),
    );
  }
}
