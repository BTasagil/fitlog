import 'package:material_ui/material_ui.dart';

import '../core/text.dart';

Future<bool> confirmDialog(
  BuildContext context,
  String title, {
  String? message,
  String ok = 'Evet',
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

Future<String?> askText(
  BuildContext context,
  String title, {
  String initial = '',
  String? hint,
}) {
  return showDialog<String>(
    context: context,
    builder: (ctx) => _InputDialog(
      title: title,
      initial: initial,
      hint: hint,
      numeric: false,
    ),
  );
}

Future<double?> askNumber(
  BuildContext context,
  String title, {
  double? initial,
  String? hint,
}) async {
  final s = await showDialog<String>(
    context: context,
    builder: (ctx) => _InputDialog(
      title: title,
      initial: initial == null ? '' : fmtNum(initial, digits: 2),
      hint: hint,
      numeric: true,
    ),
  );
  return s == null ? null : parseNum(s);
}

class _InputDialog extends StatefulWidget {
  const _InputDialog({
    required this.title,
    required this.initial,
    required this.numeric,
    this.hint,
  });

  final String title;
  final String initial;
  final String? hint;
  final bool numeric;

  @override
  State<_InputDialog> createState() => _InputDialogState();
}

class _InputDialogState extends State<_InputDialog> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _c.text.trim();
    if (v.isEmpty) return;
    if (widget.numeric && parseNum(v) == null) return;
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _c,
        autofocus: true,
        keyboardType: widget.numeric
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(hintText: widget.hint),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Tamam')),
      ],
    );
  }
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}
