// TotalTeca 2026 – idioma del programa (castellano o inglés de Estados Unidos).
//
// Cada texto se escribe en castellano dentro de [tr], y su traducción está en la tabla [textosIngles]
// (lib/idioma/en.dart), con el texto en castellano como clave. Los datos que cambian van entre llaves:
// tr('Se han reparado {n} nombres', {'n': miles(n)}).
//
// Decisiones del usuario (19/12/2026): inglés de Estados Unidos; fechas y números según el idioma (en inglés
// 12/19/2026 y 1,234.5 MB); las carpetas que crea el programa no cambian de nombre; en el primer arranque sale
// marcado el idioma de Windows.
import 'dart:io';

import 'en.dart';

/// Idiomas del programa.
enum Idioma {
  es('Castellano', 'es', 'ES'),
  en('English', 'en', 'US');

  const Idioma(this.nombre, this.codigo, this.pais);

  /// Nombre en su propio idioma (así sale en los menús, sea cual sea el idioma elegido).
  final String nombre;
  final String codigo, pais;
}

Idioma _actual = Idioma.es;

/// Idioma en uso.
Idioma get idiomaActual => _actual;

/// Cambia el idioma de los textos (la ventana se redibuja aparte: ver EstadoApp.cambiarIdioma).
set idiomaActual(Idioma i) => _actual = i;

/// Un texto ya traducido (p. ej. el nombre de un paso de deshacer, que se guarda en el idioma de cuando se hizo)
/// puesto en el idioma actual, si es uno de la tabla sin datos; si no, tal cual.
String enIdiomaActual(String texto) {
  if (texto.isEmpty) return texto;
  // Con datos («Cambiar el nombre a «UNIDAD2P»»): [tr] apuntó con qué plantilla y datos se hizo, y se rehace en el
  // idioma actual (A55, APK 15: «Redone: "Cambiar el nombre a «UNIDAD2P»"»).
  if (_hechos[texto] case (final es, final datos)) return tr(es, datos);
  if (_actual == Idioma.en) return textosIngles[texto] ?? texto;
  for (final e in textosIngles.entries) {
    if (e.value == texto) return e.key;
  }
  return texto;
}

/// Textos con datos hechos por [tr] → (plantilla en castellano, datos), para [enIdiomaActual]. Con tope: al pasar de
/// [_topeHechos] se olvida la mitad más antigua (los pasos de deshacer son de lo último que se ha hecho).
final _hechos = <String, (String, Map<String, Object?>)>{};
const _topeHechos = 20000;

void _apuntar(String hecho, String es, Map<String, Object?> datos) {
  _hechos.remove(hecho);
  _hechos[hecho] = (es, datos);
  if (_hechos.length > _topeHechos) {
    final viejos = _hechos.keys.take(_topeHechos ~/ 2).toList();
    viejos.forEach(_hechos.remove);
  }
}

bool get enIngles => _actual == Idioma.en;

/// Textos sin traducción que se han pedido con el programa en inglés (para las pruebas).
final Set<String> textosSinTraducir = {};

/// Texto en el idioma elegido. [es] es el texto en castellano (y la clave de la traducción); los datos de
/// [datos] sustituyen a {nombre} en el texto ya traducido.
String tr(String es, [Map<String, Object?> datos = const {}]) {
  var t = es;
  if (_actual == Idioma.en) {
    final en = textosIngles[es];
    if (en == null) {
      textosSinTraducir.add(es);
    } else {
      t = en;
    }
  }
  if (datos.isEmpty) return t;
  final hecho = t.replaceAllMapped(_hueco, (m) {
    final k = m.group(1)!;
    return datos.containsKey(k) ? '${datos[k]}' : m.group(0)!;
  });
  _apuntar(hecho, es, datos);
  return hecho;
}

final _hueco = RegExp(r'\{(\w+)\}');

/// Idioma de Windows (o del sistema): el que sale marcado en el primer arranque.
Idioma idiomaDelSistema() {
  final l = Platform.localeName.toLowerCase();
  return l.startsWith('en') ? Idioma.en : Idioma.es;
}

/// Idioma elegido en el instalador («idioma=en» en idioma.ini, junto al .exe), o null si no lo hay (portable).
Idioma? idiomaDelInstalador(String carpetaPrograma) {
  try {
    final f = File('$carpetaPrograma${Platform.pathSeparator}idioma.ini');
    if (!f.existsSync()) return null;
    final m = RegExp(r'^\s*idioma\s*=\s*(\w+)', multiLine: true, caseSensitive: false).firstMatch(f.readAsStringSync());
    return Idioma.values.asNameMap()[m?.group(1)?.toLowerCase()];
  } catch (_) {
    return null;
  }
}

/// Valor que depende del idioma (listas de columnas, tipos de archivo…): se crea una vez por idioma y se
/// rehace al cambiarlo.
class PorIdioma<T> {
  PorIdioma(this._crear);
  final T Function() _crear;
  T? _valor;
  Idioma? _de;

  T get valor {
    if (_de != _actual) {
      _valor = _crear();
      _de = _actual;
    }
    return _valor as T;
  }
}

/// Un nombre entre comillas, como se escriben en cada idioma: «Fotos» / “Fotos”.
String comillas(Object? texto) => enIngles ? '“$texto”' : '«$texto»';
