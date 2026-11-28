import 'ingredient.dart';

const kStockCategory = 'Belanja Bahan/Stok';
const kLegacyStockCategory = 'Belanja Stok'; // nama lama

/// Jenis catatan keuangan (tabel `expenses` dipakai untuk keduanya).
const kKindIn = 'in'; // pemasukan selain penjualan
const kKindOut = 'out'; // pengeluaran

const kExpenseCategories = [
  kStockCategory,
  'Operasional',
  'Gaji',
  'Listrik & Air',
  'Sewa',
  'Transport',
  'Lainnya',
];

const kIncomeCategories = [
  'Modal/Setoran',
  'Pinjaman',
  'Pendapatan Lain',
  'Lainnya',
];

class Product {
  final int? id;
  final String name;
  final int price; // harga jual
  final int cost; // harga modal (isi manual atau ambil dari perhitungan HPP)
  final int stock;
  /// Biaya operasional produksi per unit. null = ikut angka default di Pengaturan.
  final int? opCost;

  const Product({
    this.id,
    required this.name,
    required this.price,
    this.cost = 0,
    this.stock = 0,
    this.opCost,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'price': price,
        'cost': cost,
        'stock': stock,
        'op_cost': opCost,
      };

  factory Product.fromMap(Map<String, Object?> m) => Product(
        id: m['id'] as int,
        name: '${m['name']}',
        price: (m['price'] as num).toInt(),
        cost: ((m['cost'] as num?) ?? 0).toInt(),
        stock: ((m['stock'] as num?) ?? 0).toInt(),
        opCost: (m['op_cost'] as num?)?.toInt(),
      );
}

class SaleItem {
  final int? productId;
  final String name;
  final int price;
  final int cost;
  final int opCost; // biaya operasional per unit, disimpan saat penjualan
  final int qty;

  const SaleItem({
    this.productId,
    required this.name,
    required this.price,
    this.cost = 0,
    this.opCost = 0,
    required this.qty,
  });

  int get subtotal => price * qty;

  factory SaleItem.fromMap(Map<String, Object?> m) => SaleItem(
        productId: (m['product_id'] as num?)?.toInt(),
        name: '${m['name']}',
        price: (m['price'] as num).toInt(),
        cost: ((m['cost'] as num?) ?? 0).toInt(),
        opCost: ((m['op_cost'] as num?) ?? 0).toInt(),
        qty: (m['qty'] as num).toInt(),
      );
}

class Sale {
  final int id;
  final DateTime date;
  final int total;
  final String note;
  final List<SaleItem> items;

  const Sale({
    required this.id,
    required this.date,
    required this.total,
    this.note = '',
    this.items = const [],
  });
}

/// Catatan keuangan di luar penjualan: pemasukan atau pengeluaran.
/// [amount] = total = [unitPrice] × [qty].
class CashEntry {
  final int? id;
  final DateTime date;
  final String title;
  final int amount; // total
  final String category;
  final String kind; // kKindIn | kKindOut
  final int unitPrice; // harga satuan
  final double qty; // jumlah

  const CashEntry({
    this.id,
    required this.date,
    required this.title,
    required this.amount,
    required this.category,
    this.kind = kKindOut,
    int? unitPrice,
    this.qty = 1,
  }) : unitPrice = unitPrice ?? amount;

  bool get isIncome => kind == kKindIn;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'date': date.toIso8601String(),
        'title': title,
        'amount': amount,
        'category': category,
        'kind': kind,
        'unit_price': unitPrice,
        'qty': qty,
      };

  factory CashEntry.fromMap(Map<String, Object?> m) {
    final amt = (m['amount'] as num).toInt();
    final up = ((m['unit_price'] as num?) ?? 0).toInt();
    final q = ((m['qty'] as num?) ?? 1).toDouble();
    return CashEntry(
      id: m['id'] as int,
      date: DateTime.parse('${m['date']}'),
      title: '${m['title']}',
      amount: amt,
      category: '${m['category']}',
      kind: (m['kind'] as String?) ?? kKindOut,
      unitPrice: up > 0 ? up : amt, // catatan lama: harga satuan = total
      qty: q > 0 ? q : 1,
    );
  }
}

/// Satu perhitungan HPP (resep). Terpisah dari laporan keuangan.
class HppRecipe {
  final int? id;
  final String name;
  final int yieldQty; // seluruh resep menghasilkan berapa porsi/pcs
  final int price; // harga jual (opsional, untuk melihat margin)
  final List<Ingredient> ingredients;

  const HppRecipe({
    this.id,
    required this.name,
    this.yieldQty = 1,
    this.price = 0,
    this.ingredients = const [],
  });

  int get hpp => hppOf(ingredients, yieldQty);
}

class DailyTotal {
  final DateTime day;
  final int total;
  const DailyTotal(this.day, this.total);
}

class DashboardData {
  final int salesToday;
  final int salesMonth;
  final int trxToday;
  final int incomeMonth; // pemasukan lain bulan ini
  final int expToday;
  final int expMonth;
  final int cashMonth; // (penjualan + pemasukan lain) - pengeluaran, bulan ini
  final List<DailyTotal> week;
  final List<Product> lowStock;
  final List<Sale> recent;

  const DashboardData({
    required this.salesToday,
    required this.salesMonth,
    required this.trxToday,
    required this.incomeMonth,
    required this.expToday,
    required this.expMonth,
    required this.cashMonth,
    required this.week,
    required this.lowStock,
    required this.recent,
  });
}
