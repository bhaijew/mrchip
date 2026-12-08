import 'package:flutter_test/flutter_test.dart';
import 'package:pizza_pos_mobile/main.dart';
import 'package:pizza_pos_mobile/services/pos_store.dart';
import 'package:pizza_pos_mobile/services/printer_service.dart';

void main() {
  testWidgets('PizzaPosApp boots cleanly', (WidgetTester tester) async {
    final printer = PrinterService();
    final store = PosStore(printer);
    await tester.pumpWidget(PizzaPosApp(store: store, printer: printer));
    expect(find.byType(PizzaPosApp), findsOneWidget);
  });
}
