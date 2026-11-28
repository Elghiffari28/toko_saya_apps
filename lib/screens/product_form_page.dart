import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/models.dart';
import '../utils/format.dart';
import '../utils/ui.dart';

/// Form tambah/ubah produk. Harga modal diisi manual atau diambil dari
/// perhitungan HPP (nilainya disalin). Biaya operasional per unit dikosongkan
/// untuk memakai angka default di Pengaturan.
class ProductFormPage extends StatefulWidget {
  final Product? product;
  const ProductFormPage({super.key, this.product});

  @override
  State<ProductFormPage> createState() => _ProductFormPageState();
}

class _ProductFormPageState extends State<ProductFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _price;
  late final TextEditingController _cost;
  late final TextEditingController _op;
  late final TextEditingController _stock;
  bool _saving = false;
  int _defaultOp = 0;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _name = TextEditingController(text: p?.name ?? '');
    _price = TextEditingController(text: p == null ? '' : '${p.price}');
    _cost = TextEditingController(text: (p == null || p.cost == 0) ? '' : '${p.cost}');
    _op = TextEditingController(text: p?.opCost == null ? '' : '${p!.opCost}');
    _stock = TextEditingController(text: p == null ? '' : '${p.stock}');
    AppDb.instance.getDefaultOpCost().then((v) {
      if (mounted) setState(() => _defaultOp = v);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _cost.dispose();
    _op.dispose();
    _stock.dispose();
    super.dispose();
  }

  int get _priceVal => parseRp(_price.text);
  int get _costVal => parseRp(_cost.text);
  bool get _opEmpty => _op.text.trim().isEmpty;
  int get _opEffective => _opEmpty ? _defaultOp : parseRp(_op.text);

  Future<void> _pickFromHpp() async {
    final recipes = await AppDb.instance.getRecipes();
    if (!mounted) return;
    final picked = await showModalBottomSheet<HppRecipe>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => recipes.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'Belum ada perhitungan HPP.\nBuat dulu di Dashboard → Hitung HPP.',
                textAlign: TextAlign.center,
              ),
            )
          : ListView(
              shrinkWrap: true,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Text('Pilih perhitungan HPP',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
                for (final r in recipes)
                  ListTile(
                    title: Text(r.name),
                    subtitle: Text('${r.ingredients.length} bahan • hasil ${r.yieldQty} porsi/pcs'),
                    trailing: Text(rp(r.hpp), style: const TextStyle(fontWeight: FontWeight.bold)),
                    onTap: () => Navigator.pop(ctx, r),
                  ),
              ],
            ),
    );
    if (picked == null) return;
    setState(() {
      _cost.text = '${picked.hpp}';
      if (_price.text.trim().isEmpty && picked.price > 0) _price.text = '${picked.price}';
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    await AppDb.instance.saveProduct(Product(
      id: widget.product?.id,
      name: _name.text.trim(),
      price: _priceVal,
      cost: _costVal,
      stock: parseRp(_stock.text),
      opCost: _opEmpty ? null : parseRp(_op.text),
    ));
    if (!mounted) return;
    Navigator.pop(context);
    snack(context, 'Produk tersimpan ✅');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final totalCost = _costVal + _opEffective;
    final selisih = _priceVal - totalCost;

    return Scaffold(
      appBar: AppBar(title: Text(widget.product == null ? 'Tambah Produk' : 'Ubah Produk')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration:
                  const InputDecoration(labelText: 'Nama produk', border: OutlineInputBorder()),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _price,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                  labelText: 'Harga jual', prefixText: 'Rp ', border: OutlineInputBorder()),
              validator: (v) => parseRp(v ?? '') <= 0 ? 'Isi harga jual' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _cost,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Harga modal bahan (opsional)',
                prefixText: 'Rp ',
                border: OutlineInputBorder(),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _pickFromHpp,
                icon: const Icon(Icons.calculate_outlined),
                label: const Text('Ambil dari perhitungan HPP'),
              ),
            ),
            const SizedBox(height: 4),
            TextFormField(
              controller: _op,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Biaya operasional per unit',
                helperText: _opEmpty
                    ? 'Kosong = ikut default (${rp(_defaultOp)}). Isi 0 jika tanpa biaya operasional.'
                    : 'Dihitung otomatis × jumlah terjual',
                helperMaxLines: 2,
                prefixText: 'Rp ',
                border: const OutlineInputBorder(),
              ),
            ),
            if (_priceVal > 0 && totalCost > 0) ...[
              const SizedBox(height: 12),
              Card(
                color: cs.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'Modal ${rp(_costVal)} + operasional ${rp(_opEffective)} = ${rp(totalCost)} per unit\n'
                    'Selisih dari harga jual: ${rp(selisih)} '
                    '(${(selisih / _priceVal * 100).toStringAsFixed(1)}%)',
                    style: TextStyle(color: cs.onPrimaryContainer),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: _stock,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Stok', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save),
              label: const Text('Simpan Produk'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
          ],
        ),
      ),
    );
  }
}
