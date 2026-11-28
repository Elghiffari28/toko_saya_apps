import 'package:intl/intl.dart';

final _rp = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

String rp(num v) => _rp.format(v);
String rpShort(num v) => v == 0 ? '' : NumberFormat.compact(locale: 'id_ID').format(v);
String tgl(DateTime d) => DateFormat('d MMM yyyy', 'id_ID').format(d);
String tglJam(DateTime d) => DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(d);
String bulan(DateTime d) => DateFormat('MMMM yyyy', 'id_ID').format(d);
String hariSingkat(DateTime d) => DateFormat('E', 'id_ID').format(d);
String hariLengkap(DateTime d) => DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(d);

int parseRp(String s) => int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

/// Angka desimal (menerima koma atau titik sebagai pemisah desimal).
double parseNum(String s) => double.tryParse(s.trim().replaceAll(',', '.')) ?? 0;

String fmtNum(double v) {
  if (v == v.roundToDouble()) return v.toStringAsFixed(0);
  return NumberFormat('#,##0.##', 'id_ID').format(v);
}
