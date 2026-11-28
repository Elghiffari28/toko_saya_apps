import 'package:flutter/material.dart';

import '../utils/format.dart';

enum _P { today, week, month, lastMonth, custom }

/// Pilihan periode (hari ini / 7 hari / bulan ini / bulan lalu / pilih tanggal).
/// [onChanged] menerima rentang [start, end) — end eksklusif.
class PeriodSelector extends StatefulWidget {
  final void Function(DateTime start, DateTime end) onChanged;
  const PeriodSelector({super.key, required this.onChanged});

  /// Periode awal (bulan ini) — pakai di parent agar sama dengan pilihan awal chip.
  static DateTimeRange initialRange() {
    final n = DateTime.now();
    return DateTimeRange(start: DateTime(n.year, n.month), end: DateTime(n.year, n.month + 1));
  }

  @override
  State<PeriodSelector> createState() => _PeriodSelectorState();
}

class _PeriodSelectorState extends State<PeriodSelector> {
  _P _p = _P.month;
  late DateTime _start = PeriodSelector.initialRange().start;
  late DateTime _end = PeriodSelector.initialRange().end;

  Future<void> _select(_P p) async {
    final n = DateTime.now();
    switch (p) {
      case _P.today:
        _start = DateTime(n.year, n.month, n.day);
        _end = DateTime(n.year, n.month, n.day + 1);
      case _P.week:
        _start = DateTime(n.year, n.month, n.day - 6);
        _end = DateTime(n.year, n.month, n.day + 1);
      case _P.month:
        _start = DateTime(n.year, n.month);
        _end = DateTime(n.year, n.month + 1);
      case _P.lastMonth:
        _start = DateTime(n.year, n.month - 1);
        _end = DateTime(n.year, n.month);
      case _P.custom:
        final lastDay = DateTime(_end.year, _end.month, _end.day - 1);
        final r = await showDateRangePicker(
          context: context,
          firstDate: DateTime(2020),
          lastDate: DateTime.now().add(const Duration(days: 365)),
          initialDateRange: DateTimeRange(start: _start, end: lastDay),
        );
        if (r == null) return;
        _start = DateTime(r.start.year, r.start.month, r.start.day);
        _end = DateTime(r.end.year, r.end.month, r.end.day + 1);
    }
    setState(() => _p = p);
    widget.onChanged(_start, _end);
  }

  String get _label {
    final last = DateTime(_end.year, _end.month, _end.day - 1);
    return _start == last ? tgl(_start) : '${tgl(_start)} – ${tgl(last)}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Row(children: [
          for (final e in const {
            _P.today: 'Hari ini',
            _P.week: '7 hari',
            _P.month: 'Bulan ini',
            _P.lastMonth: 'Bulan lalu',
            _P.custom: 'Pilih tanggal',
          }.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(e.value),
                selected: _p == e.key,
                onSelected: (_) => _select(e.key),
              ),
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 4),
        child: Text(_label, style: Theme.of(context).textTheme.bodySmall),
      ),
    ]);
  }
}
