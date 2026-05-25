import 'package:flutter_test/flutter_test.dart';
import 'package:credito_local/src/app.dart';

void main() {
  testWidgets('Smoke test do dashboard do app', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const App());

    // Verificar se o texto inicial do dashboard é exibido na tela
    expect(find.text('Crédito Local'), findsOneWidget);
    expect(find.text('Caderninho Digital'), findsOneWidget);
  });
}
