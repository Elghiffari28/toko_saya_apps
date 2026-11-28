import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/ingredient.dart';
import '../models/models.dart';
import '../utils/format.dart';
import '../utils/ui.dart';

/// Kalkulator HPP. BERDIRI SENDIRI: tidak mempengaruhi laporan keuangan.
///
/// Tiap bahan bisa dihitung untuk:
///  • SELURUH resep  → total biayanya dibagi "hasil resep" (produksi massal)
///  • PER PORSI/PCS  → langsung ditambahkan ke HPP (kemasan, topping, dll)
class HppFormPage extends StatefulWidget {
  final HppRecipe? recipe;
  const HppFormPage({super.key, this.recipe});

  @override
  State<HppFormPage> createState() => _HppFormPageState();
}

class _HppFormPageState extends State<HppFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _price;
  late final TextEditingController _yield;
  late List<Ingredient> _ings;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final r = widget.recipe;
    _name = TextEditingController(text: r?.name ?? '');
    _price = TextEditingController(text: (r == null || r.price == 0) ? '' : '${r.price}');
    _yield = TextEditingController(text: '${r?.yieldQty ?? 1}');
    _ings = [...(r?.ingredients ?? const <Ingredient>[])];
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _yield.dispose();
    super.dispose();
  }

  double get _batchTotal => _ings.where((i) => !i.perUnit).fold(0.0, (a, i) => a + i.cost);
  double get _unitTotal => _ings.where((i) => i.perUnit).fold(0.0, (a, i) => a + i.cost);
  bool get _hasBatch => _ings.any((i) => !i.perUnit);
  bool get _hasUnit => _ings.any((i) => i.perUnit);
  int get _yieldQty => math.max(1, parseRp(_yield.text));
  int get _hpp => hppOf(_ings, _yieldQty);
  int get _priceVal => parseRp(_price.text);
  int _suggest(int markup) => ((_hpp * (1 + markup / 100)) / 500).ceil() * 500;

  Future<void> _editIngredient({Ingredient? edit, int? index}) async {
    final result = await showIngredientSheet(context, edit: edit);
    if (result == null) return;
    setState(() {
      if (index == null) {
        _ings.add(result);
      } else {
        _ings[index] = result;
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    if (_ings.isEmpty) {
      snack(context, 'Tambahkan minimal 1 bahan');
      return;
    }
    setState(() => _saving = true);
    await AppDb.instance.saveRecipe(HppRecipe(
      id: widget.recipe?.id,
      name: _name.text.trim(),
      yieldQty: _yieldQty,
      price: _priceVal,
      ingredients: _ings,
    ));
    if (!mounted) return;
    Navigator.pop(context);
    snack(context, 'Perhitungan HPP tersimpan ✅');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
          title: Text(widget.recipe == null ? 'Perhitungan HPP Baru' : 'Ubah Perhitungan HPP')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                  labelText: 'Nama (mis. Nasi Goreng)', border: OutlineInputBorder()),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _price,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Harga jual per porsi/pcs (opsional)',
                helperText: 'Hanya untuk melihat margin',
                prefixText: 'Rp ',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            Row(children: [
              Icon(Icons.calculate_outlined, color: cs.primary),
              const SizedBox(width: 8),
              Text('Bahan', style: tt.titleMedium),
            ]),
            const SizedBox(height: 8),
            Card(
              color: cs.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Tiap bahan bisa dihitung untuk:\n'
                  '• Seluruh resep → dibagi hasil resep (produksi massal).\n'
                  '   Contoh: 1 kg minyak untuk 50 porsi → pilih "Seluruh resep", hasil resep 50.\n'
                  '• Per porsi → langsung ditambahkan ke HPP.\n'
                  '   Contoh: 1 kemasan per porsi.',
                  style: tt.bodySmall?.copyWith(color: cs.onSecondaryContainer),
                ),
              ),
            ),
            const SizedBox(height: 4),
            for (var i = 0; i < _ings.length; i++) _ingredientTile(i),
            OutlinedButton.icon(
              onPressed: () => _editIngredient(),
              icon: const Icon(Icons.add),
              label: const Text('Tambah Bahan'),
            ),
            const SizedBox(height: 12),
            if (_ings.isEmpty || _hasBatch)
              TextFormField(
                controller: _yield,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Hasil seluruh resep (jumlah porsi/pcs)',
                  helperText: 'Bahan "Seluruh resep" menghasilkan berapa porsi/pcs?',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => parseRp(v ?? '') <= 0 ? 'Minimal 1' : null,
              ),
            if (_ings.isNotEmpty) ...[
              const SizedBox(height: 12),
              _summaryCard(),
            ],
            if (_hpp > 0) ...[
              const SizedBox(height: 16),
              Text('Saran harga jual (markup dari HPP)', style: tt.labelLarge),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final m in [20, 30, 50, 100])
                  ActionChip(
                    label: Text('+$m% • ${rp(_suggest(m))}'),
                    onPressed: () => setState(() => _price.text = '${_suggest(m)}'),
                  ),
              ]),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save),
              label: const Text('Simpan Perhitungan'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ingredientTile(int i) {
    final g = _ings[i];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: () => _editIngredient(edit: g, index: i),
        title: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
            'Beli ${rp(g.buyPrice)} / ${fmtNum(g.buyQty)} ${g.buyUnit}\n'
            'Dipakai ${fmtNum(g.useQty)} ${g.useUnit} • ${g.perUnit ? 'per porsi' : 'seluruh resep'}'),
        isThreeLine: true,
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(rp(g.cost.round()), style: const TextStyle(fontWeight: FontWeight.bold)),
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => setState(() => _ings.removeAt(i)),
          ),
        ]),
      ),
    );
  }

  Widget _summaryCard() {
    final cs = Theme.of(context).colorScheme;
    final laba = _priceVal - _hpp;
    final margin = _priceVal > 0 ? (laba / _priceVal * 100) : 0.0;
    final perFromBatch = _batchTotal / _yieldQty;

    Widget row(String l, String v, {bool bold = false, Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Expanded(child: Text(l)),
            Text(v,
                style: TextStyle(
                    fontWeight: bold ? FontWeight.bold : FontWeight.normal,
                    fontSize: bold ? 17 : 14,
                    color: color)),
          ]),
        );

    return Card(
      color: cs.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          if (_hasBatch) ...[
            row('Bahan seluruh resep', rp(_batchTotal.round())),
            row('÷ Hasil resep', '$_yieldQty porsi/pcs'),
            row('= Biaya per porsi dari resep', rp(perFromBatch.round())),
          ],
          if (_hasUnit) row('+ Bahan per porsi', rp(_unitTotal.round())),
          const Divider(),
          row('HPP per porsi/pcs', rp(_hpp), bold: true),
          if (_priceVal > 0) ...[
            row('Harga jual', rp(_priceVal)),
            row('Selisih per porsi/pcs', rp(laba),
                bold: true, color: laba >= 0 ? Colors.green.shade700 : Colors.red),
            row('Margin', '${margin.toStringAsFixed(1)}%',
                color: laba >= 0 ? Colors.green.shade700 : Colors.red),
          ],
        ]),
      ),
    );
  }
}

// ───────────────────────── Sheet tambah/ubah bahan ─────────────────────────
Future<Ingredient?> showIngredientSheet(BuildContext context, {Ingredient? edit}) {
  return showModalBottomSheet<Ingredient>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _IngredientSheet(edit: edit),
  );
}

class _IngredientSheet extends StatefulWidget {
  final Ingredient? edit;
  const _IngredientSheet({this.edit});

  @override
  State<_IngredientSheet> createState() => _IngredientSheetState();
}

class _IngredientSheetState extends State<_IngredientSheet> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _price;
  late final TextEditingController _buyQty;
  late final TextEditingController _useQty;
  late String _buyUnit;
  late String _useUnit;
  late bool _perUnit;

  @override
  void initState() {
    super.initState();
    final e = widget.edit;
    _name = TextEditingController(text: e?.name ?? '');
    _price = TextEditingController(text: e == null ? '' : '${e.buyPrice}');
    _buyQty = TextEditingController(text: e == null ? '' : fmtNum(e.buyQty));
    _useQty = TextEditingController(text: e == null ? '' : fmtNum(e.useQty));
    _buyUnit = e?.buyUnit ?? 'g';
    _useUnit = e?.useUnit ?? 'g';
    _perUnit = e?.perUnit ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _buyQty.dispose();
    _useQty.dispose();
    super.dispose();
  }

  double get _cost => Ingredient.calc(
        price: parseRp(_price.text),
        buyQty: parseNum(_buyQty.text),
        buyUnit: _buyUnit,
        useQty: parseNum(_useQty.text),
        useUnit: _useUnit,
      );

  void _submit() {
    if (!_key.currentState!.validate()) return;
    Navigator.pop(
      context,
      Ingredient(
        id: widget.edit?.id,
        name: _name.text.trim(),
        buyPrice: parseRp(_price.text),
        buyQty: parseNum(_buyQty.text),
        buyUnit: _buyUnit,
        useQty: parseNum(_useQty.text),
        useUnit: _useUnit,
        perUnit: _perUnit,
      ),
    );
  }

  Widget _unitDropdown(String value, List<UnitDef> items, ValueChanged<String> onChanged) {
    return SizedBox(
      width: 96,
      child: DropdownButtonFormField<String>(
        value: value,
        isExpanded: true,
        decoration: const InputDecoration(border: OutlineInputBorder()),
        items: items.map((u) => DropdownMenuItem(value: u.label, child: Text(u.label))).toList(),
        onChanged: (v) => onChanged(v ?? value),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const numKb = TextInputType.numberWithOptions(decimal: true);
    String? positive(String? v) => parseNum(v ?? '') <= 0 ? 'Isi angka > 0' : null;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Form(
          key: _key,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.edit == null ? 'Tambah Bahan' : 'Ubah Bahan',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text('Contoh: Minyak — beli Rp 18.000 untuk 1 kg, dipakai 1 kg untuk seluruh resep',
                  style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                    labelText: 'Nama bahan', border: OutlineInputBorder()),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _price,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                    labelText: 'Harga beli bahan',
                    prefixText: 'Rp ',
                    border: OutlineInputBorder()),
                validator: (v) => parseRp(v ?? '') <= 0 ? 'Isi harga beli' : null,
              ),
              const SizedBox(height: 12),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: TextFormField(
                    controller: _buyQty,
                    keyboardType: numKb,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                        labelText: 'Jumlah yang dibeli', border: OutlineInputBorder()),
                    validator: positive,
                  ),
                ),
                const SizedBox(width: 8),
                _unitDropdown(_buyUnit, kUnits, (v) {
                  setState(() {
                    _buyUnit = v;
                    // satuan pakai harus sejenis dengan satuan beli
                    if (unitOf(_useUnit).family != unitOf(v).family) _useUnit = v;
                  });
                }),
              ]),
              const SizedBox(height: 16),
              Text('Takaran dipakai untuk', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Seluruh resep')),
                    ButtonSegment(value: true, label: Text('Per porsi/pcs')),
                  ],
                  selected: {_perUnit},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) => setState(() => _perUnit = s.first),
                ),
              ),
              const SizedBox(height: 12),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: TextFormField(
                    controller: _useQty,
                    keyboardType: numKb,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                        labelText: _perUnit
                            ? 'Jumlah dipakai per porsi'
                            : 'Jumlah dipakai untuk seluruh resep',
                        border: const OutlineInputBorder()),
                    validator: positive,
                  ),
                ),
                const SizedBox(width: 8),
                _unitDropdown(_useUnit, unitsLike(_buyUnit),
                    (v) => setState(() => _useUnit = v)),
              ]),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: cs.primaryContainer, borderRadius: BorderRadius.circular(12)),
                child: Text(
                    'Biaya bahan ini: ${rp(_cost.round())} ${_perUnit ? '(per porsi)' : '(seluruh resep)'}',
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: cs.onPrimaryContainer)),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _submit,
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                child: const Text('Simpan Bahan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
