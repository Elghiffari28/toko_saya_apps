import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';
import '../models/report.dart';

final _head = CellStyle(bold: true, backgroundColorHex: ExcelColor.fromHexString('#B2DFDB'));
final _title = CellStyle(bold: true, fontSize: 14);
final _bold = CellStyle(bold: true);
final _money = CellStyle(numberFormat: const CustomNumericNumFormat(formatCode: '#,##0'));
final _moneyBold =
    CellStyle(bold: true, numberFormat: const CustomNumericNumFormat(formatCode: '#,##0'));
final _note = CellStyle(italic: true, fontColorHex: ExcelColor.fromHexString('#616161'));

/// Buang karakter kontrol yang tidak boleh ada di XML (bisa membuat file Excel gagal dibuat).
String _clean(Object? v) =>
    (v ?? '').toString().replaceAll(RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F]'), '');
int _int(Object? v) => v is num ? v.toInt() : (int.tryParse('$v') ?? 0);

void _put(Sheet s, int r, int c, CellValue? v, [CellStyle? st]) {
  final cell = s.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r));
  cell.value = v;
  if (st != null) cell.cellStyle = st;
}

TextCellValue _t(Object? v) => TextCellValue(_clean(v));
IntCellValue _n(int v) => IntCellValue(v);

void _headerRow(Sheet s, int r, List<String> cols) {
  for (var i = 0; i < cols.length; i++) {
    _put(s, r, i, _t(cols[i]), _head);
  }
}

void _widths(Sheet s, List<double> w) {
  for (var i = 0; i < w.length; i++) {
    s.setColumnWidth(i, w[i]);
  }
}

/// Membuat SATU file Excel (.xlsx) berisi 4 sheet:
/// Ringkasan · Penjualan · Pemasukan & Pengeluaran · Produk Terlaris
Uint8List buildReportXlsx({
  required ReportData report,
  required String storeName,
  required String periodLabel,
  required List<Map<String, Object?>> salesLines,
  required List<CashEntry> entries,
}) {
  final ex = Excel.createExcel();
  ex.rename('Sheet1', 'Ringkasan');

  // ───────────── Sheet 1: Ringkasan ─────────────
  final s1 = ex['Ringkasan'];
  var r = 0;
  _put(s1, r++, 0, _t('Laporan Keuangan $storeName'), _title);
  _put(s1, r, 0, _t('Periode'));
  _put(s1, r++, 1, _t(periodLabel));
  _put(s1, r, 0, _t('Dicetak'));
  _put(s1, r++, 1, _t(DateFormat('d MMM yyyy HH:mm', 'id_ID').format(DateTime.now())));
  r++;

  void section(String text) {
    _put(s1, r, 0, _t(text), _head);
    s1.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: r)).cellStyle = _head;
    r++;
  }

  void kv(String label, int value, {bool bold = false}) {
    _put(s1, r, 0, _t(label), bold ? _bold : null);
    _put(s1, r, 1, _n(value), bold ? _moneyBold : _money);
    r++;
  }

  section('KAS');
  kv('Saldo awal', report.openingBalance);
  kv('Uang masuk: penjualan', report.sales);
  kv('Uang masuk: pemasukan lain', report.otherIncome);
  kv('Total uang masuk', report.cashIn, bold: true);
  kv('Uang keluar: pengeluaran dicatat', report.expenses);
  kv('Uang keluar: biaya operasional produksi (otomatis)', report.autoOpCost);
  kv('Total uang keluar', report.cashOut, bold: true);
  kv('Selisih periode', report.net);
  kv('Sisa kas (saldo akhir)', report.closingBalance, bold: true);
  r++;

  section('STATISTIK PENJUALAN');
  kv('Jumlah transaksi', report.trx);
  kv('Item terjual', report.itemsSold);
  kv('Rata-rata per transaksi', report.avgPerTrx);
  r++;

  section('PEMASUKAN LAIN PER KATEGORI');
  if (report.incomeByCategory.isEmpty) _put(s1, r++, 0, _t('Tidak ada pemasukan lain'), _note);
  for (final c in report.incomeByCategory) {
    kv(c.category, c.total);
  }
  r++;

  section('PENGELUARAN PER KATEGORI');
  if (report.expenseByCategory.isEmpty) _put(s1, r++, 0, _t('Tidak ada pengeluaran'), _note);
  for (final c in report.expenseByCategory) {
    kv(c.category, c.total);
  }
  if (report.autoOpCost > 0) kv('Biaya operasional produksi (otomatis)', report.autoOpCost);
  _widths(s1, [44, 18]);

  // ───────────── Sheet 2: Penjualan ─────────────
  final s2 = ex['Penjualan'];
  _headerRow(
      s2, 0, ['ID', 'Tanggal', 'Jam', 'Produk', 'Qty', 'Harga', 'Subtotal', 'Biaya Operasional', 'Catatan']);
  final fd = DateFormat('yyyy-MM-dd');
  final ft = DateFormat('HH:mm');
  var row = 1;
  var tQty = 0, tSub = 0, tOp = 0;
  for (final l in salesLines) {
    final dt = DateTime.tryParse('${l['date']}') ?? DateTime.now();
    final qty = _int(l['qty']);
    final price = _int(l['price']);
    tQty += qty;
    tSub += price * qty;
    final op = _int(l['op_cost']) * qty;
    tOp += op;
    _put(s2, row, 0, _n(_int(l['sale_id'])));
    _put(s2, row, 1, _t(fd.format(dt)));
    _put(s2, row, 2, _t(ft.format(dt)));
    _put(s2, row, 3, _t(l['name']));
    _put(s2, row, 4, _n(qty));
    _put(s2, row, 5, _n(price), _money);
    _put(s2, row, 6, _n(price * qty), _money);
    _put(s2, row, 7, _n(op), _money);
    _put(s2, row, 8, _t(l['note']));
    row++;
  }
  _put(s2, row, 3, _t('TOTAL'), _bold);
  _put(s2, row, 4, _n(tQty), _bold);
  _put(s2, row, 6, _n(tSub), _moneyBold);
  _put(s2, row, 7, _n(tOp), _moneyBold);
  _widths(s2, [8, 12, 8, 28, 8, 14, 14, 18, 26]);

  // ───────────── Sheet 3: Pemasukan & Pengeluaran ─────────────
  final s3 = ex['Pemasukan & Pengeluaran'];
  _headerRow(
      s3, 0, ['Tanggal', 'Keterangan', 'Kategori', 'Jenis', 'Qty', 'Harga Satuan', 'Masuk', 'Keluar']);
  row = 1;
  var tIn = 0, tOut = 0;
  for (final e in entries) {
    if (e.isIncome) {
      tIn += e.amount;
    } else {
      tOut += e.amount;
    }
    final CellValue qtyCell =
        e.qty == e.qty.roundToDouble() ? _n(e.qty.round()) : DoubleCellValue(e.qty);
    _put(s3, row, 0, _t(fd.format(e.date)));
    _put(s3, row, 1, _t(e.title));
    _put(s3, row, 2, _t(e.category));
    _put(s3, row, 3, _t(e.isIncome ? 'Pemasukan' : 'Pengeluaran'));
    _put(s3, row, 4, qtyCell);
    _put(s3, row, 5, _n(e.unitPrice), _money);
    if (e.isIncome) {
      _put(s3, row, 6, _n(e.amount), _money);
    } else {
      _put(s3, row, 7, _n(e.amount), _money);
    }
    row++;
  }
  _put(s3, row, 3, _t('TOTAL'), _bold);
  _put(s3, row, 6, _n(tIn), _moneyBold);
  _put(s3, row, 7, _n(tOut), _moneyBold);
  _widths(s3, [12, 30, 20, 14, 8, 16, 16, 16]);

  // ───────────── Sheet 4: Produk Terlaris ─────────────
  final s4 = ex['Produk Terlaris'];
  _headerRow(s4, 0, ['Peringkat', 'Produk', 'Terjual', 'Omzet']);
  for (var i = 0; i < report.topProducts.length; i++) {
    final p = report.topProducts[i];
    _put(s4, i + 1, 0, _n(i + 1));
    _put(s4, i + 1, 1, _t(p.name));
    _put(s4, i + 1, 2, _n(p.qty));
    _put(s4, i + 1, 3, _n(p.revenue), _money);
  }
  _widths(s4, [10, 30, 10, 16]);

  final bytes = ex.encode();
  if (bytes == null) throw StateError('Gagal membuat file Excel');
  return Uint8List.fromList(bytes);
}
