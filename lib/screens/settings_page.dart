import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../db/database_helper.dart';
import '../utils/app_state.dart';
import '../utils/format.dart';
import '../utils/ui.dart';
import '../utils/watch.dart';
import '../widgets/app_logo.dart';
import 'about_page.dart';

/// Pengaturan dasar. Menu lain (Laporan, Kelola Staff, Data, Hitung HPP, Biaya Operasional)
/// ada di Dashboard.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  int _lowStock = 5;
  VoidCallback? _stopWatch;

  @override
  void initState() {
    super.initState();
    _stopWatch = watchData(4, _load);
    _load();
  }

  @override
  void dispose() {
    _stopWatch?.call();
    super.dispose();
  }

  Future<void> _load() async {
    final db = AppDb.instance;
    await db.refreshSettings();
    final v = int.tryParse(await db.getSetting('low_stock') ?? '') ?? 5;
    final name = await db.getSetting('store_name');
    if (name != null && name.isNotEmpty) storeName.value = name;
    if (mounted) setState(() => _lowStock = v);
  }

  @override
  Widget build(BuildContext context) {
    final owner = isOwner;

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(children: [
                const AppLogo(size: 60, radius: 30),
                const SizedBox(width: 16),
                Expanded(
                  child: ValueListenableBuilder<String>(
                    valueListenable: storeName,
                    builder: (_, name, __) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 2),
                        ValueListenableBuilder<String>(
                          valueListenable: userEmail,
                          builder: (_, email, __) =>
                              Text(email, style: Theme.of(context).textTheme.bodySmall),
                        ),
                        const SizedBox(height: 6),
                        Chip(
                          visualDensity: VisualDensity.compact,
                          avatar: Icon(owner ? Icons.verified_user : Icons.person_outline, size: 16),
                          label: Text(owner ? 'Owner' : 'Staff'),
                        ),
                      ],
                    ),
                  ),
                ),
              ]),
            ),
          ),

          _header('Pengaturan'),
          Card(
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Nama toko'),
                subtitle: ValueListenableBuilder<String>(
                    valueListenable: storeName, builder: (_, n, __) => Text(n)),
                enabled: owner,
                onTap: !owner
                    ? null
                    : () async {
                        final v = await askText(context,
                            title: 'Nama toko', initial: storeName.value, label: 'Nama toko');
                        if (v != null && v.isNotEmpty) {
                          await AppDb.instance.setSetting('store_name', v);
                          storeName.value = v;
                        }
                      },
              ),
              const Divider(height: 1),
              ValueListenableBuilder<ThemeMode>(
                valueListenable: themeMode,
                builder: (_, mode, __) => SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: const Text('Mode gelap'),
                  subtitle: const Text('Hanya di perangkat ini'),
                  value: mode == ThemeMode.dark,
                  onChanged: (v) async {
                    themeMode.value = v ? ThemeMode.dark : ThemeMode.light;
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('dark', v);
                  },
                ),
              ),
              if (owner) ...[
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.inventory_outlined),
                  title: const Text('Batas stok menipis'),
                  subtitle: Text('Peringatan di dashboard jika stok ≤ $_lowStock'),
                  onTap: () async {
                    final v = await askText(context,
                        title: 'Batas stok menipis',
                        initial: '$_lowStock',
                        number: true,
                        label: 'Jumlah stok');
                    if (v != null) {
                      final n = parseRp(v);
                      await AppDb.instance.setSetting('low_stock', '$n');
                      setState(() => _lowStock = n);
                      AppDb.instance.changes.value++;
                    }
                  },
                ),
              ],
            ]),
          ),
          if (owner)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Text(
                'Laporan, Kelola Staff, Data, Hitung HPP, dan Biaya Operasional ada di menu Dashboard.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),

          _header('Akun'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Keluar'),
              subtitle: const Text('Keluar dari akun di perangkat ini'),
              onTap: () async {
                if (await confirm(context, 'Keluar?', 'Kamu perlu masuk lagi untuk memakai aplikasi.',
                    okText: 'Keluar')) {
                  await AppDb.instance.signOut();
                }
              },
            ),
          ),

          _header('Lainnya'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Tentang aplikasi'),
              subtitle: const Text('Versi $kAppVersion'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () =>
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutPage())),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
        child: Text(t,
            style: Theme.of(context)
                .textTheme
                .labelLarge
                ?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );
}
