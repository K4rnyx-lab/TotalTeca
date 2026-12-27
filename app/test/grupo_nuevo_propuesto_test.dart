// «Grupo nuevo…» elegido a mano trae el nombre propuesto por lo que tiene el disco (portable n276: con un CD de
// audio salía vacío en vez de «Música»). Necesita la biblioteca compilada.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/pantallas/destino.dart';

void main() {
  test('Grupo nuevo: nombre propuesto y dentro del grupo que ya existe', () async {
    final dir = Directory.systemTemp.createTempSync('tt_grupo_nuevo_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    e.conectadas.parar();
    await e.abrir(p.join(dir.path, 'Prueba.tteca'));
    final juegos = e.sesion.catalogo!.crearGrupo('Juegos');
    e.sesion.catalogo!.crearGrupo('Películas');
    e.recargarSesion(e.sesion);

    // «¿Añadir otra?» trae el grupo del disco anterior; la propuesta solo rellena «Grupo nuevo…».
    final d = Destino(e, grupoInicial: e.grupos.firstWhere((g) => g.nombre == 'Películas').id)..sugerencia = 'Música';
    d.aplicarSugerencia();
    expect(d.creaGrupo, isFalse);
    d.rellenarGrupoNuevo();
    expect(d.nombreGrupoNuevo, 'Música');
    expect(d.padreGrupoNuevo, isNull);

    final j = Destino(e)..sugerencia = 'Juegos › PC';
    j.rellenarGrupoNuevo();
    expect((j.nombreGrupoNuevo, j.padreGrupoNuevo), ('PC', juegos));

    // Lo escrito no se toca, y si el grupo ya existe no se propone otro igual.
    final escrito = Destino(e)
      ..sugerencia = 'Música'
      ..nombreGrupoNuevo = 'Mis CD';
    escrito.rellenarGrupoNuevo();
    expect(escrito.nombreGrupoNuevo, 'Mis CD');
    final existe = Destino(e)..sugerencia = 'Películas';
    existe.rellenarGrupoNuevo();
    expect(existe.nombreGrupoNuevo, '');
    e.cerrarTodos();
  });
}
