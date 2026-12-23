// La tabla común (Buscar, Reparar nombres, Préstamos…) lleva la barra vertical siempre a la vista y a la
// derecha de la ventana, aunque las columnas no quepan y haya barra a los lados (pedido por el usuario, n265).
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryButton;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/estado.dart';
import 'package:totalteca/pantallas/tabla.dart';

void main() {
  Future<void> poner(
    WidgetTester tester, {
    required double anchoColumna,
    List<int>? filas,
    TargetPlatform plataforma = TargetPlatform.windows,
  }) async {
    debugDefaultTargetPlatformOverride = plataforma;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Tabla<int>(
            estado: e,
            prefijo: 'prueba',
            filas: filas ?? List.generate(300, (i) => i),
            columnas: [
              ColumnaTabla<int>('n', 'Nombre', texto: (i) => 'Fila ${i.toString().padLeft(3, '0')}'),
              ColumnaTabla<int>('u', 'Ubicación', ancho: anchoColumna, texto: (i) => 'Unidad:\\Carpeta $i'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final ancha in [false, true]) {
    testWidgets('barra vertical visible y que se arrastra${ancha ? ' (columnas más anchas que la ventana)' : ''}', (
      tester,
    ) async {
      await poner(tester, anchoColumna: ancha ? 1500 : 300);
      final barras = tester.widgetList<Scrollbar>(find.byType(Scrollbar)).where((b) => b.thumbVisibility == true);
      expect(barras.length, ancha ? 2 : 1);
      expect(find.text('Fila 000'), findsOneWidget);
      // Arrastrar la barra pegada al borde derecho de la ventana mueve la lista.
      final g = await tester.startGesture(const Offset(795, 60), kind: PointerDeviceKind.mouse);
      for (var i = 0; i < 10; i++) {
        await g.moveBy(const Offset(0, 20));
        await tester.pump();
      }
      await g.up();
      await tester.pumpAndSettle();
      expect(find.text('Fila 000'), findsNothing);
    });
  }

  testWidgets('sin filas no hay barra ni error', (tester) async {
    await poner(tester, anchoColumna: 1500, filas: const []);
    expect(find.text('No hay nada.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('botón derecho en los títulos: quitar y volver a poner columnas', (tester) async {
    await poner(tester, anchoColumna: 300);
    final e = tester.widget<Tabla<int>>(find.byType(Tabla<int>)).estado;
    final titulos = find.byKey(const ValueKey('titulos-tabla'));
    expect(find.descendant(of: titulos, matching: find.text('Ubicación')), findsOneWidget);
    await tester.tap(
      find.descendant(of: titulos, matching: find.text('Nombre')),
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ubicación').last);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(e.ajustes.columnasOcultas['prueba'], ['u']);
    expect(find.descendant(of: titulos, matching: find.text('Ubicación')), findsNothing);
    await tester.tap(
      find.descendant(of: titulos, matching: find.text('Nombre')),
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mostrar todas las columnas'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: titulos, matching: find.text('Ubicación')), findsOneWidget);
  });

  testWidgets('en Android, mantener pulsado en los títulos abre el menú de columnas', (tester) async {
    await poner(tester, anchoColumna: 300, plataforma: TargetPlatform.android);
    final titulos = find.byKey(const ValueKey('titulos-tabla'));
    expect(find.text('Ubicación'), findsOneWidget);
    await tester.longPress(find.descendant(of: titulos, matching: find.text('Nombre')));
    await tester.pumpAndSettle();
    // El menú lista las columnas: «Ubicación» sale también en él.
    expect(find.text('Ubicación'), findsNWidgets(2));
  });

  testWidgets('sin filas, el mensaje se ve aunque las columnas sean más anchas que la ventana', (tester) async {
    await poner(tester, anchoColumna: 1500, filas: const []);
    expect(find.text('No hay nada.'), findsOneWidget);
    final r = tester.getRect(find.text('No hay nada.'));
    expect(r.left >= 0 && r.right <= 800, isTrue, reason: 'el mensaje queda fuera: $r');
  });
}
