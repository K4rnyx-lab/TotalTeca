// Menú «Tema y avisos»: las opciones marcables no lo cierran (pedido por el usuario el 23/12/2026: se cambian varias de
// una vez y se cierra a mano) y la marca pasa al momento de una opción a otra del mismo grupo.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('El menú del tema sigue abierto al marcar opciones', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    t.view.physicalSize = const Size(1400, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    e.conectadas.parar();
    await t.pumpWidget(TotalTecaApp(estado: e));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Tema y avisos').first);
    await t.pumpAndSettle();
    expect(find.text('Tema oscuro'), findsOneWidget);
    await t.tap(find.text('Tema oscuro'));
    await t.pumpAndSettle();
    expect(e.ajustes.tema, ThemeMode.dark);
    // Sigue abierto: se puede cambiar otra cosa sin volver a abrirlo.
    expect(find.text('Tema claro'), findsOneWidget);
    await t.tap(find.text('Iconos clásicos (de un solo color)'));
    await t.pumpAndSettle();
    expect(e.ajustes.iconosColores, isFalse);
    // La marca está en «Iconos clásicos» y ya no en «Iconos de colores».
    bool marcada(String texto) => find
        .descendant(
          of: find.ancestor(of: find.text(texto), matching: find.byType(Row)).first,
          matching: find.byIcon(Icons.done),
        )
        .evaluate()
        .isNotEmpty;
    expect(marcada('Iconos clásicos (de un solo color)'), isTrue);
    expect(marcada('Iconos de colores'), isFalse);
    // Se cierra a mano (tocando fuera o con Esc).
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(find.text('Tema claro'), findsNothing);
  });
}
