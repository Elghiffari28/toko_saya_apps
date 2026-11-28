import 'package:flutter/foundation.dart';

import '../db/database_helper.dart';
import 'app_state.dart';

/// Memuat ulang data saat database berubah, tetapi HANYA jika tab pemilik halaman
/// sedang terbuka. Tab lain ditandai "kotor" dan dimuat saat dibuka.
/// Hasilnya lebih ringan dan lebih mulus (tidak ada 5 halaman reload bersamaan).
/// [tab] null = halaman yang di-push (selalu aktif). Mengembalikan fungsi pembatal.
VoidCallback watchData(int? tab, VoidCallback reload) {
  var dirty = false;
  bool active() => tab == null || currentTab.value == tab;

  void onChange() {
    if (active()) {
      reload();
    } else {
      dirty = true;
    }
  }

  void onTab() {
    // Data online bisa diubah dari perangkat lain → selalu segarkan saat tab dibuka.
    if (active()) {
      dirty = false;
      reload();
    }
  }

  AppDb.instance.changes.addListener(onChange);
  currentTab.addListener(onTab);
  return () {
    AppDb.instance.changes.removeListener(onChange);
    currentTab.removeListener(onTab);
  };
}
