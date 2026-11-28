import 'package:flutter/material.dart';

import 'hpp_form_page.dart';
import 'hpp_tab.dart';

/// Hitung HPP (khusus owner) — dibuka dari menu di Dashboard.
class HppPage extends StatelessWidget {
  const HppPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hitung HPP'),
        actions: [
          IconButton(
            tooltip: 'Tambah perhitungan HPP',
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const HppFormPage())),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
      body: const HppTab(),
    );
  }
}
