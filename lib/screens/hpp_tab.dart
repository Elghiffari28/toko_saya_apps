import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/models.dart';
import '../utils/format.dart';
import '../utils/ui.dart';
import '../utils/watch.dart';
import 'hpp_form_page.dart';

/// Daftar perhitungan HPP. Terpisah dari laporan keuangan.
class HppTab extends StatefulWidget {
  const HppTab({super.key});

  @override
  State<HppTab> createState() => _HppTabState();
}

class _HppTabState extends State<HppTab> {
  VoidCallback? _stopWatch;
  List<HppRecipe>? _items;

  @override
  void initState() {
    super.initState();
    _stopWatch = watchData(null, _load);
    _load();
  }

  @override
  void dispose() {
    _stopWatch?.call();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await AppDb.instance.getRecipes();
    if (!mounted) return;
    setState(() => _items = list);
  }

  void _open([HppRecipe? r]) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => HppFormPage(recipe: r)));

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final items = _items;
    if (items == null) return const Center(child: CircularProgressIndicator());

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        Card(
          color: cs.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline, size: 20, color: cs.onSecondaryContainer),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Bagian ini hanya kalkulator modal dan tidak mempengaruhi Laporan Keuangan. '
                  'Hasilnya bisa dipakai di form Produk lewat tombol "Ambil dari HPP".',
                  style: tt.bodySmall?.copyWith(color: cs.onSecondaryContainer),
                ),
              ),
            ]),
          ),
        ),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 32),
            child: Column(children: [
              const Text('Belum ada perhitungan HPP.'),
              const SizedBox(height: 12),
              FilledButton.icon(
                  onPressed: _open,
                  icon: const Icon(Icons.add),
                  label: const Text('Buat Perhitungan HPP')),
            ]),
          ),
        for (final r in items)
          Card(
            child: ListTile(
              onTap: () => _open(r),
              title: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                  '${r.ingredients.length} bahan • hasil ${r.yieldQty} porsi/pcs'
                  '${r.price > 0 ? '\nJual ${rp(r.price)} • Margin ${((r.price - r.hpp) / r.price * 100).round()}%' : ''}'),
              isThreeLine: r.price > 0,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('HPP', style: tt.bodySmall),
                  Text(rp(r.hpp), style: const TextStyle(fontWeight: FontWeight.bold)),
                ]),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirm(context, 'Hapus perhitungan?',
                        '${r.name} akan dihapus. Produk yang sudah memakai nilai HPP ini tidak berubah.')) {
                      await AppDb.instance.deleteRecipe(r.id!);
                    }
                  },
                ),
              ]),
            ),
          ),
      ],
    );
  }
}
