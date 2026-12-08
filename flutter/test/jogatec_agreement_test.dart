import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/common/widgets/jogatec_agreement.dart';

void main() {
  testWidgets('Privacy opens the bundled agreement and can be closed',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showJogatecAgreement(context),
            child: const Text('Declaración de privacidad'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Declaración de privacidad'));
    await tester.pumpAndSettle();
    expect(find.text('Acuerdo de uso y privacidad'), findsOneWidget);
    expect(find.textContaining('Privacy policy'), findsOneWidget);
    final agreement = tester.widget<SelectableText>(find.byType(SelectableText));
    expect(agreement.style?.fontSize, 12);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('Acuerdo de uso y privacidad'), findsNothing);
  });
}
