import 'package:flutter/material.dart';

Future<bool> confirm(BuildContext context, String title, String message,
    {String okText = 'Hapus'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(okText)),
      ],
    ),
  );
  return r ?? false;
}

void snack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
}

/// Tampilkan error lengkap di dialog (teks bisa diseleksi/disalin).
Future<void> showError(BuildContext context, String title, Object error) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: SelectableText('$error')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup')),
      ],
    ),
  );
}

/// Dialog input teks/angka (controller dikelola State sendiri, aman di-dispose).
Future<String?> askText(BuildContext context,
    {required String title, String initial = '', bool number = false, String? label}) {
  return showDialog<String>(
    context: context,
    builder: (_) => TextPromptDialog(title: title, initial: initial, number: number, label: label),
  );
}

class TextPromptDialog extends StatefulWidget {
  final String title;
  final String initial;
  final bool number;
  final String? label;
  const TextPromptDialog(
      {super.key, required this.title, required this.initial, required this.number, this.label});

  @override
  State<TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<TextPromptDialog> {
  late final TextEditingController _ctrl = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        keyboardType: widget.number ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(labelText: widget.label),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(
            onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
            child: const Text('Simpan')),
      ],
    );
  }
}
