import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../utils/format.dart';
import '../utils/ui.dart';

/// Biaya operasional produksi (khusus owner): angka default per unit + saklar uang keluar otomatis.
class OpCostPage extends StatefulWidget {
  const OpCostPage({super.key});

  @override
  State<OpCostPage> createState() => _OpCostPageState();
}

class _OpCostPageState extends State<OpCostPage> {
  int _defaultOp = 0;
  bool _opInCash = true;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = AppDb.instance;
    await db.refreshSettings();
    final op = await db.getDefaultOpCost();
    final inCash = await db.opInCash();
    if (!mounted) return;
    setState(() {
      _defaultOp = op;
      _opInCash = inCash;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Biaya Operasional')),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  color: cs.secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'Biaya tidak langsung (gas, listrik, gaji, dll.) dirata-ratakan menjadi satu angka per unit terjual. '
                      'Tiap produk bisa punya angkanya sendiri di form Produk; yang dikosongkan memakai angka default di bawah.',
                      style: TextStyle(color: cs.onSecondaryContainer, fontSize: 13),
                    ),
                  ),
                ),
                Card(
                  child: Column(children: [
                    ListTile(
                      leading: const Icon(Icons.factory_outlined),
                      title: const Text('Biaya operasional default per unit'),
                      subtitle: Text('${rp(_defaultOp)} per unit terjual'),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () async {
                        final v = await askText(context,
                            title: 'Biaya operasional per unit',
                            initial: '$_defaultOp',
                            number: true,
                            label: 'Rupiah per unit');
                        if (v != null) {
                          await AppDb.instance.setSetting('default_op_cost', '${parseRp(v)}');
                          setState(() => _defaultOp = parseRp(v));
                          AppDb.instance.changes.value++;
                        }
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.account_balance_wallet_outlined),
                      title: const Text('Hitung otomatis ke uang keluar'),
                      subtitle: const Text(
                          'Biaya operasional × jumlah terjual otomatis masuk uang keluar di laporan dan dashboard. Matikan jika kamu mencatatnya manual di Keuangan.'),
                      isThreeLine: true,
                      value: _opInCash,
                      onChanged: (v) async {
                        setState(() => _opInCash = v);
                        await AppDb.instance.setSetting('op_in_cash', v ? '1' : '0');
                        AppDb.instance.changes.value++;
                      },
                    ),
                  ]),
                ),
              ],
            ),
    );
  }
}
