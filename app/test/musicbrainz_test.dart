import 'package:flutter_test/flutter_test.dart';
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/util/musicbrainz.dart';

void main() {
  test('lee las ediciones de la respuesta de MusicBrainz y elige el disco correcto', () {
    final j = <String, dynamic>{
      'releases': [
        {
          'id': 'r1',
          'title': 'Álbum',
          'date': '1999-05-01',
          'barcode': '123456',
          'country': 'ES',
          'artist-credit': [
            {'name': 'Ana', 'joinphrase': ' & '},
            {'name': 'Luis'},
          ],
          'genres': [
            {'name': 'pop', 'count': 1},
            {'name': 'rock', 'count': 5},
          ],
          'media': [
            {
              'position': 1,
              'discs': [
                {'id': 'otro'},
              ],
              'tracks': [],
            },
            {
              'position': 2,
              'discs': [
                {'id': 'ID'},
              ],
              'tracks': [
                {'position': 1, 'title': 'Uno', 'length': 1000},
                {
                  'position': 2,
                  'title': 'Dos',
                  'artist-credit': [
                    {'name': 'Invitado'},
                  ],
                },
              ],
            },
          ],
        },
      ],
    };
    final d = discosDesdeJson(j, 'ID').single;
    expect(d.nombre, 'Ana & Luis - Álbum');
    expect(d.anio, '1999');
    expect(d.genero, 'Rock');
    expect(d.disco, 2);
    expect(d.discos, 2);
    expect(d.pistas.map((p) => p.titulo), ['Uno', 'Dos']);
    expect(d.pistas[0].artista, 'Ana & Luis');
    expect(d.pistas[1].artista, 'Invitado');
    expect(d.descripcion, contains('disco 2 de 2'));
  });

  test('Multimedia.con mezcla sin perder lo que ya había', () {
    final m = Multimedia.desdeTexto('hz=44100\nch=2').con({'ti': 'Uno\nlinea', 'ar': '', 'mb': 'r1'});
    final t = Multimedia.desdeTexto(m.aTexto());
    expect(t.frecuencia, 44100);
    expect(t.canales, 2);
    expect(t.titulo, 'Uno linea');
    expect(t.artista, '');
    expect(t.idMusicBrainz, 'r1');
  });
}
