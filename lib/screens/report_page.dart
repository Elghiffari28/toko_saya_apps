import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../db/database_helper.dart';
import '../models/report.dart';
import '../utils/app_state.dart';
import '../utils/format.dart';
import '../utils/report_export.dart';
import '../utils/ui.dart';
import '../utils/watch.dart';

enum _Period { today, week, month, lastMonth, custom }

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  VoidCallback? _stopWatch;
  _Period _period = _Period.month;
  late DateTime _start;
  late DateTime _end; // eksklusif
  ReportData? _data;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _apply(_Period.month);
    _stopWatch = watchData(null, _load);
    _load();
  }

  @override
  void dispose() {
    _stopWatch?.call();
    super.dispose();
  }

  void _apply(_Period p) {
    final n = DateTime.now();
    switch (p) {
      case _Period.today:
        _start = DateTime(n.year, n.month, n.day);
        _end = DateTime(n.year, n.month, n.day + 1);
      case _Period.week:
        _start = DateTime(n.year, n.month, n.day - 6);
        _end = DateTime(n.year, n.month, n.day + 1);
      case _Period.month:
        _start = DateTime(n.year, n.month);
        _end = DateTime(n.year, n.month + 1);
      case _Period.lastMonth:
        _start = DateTime(n.year, n.month - 1);
        _end = DateTime(n.year, n.month);
      case _Period.custom:
        break;
    }
    _period = p;
  }

  Future<void> _load() async {
    final d = await AppDb.instance.report(_start, _end);
    if (!mounted) return;
    setState(() => _data = d);
  }

  Future<void> _select(_Period p) async {
    if (p == _Period.custom) {
      final lastDay = DateTime(_end.year, _end.month, _end.day - 1);
      final r = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime.now().add(const Duration(days: 365)),
        initialDateRange: DateTimeRange(start: _start, end: lastDay),
      );
      if (r == null) return;
      _start = DateTime(r.start.year, r.start.month, r.start.day);
      _end = DateTime(r.end.year, r.end.month, r.end.day + 1);
      _period = p;
    } else {
      _apply(p);
    }
    setState(() => _data = null);
    _load();
  }

  String get _label {
    final last = DateTime(_end.year, _end.month, _end.day - 1);
    if (_start == last) return tgl(_start);
    return '${tgl(_start)} – ${tgl(last)}';
  }

  /// Ekspor SATU file Excel (.xlsx) berisi semua sheet laporan.
  Future<void> _exportXlsx() async {
    final d = _data;
    if (d == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      final db = AppDb.instance;
      final lines = await db.salesLines(_start, _end);
      final entries = await db.getCashEntriesInRange(_start, _end);
      final bytes = buildReportXlsx(
        report: d,
        storeName: storeName.value,
        periodLabel: _label,
        salesLines: lines,
        entries: entries,
      );
      final last = DateTime(_end.year, _end.month, _end.day - 1);
      final f = DateFormat('yyyyMMdd');
      final name = 'laporan_${f.format(_start)}_${f.format(last)}.xlsx';
      await Share.shareXFiles(
        [
          XFile.fromData(bytes,
              mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
              name: name)
        ],
        fileNameOverrides: [name],
        subject: 'Laporan Keuangan ${storeName.value} $_label',
      );
    } catch (e) {
      if (mounted) await showError(context, 'Gagal ekspor laporan', e);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Keuangan'),
        actions: [
          if (isOwner)
            IconButton(
            tooltip: 'Ekspor ke Excel',
            onPressed: (d == null || _exporting) ? null : _exportXlsx,
            icon: _exporting
                ? const SizedBox(
                    width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.file_download_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(children: [
              for (final e in {
                _Period.today: 'Hari ini',
                _Period.week: '7 hari',
                _Period.month: 'Bulan ini',
                _Period.lastMonth: 'Bulan lalu',
                _Period.custom: 'Pilih tanggal',
              }.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(e.value),
                    selected: _period == e.key,
                    onSelected: (_) => _select(e.key),
                  ),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
            child: Align(
                alignment: Alignment.centerLeft,
                child: Text(_label, style: Theme.of(context).textTheme.bodySmall)),
          ),
          Expanded(
            child: d == null
                ? const Center(child: CircularProgressIndicator())
                : _content(d),
          ),
        ],
      ),
    );
  }

  Widget _content(ReportData d) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final green = Colors.green.shade700;

    Widget line(String l, String v, {bool bold = false, Color? color, bool indent = false}) =>
        Padding(
          padding: EdgeInsets.fromLTRB(indent ? 16 : 0, 4, 0, 4),
          child: Row(children: [
            Expanded(
                child: Text(l,
                    style: bold
                        ? const TextStyle(fontWeight: FontWeight.w600)
                        : tt.bodyMedium?.copyWith(color: indent ? cs.onSurfaceVariant : null))),
            Text(v,
                style: TextStyle(
                    fontWeight: bold ? FontWeight.bold : FontWeight.normal,
                    fontSize: bold ? 16 : 14,
                    color: color)),
          ]),
        );

    final maxDaily = d.daily.fold<int>(0, (m, e) => e.total > m ? e.total : m);
    final maxIn = d.incomeByCategory.fold<int>(0, (m, e) => e.total > m ? e.total : m);
    final outList = [
      ...d.expenseByCategory,
      if (d.autoOpCost > 0)
        CategoryTotal('Biaya operasional produksi (otomatis)', d.autoOpCost, 0),
    ]..sort((a, b) => b.total.compareTo(a.total));
    final maxOut = outList.fold<int>(0, (m, e) => e.total > m ? e.total : m);
    final shownDaily = d.daily.length > 31 ? d.daily.sublist(d.daily.length - 31) : d.daily;

    Widget bar(double ratio, Color color) => ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
              value: ratio.clamp(0, 1).toDouble(),
              minHeight: 8,
              color: color,
              backgroundColor: cs.surfaceContainerHighest),
        );

    Widget categoryCard(List<CategoryTotal> list, int total, int maxV, Color color, String empty) =>
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: list.isEmpty
                ? Text(empty)
                : Column(children: [
                    for (final c in list)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(children: [
                          Row(children: [
                            Expanded(child: Text(c.category)),
                            Text(
                                '${rp(c.total)}  (${total == 0 ? 0 : (c.total / total * 100).round()}%)',
                                style: tt.bodySmall),
                          ]),
                          const SizedBox(height: 4),
                          bar(maxV == 0 ? 0 : c.total / maxV, color),
                        ]),
                      ),
                  ]),
          ),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        // ── Kas ──
        _title('Kas', top: 4),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              line('Saldo awal periode', rp(d.openingBalance)),
              const Divider(),
              line('Uang masuk', '+ ${rp(d.cashIn)}', bold: true, color: green),
              line('Penjualan', rp(d.sales), indent: true),
              line('Pemasukan lain', rp(d.otherIncome), indent: true),
              const SizedBox(height: 4),
              line('Uang keluar', '- ${rp(d.cashOut)}', bold: true, color: Colors.red),
              line('Pengeluaran dicatat', rp(d.expenses), indent: true),
              if (d.autoOpCost > 0)
                line('Biaya operasional produksi (otomatis)', rp(d.autoOpCost), indent: true),
              const Divider(),
              line('Sisa kas', rp(d.closingBalance),
                  bold: true, color: d.closingBalance >= 0 ? green : Colors.red),
              line('Selisih periode ini', '${d.net >= 0 ? '+' : '-'} ${rp(d.net.abs())}',
                  indent: true),
            ]),
          ),
        ),
        Row(children: [
          Expanded(child: _mini('Transaksi', '${d.trx}', Icons.receipt_long)),
          Expanded(child: _mini('Item terjual', '${d.itemsSold}', Icons.shopping_bag)),
          Expanded(child: _mini('Rata-rata', rp(d.avgPerTrx), Icons.functions)),
        ]),

        // ── Penjualan per hari ──
        _title('Penjualan per Hari'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: shownDaily.isEmpty
                ? const Text('Belum ada penjualan pada periode ini.')
                : Column(children: [
                    for (final e in shownDaily)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(children: [
                          SizedBox(
                              width: 56,
                              child: Text(DateFormat('d MMM', 'id_ID').format(e.day),
                                  style: tt.bodySmall)),
                          Expanded(child: bar(maxDaily == 0 ? 0 : e.total / maxDaily, cs.primary)),
                          SizedBox(
                              width: 96,
                              child: Text(rp(e.total),
                                  textAlign: TextAlign.right, style: tt.bodySmall)),
                        ]),
                      ),
                  ]),
          ),
        ),

        // ── Produk terlaris ──
        _title('Produk Terlaris'),
        Card(
          child: d.topProducts.isEmpty
              ? const Padding(padding: EdgeInsets.all(16), child: Text('Belum ada data.'))
              : Column(children: [
                  for (var i = 0; i < d.topProducts.length; i++)
                    ListTile(
                      dense: true,
                      leading: CircleAvatar(
                          radius: 14,
                          backgroundColor: cs.primaryContainer,
                          child: Text('${i + 1}', style: const TextStyle(fontSize: 12))),
                      title: Text(d.topProducts[i].name),
                      subtitle: Text('${d.topProducts[i].qty} terjual'),
                      trailing: Text(rp(d.topProducts[i].revenue),
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                ]),
        ),

        // ── Pemasukan lain per kategori ──
        _title('Pemasukan Lain per Kategori'),
        categoryCard(d.incomeByCategory, d.otherIncome, maxIn, green,
            'Tidak ada pemasukan lain pada periode ini.'),

        // ── Pengeluaran per kategori ──
        _title('Pengeluaran per Kategori'),
        categoryCard(outList, d.cashOut, maxOut, Colors.red.shade400,
            'Belum ada pengeluaran pada periode ini.'),
      ],
    );
  }

  Widget _title(String t, {double top = 16}) => Padding(
        padding: EdgeInsets.fromLTRB(4, top, 4, 4),
        child: Text(t, style: Theme.of(context).textTheme.titleMedium),
      );

  Widget _mini(String label, String value, IconData icon) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 6),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value, style: const TextStyle(fontWeight: FontWeight.bold))),
          ]),
        ),
      );
}
