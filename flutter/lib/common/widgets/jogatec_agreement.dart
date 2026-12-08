import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

Future<void> showJogatecAgreement(BuildContext context) async {
  final agreement = await rootBundle.loadString('assets/jogatec_agreement.txt');
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Acuerdo de uso y privacidad'),
      content: SizedBox(
        width: 680,
        height: 440,
        child: Scrollbar(
          child: SingleChildScrollView(
            child: SelectableText(
              agreement,
              style: const TextStyle(fontSize: 12, height: 1.35),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );
}
