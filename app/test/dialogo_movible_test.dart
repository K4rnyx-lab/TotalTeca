// Las ventanas se mueven arrastrando su título (o, con el ratón, cualquier parte) con el botón izquierdo, como en Windows, y nunca salen de la
// ventana del programa (pedido por el usuario el 18/12/2026).
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/estado.dart';
import 'package:totalteca/pantallas/borde_columna.dart';
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:totalteca/pantallas/tabla.dart';

void main() {
  testWidgets('arrastrar el título mueve la ventana sin sacarla de la pantalla', (tester) async {
    // La franja de arriba es del escritorio (en táctil no la hay: tapaba los botones de la cabecera).
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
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
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('la franja de mover no tapa un botón de la cabecera (portable n276: flecha de la Ayuda)', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1000, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var atras = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => mostrarDialogo<void>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: Row(
                      children: [
                        IconButton(
                          key: const ValueKey('atras'),
                          onPressed: () => atras++,
                          icon: const Icon(Icons.arrow_back),
                        ),
                        const Text('Ayuda'),
                      ],
                    ),
                    content: const SizedBox(width: 400, height: 200),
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
    final boton = tester.getRect(find.byKey(const ValueKey('atras')));
    final franja = tester.getRect(find.byKey(const ValueKey('mover-ventana')));
    // Un punto del botón que está también en la franja.
    final centro = Offset(boton.center.dx, (boton.top + franja.bottom) / 2);
    expect(franja.contains(centro), isTrue, reason: 'el botón está dentro de la franja');
    // Un clic con un temblor del ratón muy pequeño llega al botón y la ventana no se mueve.
    final antes = tester.getTopLeft(find.text('Ayuda'));
    final g = await tester.startGesture(centro, kind: PointerDeviceKind.mouse);
    await g.moveBy(const Offset(0.8, 0.5));
    await g.up();
    await tester.pumpAndSettle();
    expect(atras, 1);
    expect(tester.getTopLeft(find.text('Ayuda')), antes);
    // La franja de mover (con su cursor) no está encima del botón, y sí en el resto del título.
    final franjaRender = tester.renderObject(find.byKey(const ValueKey('mover-ventana')));
    bool franjaEn(Offset o) => tester.hitTestOnBinding(o).path.any((e) => e.target == franjaRender);
    expect(franjaEn(centro), isFalse);
    expect(franjaEn(Offset(franja.right - 80, franja.top + 6)), isTrue);
    // Desde el título (sin botón) se sigue moviendo.
    await tester.drag(find.text('Ayuda'), const Offset(100, 50), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect((tester.getTopLeft(find.text('Ayuda')) - antes).dx, closeTo(100, 25));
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

  testWidgets('en táctil se mueve con el dedo desde un hueco, y la lista de dentro se sigue desplazando', (
    tester,
  ) async {
    // Pedido por el usuario (23/12/2026): en Android, como con el ratón en Windows.
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final lista = ScrollController();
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
                    title: const Text('Ventana'),
                    content: SizedBox(
                      width: 400,
                      height: 260,
                      child: Column(
                        children: [
                          const SizedBox(height: 80, child: Center(child: Text('Hueco'))),
                          Expanded(
                            child: ListView(
                              controller: lista,
                              children: [for (var i = 0; i < 40; i++) SizedBox(height: 30, child: Text('Fila $i'))],
                            ),
                          ),
                        ],
                      ),
                    ),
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
    Offset arriba() => tester.getTopLeft(find.text('Ventana'));

    var antes = arriba();
    await tester.drag(find.text('Hueco'), const Offset(150, 60), kind: PointerDeviceKind.touch);
    await tester.pumpAndSettle();
    expect((arriba() - antes).dx, closeTo(150, 40));
    expect((arriba() - antes).dy, closeTo(60, 40));

    // Deslizar la lista hacia arriba la desplaza y no mueve la ventana.
    antes = arriba();
    await tester.drag(find.text('Fila 2'), const Offset(0, -120), kind: PointerDeviceKind.touch);
    await tester.pumpAndSettle();
    expect(lista.offset, greaterThan(50));
    expect(arriba(), antes);

    // Los botones siguen respondiendo a un toque.
    await tester.tap(find.text('Aceptar'));
    expect(pulsado, 1);
    debugDefaultTargetPlatformOverride = null;
  });

  // n265, punto 7: dentro de una ventana, arrastrar la raya de una columna (o la barra de desplazamiento)
  // cambia el ancho (o desplaza) sin mover a la vez la ventana.
  testWidgets('arrastrar la raya de una columna o la barra no mueve la ventana', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = const Size(1000, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => mostrarDialogo<void>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: const Text('Ventana'),
                    content: SizedBox(
                      width: 500,
                      height: 300,
                      child: Tabla<int>(
                        estado: e,
                        prefijo: 'prueba',
                        columnas: [
                          ColumnaTabla('nombre', 'Nombre', texto: (i) => 'Archivo $i', ancho: 200),
                          ColumnaTabla('otro', 'Otro', texto: (i) => '$i'),
                        ],
                        filas: List.generate(80, (i) => i),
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
    Future<void> arrastrar(Offset desde, Offset paso) async {
      final g = await tester.startGesture(desde, kind: PointerDeviceKind.mouse);
      for (var i = 0; i < 8; i++) {
        await g.moveBy(paso);
        await tester.pump();
      }
      await g.up();
      await tester.pumpAndSettle();
    }

    // La raya de «Nombre»: ensancha la columna y la ventana sigue donde estaba.
    var antes = arriba();
    final raya = find.byType(BordeColumna).first;
    await arrastrar(tester.getCenter(raya), const Offset(8, 0));
    expect(arriba(), antes);
    expect(e.ajustes.anchosColumnas['prueba.nombre'], greaterThan(240));

    // La barra de desplazamiento vertical: desplaza y la ventana no se mueve.
    antes = arriba();
    final lista = tester.getRect(find.byType(ListView).first);
    await arrastrar(Offset(lista.right - 4, lista.top + 15), const Offset(0, 10));
    expect(arriba(), antes);
    expect(find.text('Archivo 0'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });
}
