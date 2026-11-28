import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../models/ingredient.dart';
import '../models/models.dart';
import '../models/profile.dart';
import '../models/report.dart';

int _i(Object? v) => v is num ? v.toInt() : (int.tryParse('$v') ?? 0);
double _d(Object? v) => v is num ? v.toDouble() : (double.tryParse('$v') ?? 0);
Map<String, dynamic> _map(Object? v) => Map<String, dynamic>.from(v as Map);
List<Map<String, dynamic>> _list(Object? v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

/// Akses data ke Supabase (online). Nama method SAMA dengan versi offline (SQLite),
/// sehingga halaman-halaman tidak perlu tahu data datang dari mana.
/// Hak akses ditegakkan di SERVER (Row Level Security + fungsi RPC), bukan di sini.
class AppDb {
  AppDb._();
  static final AppDb instance = AppDb._();

  SupabaseClient get _c => Supabase.instance.client;

  final ValueNotifier<int> changes = ValueNotifier<int>(0);
  void _notify() => changes.value++;

  // ───────────────────────── Akun ─────────────────────────
  Future<Profile?> myProfile() async {
    final uid = _c.auth.currentUser?.id;
    if (uid == null) return null;
    final r = await _c.from('profiles').select().eq('id', uid).maybeSingle();
    return r == null ? null : Profile.fromMap(r);
  }

  Future<List<Profile>> getProfiles() async {
    final rows = await _c.from('profiles').select().order('created_at');
    return rows.map((r) => Profile.fromMap(r)).toList();
  }

  Future<void> updateProfile(String id, {String? role, bool? active}) async {
    final m = <String, dynamic>{if (role != null) 'role': role, if (active != null) 'active': active};
    if (m.isEmpty) return;
    await _c.from('profiles').update(m).eq('id', id);
  }

  Future<void> signOut() => _c.auth.signOut();

  /// Owner menambah staff. Akun dibuat lewat klien SEMENTARA (tanpa menyimpan sesi),
  /// sehingga sesi owner yang sedang login tidak terganggu. Lalu langsung diaktifkan.
  /// Syarat di Supabase: "Confirm email" dimatikan & pendaftaran baru diizinkan.
  Future<void> createStaff(
      {required String name, required String email, required String password}) async {
    final tmp = SupabaseClient(
      supabaseUrl,
      supabaseAnonKey,
      authOptions: const AuthClientOptions(
          autoRefreshToken: false, authFlowType: AuthFlowType.implicit),
    );
    try {
      final res = await tmp.auth.signUp(
          email: email.trim(), password: password, data: {'full_name': name.trim()});
      final user = res.user;
      if (user == null || (user.identities?.isEmpty ?? false)) {
        throw AuthException('User already registered');
      }
      await _c.from('profiles').update({'active': true, 'role': 'staff'}).eq('id', user.id);
    } finally {
      await tmp.dispose();
    }
    _notify();
  }

  /// Owner menghapus akun (fungsi server delete_staff). Transaksi lamanya tetap ada.
  Future<void> deleteStaff(String id) async {
    await _c.rpc('delete_staff', params: {'p_id': id});
    _notify();
  }

  // ───────────────────────── Pengaturan (cache) ─────────────────────────
  final Map<String, String> _settings = {};

  Future<void> refreshSettings() async {
    final rows = await _c.from('settings').select('key,value');
    _settings
      ..clear()
      ..addAll({for (final r in rows) '${r['key']}': '${r['value'] ?? ''}'});
  }

  Future<String?> getSetting(String key) async => _settings[key];

  Future<void> setSetting(String key, String value) async {
    await _c.from('settings').upsert({'key': key, 'value': value});
    _settings[key] = value;
  }

  Future<int> getDefaultOpCost() async => int.tryParse(_settings['default_op_cost'] ?? '') ?? 0;
  Future<bool> opInCash() async => _settings['op_in_cash'] != '0';

  Future<int> autoOpCost(DateTime s, DateTime e) async {
    final r = await _c.rpc('auto_op_cost', params: {
      'p_start': s.toIso8601String(),
      'p_end': e.toIso8601String(),
    });
    return _i(r);
  }

  // ───────────────────────── Produk ─────────────────────────
  Product _productFromRow(Map<String, dynamic> r) {
    var c = r['product_costs'];
    if (c is List) c = c.isEmpty ? null : c.first;
    final cm = c is Map ? c : const {};
    return Product(
      id: _i(r['id']),
      name: '${r['name']}',
      price: _i(r['price']),
      stock: _i(r['stock']),
      cost: _i(cm['cost']),
      opCost: cm['op_cost'] == null ? null : _i(cm['op_cost']),
    );
  }

  Future<List<Product>> getProducts({String query = ''}) async {
    var q = _c.from('products').select('id,name,price,stock,product_costs(cost,op_cost)');
    if (query.isNotEmpty) q = q.ilike('name', '%$query%');
    final rows = await q.order('name');
    return rows.map(_productFromRow).toList();
  }

  Future<void> saveProduct(Product p) async {
    await _c.rpc('save_product', params: {
      'p_id': p.id,
      'p_name': p.name,
      'p_price': p.price,
      'p_stock': p.stock,
      'p_cost': p.cost,
      'p_op_cost': p.opCost,
    });
    _notify();
  }

  Future<void> deleteProduct(int id) async {
    await _c.from('products').delete().eq('id', id);
    _notify();
  }

  // ───────────────────────── HPP (khusus owner) ─────────────────────────
  Future<List<HppRecipe>> getRecipes() async {
    final rows = await _c.from('hpp_recipes').select(
        'id,name,yield_qty,price,hpp_ingredients(id,name,buy_price,buy_qty,buy_unit,use_qty,use_unit,per_unit)').order('name');
    return rows.map((r) {
      final ings = _list(r['hpp_ingredients'])..sort((a, b) => _i(a['id']).compareTo(_i(b['id'])));
      return HppRecipe(
        id: _i(r['id']),
        name: '${r['name']}',
        yieldQty: _i(r['yield_qty']) < 1 ? 1 : _i(r['yield_qty']),
        price: _i(r['price']),
        ingredients: ings.map(Ingredient.fromMap).toList(),
      );
    }).toList();
  }

  Future<void> saveRecipe(HppRecipe r) async {
    await _c.rpc('save_recipe', params: {
      'p_id': r.id,
      'p_name': r.name,
      'p_yield': r.yieldQty,
      'p_price': r.price,
      'p_ings': [
        for (final i in r.ingredients)
          {
            'name': i.name,
            'buy_price': i.buyPrice,
            'buy_qty': i.buyQty,
            'buy_unit': i.buyUnit,
            'use_qty': i.useQty,
            'use_unit': i.useUnit,
            'per_unit': i.perUnit ? 1 : 0,
          }
      ],
    });
    _notify();
  }

  Future<void> deleteRecipe(int id) async {
    await _c.from('hpp_recipes').delete().eq('id', id);
    _notify();
  }

  // ───────────────────────── Penjualan ─────────────────────────
  /// Harga, modal, dan stok dihitung di SERVER; klien hanya mengirim produk & jumlah.
  Future<void> createSale(List<SaleItem> items, {String note = ''}) async {
    await _c.rpc('create_sale', params: {
      'p_items': [
        for (final i in items) {'product_id': i.productId, 'qty': i.qty}
      ],
      'p_note': note,
    });
    _notify();
  }

  Future<void> deleteSale(int id) async {
    await _c.rpc('delete_sale', params: {'p_id': id});
    _notify();
  }

  Sale _saleFromJson(Map<String, dynamic> r) => Sale(
        id: _i(r['id']),
        date: DateTime.parse('${r['sold_at']}'),
        total: _i(r['total']),
        note: (r['note'] as String?) ?? '',
        items: _list(r['items'] ?? r['sale_items']).map(SaleItem.fromMap).toList(),
      );

  Future<List<Sale>> getSales({int limit = 100}) async {
    final rows = await _c
        .from('sales')
        .select('id,sold_at,total,note,sale_items(product_id,name,price,qty)')
        .order('sold_at', ascending: false)
        .limit(limit);
    return rows.map(_saleFromJson).toList();
  }

  // ───────────────────────── Keuangan ─────────────────────────
  CashEntry _entryFromRow(Map<String, dynamic> r) =>
      CashEntry.fromMap({...r, 'date': r['entry_date']});

  Future<List<CashEntry>> getCashEntries(DateTime month) {
    return getCashEntriesInRange(
        DateTime(month.year, month.month), DateTime(month.year, month.month + 1),
        newestFirst: true);
  }

  Future<List<CashEntry>> getCashEntriesInRange(DateTime start, DateTime end,
      {bool newestFirst = false}) async {
    final rows = await _c
        .from('cash_entries')
        .select()
        .gte('entry_date', start.toIso8601String())
        .lt('entry_date', end.toIso8601String())
        .order('entry_date', ascending: !newestFirst);
    return rows.map(_entryFromRow).toList();
  }

  Future<void> saveCashEntry(CashEntry e) async {
    final m = {
      'entry_date': e.date.toIso8601String(),
      'title': e.title,
      'amount': e.amount,
      'category': e.category,
      'kind': e.kind,
      'unit_price': e.unitPrice,
      'qty': e.qty,
    };
    if (e.id == null) {
      await _c.from('cash_entries').insert(m);
    } else {
      await _c.from('cash_entries').update(m).eq('id', e.id!);
    }
    _notify();
  }

  Future<void> deleteCashEntry(int id) async {
    await _c.from('cash_entries').delete().eq('id', id);
    _notify();
  }

  // ───────────────────────── Dashboard & laporan ─────────────────────────
  Future<DashboardData> dashboard() async {
    await refreshSettings(); // pengaturan bisa diubah dari perangkat lain
    final m = _map(await _c.rpc('dashboard_data'));
    return DashboardData(
      salesToday: _i(m['sales_today']),
      salesMonth: _i(m['sales_month']),
      trxToday: _i(m['trx_today']),
      incomeMonth: _i(m['income_month']),
      expToday: _i(m['exp_today']),
      expMonth: _i(m['exp_month']),
      cashMonth: _i(m['cash_month']),
      week: _list(m['week']).map((e) => DailyTotal(DateTime.parse('${e['day']}'), _i(e['total']))).toList(),
      lowStock: _list(m['low_stock']).map(Product.fromMap).toList(),
      recent: _list(m['recent']).map(_saleFromJson).toList(),
    );
  }

  List<CategoryTotal> _cats(Object? v) => _list(v)
      .map((e) => CategoryTotal('${e['category']}', _i(e['total']), _i(e['count'])))
      .toList();

  Future<ReportData> report(DateTime start, DateTime end) async {
    final m = _map(await _c.rpc('report_data', params: {
      'p_start': start.toIso8601String(),
      'p_end': end.toIso8601String(),
    }));
    return ReportData(
      start: start,
      end: end,
      sales: _i(m['sales']),
      trx: _i(m['trx']),
      itemsSold: _i(m['items_sold']),
      otherIncome: _i(m['other_income']),
      expenses: _i(m['expenses']),
      autoOpCost: _i(m['auto_op']),
      openingBalance: _i(m['opening']),
      daily: _list(m['daily']).map((e) => DailyTotal(DateTime.parse('${e['day']}'), _i(e['total']))).toList(),
      incomeByCategory: _cats(m['income_by_cat']),
      expenseByCategory: _cats(m['expense_by_cat']),
      topProducts: _list(m['top'])
          .map((e) => TopProduct('${e['name']}', _i(e['qty']), _i(e['revenue'])))
          .toList(),
    );
  }

  /// Khusus owner.
  Future<List<ProductionCost>> productionCosts(DateTime start, DateTime end) async {
    final r = await _c.rpc('production_costs', params: {
      'p_start': start.toIso8601String(),
      'p_end': end.toIso8601String(),
    });
    return _list(r)
        .map((e) => ProductionCost(
              name: '${e['name']}',
              qty: _i(e['qty']),
              revenue: _i(e['revenue']),
              cost: _i(e['cost']),
              opCost: _i(e['op']),
              missingCost: e['missing'] == true,
            ))
        .toList();
  }

  /// Khusus owner (untuk ekspor Excel).
  Future<List<Map<String, Object?>>> salesLines(DateTime start, DateTime end) async {
    final r = await _c.rpc('sales_lines', params: {
      'p_start': start.toIso8601String(),
      'p_end': end.toIso8601String(),
    });
    return _list(r);
  }

  // ───────────────────────── Backup (khusus owner) ─────────────────────────
  static const backupFormat = 2;

  Future<Map<String, dynamic>> exportAll() async => _map(await _c.rpc('export_backup'));

  /// Lempar [FormatException] jika data bukan backup Toko Saya yang valid.
  static void validateBackup(Map<String, dynamic> data) {
    if (data['app'] != 'toko_saya') {
      throw const FormatException('Bukan file backup Toko Saya');
    }
    final f = data['format'];
    if (f is! int || f > backupFormat) {
      throw const FormatException('Versi backup tidak didukung');
    }
    for (final k in ['products', 'sales', 'sale_items', 'expenses']) {
      if (data[k] is! List) throw FormatException('Data "$k" tidak ditemukan');
    }
  }

  int? _iOrNull(Object? v) => v == null ? null : _i(v);

  /// Menyiapkan isi backup (juga backup lama dari aplikasi offline) agar tipenya
  /// pasti benar sebelum dikirim ke server.
  Map<String, dynamic> _buildImportPayload(Map<String, dynamic> data) {
    final products = _list(data['products'])
        .map((r) => {
              'id': _i(r['id']),
              'name': '${r['name']}',
              'price': _i(r['price']),
              'cost': _i(r['cost']),
              'stock': _i(r['stock']),
              'op_cost': _iOrNull(r['op_cost']),
            })
        .toList();

    final sales = _list(data['sales'])
        .map((r) => {'id': _i(r['id']), 'date': '${r['date']}', 'total': _i(r['total']), 'note': r['note']})
        .toList();

    final saleItems = _list(data['sale_items'])
        .map((r) => {
              'id': _i(r['id']),
              'sale_id': _i(r['sale_id']),
              'product_id': _iOrNull(r['product_id']),
              'name': '${r['name']}',
              'price': _i(r['price']),
              'cost': _i(r['cost']),
              'op_cost': _i(r['op_cost']),
              'qty': _i(r['qty']),
            })
        .toList();

    final expenses = _list(data['expenses']).map((r) {
      final amount = _i(r['amount']);
      var cat = '${r['category']}';
      if (cat == kLegacyStockCategory) cat = kStockCategory;
      return {
        'id': _i(r['id']),
        'date': '${r['date']}',
        'title': '${r['title']}',
        'amount': amount,
        'category': cat,
        'kind': (r['kind'] as String?) ?? kKindOut,
        'unit_price': _i(r['unit_price']) > 0 ? _i(r['unit_price']) : amount,
        'qty': _d(r['qty']) > 0 ? _d(r['qty']) : 1.0,
      };
    }).toList();

    var recipes = <Map<String, dynamic>>[];
    var ings = <Map<String, dynamic>>[];
    if (data['hpp_recipes'] is List) {
      recipes = _list(data['hpp_recipes'])
          .map((r) => {
                'id': _i(r['id']),
                'name': '${r['name']}',
                'yield_qty': _i(r['yield_qty']) < 1 ? 1 : _i(r['yield_qty']),
                'price': _i(r['price']),
              })
          .toList();
      ings = _list(data['hpp_ingredients']).map(_ingredientJson).toList();
    } else if (data['product_ingredients'] is List) {
      // backup format 1: bahan menempel di produk → jadikan perhitungan HPP
      final byProduct = <int, List<Map<String, dynamic>>>{};
      for (final i in _list(data['product_ingredients'])) {
        byProduct.putIfAbsent(_i(i['product_id']), () => []).add(i);
      }
      var rid = 0, iid = 0;
      for (final p in _list(data['products'])) {
        final list = byProduct[_i(p['id'])];
        if (list == null) continue;
        rid++;
        recipes.add({
          'id': rid,
          'name': '${p['name']}',
          'yield_qty': _i(p['yield_qty']) < 1 ? 1 : _i(p['yield_qty']),
          'price': _i(p['price']),
        });
        for (final i in list) {
          iid++;
          ings.add({..._ingredientJson(i), 'id': iid, 'recipe_id': rid});
        }
      }
    }

    final settings = _list(data['settings'])
        .map((r) => {'key': '${r['key']}', 'value': '${r['value'] ?? ''}'})
        .toList();

    return {
      'products': products,
      'sales': sales,
      'sale_items': saleItems,
      'expenses': expenses,
      'hpp_recipes': recipes,
      'hpp_ingredients': ings,
      'settings': settings,
    };
  }

  Map<String, dynamic> _ingredientJson(Map<String, dynamic> i) => {
        'id': _i(i['id']),
        'recipe_id': _i(i['recipe_id']),
        'name': '${i['name']}',
        'buy_price': _i(i['buy_price']),
        'buy_qty': _d(i['buy_qty']),
        'buy_unit': '${i['buy_unit']}',
        'use_qty': _d(i['use_qty']),
        'use_unit': '${i['use_unit']}',
        'per_unit': _i(i['per_unit']),
      };

  /// Ganti SELURUH data dengan isi backup (satu transaksi di server).
  Future<void> importAll(Map<String, dynamic> data) async {
    validateBackup(data);
    await _c.rpc('import_backup', params: {'p': _buildImportPayload(data)});
    await refreshSettings();
    _notify();
  }

  Future<void> resetAll() async {
    await _c.rpc('reset_all');
    _notify();
  }
}
