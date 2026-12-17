// «Exportar a CD Bank»: importar la muestra hecha en CD Bank (../core/tests/cdbank/muestra.cba), exportarla
// y volver a importarla; préstamos «Me lo prestaron».
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test test/exportar_cdbank_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/nucleo/catalogo.dart';
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/pantallas/exportar_cdbank.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('tt_cdbank_'));
  tearDown(() => dir.deleteSync(recursive: true));
  final muestra = p.join('..', 'core', 'tests', 'cdbank', 'muestra.cba');

  test('nombre del archivo: «Nombre (CDBANK).cba»', () {
    expect(nombreCdBank(r'C:\Catálogos\Mis discos.tteca'.replaceAll(r'\', '/')), 'Mis discos (CDBANK).cba');
  });

  test('importar la muestra, exportarla y volver a importarla', () async {
    final a = await Catalogo.abrir(p.join(dir.path, 'a.tteca'));
    final ri = await a.importarCdBank(muestra);
    expect((ri.grupos, ri.unidades, ri.alias, ri.personas, ri.prestamos), (3, 2, 2, 1, 2));
    final todos = a.prestamos(ConsultaPrestamos.todos);
    expect(todos.where((x) => x.meLoPrestaron).map((x) => x.nombreUnidad), ['UNIDAD1']);
    expect(todos.where((x) => !x.meLoPrestaron).map((x) => x.nombreUnidad), ['UNIDAD2']);

    final cba = p.join(dir.path, 'a (CDBANK).cba');
    final re = await a.exportarCdBank(cba);
    expect((re.grupos, re.unidades, re.carpetas, re.archivos), (3, 2, 8, 9));
    expect((re.alias, re.personas, re.prestamos, re.ubicaciones, re.ejemplares), (2, 1, 2, 1, 1));
    expect(re.perdidos.values.every((v) => v == 0), isTrue);
    a.cerrar();

    final b = await Catalogo.abrir(p.join(dir.path, 'b.tteca'));
    final rb = await b.importarCdBank(cba);
    expect((rb.grupos, rb.unidades, rb.carpetas, rb.archivos, rb.conDiferencias), (3, 2, 8, 9, 0));
    expect(b.prestamos(ConsultaPrestamos.todos).where((x) => x.meLoPrestaron).length, 1);
    // El precio de CD Bank llega y se ve con coma y dos decimales.
    final u1 = b.unidades().firstWhere((u) => u.nombre == 'UNIDAD1');
    expect((u1.precio, u1.precioTexto, u1.codigo), (12.5, '12,50', 'U1-001'));
    expect(b.unidades().firstWhere((u) => u.nombre == 'UNIDAD2').precio, isNull);
    b.cerrar();
  });

  test('cambiar el tipo de préstamo', () async {
    final c = await Catalogo.abrir(p.join(dir.path, 'c.tteca'));
    await c.importarCdBank(muestra);
    final x = c.prestamos(ConsultaPrestamos.activos).single;
    expect(x.meLoPrestaron, isFalse);
    c.tipoPrestamo(x.id, meLoPrestaron: true);
    expect(c.prestamos(ConsultaPrestamos.activos).single.meLoPrestaron, isTrue);
    c.cerrar();
  });

  testWidgets('«Ver cuáles…»: lista de lo que cambia al pasar a CD Bank, con filtro', (tester) async {
    final r = ResultadoExportacionCdBank.desdeJson({
      'unmapped_chars': 2,
      'changed_texts': 2,
      'changes': [
        {'where': r'UNIDAD1:\Música', 'what': 'Archivo', 'from': 'Canción ✓.mp3', 'to': 'Canción ?.mp3'},
        {'where': 'Grupo A', 'what': 'Unidad', 'from': 'Unidad ★', 'to': 'Unidad ?'},
      ],
    });
    expect(r.cambios.length, 2);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Builder(builder: (c) => const SizedBox())),
      ),
    );
    final ctx = tester.element(find.byType(SizedBox).first);
    verCambiosCdBank(ctx, e, 'Mis discos (CDBANK).cba', r);
    await tester.pumpAndSettle();
    expect(find.text('Canción ?.mp3'), findsOneWidget);
    expect(find.text('Unidad ★'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('filtro-cambios')), 'música');
    await tester.pumpAndSettle();
    expect(find.text('Canción ✓.mp3'), findsOneWidget);
    expect(find.text('Unidad ★'), findsNothing);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('Lo que cambia al pasar a CD Bank'), findsNothing);
    await tester.binding.setSurfaceSize(null);
  });
}
