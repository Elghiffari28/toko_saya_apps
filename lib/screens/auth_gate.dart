import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../db/database_helper.dart';
import '../utils/app_state.dart';
import '../utils/errors.dart';
import '../widgets/app_logo.dart';
import 'home_shell.dart';

enum _Phase { loading, loggedOut, pending, ready, error }

/// Penjaga pintu: belum login → LoginPage; belum disetujui owner → PendingPage;
/// sudah aktif → aplikasi (role disimpan di [userRole]).
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthState>? _sub;
  _Phase _phase = _Phase.loading;
  String _error = '';
  bool _resolving = false;
  bool _rerun = false;

  @override
  void initState() {
    super.initState();
    _sub = Supabase.instance.client.auth.onAuthStateChange.listen((s) {
      if (s.event == AuthChangeEvent.tokenRefreshed) return;
      _resolve();
    });
    _resolve();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _set(_Phase p) {
    if (mounted) setState(() => _phase = p);
  }

  Future<void> _resolve() async {
    if (_resolving) {
      _rerun = true;
      return;
    }
    _resolving = true;
    try {
      final c = Supabase.instance.client;
      if (c.auth.currentSession == null) {
        currentTab.value = 0;
        userRole.value = 'staff';
        _set(_Phase.loggedOut);
        return;
      }
      final p = await AppDb.instance.myProfile();
      if (p == null) {
        _set(_Phase.pending);
        return;
      }
      userRole.value = p.role;
      userEmail.value = p.email;
      userName.value = p.displayName;
      if (!p.active) {
        _set(_Phase.pending);
        return;
      }
      await AppDb.instance.refreshSettings();
      storeName.value = await AppDb.instance.getSetting('store_name') ?? 'Toko Saya';
      _set(_Phase.ready);
    } catch (e) {
      _error = friendlyError(e);
      _set(_Phase.error);
    } finally {
      _resolving = false;
      if (_rerun) {
        _rerun = false;
        _resolve();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    switch (_phase) {
      case _Phase.loading:
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      case _Phase.loggedOut:
        return const LoginPage();
      case _Phase.pending:
        return PendingPage(onCheck: _resolve);
      case _Phase.ready:
        return const HomeShell();
      case _Phase.error:
        return Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.wifi_off, size: 48),
                const SizedBox(height: 12),
                Text(_error, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton.icon(
                    onPressed: () {
                      _set(_Phase.loading);
                      _resolve();
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba lagi')),
                TextButton(onPressed: () => AppDb.instance.signOut(), child: const Text('Keluar')),
              ]),
            ),
          ),
        );
    }
  }
}

// ───────────────────────── Login / Daftar ─────────────────────────
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _register = false;
  bool _busy = false;
  bool _showPass = false;
  String? _message;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final auth = Supabase.instance.client.auth;
    try {
      if (_register) {
        final r = await auth.signUp(
          email: _email.text.trim(),
          password: _pass.text,
          data: {'full_name': _name.text.trim()},
        );
        if (r.session == null && mounted) {
          setState(() => _message =
              'Pendaftaran berhasil. Cek email untuk konfirmasi, lalu masuk.');
          _register = false;
        }
      } else {
        await auth.signInWithPassword(email: _email.text.trim(), password: _pass.text);
      }
      // sukses: AuthGate akan berpindah otomatis lewat onAuthStateChange
    } on AuthException catch (e) {
      if (mounted) setState(() => _message = authMessage(e.message));
    } catch (e) {
      if (mounted) setState(() => _message = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const AppLogo(size: 88, radius: 24),
                  const SizedBox(height: 16),
                  Text('Toko Saya', style: tt.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(_register ? 'Buat akun baru' : 'Masuk untuk melanjutkan',
                      style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 24),
                  if (_register) ...[
                    TextFormField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                          labelText: 'Nama', prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder()),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Isi nama' : null,
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                        labelText: 'Email', prefixIcon: Icon(Icons.mail_outline),
                        border: OutlineInputBorder()),
                    validator: (v) =>
                        (v == null || !v.contains('@') || v.trim().length < 5) ? 'Email tidak valid' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _pass,
                    obscureText: !_showPass,
                    autofillHints: const [AutofillHints.password],
                    onFieldSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(_showPass ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _showPass = !_showPass),
                      ),
                    ),
                    validator: (v) => (v == null || v.length < 6) ? 'Minimal 6 karakter' : null,
                  ),
                  if (_message != null) ...[
                    const SizedBox(height: 12),
                    Text(_message!, style: TextStyle(color: cs.error), textAlign: TextAlign.center),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    child: _busy
                        ? const SizedBox(
                            width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(_register ? 'Daftar' : 'Masuk'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _register = !_register;
                              _message = null;
                            }),
                    child: Text(_register ? 'Sudah punya akun? Masuk' : 'Belum punya akun? Daftar'),
                  ),
                  if (_register)
                    Text(
                      'Akun baru perlu disetujui owner sebelum bisa dipakai.',
                      style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      textAlign: TextAlign.center,
                    ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Menunggu persetujuan ─────────────────────────
class PendingPage extends StatelessWidget {
  final Future<void> Function() onCheck;
  const PendingPage({super.key, required this.onCheck});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.hourglass_top, size: 64, color: cs.primary),
              const SizedBox(height: 16),
              Text('Menunggu persetujuan owner',
                  style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              ValueListenableBuilder<String>(
                valueListenable: userEmail,
                builder: (_, email, __) => Text(
                  'Akun $email sudah terdaftar. Minta owner mengaktifkannya di menu '
                  'Pengaturan → Kelola Staff, lalu tekan "Cek lagi".',
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                  onPressed: onCheck,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Cek lagi')),
              TextButton(
                  onPressed: () => AppDb.instance.signOut(), child: const Text('Keluar')),
            ]),
          ),
        ),
      ),
    );
  }
}
