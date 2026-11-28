import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/models.dart';
import '../utils/app_state.dart';
import '../utils/format.dart';
import '../utils/watch.dart';
import '../widgets/animations.dart';
import 'data_page.dart';
import 'hpp_page.dart';
import 'opcost_page.dart';
import 'production_cost_page.dart';
import 'report_page.dart';
import 'staff_page.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  DashboardData? _data;
  VoidCallback? _stopWatch;

  @override
  void initState() {
    super.initState();
    _stopWatch = watchData(0, _load);
    _load();
  }

  @override
  void dispose() {
    _stopWatch?.call();
    super.dispose();
  }

  Future<void> _load() async {
    final d = await AppDb.instance.dashboard();
    if (!mounted) return;
    setState(() => _data = d);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final d = _data;

    return Scaffold(
      appBar: AppBar(
        title: ValueListenableBuilder<String>(
          valueListenable: storeName,
          builder: (_, name, __) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
              Text(hariLengkap(DateTime.now()), style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
      body: d == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  // Kartu utama: penjualan hari ini
                  FadeSlideIn(
                    index: 0,
                    child: Card(
                      color: cs.primary,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Icon(Icons.trending_up, color: cs.onPrimary),
                              const SizedBox(width: 8),
                              Text('Penjualan Hari Ini', style: TextStyle(color: cs.onPrimary)),
                            ]),
                            const SizedBox(height: 8),
                            AnimatedMoney(
                              value: d.salesToday,
                              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                  color: cs.onPrimary, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text('${d.trxToday} transaksi',
                                style: TextStyle(color: cs.onPrimary.withOpacity(0.85))),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  FadeSlideIn(
                    index: 1,
                    child: Row(children: [
                      Expanded(
                          child: _StatCard(
                              icon: Icons.calendar_month,
                              label: 'Penjualan Bulan Ini',
                              amount: d.salesMonth,
                              color: Colors.green)),
                      Expanded(
                          child: _StatCard(
                              icon: Icons.add_card,
                              label: 'Pemasukan Lain Bulan Ini',
                              amount: d.incomeMonth,
                              color: Colors.teal)),
                    ]),
                  ),
                  FadeSlideIn(
                    index: 2,
                    child: Row(children: [
                      Expanded(
                          child: _StatCard(
                              icon: Icons.south_west,
                              label: 'Pengeluaran Hari Ini',
                              amount: d.expToday,
                              color: Colors.orange)),
                      Expanded(
                          child: _StatCard(
                              icon: Icons.account_balance_wallet,
                              label: 'Pengeluaran Bulan Ini',
                              amount: d.expMonth,
                              color: Colors.red)),
                    ]),
                  ),
                  FadeSlideIn(
                    index: 3,
                    child: Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              (d.cashMonth >= 0 ? Colors.blue : Colors.red).withOpacity(0.15),
                          child: Icon(Icons.savings,
                              color: d.cashMonth >= 0 ? Colors.blue : Colors.red),
                        ),
                        title: const Text('Sisa Kas Bulan Ini'),
                        subtitle: const Text('Uang masuk − uang keluar'),
                        trailing: AnimatedMoney(
                            value: d.cashMonth,
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: d.cashMonth >= 0 ? Colors.blue : Colors.red)),
                      ),
                    ),
                  ),
                  FadeSlideIn(
                    index: 4,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _section('Menu'),
                      _menuGrid(),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  FadeSlideIn(
                    index: 5,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _section('Penjualan 7 Hari Terakhir'),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 16, 8, 12),
                          child: _WeekChart(data: d.week),
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  FadeSlideIn(
                    index: 6,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _section('Stok Menipis'),
                      Card(
                        child: d.lowStock.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(16), child: Text('Semua stok aman 👍'))
                            : Column(
                                children: d.lowStock
                                    .map((p) => ListTile(
                                          dense: true,
                                          leading: const Icon(Icons.warning_amber,
                                              color: Colors.orange),
                                          title: Text(p.name),
                                          trailing: Text('Sisa ${p.stock}',
                                              style: TextStyle(
                                                  color: p.stock == 0 ? Colors.red : null,
                                                  fontWeight: FontWeight.bold)),
                                        ))
                                    .toList(),
                              ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  FadeSlideIn(
                    index: 7,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _section('Transaksi Terakhir'),
                      Card(
                        child: d.recent.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(16), child: Text('Belum ada transaksi.'))
                            : Column(
                                children: d.recent
                                    .map((s) => ListTile(
                                          dense: true,
                                          leading: const Icon(Icons.receipt_long),
                                          title: Text(rp(s.total),
                                              style:
                                                  const TextStyle(fontWeight: FontWeight.bold)),
                                          subtitle: Text(
                                              '${tglJam(s.date)} • ${s.items.fold<int>(0, (a, i) => a + i.qty)} item'),
                                        ))
                                    .toList(),
                              ),
                      ),
                    ]),
                  ),
                ],
              ),
            ),
    );
  }

  void _open(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  /// Pintasan menu, 4 kolom. Owner melihat semua; staff hanya Laporan.
  Widget _menuGrid() {
    final items = <_MenuItem>[
      _MenuItem(Icons.bar_chart, 'Laporan', Colors.indigo, () => _open(const ReportPage())),
      if (isOwner) ...[
        _MenuItem(Icons.groups_outlined, 'Kelola Staff', Colors.teal, () => _open(const StaffPage())),
        _MenuItem(Icons.storage_outlined, 'Data', Colors.blueGrey, () => _open(const DataPage())),
        _MenuItem(Icons.calculate_outlined, 'Hitung HPP', Colors.orange, () => _open(const HppPage())),
        _MenuItem(Icons.factory_outlined, 'Biaya Produksi', Colors.deepOrange,
            () => _open(const ProductionCostPage())),
        _MenuItem(Icons.tune, 'Biaya Operasional', Colors.purple, () => _open(const OpCostPage())),
      ],
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
        child: GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          childAspectRatio: 0.8,
          children: [for (final m in items) _MenuTile(item: m)],
        ),
      ),
    );
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
        child: Text(t, style: Theme.of(context).textTheme.titleMedium),
      );
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final int amount;
  final Color color;

  const _StatCard(
      {required this.icon, required this.label, required this.amount, required this.color});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
                radius: 16,
                backgroundColor: color.withOpacity(0.15),
                child: Icon(icon, size: 18, color: color)),
            const SizedBox(height: 10),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: AnimatedMoney(
                value: amount,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekChart extends StatelessWidget {
  final List<DailyTotal> data;
  const _WeekChart({required this.data});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final maxV = data.fold<int>(0, (m, e) => e.total > m ? e.total : m);
    final today = DateTime.now().day;

    return SizedBox(
      height: 150,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: data.map((e) {
          final h = maxV == 0 ? 4.0 : 4.0 + (e.total / maxV) * 90;
          final isToday = e.day.day == today;
          return Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(rpShort(e.total), style: const TextStyle(fontSize: 10)),
                const SizedBox(height: 4),
                GrowBar(height: h, color: isToday ? cs.primary : cs.primary.withOpacity(0.35)),
                const SizedBox(height: 6),
                Text(hariSingkat(e.day), style: const TextStyle(fontSize: 11)),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _MenuItem {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _MenuItem(this.icon, this.label, this.color, this.onTap);
}

class _MenuTile extends StatelessWidget {
  final _MenuItem item;
  const _MenuTile({required this.item});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: item.onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: item.color.withOpacity(0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(item.icon, color: item.color),
          ),
          const SizedBox(height: 6),
          Text(item.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, height: 1.15)),
        ],
      ),
    );
  }
}
