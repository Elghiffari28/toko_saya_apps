import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/models.dart';
import '../utils/app_state.dart';
import '../utils/format.dart';
import '../utils/ui.dart';
import '../utils/watch.dart';

class SalesPage extends StatelessWidget {
  const SalesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Penjualan'),
          bottom: const TabBar(tabs: [
            Tab(icon: Icon(Icons.shopping_cart_outlined), text: 'Kasir'),
            Tab(icon: Icon(Icons.history), text: 'Riwayat'),
          ]),
        ),
        body: const TabBarView(children: [_CashierTab(), _HistoryTab()]),
      ),
    );
  }
}

// ───────────────────────── Kasir ─────────────────────────
class _CashierTab extends StatefulWidget {
  const _CashierTab();

  @override
  State<_CashierTab> createState() => _CashierTabState();
}

class _CashierTabState extends State<_CashierTab> with AutomaticKeepAliveClientMixin {
  VoidCallback? _stopWatch;
  List<Product> _products = [];
  final Map<int, int> _cart = {}; // productId -> qty
  String _query = '';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _stopWatch = watchData(2, _load);
    _load();
  }

  @override
  void dispose() {
    _stopWatch?.call();
    super.dispose();
  }

  int _defaultOp = 0; // biaya operasional default per unit (Pengaturan)

  Future<void> _load() async {
    final list = await AppDb.instance.getProducts();
    final op = await AppDb.instance.getDefaultOpCost();
    if (!mounted) return;
    setState(() {
      _defaultOp = op;
      _products = list;
      // sesuaikan keranjang dengan stok terbaru
      _cart.removeWhere((id, q) => !list.any((p) => p.id == id));
      for (final p in list) {
        final q = _cart[p.id];
        if (q != null) {
          if (p.stock <= 0) {
            _cart.remove(p.id);
          } else if (q > p.stock) {
            _cart[p.id!] = p.stock;
          }
        }
      }
    });
  }

  int get _totalItems => _cart.values.fold(0, (a, b) => a + b);
  int get _totalPrice => _cart.entries.fold(0, (sum, e) {
        final p = _products.firstWhere((p) => p.id == e.key);
        return sum + p.price * e.value;
      });

  void _change(Product p, int delta) {
    final cur = _cart[p.id] ?? 0;
    final next = cur + delta;
    if (next > p.stock) {
      snack(context, 'Stok ${p.name} hanya ${p.stock}');
      return;
    }
    setState(() {
      if (next <= 0) {
        _cart.remove(p.id);
      } else {
        _cart[p.id!] = next;
      }
    });
  }

  Future<void> _checkout() async {
    final items = _cart.entries.map((e) {
      final p = _products.firstWhere((p) => p.id == e.key);
      return SaleItem(
          productId: p.id,
          name: p.name,
          price: p.price,
          cost: p.cost,
          opCost: p.opCost ?? _defaultOp, // angka produk, atau default jika kosong
          qty: e.value);
    }).toList();
    final total = _totalPrice;
    final cashCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        final cash = parseRp(cashCtrl.text);
        return AlertDialog(
          title: const Text('Konfirmasi Penjualan'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final i in items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(children: [
                      Expanded(child: Text('${i.qty}× ${i.name}')),
                      Text(rp(i.subtotal)),
                    ]),
                  ),
                const Divider(),
                Row(children: [
                  const Expanded(
                      child: Text('Total', style: TextStyle(fontWeight: FontWeight.bold))),
                  Text(rp(total),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ]),
                const SizedBox(height: 12),
                TextField(
                  controller: cashCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setS(() {}),
                  decoration: const InputDecoration(
                      labelText: 'Uang diterima (opsional)',
                      prefixText: 'Rp ',
                      border: OutlineInputBorder()),
                ),
                if (cash > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      cash >= total
                          ? 'Kembalian: ${rp(cash - total)}'
                          : 'Kurang: ${rp(total - cash)}',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: cash >= total ? Colors.green : Colors.red),
                    ),
                  ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Catatan (opsional)', border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
          ],
        );
      }),
    );

    final note = noteCtrl.text.trim();
    if (ok != true) return;

    await AppDb.instance.createSale(items, note: note);
    if (!mounted) return;
    setState(() => _cart.clear());
    snack(context, 'Penjualan ${rp(total)} tersimpan ✅');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cs = Theme.of(context).colorScheme;
    final shown = _products
        .where((p) => p.name.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'Cari produk...',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        Expanded(
          child: _products.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                        'Belum ada produk.\nTambahkan dulu di menu Produk.',
                        textAlign: TextAlign.center),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  itemCount: shown.length,
                  itemBuilder: (_, i) {
                    final p = shown[i];
                    final qty = _cart[p.id] ?? 0;
                    final out = p.stock <= 0;
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Row(children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(p.name,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600, fontSize: 15)),
                                const SizedBox(height: 2),
                                Text(rp(p.price),
                                    style: TextStyle(
                                        color: cs.primary, fontWeight: FontWeight.bold)),
                                Text(out ? 'Stok habis' : 'Stok: ${p.stock}',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: out ? Colors.red : cs.onSurfaceVariant)),
                              ],
                            ),
                          ),
                          if (out)
                            const SizedBox.shrink()
                          else if (qty == 0)
                            FilledButton.tonalIcon(
                              onPressed: () => _change(p, 1),
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('Tambah'),
                            )
                          else
                            Row(children: [
                              IconButton.filledTonal(
                                  onPressed: () => _change(p, -1),
                                  icon: const Icon(Icons.remove)),
                              SizedBox(
                                  width: 36,
                                  child: Text('$qty',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold, fontSize: 16))),
                              IconButton.filled(
                                  onPressed: () => _change(p, 1),
                                  icon: const Icon(Icons.add)),
                            ]),
                        ]),
                      ),
                    );
                  },
                ),
        ),
        if (_cart.isNotEmpty)
          Material(
            elevation: 8,
            color: cs.surface,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Row(children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('$_totalItems item', style: Theme.of(context).textTheme.bodySmall),
                        Text(rp(_totalPrice),
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                  TextButton(
                      onPressed: () => setState(() => _cart.clear()),
                      child: const Text('Kosongkan')),
                  const SizedBox(width: 4),
                  FilledButton.icon(
                      onPressed: _checkout,
                      icon: const Icon(Icons.check),
                      label: const Text('Simpan')),
                ]),
              ),
            ),
          ),
      ],
    );
  }
}

// ───────────────────────── Riwayat ─────────────────────────
class _HistoryTab extends StatefulWidget {
  const _HistoryTab();

  @override
  State<_HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<_HistoryTab> {
  VoidCallback? _stopWatch;
  List<Sale>? _sales;

  @override
  void initState() {
    super.initState();
    _stopWatch = watchData(2, _load);
    _load();
  }

  @override
  void dispose() {
    _stopWatch?.call();
    super.dispose();
  }

  Future<void> _load() async {
    final s = await AppDb.instance.getSales();
    if (!mounted) return;
    setState(() => _sales = s);
  }

  @override
  Widget build(BuildContext context) {
    final sales = _sales;
    if (sales == null) return const Center(child: CircularProgressIndicator());
    if (sales.isEmpty) return const Center(child: Text('Belum ada riwayat penjualan.'));

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: sales.length,
      itemBuilder: (_, i) {
        final s = sales[i];
        final qty = s.items.fold<int>(0, (a, e) => a + e.qty);
        return Card(
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            leading: const CircleAvatar(child: Icon(Icons.receipt_long)),
            title: Text(rp(s.total), style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${tglJam(s.date)} • $qty item'),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [
              for (final it in s.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    Expanded(child: Text('${it.qty}× ${it.name}')),
                    Text(rp(it.subtotal)),
                  ]),
                ),
              if (s.note.isNotEmpty)
                Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('Catatan: ${s.note}',
                            style: Theme.of(context).textTheme.bodySmall))),
              if (isOwner)
                Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () async {
                    if (await confirm(context, 'Hapus penjualan?',
                        'Stok produk akan dikembalikan.')) {
                      await AppDb.instance.deleteSale(s.id);
                    }
                  },
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  label: const Text('Hapus', style: TextStyle(color: Colors.red)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
