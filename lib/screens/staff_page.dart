import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../db/database_helper.dart';
import '../models/profile.dart';
import '../utils/errors.dart';
import '../utils/ui.dart';
import '../widgets/animations.dart';

/// Kelola Staff (khusus owner): tambah, aktif/nonaktifkan, ganti role, hapus.
class StaffPage extends StatefulWidget {
  const StaffPage({super.key});

  @override
  State<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends State<StaffPage> {
  List<Profile>? _items;
  String? _error;
  bool _busy = false;
  final String? _me = Supabase.instance.client.auth.currentUser?.id;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await AppDb.instance.getProfiles();
      if (!mounted) return;
      setState(() {
        _items = list;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  Future<void> _run(Future<void> Function() job, {String? success}) async {
    setState(() => _busy = true);
    try {
      await job();
      await _load();
      if (mounted && success != null) snack(context, success);
    } catch (e) {
      if (mounted) snack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _add() async {
    final r = await showDialog<_NewStaff>(
      context: context,
      builder: (_) => const _AddStaffDialog(),
    );
    if (r == null) return;
    await _run(
      () => AppDb.instance.createStaff(name: r.name, email: r.email, password: r.password),
      success: 'Staff ${r.name} ditambahkan dan sudah aktif ✅',
    );
  }

  Future<void> _update(Profile p, {String? role, bool? active}) async {
    // jangan sampai tidak ada owner aktif tersisa
    final owners = (_items ?? []).where((x) => x.isOwner && x.active).length;
    final losesOwner = p.isOwner && p.active && ((role == 'staff') || active == false);
    if (losesOwner && owners <= 1) {
      snack(context, 'Harus ada minimal satu owner aktif.');
      return;
    }
    await _run(() => AppDb.instance.updateProfile(p.id, role: role, active: active));
  }

  Future<void> _delete(Profile p) async {
    final ok = await confirm(
      context,
      'Hapus ${p.displayName}?',
      'Akun ini tidak bisa masuk lagi. Penjualan dan catatan keuangan yang pernah dia buat TETAP ada. '
      'Tindakan ini tidak bisa dibatalkan.',
    );
    if (!ok) return;
    await _run(() => AppDb.instance.deleteStaff(p.id), success: '${p.displayName} dihapus');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = _items;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Staff'),
        bottom: _busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(3), child: LinearProgressIndicator(minHeight: 3))
            : null,
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: _busy ? null : _add,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Tambah Staff'),
      ),
      body: _error != null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)))
          : items == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    children: [
                      Card(
                        color: cs.secondaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            'Staff bisa mencatat penjualan & keuangan serta melihat laporan, '
                            'tapi tidak bisa mengubah atau menghapus data, dan tidak melihat modal/HPP.\n\n'
                            'Tekan "Tambah Staff", isi nama, email, dan password, lalu beri tahu staff email & '
                            'passwordnya. Akun langsung aktif.',
                            style: TextStyle(color: cs.onSecondaryContainer, fontSize: 13),
                          ),
                        ),
                      ),
                      for (var i = 0; i < items.length; i++)
                        FadeSlideIn(key: ValueKey(items[i].id), index: i, child: _tile(items[i])),
                    ],
                  ),
                ),
    );
  }

  Widget _tile(Profile p) {
    final cs = Theme.of(context).colorScheme;
    final me = p.id == _me;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: p.isOwner ? cs.primaryContainer : cs.surfaceContainerHighest,
          child: Icon(p.isOwner ? Icons.verified_user : Icons.person_outline),
        ),
        title: Text('${p.displayName}${me ? ' (kamu)' : ''}',
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
            '${p.email}\n${p.isOwner ? 'Owner' : 'Staff'} • ${p.active ? 'Aktif' : 'Nonaktif / menunggu persetujuan'}'),
        isThreeLine: true,
        trailing: me
            ? null
            : Row(mainAxisSize: MainAxisSize.min, children: [
                Switch(value: p.active, onChanged: _busy ? null : (v) => _update(p, active: v)),
                PopupMenuButton<String>(
                  tooltip: 'Opsi',
                  enabled: !_busy,
                  onSelected: (v) {
                    if (v == 'delete') {
                      _delete(p);
                    } else {
                      _update(p, role: v);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                        value: 'staff',
                        enabled: p.role != 'staff',
                        child: const Text('Jadikan Staff')),
                    PopupMenuItem(
                        value: 'owner',
                        enabled: p.role != 'owner',
                        child: const Text('Jadikan Owner')),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                        value: 'delete',
                        child: Text('Hapus akun', style: TextStyle(color: Colors.red))),
                  ],
                ),
              ]),
      ),
    );
  }
}

class _NewStaff {
  final String name;
  final String email;
  final String password;
  const _NewStaff(this.name, this.email, this.password);
}

/// Form tambah staff. Controller dikelola State sendiri (aman di-dispose).
class _AddStaffDialog extends StatefulWidget {
  const _AddStaffDialog();

  @override
  State<_AddStaffDialog> createState() => _AddStaffDialogState();
}

class _AddStaffDialogState extends State<_AddStaffDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _show = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, _NewStaff(_name.text.trim(), _email.text.trim(), _pass.text));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tambah Staff'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nama'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Isi nama' : null,
            ),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
              validator: (v) =>
                  (v == null || !v.contains('@') || v.trim().length < 5) ? 'Email tidak valid' : null,
            ),
            TextFormField(
              controller: _pass,
              obscureText: !_show,
              decoration: InputDecoration(
                labelText: 'Password (min. 6 karakter)',
                suffixIcon: IconButton(
                  icon: Icon(_show ? Icons.visibility_off : Icons.visibility),
                  onPressed: () => setState(() => _show = !_show),
                ),
              ),
              validator: (v) => (v == null || v.length < 6) ? 'Minimal 6 karakter' : null,
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(onPressed: _submit, child: const Text('Tambah')),
      ],
    );
  }
}
