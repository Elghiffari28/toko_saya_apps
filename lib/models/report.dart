import 'models.dart';

class CategoryTotal {
  final String category;
  final int total;
  final int count;
  const CategoryTotal(this.category, this.total, this.count);
}

class TopProduct {
  final String name;
  final int qty;
  final int revenue;
  const TopProduct(this.name, this.qty, this.revenue);
}

/// Laporan keuangan = murni uang masuk, uang keluar, dan sisa kas.
/// (Tidak ada HPP / laba di sini.)
class ReportData {
  final DateTime start; // inklusif
  final DateTime end; // eksklusif
  final int sales; // uang masuk dari penjualan
  final int trx;
  final int itemsSold;
  final int otherIncome; // pemasukan lain
  final int expenses; // pengeluaran yang dicatat manual
  final int autoOpCost; // biaya operasional produksi (otomatis dari penjualan)
  final int openingBalance; // saldo sebelum periode
  final List<DailyTotal> daily;
  final List<CategoryTotal> incomeByCategory;
  final List<CategoryTotal> expenseByCategory;
  final List<TopProduct> topProducts;

  const ReportData({
    required this.start,
    required this.end,
    required this.sales,
    required this.trx,
    required this.itemsSold,
    required this.otherIncome,
    required this.expenses,
    required this.autoOpCost,
    required this.openingBalance,
    required this.daily,
    required this.incomeByCategory,
    required this.expenseByCategory,
    required this.topProducts,
  });

  int get cashIn => sales + otherIncome;
  int get cashOut => expenses + autoOpCost; // total uang keluar
  int get net => cashIn - cashOut; // selisih periode
  int get closingBalance => openingBalance + net; // sisa kas
  int get avgPerTrx => trx == 0 ? 0 : (sales / trx).round();
}

/// Biaya produksi satu produk yang terjual dalam suatu periode.
/// Memakai harga modal & biaya operasional yang tersimpan SAAT penjualan terjadi.
class ProductionCost {
  final String name;
  final int qty; // jumlah terjual
  final int revenue; // omzet
  final int cost; // biaya bahan/modal = Σ modal × qty
  final int opCost; // biaya operasional = Σ operasional × qty
  final bool missingCost; // ada penjualan tanpa harga modal

  const ProductionCost({
    required this.name,
    required this.qty,
    required this.revenue,
    required this.cost,
    required this.opCost,
    required this.missingCost,
  });

  int get totalCost => cost + opCost;
  int get unitCost => qty == 0 ? 0 : (cost / qty).round();
  int get unitOp => qty == 0 ? 0 : (opCost / qty).round();
  int get margin => revenue - totalCost;
}
