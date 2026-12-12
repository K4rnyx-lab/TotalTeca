// Grupo propuesto al añadir un disco según lo que tiene (Música / Películas / Datos), icono de película
// en los discos de vídeo y nota musical en las pistas de un CD de audio.
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test test/grupo_contenido_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/nucleo/catalogo.dart';
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/pantallas/acciones.dart';
import 'package:totalteca/pantallas/iconos.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('tt_contenido_'));
  tearDown(() => dir.deleteSync(recursive: true));

  Directory disco(String nombre, [String? carpeta]) {
    final d = Directory(p.join(dir.path, nombre))..createSync();
    if (carpeta != null) Directory(p.join(d.path, carpeta)).createSync();
    File(p.join(d.path, 'leeme.txt')).writeAsStringSync('x');
    return d;
  }

  test('discos: Música, Películas o Datos según lo que tienen', () {
    expect(grupoPorContenido(disco('cd').path, 5), 'Música');
    expect(grupoPorContenido(disco('mixto').path, 6), 'Música');
    expect(grupoPorContenido(disco('dvd', 'VIDEO_TS').path, 2), 'Películas');
    expect(grupoPorContenido(disco('dvd2', 'video_ts').path, 2), 'Películas'); // da igual mayúsculas
    expect(grupoPorContenido(disco('bd', 'BDMV').path, soporteBluRay), 'Películas');
    expect(grupoPorContenido(disco('vcd', 'MPEGAV').path, 1), 'Películas');
    expect(grupoPorContenido(disco('svcd', 'MPEG2').path, 1), 'Películas');
    expect(grupoPorContenido(disco('datos', 'Fotos').path, 2), 'Datos');
    expect(grupoPorContenido(p.join(dir.path, 'no existe'), 1), 'Datos');
    // Discos duros y pendrives: según el tipo de unidad, como antes.
    expect(grupoPorContenido(disco('hdd', 'VIDEO_TS').path, 4), 'Discos duros');
    expect(grupoPorContenido(disco('usb').path, 3), 'Pendrives y tarjetas');
  });

  test('icono y nombre de las unidades: película si es un disco de vídeo', () async {
    final c = await Catalogo.abrir(p.join(dir.path, 'Prueba.tteca'));
    addTearDown(c.cerrar);
    final peli = await c.anadirUnidad(disco('peli', 'VIDEO_TS').path, nombre: 'Peli');
    final otra = await c.anadirUnidad(disco('otra', 'Fotos').path, nombre: 'Otra');
    final us = {for (final u in c.unidades()) u.id: u};
    expect(us[peli]!.discoVideo, 'dvd');
    expect(us[peli]!.icono, Icons.local_movies_outlined);
    expect(us[peli]!.clase, 'DVD-Vídeo');
    expect(us[otra]!.discoVideo, isEmpty);
    expect(us[otra]!.icono, iconoSoporte(us[otra]!.soporteMostrado));
  });

  test('las pistas de un CD de audio llevan una nota musical', () {
    final pista = Entrada.desdeJson(const {'id': 1, 'unit_id': 1, 'is_dir': false, 'name': 'Pista 01', 'ext': 'cda'});
    expect(iconoEntrada(pista), Icons.music_note);
    expect(tipoDe(pista).nombre, 'Pista de CD de audio');
    // Renombrada con MusicBrainz en un catálogo de antes del arreglo: perdió «cda», pero tiene duración.
    final vieja = Entrada.desdeJson(const {
      'id': 2,
      'unit_id': 1,
      'is_dir': false,
      'name': '01 - Título',
      'ext': '',
      'duration': 215,
    });
    expect(iconoEntrada(vieja), Icons.music_note);
  });
}
