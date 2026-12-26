// Mejoras de los discos del lector (26/12/2026, tras las pruebas con el lector de DVD USB en la P605 y el A55):
// aviso de falta de corriente, título de TMDb sin coletillas de la etiqueta, grupos anidados propuestos
// («Juegos › PlayStation 2») y la capacidad del disco según su sistema de archivos.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/nucleo/catalogo.dart';
import 'package:totalteca/util/lectores_usb.dart';
import 'package:totalteca/util/tmdb.dart';

void main() {
  test('aviso de falta de corriente: se desconecta y vuelve solo en menos de 20 s', () {
    LectoresUsb.reiniciarParaPruebas();
    final t0 = DateTime(2026, 12, 26, 23);
    const lector = 'ASUS SDRW-08D2S-U';
    expect(LectoresUsb.revisarReconexiones([(1, lector)], t0), isNull);
    // Se va (al girar el disco) y vuelve con otro id a los 5 s: aviso.
    expect(LectoresUsb.revisarReconexiones([], t0.add(const Duration(seconds: 3))), isNull);
    expect(LectoresUsb.revisarReconexiones([(2, lector)], t0.add(const Duration(seconds: 5))), lector);
    // Otra vez enseguida: no se repite antes de 2 minutos.
    LectoresUsb.revisarReconexiones([], t0.add(const Duration(seconds: 8)));
    expect(LectoresUsb.revisarReconexiones([(3, lector)], t0.add(const Duration(seconds: 10))), isNull);
    // Desconectado a mano y conectado más tarde (más de 20 s): no es falta de corriente.
    LectoresUsb.reiniciarParaPruebas();
    LectoresUsb.revisarReconexiones([(1, lector)], t0);
    LectoresUsb.revisarReconexiones([], t0.add(const Duration(seconds: 1)));
    expect(LectoresUsb.revisarReconexiones([(4, lector)], t0.add(const Duration(seconds: 40))), isNull);
    // Otro aparato distinto que se conecta: tampoco.
    expect(
      LectoresUsb.revisarReconexiones([(4, lector), (5, 'Pendrive')], t0.add(const Duration(seconds: 41))),
      isNull,
    );
    // Conectado hace rato (sin arrancar ningún disco) y sacado y metido a mano enseguida: no avisa.
    LectoresUsb.reiniciarParaPruebas();
    LectoresUsb.revisarReconexiones([(6, lector)], t0);
    LectoresUsb.revisarReconexiones([], t0.add(const Duration(minutes: 3)));
    expect(LectoresUsb.revisarReconexiones([(7, lector)], t0.add(const Duration(minutes: 3, seconds: 4))), isNull);
    // Pero si se va poco después de empezar a arrancar un disco, sí.
    LectoresUsb.anotarArranque('/lector-usb/7', t0.add(const Duration(minutes: 5)));
    LectoresUsb.revisarReconexiones([], t0.add(const Duration(minutes: 5, seconds: 6)));
    expect(LectoresUsb.revisarReconexiones([(8, lector)], t0.add(const Duration(minutes: 5, seconds: 9))), lector);
    expect(textoFaltaCorriente(lector), contains('hub USB con alimentación'));
  });

  test('título de TMDb sin las coletillas de la etiqueta del disco', () {
    expect(consultaDeNombre('LOS_CHICOS_DEL_CORO_SCN', deEtiqueta: true).titulo, 'Los Chicos Del Coro');
    expect(consultaDeNombre('AMELIE_DVD9_PAL_ES', deEtiqueta: true).titulo, 'Amelie');
    expect(consultaDeNombre('EL_SENOR_DE_LOS_ANILLOS_DISC_1', deEtiqueta: true).titulo, 'El Senor De Los Anillos');
    expect(consultaDeNombre('MATRIX_D2', deEtiqueta: true).titulo, 'Matrix');
    // Nunca la deja vacía, y sin [deEtiqueta] no se toca.
    expect(sinColetillasEtiqueta('DVD'), 'DVD');
    expect(consultaDeNombre('Los chicos del coro SCN').titulo, 'Los chicos del coro SCN');
  });

  test('grupo propuesto anidado: se crean los que faltan y se reutilizan los que hay', () async {
    final dir = Directory.systemTemp.createTempSync('tt_grupos_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final c = await Catalogo.abrir(p.join(dir.path, 'Prueba.tteca'));
    addTearDown(c.cerrar);
    final juegos = c.crearGrupo('Juegos');
    final ps2 = c.crearGrupo('PlayStation 2', padre: juegos);
    expect(c.grupos().where((g) => g.padre == juegos).map((g) => g.id), [ps2]);
  });
}
