import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:svitlo/main.dart';

void main() {
  testWidgets('browser fallback explains how to view the official schedule', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(const MaterialApp(home: ScheduleBrowserFallback()));

    expect(find.text('Графік відключень'), findsOneWidget);
    expect(find.text('Відкрити офіційний графік'), findsOneWidget);
    expect(
      find.textContaining('доступний у мобільному застосунку'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Увага. Графік прогнозний і може змінюватися протягом доби. '
        'Перевіряйте актуальну інформацію на офіційному сайті.',
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });
}
