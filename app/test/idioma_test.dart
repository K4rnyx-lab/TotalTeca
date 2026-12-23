// Idioma: cada texto de tr('…') tiene su traducción al inglés, con los mismos huecos {…}; fechas y números.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:totalteca/idioma/en.dart';
import 'package:totalteca/idioma/idioma.dart';
import 'package:totalteca/util/formato.dart';

import '../tool/textos_idioma.dart';

void main() {
  tearDown(() => idiomaActual = Idioma.es);

  test('Todo tr(…) del programa tiene traducción al inglés, con los mismos huecos', () {
    final textos = textosDelPrograma();
    expect(textos, isNotEmpty);
    final errores = <String>[];
    for (final t in textos) {
      if (t.error != null) {
        errores.add('${t.archivo}:${t.linea}: ${t.error}');
        continue;
      }
      final en = textosIngles[t.clave];
      if (en == null) {
        errores.add('${t.archivo}:${t.linea}: sin traducir: «${t.clave}»');
      } else if (!setEquals(huecos(en), huecos(t.clave))) {
        errores.add('${t.archivo}:${t.linea}: huecos distintos: «${t.clave}» → «$en»');
      }
    }
    expect(errores, isEmpty, reason: errores.take(40).join('\n'));
  });

  test('tr: castellano tal cual, inglés de la tabla y huecos', () {
    expect(tr('Idioma'), 'Idioma');
    expect(tr('Se han reparado {n} nombres', {'n': 3}), 'Se han reparado 3 nombres');
    idiomaActual = Idioma.en;
    expect(tr('Idioma'), 'Language');
  });

  test('Fechas y números según el idioma', () {
    final d = DateTime(2026, 12, 19, 18, 5);
    expect(fechaHora(d), '19/12/2026 18:05');
    expect(miles(1234567), '1.234.567');
    expect(tamanoLegible(1234567), '1,23 MB');
    idiomaActual = Idioma.en;
    expect(fechaHora(d), '12/19/2026 6:05 PM');
    expect(fechaHora(DateTime(2026, 1, 2, 0, 7)), '01/02/2026 12:07 AM');
    expect(miles(1234567), '1,234,567');
    expect(tamanoLegible(1234567), '1.23 MB');
  });

  test('los pasos de deshacer guardados en un idioma se ven en el otro', () {
    idiomaActual = Idioma.en;
    expect(enIdiomaActual('Prestar una unidad'), 'Lend a drive');
    expect(enIdiomaActual('Lend a drive'), 'Lend a drive');
    expect(enIdiomaActual('Texto que no está en la tabla'), 'Texto que no está en la tabla');
    idiomaActual = Idioma.es;
    expect(enIdiomaActual('Lend a drive'), 'Prestar una unidad');
    expect(enIdiomaActual('Prestar una unidad'), 'Prestar una unidad');
    // Con datos: la plantilla del otro idioma (A55, APK 15).
    idiomaActual = Idioma.en;
    // El paso se hizo con el programa en castellano.
    idiomaActual = Idioma.es;
    final es = tr('Cambiar el nombre a «{nombre}»', {'nombre': 'UNIDAD2P'});
    idiomaActual = Idioma.en;
    final en = enIdiomaActual(es);
    expect(en, tr('Cambiar el nombre a «{nombre}»', {'nombre': 'UNIDAD2P'}));
    expect(en, isNot(contains('Cambiar')));
    idiomaActual = Idioma.es;
    expect(enIdiomaActual(en), 'Cambiar el nombre a «UNIDAD2P»');
  });
}
