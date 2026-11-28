import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/report.dart';
import '../utils/format.dart';
import '../utils/watch.dart';
import '../widgets/animations.dart';
import '../widgets/period_selector.dart';

/// Biaya produksi per produk yang terjual = jumlah terjual × harga modal saat dijual.
/// Hanya informasi: TIDAK mengurangi sisa kas (belanja bahan sudah dicatat sebagai pengeluaran).
class ProductionCostTab extends StatefulWidget {
  /// Tab pemilik data (1 = Keuangan). null = dipakai sebagai halaman terpisah (selalu aktif).
  final int? watchTab;
  const ProductionCostTab({super.key, this.watchTab = 1});

  @override
  State<ProductionCostTab> createState() => _ProductionCostTabState();
}

class _ProductionCostTabState extends State<ProductionCostTab> {
  late DateTime _start = PeriodSelector.initialRange().start;
  late DateTime _end = PeriodSelector.initialRange().end;
  List<ProductionCost>? _items;
  VoidCallback? _stopWatch;

  @override
  void initState() {
    super.initState();
    _stopWatch = watchData(widget.watchTab, _load);
    _load();
  }

  @override
  void dispose() {
    _stopWatch?.call();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await AppDb.instance.productionCosts(_start, _end);
    if (!mounted) return;
    setState(() => _items = list);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final items = _items;

    final revenue = items?.fold<int>(0, (a, e) => a + e.revenue) ?? 0;
    final material = items?.fold<int>(0, (a, e) => a + e.cost) ?? 0;
    final ops = items?.fold<int>(0, (a, e) => a + e.opCost) ?? 0;
    final totalCost = material + ops;
    final margin = revenue - totalCost;
    final anyMissing = items?.any((e) => e.missingCost) ?? false;

    return Column(
      children: [
        PeriodSelector(onChanged: (s, e) {
          _start = s;
          _end = e;
          setState(() => _items = null);
          _load();
        }),
        Expanded(
          child: items == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: [
                    FadeSlideIn(
                      index: 0,
                      child: Card(
                        color: cs.secondaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Icon(Icons.info_outline, size: 20, color: cs.onSecondaryContainer),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Biaya produksi = jumlah terjual × (modal bahan + biaya operasional per unit saat dijual). '
                                'Biaya bahan hanya informasi (belanja bahan sudah kamu catat sebagai pengeluaran). '
                                'Biaya operasional otomatis masuk uang keluar di laporan.',
                                style: tt.bodySmall?.copyWith(color: cs.onSecondaryContainer),
                              ),
                            ),
                          ]),
                        ),
                      ),
                    ),
                    if (items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 40),
                        child: Center(child: Text('Belum ada penjualan pada periode ini.')),
                      )
                    else ...[
                      FadeSlideIn(
                        index: 1,
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(children: [
                              _row('Omzet penjualan', revenue),
                              _row('Biaya bahan (modal)', material, color: Colors.orange.shade800),
                              _row('Biaya operasional', ops, color: Colors.orange.shade800),
                              _row('Total biaya produksi', totalCost, bold: true),
                              const Divider(),
                              _row('Omzet − biaya produksi', margin,
                                  bold: true,
                                  color: margin >= 0 ? Colors.green.shade700 : Colors.red),
                              if (revenue > 0)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                      '${(margin / revenue * 100).toStringAsFixed(1)}% dari omzet',
                                      style: tt.bodySmall),
                                ),
                            ]),
                          ),
                        ),
                      ),
                      if (anyMissing)
                        FadeSlideIn(
                          index: 2,
                          child: Card(
                            color: Colors.orange.withOpacity(0.18),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(children: [
                                Icon(Icons.warning_amber_rounded,
                                    size: 20, color: Colors.orange.shade900),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Beberapa produk belum punya harga modal sehingga biaya produksinya Rp 0. '
                                    'Isi harga modal di menu Produk agar akurat.',
                                    style: tt.bodySmall?.copyWith(color: Colors.orange.shade900),
                                  ),
                                ),
                              ]),
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
                        child: Text('Per Produk Terjual', style: tt.titleMedium),
                      ),
                      for (var i = 0; i < items.length; i++)
                        FadeSlideIn(
                          key: ValueKey(items[i].name),
                          index: i + 3,
                          child: _productCard(items[i]),
                        ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _row(String label, int value, {bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: bold ? const TextStyle(fontWeight: FontWeight.w600) : null)),
          AnimatedMoney(
              value: value,
              style: TextStyle(
                  fontWeight: bold ? FontWeight.bold : FontWeight.normal,
                  fontSize: bold ? 16 : 14,
                  color: color)),
        ]),
      );

  Widget _productCard(ProductionCost p) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pos = p.margin >= 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(p.name,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
            ),
            if (p.missingCost)
              Tooltip(
                message: 'Belum ada harga modal',
                child: Icon(Icons.warning_amber_rounded, size: 18, color: Colors.orange.shade800),
              ),
          ]),
          const SizedBox(height: 6),
          Text('${p.qty} terjual × (modal ${rp(p.unitCost)} + operasional ${rp(p.unitOp)})',
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _mini('Biaya produksi', rp(p.totalCost), Colors.orange.shade800)),
            Expanded(child: _mini('Omzet', rp(p.revenue), null)),
            Expanded(
                child: _mini('Selisih', rp(p.margin), pos ? Colors.green.shade700 : Colors.red)),
          ]),
          const SizedBox(height: 6),
          Text('Bahan ${rp(p.cost)} • Operasional ${rp(p.opCost)}',
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        ]),
      ),
    );
  }

  Widget _mini(String label, String value, Color? color) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: TextStyle(fontWeight: FontWeight.bold, color: color)),
        ),
      ]);
}
