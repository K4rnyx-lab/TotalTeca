import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/pantallas/boton_buscar.dart';

// P605 con la APK 30: al tocar «Buscar» no se notaba que buscaba. Mientras busca, el botón sigue de color, lleva una
// ruedecita y dice «Buscando…»; tocarlo otra vez no lanza otra búsqueda.
void main() {
  testWidgets('el botón Buscar dice «Buscando…» con una ruedecita mientras busca', (tester) async {
    var veces = 0;
    var buscando = false;
    late StateSetter cambiar;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, s) {
              cambiar = s;
              return BotonBuscar(buscando: buscando, onPressed: () => veces++);
            },
          ),
        ),
      ),
    );
    expect(find.text('Buscar'), findsOneWidget);
    expect(find.byKey(const ValueKey('buscando')), findsNothing);
    await tester.tap(find.text('Buscar'));
    expect(veces, 1);

    cambiar(() => buscando = true);
    await tester.pump();
    expect(find.text('Buscando…'), findsOneWidget);
    expect(find.byKey(const ValueKey('buscando')), findsOneWidget);
    // Sigue encendido (se ve marcado), pero no busca otra vez.
    final boton = tester.widget<ButtonStyleButton>(find.byWidgetPredicate((w) => w is FilledButton));
    expect(boton.onPressed, isNotNull);
    await tester.tap(find.text('Buscando…'));
    expect(veces, 1);

    cambiar(() => buscando = false);
    await tester.pump();
    expect(find.text('Buscar'), findsOneWidget);
  });
}
