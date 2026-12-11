// El recuadro de ayuda al pasar el ratón se quita con cualquier tecla (Esc incluida), como en Windows.
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/util/ayuda_raton.dart';

void main() {
  testWidgets('Esc quita la ayuda del ratón', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: AyudaRaton(mensaje: 'Texto de ayuda', child: SizedBox(width: 100, height: 40)),
          ),
        ),
      ),
    );
    final raton = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await raton.addPointer(location: Offset.zero);
    addTearDown(raton.removePointer);
    await raton.moveTo(tester.getCenter(find.byType(SizedBox).last));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Texto de ayuda'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('Texto de ayuda'), findsNothing);
  });
}
