import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/models.dart';
import '../utils/app_state.dart';
import '../utils/format.dart';
import '../utils/ui.dart';
import '../utils/watch.dart';
import 'product_form_page.dart';

/// Halaman Produk. (Perhitungan HPP sekarang ada di Dashboard → Hitung HPP.)
class ProductsPage extends StatelessWidget {
  const ProductsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Produk'),
        actions: [
          if (isOwner)
            IconButton(
              tooltip: 'Tambah produk',
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const ProductFormPage())),
              icon: const Icon(Icons.add_circle_outline),
            ),
        ],
      ),
      body: const _ProductsTab(),
    );
  }
}

class _ProductsTab extends StatefulWidget {
  const _ProductsTab();

  @override
  State<_ProductsTab> createState() => _ProductsTabState();
}

class _ProductsTabState extends State<_ProductsTab> {
  VoidCallback? _stopWatch;
  List<Product>? _items;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _stopWatch = watchData(3, _load);
    _load();
  }

  @override
  void dispose() {
    _stopWatch?.call();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await AppDb.instance.getProducts(query: _query);
    if (!mounted) return;
    setState(() => _items = list);
  }

  void _form([Product? p]) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => ProductFormPage(product: p)));

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = _items;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextField(
            onChanged: (v) {
              _query = v;
              _load();
            },
            decoration: InputDecoration(
              hintText: 'Cari produk...',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        Expanded(
          child: items == null
              ? const Center(child: CircularProgressIndicator())
              : items.isEmpty
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_query.isEmpty ? 'Belum ada produk.' : 'Produk tidak ditemukan.'),
                        if (_query.isEmpty && isOwner) ...[
                          const SizedBox(height: 12),
                          FilledButton.icon(
                              onPressed: _form,
                              icon: const Icon(Icons.add),
                              label: const Text('Tambah Produk')),
                        ],
                      ]),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: items.length,
                      itemBuilder: (_, i) {
                        final p = items[i];
                        final low = p.stock <= 5;
                        return Card(
                          child: ListTile(
                            onTap: isOwner ? () => _form(p) : null,
                            title: Text(p.name,
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Jual ${rp(p.price)}'),
                                if (p.cost > 0)
                                  Text('Modal ${rp(p.cost)}',
                                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                              ],
                            ),
                            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: low
                                      ? Colors.red.withOpacity(0.12)
                                      : cs.secondaryContainer,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text('Stok ${p.stock}',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: low ? Colors.red : cs.onSecondaryContainer)),
                              ),
                              if (isOwner)
                                IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () async {
                                  if (await confirm(context, 'Hapus produk?',
                                      '${p.name} akan dihapus. Riwayat penjualan tetap aman.')) {
                                    await AppDb.instance.deleteProduct(p.id!);
                                  }
                                },
                              ),
                            ]),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}
