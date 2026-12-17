// Búsqueda a mano en MusicBrainz con el año pegado al artista o al álbum: se quita (MusicBrainz no lo encuentra).
import 'package:flutter_test/flutter_test.dart';
import 'package:totalteca/util/musicbrainz.dart';

void main() {
  test('sin el año delante o detrás', () {
    expect(sinAnio('(1975) - Queen'), 'Queen');
    expect(sinAnio('[1975] Queen'), 'Queen');
    expect(sinAnio('1975 - Queen'), 'Queen');
    expect(sinAnio('A Night at the Opera (1975)'), 'A Night at the Opera');
    expect(sinAnio('A Night at the Opera - 1975'), 'A Night at the Opera');
    // Lo que es el propio nombre se queda.
    expect(sinAnio('1999'), '1999');
    expect(sinAnio('The 1975'), 'The 1975');
    expect(sinAnio('Queen'), 'Queen');
    expect(
      consultaArtistaAlbum('(1975) - Queen', 'A Night at the Opera'),
      consultaArtistaAlbum('Queen', 'A Night at the Opera'),
    );
  });
}
