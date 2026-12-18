// Las ventanas se mueven arrastrando su título (o, con el ratón, cualquier parte) con el botón izquierdo, como en Windows, y nunca salen de la
// ventana del programa (pedido por el usuario el 18/12/2026).
import 'package:flutter/gestures.dart' show PointerDeviceKind;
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

  testWidgets('con el ratón se mueve desde cualquier parte, salvo donde se selecciona texto', (tester) async {
    tester.view.physicalSize = const Size(1000, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => mostrarDialogo<void>(
                  context: context,
                  builder: (d) => const AlertDialog(
                    title: Text('Ventana'),
                    content: SizedBox(
                      width: 400,
                      height: 200,
                      child: Column(
                        children: [
                          SizedBox(height: 80, child: Center(child: Text('Hueco'))),
                          SelectionArea(child: Text('Texto que se puede seleccionar con el ratón')),
                        ],
                      ),
                    ),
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
    Offset arriba() => tester.getTopLeft(find.text('Ventana'));

    // Desde el hueco del contenido (lejos del título): se mueve.
    var antes = arriba();
    var g = await tester.startGesture(tester.getCenter(find.text('Hueco')), kind: PointerDeviceKind.mouse);
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(10, 5));
      await tester.pump();
    }
    await g.up();
    await tester.pumpAndSettle();
    expect((arriba() - antes).dx, closeTo(100, 15));
    expect((arriba() - antes).dy, closeTo(50, 15));

    // Desde el texto seleccionable: selecciona y no mueve.
    antes = arriba();
    final texto = find.text('Texto que se puede seleccionar con el ratón');
    g = await tester.startGesture(tester.getTopLeft(texto) + const Offset(4, 6), kind: PointerDeviceKind.mouse);
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(15, 0));
      await tester.pump();
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(arriba(), antes);

    // Fuera de la ventana: no se mueve.
    antes = arriba();
    g = await tester.startGesture(const Offset(20, 20), kind: PointerDeviceKind.mouse);
    await g.moveBy(const Offset(100, 100));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expect(arriba(), antes);
  });
}
