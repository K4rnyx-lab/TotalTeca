// Lectores de CD/DVD por USB (Android): con un lector de mentira del núcleo que lleva dentro una imagen de CD con
// VIDEO_TS (core/tests/discos/joliet.iso.gz). Se ve en las unidades conectadas como un lector con disco, se propone
// como película, se añade al catálogo con todo su contenido y se expulsa.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/nucleo/catalogo.dart';
import 'package:totalteca/pantallas/acciones.dart';
import 'package:totalteca/util/conectadas.dart';
import 'package:totalteca/util/lectores_usb.dart';

void main() {
  // Los lectores y discos por USB son de Android: en Windows las unidades son las del sistema (letras).
  final soloAndroid = Platform.isWindows ? 'Solo para Android (en Windows las unidades las da el sistema)' : null;

  test('lector USB con un CD de datos: conectado, película, añadir y expulsar', skip: soloAndroid, () async {
    final dir = Directory.systemTemp.createTempSync('tt_lector_usb_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final iso = File(p.join(dir.path, 'cd.iso'))
      ..writeAsBytesSync(gzip.decode(File('../core/tests/discos/joliet.iso.gz').readAsBytesSync()));
    final raiz = LectoresUsb.raizDe(9001);
    expect(LectoresUsb.esRaizLector(raiz), isTrue);
    expect(Catalogo.conectarLectorPrueba(raiz, iso.path), isTrue);
    addTearDown(() => Catalogo.desconectarLectorUsb(raiz));

    final conectadas = Conectadas();
    await conectadas.refrescar();
    final u = conectadas.lista.firstWhere((x) => x.raiz == raiz);
    expect(u.esLector, isTrue);
    expect(u.legible, isTrue);
    expect(u.letra, '');
    expect(u.volumen!.etiqueta, 'PRUEBA ISO');
    expect(u.lector!.nombre, 'TOTALTEC IMAGEN DE PRUEBA');

    // Lleva VIDEO_TS: es una película aunque el lector lo vea como disco de datos.
    expect(esDiscoVideo(raiz), isTrue);
    expect(Catalogo.tipoDiscoVideo(raiz), 'dvd');
    expect(grupoPorContenido(raiz, 1), 'Películas');

    final c = await Catalogo.abrir(p.join(dir.path, 'Prueba.tteca'));
    addTearDown(c.cerrar);
    final id = await c.anadirUnidad(raiz, nombre: 'CD por USB');
    final unidad = c.unidades().firstWhere((x) => x.id == id);
    expect(unidad.archivos, 3);
    expect(c.contenido(id, null).map((x) => x.nombre).toSet(), {'LEEME.TXT', 'Música', 'VIDEO_TS', 'vacía'});

    expect(await Catalogo.expulsar(raiz), isNull);
    await conectadas.refrescar();
    final sin = conectadas.lista.firstWhere((x) => x.raiz == raiz);
    expect(sin.sinDisco, isTrue);
    expect(sin.legible, isFalse);
  });

  test(
    'pendrive NTFS por USB (Android sin NTFS): unidad conectada, elegir carpetas, añadir y quitar',
    skip: soloAndroid,
    () async {
      final dir = Directory.systemTemp.createTempSync('tt_disco_usb_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final img = File(p.join(dir.path, 'pendrive.img'))
        ..writeAsBytesSync(gzip.decode(File('../core/tests/discos/mbr.img.gz').readAsBytesSync()));
      final raiz = LectoresUsb.raizDe(9002);
      expect(Catalogo.conectarDiscoPrueba(raiz, img.path), [raiz]);
      addTearDown(() => Catalogo.desconectarLectorUsb(raiz));
      expect(Catalogo.discosUsb(), [raiz]);

      final conectadas = Conectadas();
      await conectadas.refrescar();
      final u = conectadas.lista.firstWhere((x) => x.raiz == raiz);
      expect(u.esLector, isFalse);
      expect(u.letra, '');
      expect(u.expulsable, isTrue);
      expect(u.volumen!.etiqueta, 'NTFS PRUEBA');
      expect(u.volumen!.serie, '0A434D98');
      expect(u.volumen!.sistemaArchivos, 'NTFS');

      final hijos = Catalogo.listarVirtual('$raiz/Música')!;
      expect(hijos.map((h) => (h.nombre, h.carpeta)), [('Álbum Ñandú', true)]);
      expect(Catalogo.listarVirtual('/no/es/virtual'), isNull);
      expect(esDiscoVideo(raiz), isTrue);

      final c = await Catalogo.abrir(p.join(dir.path, 'Prueba.tteca'));
      addTearDown(c.cerrar);
      final plan = await c.planLectura(raiz);
      expect(plan.elementos, 209);
      final id = await c.anadirUnidad(raiz, nombre: 'NTFS PRUEBA');
      final unidad = c.unidades().firstWhere((x) => x.id == id);
      expect(unidad.archivos, 204);
      expect(unidad.serie, '0A434D98');
      // Propiedades: «Conectada ahora» con la unidad puesta (en Android las raíces las da raicesConSerie).
      final antes = Catalogo.raicesConSerie;
      Catalogo.raicesConSerie = () async => [
        for (final r in Catalogo.discosUsb()) (r, Catalogo.volumen(r)?.serie ?? ''),
      ];
      addTearDown(() => Catalogo.raicesConSerie = antes);
      expect(await Catalogo.rutaConectadaAsync(unidad), raiz);

      expect(await Catalogo.expulsar(raiz), isNull);
      expect(Catalogo.discosUsb(), isEmpty);
      await conectadas.refrescar();
      expect(conectadas.lista.where((x) => x.raiz == raiz), isEmpty);
    },
  );
}
