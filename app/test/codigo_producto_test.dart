// Código de barras de producto → título y tipo, en cadena: Biblioteca Nacional, UPCitemdb y Discogs (con clave).
// Webs simuladas.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:totalteca/util/codigo_producto.dart';
import 'package:totalteca/util/foto_disco.dart';
import 'package:totalteca/util/libros.dart';

const _vacioBne = '<searchRetrieveResponse><records></records></searchRetrieveResponse>';

void main() {
  setUp(() {
    olvidarProductos();
    peticionLibros = (uri) async => (codigo: 200, cuerpo: _vacioBne);
  });

  test('limpiar el nombre de un producto', () {
    expect(limpiarTituloProducto('The Matrix (DVD, 1999) Widescreen'), 'The Matrix');
    expect(limpiarTituloProducto('El laberinto del fauno [Blu-ray] Edición especial'), 'El laberinto del fauno');
    expect(limpiarTituloProducto('Amélie - DVD'), 'Amélie');
  });

  test('sin la BNE, UPCitemdb da el título y que es una película; Discogs no se pregunta', () async {
    final pedidas = <Uri>[];
    peticionProducto = (uri, cab) async {
      pedidas.add(uri);
      return (
        codigo: 200,
        cuerpo: jsonEncode({
          'code': 'OK',
          'items': [
            {'title': 'Película Inventada (DVD, 2004)', 'category': 'Media > DVDs & Videos'},
          ],
        }),
      );
    };
    final p = await buscarProductoPorCodigo('8436027571421', tokenDiscogs: 'clave');
    expect(p?.titulo, 'Película Inventada');
    expect(p?.anio, '2004');
    expect(p?.medio, MedioFoto.pelicula);
    expect(p?.base, 'UPCitemdb');
    expect(pedidas.map((u) => u.host), ['api.upcitemdb.com']);
  });

  test('ni BNE ni UPCitemdb: Discogs con la clave («Artista - Título», formato DVD = película)', () async {
    final cabeceras = <Map<String, String>>[];
    peticionProducto = (uri, cab) async {
      cabeceras.add(cab);
      if (uri.host == 'api.upcitemdb.com') return (codigo: 200, cuerpo: jsonEncode({'code': 'OK', 'items': []}));
      return (
        codigo: 200,
        cuerpo: jsonEncode({
          'results': [
            {
              'title': 'Grupo Inventado (2) - Concierto En Directo',
              'year': '2008',
              'format': ['DVD', 'DVD-Video', 'PAL'],
            },
          ],
        }),
      );
    };
    final p = await buscarProductoPorCodigo('8436027571421', tokenDiscogs: 'clave-x');
    expect(p?.titulo, 'Concierto En Directo');
    expect(p?.artista, 'Grupo Inventado');
    expect(p?.medio, MedioFoto.pelicula);
    expect(p?.base, 'Discogs');
    expect(cabeceras.last['Authorization'], 'Discogs token=clave-x');
  });

  test('sin clave de Discogs y sin nada en las otras: null', () async {
    final hosts = <String>[];
    peticionProducto = (uri, cab) async {
      hosts.add(uri.host);
      return (codigo: 429, cuerpo: '{"code":"EXCEED_LIMIT"}');
    };
    expect(await buscarProductoPorCodigo('8436027571421', tokenDiscogs: ''), isNull);
    expect(hosts, ['api.upcitemdb.com']);
    // 429 = no se ha podido mirar: no se guarda como «no está» y se vuelve a preguntar.
    expect(productoSinComprobar('8436027571421'), isTrue);
    await buscarProductoPorCodigo('8436027571421', tokenDiscogs: '');
    expect(hosts.length, 2);
  });

  test('nombres de empresa y trozos no son título', () {
    for (final l in [
      'media s.l.',
      'edia s.',
      'Distribuciones Ejemplo S.A.',
      'Ejemplo Films S.L.U.',
      'KeT. O8O',
      'KeT 080',
    ]) {
      expect(esLineaDeCreditos(l), isTrue, reason: l);
    }
    for (final l in ['El laberinto del fauno', 'Mar adentro', 'Los otros', 'Alien 3', 'Blade Runner 2049']) {
      expect(esLineaDeCreditos(l), isFalse, reason: l);
    }
  });

  test('Discogs con una clave que no vale (401): se avisa y no se da por «no está»', () async {
    peticionProducto = (uri, cab) async => uri.host == 'api.upcitemdb.com'
        ? (codigo: 200, cuerpo: jsonEncode({'code': 'OK', 'items': []}))
        : (codigo: 401, cuerpo: '{"message":"Invalid consumer token."}');
    expect(await buscarProductoPorCodigo('8436027571421', tokenDiscogs: 'mala'), isNull);
    expect(discogsRechazaClave, isTrue);
    expect(productoSinComprobar('8436027571421'), isTrue);
  });
}
