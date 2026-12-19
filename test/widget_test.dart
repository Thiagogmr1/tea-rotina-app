import 'package:flutter_test/flutter_test.dart';
import 'package:tea_rotina_app/main.dart';

void main() {
  testWidgets('Exibe tela inicial de login Rotina TEA', (tester) async {
    await tester.pumpWidget(const TeaRotinaApp());

    expect(find.text('Rotina TEA'), findsOneWidget);
    expect(find.text('Entrar'), findsOneWidget);
  });
}
