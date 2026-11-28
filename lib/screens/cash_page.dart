import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/models.dart';
import '../utils/app_state.dart';
import '../utils/format.dart';
import '../utils/ui.dart';
import '../utils/watch.dart';
import '../widgets/animations.dart';
import 'production_cost_tab.dart';

IconData _catIcon(String c, bool income) {
  if (income) {
    switch (c) {
      case 'Modal/Setoran':
        return Icons.savings;
      case 'Pinjaman':
        return Icons.handshake;
      default:
        return Icons.add_card;
    }
  }
  switch (c) {
    case kStockCategory:
      return Icons.shopping_basket;
    case 'Gaji':
      return Icons.groups;
    case 'Listrik & Air':
      return Icons.bolt;
    case 'Sewa':
      return Icons.home_work;
    case 'Transport':
      return Icons.local_shipping;
    case 'Operasional':
      return Icons.build;
    default:
      return Icons.receipt;
  }
}

/// Menu Keuangan. Tab "Catatan": pemasukan (selain penjualan) & pengeluaran,
/// dengan harga satuan × qty. Tab "Biaya Produksi": biaya produksi per produk terjual.
class CashPage extends StatefulWidget {
  const CashPage({super.key});

  @override
  State<CashPage> createState() => _CashPageState();
}

class _CashPageState extends State<CashPage> with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: isOwner ? 2 : 1, vsync: this);
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  List<CashEntry>? _items;
  int _autoOp = 0; // biaya operasional produksi otomatis bulan ini
  String _filter = 'all'; // all | in | out
  VoidCallback? _stopWatch;

  @override
  void initState() {
    super.initState();
    _tab.addListener(() => setState(() {}));
    _stopWatch = watchData(1, _load);
    _load();
  }

  @override
  void dispose() {
    _stopWatch?.call();
    _tab.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await AppDb.instance.getCashEntries(_month);
    final auto = await AppDb.instance.autoOpCost(
        DateTime(_month.year, _month.month), DateTime(_month.year, _month.month + 1));
    if (!mounted) return;
    setState(() {
      _items = list;
      _autoOp = auto;
    });
  }

  void _shift(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
    _load();
  }

  Future<void> _form({CashEntry? edit, String kind = kKindOut}) async {
    final result = await showDialog<CashEntry>(
      context: context,
      builder: (_) => _EntryDialog(edit: edit, kind: edit?.kind ?? kind),
    );
    if (result == null) return;
    await AppDb.instance.saveCashEntry(result);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Keuangan'),
        actions: [
          if (_tab.index == 0)
            PopupMenuButton<String>(
              tooltip: 'Tambah catatan',
              icon: const Icon(Icons.add_circle_outline),
              onSelected: (k) => _form(kind: k),
              itemBuilder: (_) => const [
                PopupMenuItem(
                    value: kKindOut,
                    child: ListTile(
                        leading: Icon(Icons.north_east, color: Colors.red),
                        title: Text('Catat Pengeluaran'))),
                PopupMenuItem(
                    value: kKindIn,
                    child: ListTile(
                        leading: Icon(Icons.south_west, color: Colors.green),
                        title: Text('Catat Pemasukan'))),
              ],
            ),
        ],
        bottom: isOwner
            ? TabBar(
                controller: _tab,
                tabs: const [
                  Tab(icon: Icon(Icons.swap_vert), text: 'Catatan'),
                  Tab(icon: Icon(Icons.factory_outlined), text: 'Biaya Produksi'),
                ],
              )
            : null,
      ),
      body: isOwner
          ? TabBarView(
              controller: _tab,
              children: [_notesTab(), const ProductionCostTab()],
            )
          : _notesTab(),
    );
  }

  Widget _notesTab() {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final all = _items;
    final inTotal = all?.where((e) => e.isIncome).fold<int>(0, (a, e) => a + e.amount) ?? 0;
    final outTotal = all?.where((e) => !e.isIncome).fold<int>(0, (a, e) => a + e.amount) ?? 0;
    final now = DateTime.now();
    final isCurrent = _month.year == now.year && _month.month == now.month;
    final shown = all
        ?.where((e) => _filter == 'all' || (_filter == 'in' ? e.isIncome : !e.isIncome))
        .toList();

    return Column(
      children: [
        Card(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
            child: Column(children: [
              Row(children: [
                IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left)),
                Expanded(
                    child: Center(
                        child: Text(bulan(_month),
                            style: tt.titleMedium?.copyWith(fontWeight: FontWeight.bold)))),
                IconButton(
                    onPressed: isCurrent ? null : () => _shift(1),
                    icon: const Icon(Icons.chevron_right)),
              ]),
              Row(children: [
                Expanded(child: _total('Pemasukan lain', inTotal, Colors.green.shade700)),
                Container(width: 1, height: 36, color: cs.outlineVariant),
                Expanded(child: _total('Pengeluaran', outTotal, Colors.red)),
              ]),
              if (_autoOp > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                  child: Row(children: [
                    Icon(Icons.auto_awesome, size: 16, color: cs.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                          'Biaya operasional produksi (otomatis dari penjualan): ${rp(_autoOp)}',
                          style: tt.bodySmall),
                    ),
                  ]),
                ),
            ]),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Row(children: [
            for (final e in const {
              'all': 'Semua',
              'in': 'Pemasukan',
              'out': 'Pengeluaran',
            }.entries)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(e.value),
                  selected: _filter == e.key,
                  onSelected: (_) => setState(() => _filter = e.key),
                ),
              ),
          ]),
        ),
        Expanded(
          child: shown == null
              ? const Center(child: CircularProgressIndicator())
              : shown.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          const Text(
                            'Belum ada catatan.\nCatat pemasukan selain penjualan (mis. tambahan modal) dan semua pengeluaran. '
                            'Penjualan dari menu Penjualan otomatis dihitung di laporan.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          Wrap(spacing: 8, runSpacing: 8, children: [
                            FilledButton.icon(
                                onPressed: () => _form(kind: kKindOut),
                                icon: const Icon(Icons.north_east),
                                label: const Text('Pengeluaran')),
                            FilledButton.tonalIcon(
                                onPressed: () => _form(kind: kKindIn),
                                icon: const Icon(Icons.south_west),
                                label: const Text('Pemasukan')),
                          ]),
                        ]),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: shown.length,
                      itemBuilder: (_, i) {
                        final e = shown[i];
                        final color = e.isIncome ? Colors.green.shade700 : Colors.red;
                        return FadeSlideIn(
                          key: ValueKey(e.id),
                          index: i,
                          child: Card(
                            child: ListTile(
                              onTap: isOwner ? () => _form(edit: e) : null,
                              leading: CircleAvatar(
                                  backgroundColor: color.withOpacity(0.12),
                                  child: Icon(_catIcon(e.category, e.isIncome), color: color)),
                              title: Text(e.title),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${e.category} • ${tgl(e.date)}'),
                                  if (e.qty != 1)
                                    Text('${fmtNum(e.qty)} × ${rp(e.unitPrice)}',
                                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                                ],
                              ),
                              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                Text('${e.isIncome ? '+' : '-'} ${rp(e.amount)}',
                                    style: TextStyle(fontWeight: FontWeight.bold, color: color)),
                                if (isOwner)
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () async {
                                    if (await confirm(context, 'Hapus catatan?', e.title)) {
                                      await AppDb.instance.deleteCashEntry(e.id!);
                                    }
                                  },
                                ),
                              ]),
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _total(String label, int value, Color color) => Column(children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: AnimatedMoney(
              value: value,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: color)),
        ),
      ]);
}

/// Dialog tambah/ubah catatan: harga satuan × qty = total.
/// Controller dikelola State sendiri (aman di-dispose).
class _EntryDialog extends StatefulWidget {
  final CashEntry? edit;
  final String kind;
  const _EntryDialog({this.edit, required this.kind});

  @override
  State<_EntryDialog> createState() => _EntryDialogState();
}

class _EntryDialogState extends State<_EntryDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title =
      TextEditingController(text: widget.edit?.title ?? '');
  late final TextEditingController _price = TextEditingController(
      text: widget.edit == null ? '' : '${widget.edit!.unitPrice}');
  late final TextEditingController _qty =
      TextEditingController(text: widget.edit == null ? '1' : fmtNum(widget.edit!.qty));
  late String _kind = widget.kind;
  late String _category;
  late DateTime _date = widget.edit?.date ?? DateTime.now();

  List<String> get _cats => _kind == kKindIn ? kIncomeCategories : kExpenseCategories;

  int get _total => (parseRp(_price.text) * parseNum(_qty.text)).round();

  @override
  void initState() {
    super.initState();
    var c = widget.edit?.category ?? _cats.first;
    if (c == kLegacyStockCategory) c = kStockCategory;
    _category = _cats.contains(c) ? c : 'Lainnya';
  }

  @override
  void dispose() {
    _title.dispose();
    _price.dispose();
    _qty.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      CashEntry(
        id: widget.edit?.id,
        date: _date,
        title: _title.text.trim(),
        amount: _total,
        category: _category,
        kind: _kind,
        unitPrice: parseRp(_price.text),
        qty: parseNum(_qty.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.edit == null ? 'Tambah Catatan' : 'Ubah Catatan'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: kKindOut, label: Text('Pengeluaran')),
                  ButtonSegment(value: kKindIn, label: Text('Pemasukan')),
                ],
                selected: {_kind},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() {
                  _kind = s.first;
                  _category = _cats.first;
                }),
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                  labelText: 'Keterangan',
                  hintText: _kind == kKindIn ? 'mis. Tambahan modal' : 'mis. Beli minyak'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
            ),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                flex: 3,
                child: TextFormField(
                  controller: _price,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration:
                      const InputDecoration(labelText: 'Harga satuan', prefixText: 'Rp '),
                  validator: (v) => parseRp(v ?? '') <= 0 ? 'Isi harga' : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: TextFormField(
                  controller: _qty,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(labelText: 'Qty'),
                  validator: (v) => parseNum(v ?? '') <= 0 ? 'Isi > 0' : null,
                ),
              ),
            ]),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: cs.primaryContainer, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Text('Total', style: TextStyle(color: cs.onPrimaryContainer)),
                const Spacer(),
                Text(rp(_total),
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: cs.onPrimaryContainer)),
              ]),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _category,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: _cats.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: (v) => setState(() => _category = v ?? _category),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text(tgl(_date)),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (picked != null) {
                  final n = DateTime.now();
                  setState(() =>
                      _date = DateTime(picked.year, picked.month, picked.day, n.hour, n.minute));
                }
              },
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(onPressed: _submit, child: const Text('Simpan')),
      ],
    );
  }
}
