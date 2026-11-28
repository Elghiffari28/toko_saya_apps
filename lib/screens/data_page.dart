import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../db/database_helper.dart';
import '../utils/format.dart';
import '../utils/ui.dart';

/// Data (khusus owner): ekspor backup, impor backup, hapus semua data.
class DataPage extends StatelessWidget {
  const DataPage({super.key});

  Future<void> _export(BuildContext context) async {
    try {
      final data = await AppDb.instance.exportAll();
      final bytes = Uint8List.fromList(
          utf8.encode(jsonEncode(data, toEncodable: (o) => o.toString())));
      final name = 'backup_toko_saya_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.json';
      await Share.shareXFiles(
        [XFile.fromData(bytes, mimeType: 'application/json', name: name)],
        fileNameOverrides: [name],
        subject: 'Backup Toko Saya',
      );
    } catch (e) {
      if (context.mounted) await showError(context, 'Gagal ekspor backup', e);
    }
  }

  Future<void> _import(BuildContext context) async {
    final res = await FilePicker.platform.pickFiles(withData: true);
    if (res == null || res.files.isEmpty) return;
    final bytes = res.files.single.bytes;
    if (bytes == null) {
      if (context.mounted) snack(context, 'File tidak bisa dibaca');
      return;
    }

    Map<String, dynamic> data;
    try {
      final decoded =
          jsonDecode(utf8.decode(bytes, allowMalformed: true).replaceFirst('\uFEFF', ''));
      if (decoded is! Map<String, dynamic>) throw const FormatException('Format salah');
      AppDb.validateBackup(decoded);
      data = decoded;
    } catch (e) {
      if (context.mounted) await showError(context, 'File backup tidak valid', e);
      return;
    }

    int n(String k) => (data[k] as List?)?.length ?? 0;
    final when = DateTime.tryParse('${data['exported_at']}');
    if (!context.mounted) return;
    final ok = await confirm(
      context,
      'Impor data?',
      'Backup${when == null ? '' : ' tanggal ${tglJam(when)}'}:\n'
      '• ${n('products')} produk\n'
      '• ${n('sales')} penjualan\n'
      '• ${n('expenses')} catatan keuangan\n'
      '• ${n('hpp_recipes')} perhitungan HPP\n\n'
      'SEMUA data di server akan DIGANTI dan berlaku untuk semua pengguna.',
      okText: 'Ya, ganti data',
    );
    if (!ok) return;

    try {
      await AppDb.instance.importAll(data);
      if (context.mounted) snack(context, 'Impor berhasil ✅');
    } catch (e) {
      if (context.mounted) await showError(context, 'Impor gagal (data lama tetap aman)', e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Data')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.upload_file),
                title: const Text('Ekspor data (backup)'),
                subtitle: const Text('Simpan semua data ke file .json'),
                onTap: () => _export(context),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.download),
                title: const Text('Impor data (restore)'),
                subtitle: const Text('Pulihkan dari file backup, termasuk dari aplikasi offline'),
                onTap: () => _import(context),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.delete_forever, color: Colors.red),
              title: const Text('Hapus semua data', style: TextStyle(color: Colors.red)),
              subtitle: const Text('Produk, penjualan, keuangan, dan HPP — untuk SEMUA pengguna'),
              onTap: () async {
                final ok = await confirm(context, 'Hapus SEMUA data?',
                    'Semua produk, penjualan, catatan keuangan, dan HPP di server akan dihapus permanen dan tidak bisa dikembalikan. Disarankan ekspor backup dulu.',
                    okText: 'Ya, hapus semua');
                if (ok) {
                  await AppDb.instance.resetAll();
                  if (context.mounted) snack(context, 'Semua data telah dihapus');
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
