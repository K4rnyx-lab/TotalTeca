// Las ventanas se mueven arrastrando su título con el botón izquierdo, como en Windows, y nunca salen de la
// ventana del programa (pedido por el usuario el 18/12/2026).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/pantallas/dialogo_movible.dart';

void main() {
  testWidgets('arrastrar el título mueve la ventana sin sacarla de la pantalla', (tester) async {
    tester.view.physicalSize = const Size(1000, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var pulsado = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => mostrarDialogo<void>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: const Text('Propiedades de prueba'),
                    content: const SizedBox(width: 400, height: 200, child: Text('Contenido')),
                    actions: [TextButton(onPressed: () => pulsado++, child: const Text('Aceptar'))],
                  ),
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    final antes = tester.getTopLeft(find.text('Propiedades de prueba'));
    expect(find.byKey(const ValueKey('mover-ventana')), findsOneWidget);

    await tester.drag(find.byKey(const ValueKey('mover-ventana')), const Offset(120, 80));
    await tester.pumpAndSettle();
    final despues = tester.getTopLeft(find.text('Propiedades de prueba'));
    expect((despues - antes).dx, closeTo(120, 25));
    expect((despues - antes).dy, closeTo(80, 25));

    // Los botones siguen funcionando donde está ahora la ventana.
    await tester.tap(find.text('Aceptar'));
    expect(pulsado, 1);

    // Muy lejos: se queda pegada al borde, entera dentro de la ventana del programa.
    await tester.drag(find.byKey(const ValueKey('mover-ventana')), const Offset(3000, 3000));
    await tester.pumpAndSettle();
    final ventana = tester.getRect(
      find.descendant(of: find.byType(AlertDialog), matching: find.byType(Material)).first,
    );
    expect(ventana.right, lessThanOrEqualTo(1000.5));
    expect(ventana.bottom, lessThanOrEqualTo(700.5));
    await tester.drag(find.byKey(const ValueKey('mover-ventana')), const Offset(-5000, -5000));
    await tester.pumpAndSettle();
    final otra = tester.getRect(find.descendant(of: find.byType(AlertDialog), matching: find.byType(Material)).first);
    expect(otra.left, greaterThanOrEqualTo(-0.5));
    expect(otra.top, greaterThanOrEqualTo(-0.5));
  });
}
