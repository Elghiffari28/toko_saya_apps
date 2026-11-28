import 'package:flutter/material.dart';

import 'production_cost_tab.dart';

/// Biaya Produksi per produk (khusus owner) — dibuka dari menu di Dashboard.
class ProductionCostPage extends StatelessWidget {
  const ProductionCostPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Biaya Produksi')),
      body: const ProductionCostTab(watchTab: null),
    );
  }
}
