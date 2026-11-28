import 'package:flutter/material.dart';

import '../utils/app_state.dart';
import 'cash_page.dart';
import 'dashboard_page.dart';
import 'products_page.dart';
import 'sales_page.dart';
import 'settings_page.dart';

/// Kerangka utama dengan navigasi di bawah.
/// Urutan: Dashboard · Keuangan · [PENJUALAN di tengah] · Produk · Pengaturan
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with SingleTickerProviderStateMixin {
  int _index = 0;
  static const _salesIndex = 2;

  // transisi halus saat pindah tab (fade + geser sedikit)
  late final AnimationController _anim = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 280), value: 1);
  late final Animation<double> _curve = CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic);
  late final Animation<Offset> _slide =
      Tween<Offset>(begin: const Offset(0, 0.02), end: Offset.zero).animate(_curve);

  final _pages = const <Widget>[
    DashboardPage(),
    CashPage(),
    SalesPage(),
    ProductsPage(),
    SettingsPage(),
  ];

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _select(int i) {
    if (i == _index) return;
    setState(() => _index = i);
    currentTab.value = i; // halaman lain hanya memuat ulang saat tab-nya dibuka
    _anim.forward(from: 0);
  }

  Widget _navItem(int i, IconData icon, IconData activeIcon, String label) {
    final cs = Theme.of(context).colorScheme;
    final selected = _index == i;
    final color = selected ? cs.primary : cs.onSurfaceVariant;
    return Expanded(
      child: InkWell(
        onTap: () => _select(i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
              decoration: BoxDecoration(
                color: selected ? cs.primaryContainer : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                child: Icon(selected ? activeIcon : icon, key: ValueKey(selected), color: color),
              ),
            ),
            const SizedBox(height: 2),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                  fontSize: 11,
                  color: color,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal),
              child: Text(label),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final salesSelected = _index == _salesIndex;

    return Scaffold(
      body: FadeTransition(
        opacity: _curve,
        child: SlideTransition(
          position: _slide,
          child: IndexedStack(index: _index, children: _pages),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: AnimatedScale(
        scale: salesSelected ? 1.08 : 1.0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutBack,
        child: SizedBox(
          width: 68,
          height: 68,
          child: FloatingActionButton(
            heroTag: 'nav_sales',
            shape: const CircleBorder(),
            elevation: salesSelected ? 6 : 3,
            backgroundColor: salesSelected ? cs.primary : cs.primaryContainer,
            foregroundColor: salesSelected ? cs.onPrimary : cs.onPrimaryContainer,
            onPressed: () => _select(_salesIndex),
            child: const Icon(Icons.point_of_sale, size: 32),
          ),
        ),
      ),
      bottomNavigationBar: BottomAppBar(
        height: 72,
        padding: EdgeInsets.zero,
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        child: Row(
          children: [
            _navItem(0, Icons.dashboard_outlined, Icons.dashboard, 'Dashboard'),
            _navItem(1, Icons.account_balance_wallet_outlined, Icons.account_balance_wallet,
                'Keuangan'),
            Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 200),
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: salesSelected ? FontWeight.bold : FontWeight.normal,
                        color: salesSelected ? cs.primary : cs.onSurfaceVariant),
                    child: const Text('Penjualan'),
                  ),
                ),
              ),
            ),
            _navItem(3, Icons.inventory_2_outlined, Icons.inventory_2, 'Produk'),
            _navItem(4, Icons.settings_outlined, Icons.settings, 'Pengaturan'),
          ],
        ),
      ),
    );
  }
}
