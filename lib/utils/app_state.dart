import 'package:flutter/material.dart';

final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.light);
final ValueNotifier<String> storeName = ValueNotifier('Toko Saya');

/// Tab yang sedang terbuka di navigasi bawah (0 Dashboard, 1 Keuangan, 2 Penjualan, 3 Produk, 4 Pengaturan).
final ValueNotifier<int> currentTab = ValueNotifier(0);

/// Role pengguna yang sedang login: 'owner' atau 'staff'.
final ValueNotifier<String> userRole = ValueNotifier('staff');
final ValueNotifier<String> userEmail = ValueNotifier('');
final ValueNotifier<String> userName = ValueNotifier('');
bool get isOwner => userRole.value == 'owner';

/// Untuk menampilkan pesan error dari mana saja.
final GlobalKey<ScaffoldMessengerState> messengerKey = GlobalKey<ScaffoldMessengerState>();
