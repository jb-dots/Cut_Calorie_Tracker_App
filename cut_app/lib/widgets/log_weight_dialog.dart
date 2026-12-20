import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../utils/format.dart';

/// Asks for a body weight in kg. Returns null if cancelled. [initial] fills in
/// the last known weight, and [title] says which day it is for.
Future<double?> showLogWeightDialog(
  BuildContext context, {
  String title = 'Log your weight',
  double? initial,
}) {
  return showDialog<double>(
    context: context,
    builder: (_) => _LogWeightDialog(title: title, initial: initial),
  );
}

class _LogWeightDialog extends StatefulWidget {
  final String title;
  final double? initial;

  const _LogWeightDialog({required this.title, this.initial});

  @override
  State<_LogWeightDialog> createState() => _LogWeightDialogState();
}

class _LogWeightDialogState extends State<_LogWeightDialog> {
  late final _controller = TextEditingController(
    text: widget.initial == null ? '' : formatAmount(widget.initial!),
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final kg = parseAmount(_controller.text);
    if (kg == null || kg < 20 || kg > 400) {
      setState(() => _error = 'Enter a weight between 20 and 400 kg.');
      return;
    }
    Navigator.of(context).pop(kg);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.card,
      title: Text(widget.title, style: const TextStyle(color: AppColors.text)),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))
        ],
        style: const TextStyle(color: AppColors.text),
        onSubmitted: (_) => _save(),
        decoration: InputDecoration(
          hintText: 'e.g. 72.4',
          suffixText: 'kg',
          errorText: _error,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
