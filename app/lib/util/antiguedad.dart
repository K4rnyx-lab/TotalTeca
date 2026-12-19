// TotalTeca 2026 – aviso de unidades que llevan mucho tiempo sin actualizar.
import '../nucleo/modelos.dart';
import '../idioma/idioma.dart';

/// Opciones del menú de ajustes: meses sin actualizar a partir de los que se avisa (0 = nunca).
final _opcionesSinActualizarPorIdioma = PorIdioma<List<(int, String)>>(
  () => [(0, tr('Nunca avisar')), (1, tr('1 mes')), (3, tr('3 meses')), (6, tr('6 meses')), (12, tr('1 año'))],
);
List<(int, String)> get opcionesSinActualizar => _opcionesSinActualizarPorIdioma.valor;

/// Última vez que se leyó la unidad: su última actualización o, si no la tiene, cuándo se
/// añadió. Null si no consta (algunas unidades importadas de CD Bank).
DateTime? ultimaLectura(Unidad u) {
  for (final t in [u.modificada, u.catalogada]) {
    final d = DateTime.tryParse(t.trim());
    if (d != null) return d.isUtc ? d.toLocal() : d;
  }
  return null;
}

/// Meses enteros de calendario entre [desde] y [hasta] (0 si [hasta] es anterior).
int mesesEntre(DateTime desde, DateTime hasta) {
  var m = (hasta.year - desde.year) * 12 + hasta.month - desde.month;
  if (hasta.day < desde.day) m--;
  return m < 0 ? 0 : m;
}

/// «hace 5 días», «hace 1 mes», «hace 7 meses», «hace 1 año», «hace 2 años y 3 meses».
String haceTiempo(DateTime desde, DateTime ahora) {
  final meses = mesesEntre(desde, ahora);
  if (meses == 0) {
    final dias = ahora.difference(desde).inDays;
    if (dias <= 0) return tr('hoy');
    return dias == 1 ? tr('hace 1 día') : tr('hace {dias} días', {'dias': dias});
  }
  if (meses < 12) return meses == 1 ? tr('hace 1 mes') : tr('hace {meses} meses', {'meses': meses});
  final anos = meses ~/ 12, resto = meses % 12;
  final a = anos == 1 ? tr('1 año') : tr('{anos} años', {'anos': anos});
  if (resto == 0) return tr('hace {a}', {'a': a});
  return tr('hace {a} y {x}', {
    'a': a,
    'x': resto == 1 ? tr('1 mes') : tr('{meses} meses', {'meses': resto}),
  });
}

/// Texto del aviso si la unidad lleva [meses] o más sin actualizar («Sin actualizar desde hace
/// 7 meses»), o null si no toca avisar. Con [meses] = 0 nunca se avisa. Si no consta cuándo se
/// leyó, solo se avisa con [avisarSinFecha] («No consta cuándo se leyó»).
String? avisoSinActualizarUnidad(Unidad u, {required int meses, bool avisarSinFecha = false, DateTime? ahora}) {
  if (meses <= 0) return null;
  final d = ultimaLectura(u);
  if (d == null) return avisarSinFecha ? tr('No consta cuándo se leyó') : null;
  final hoy = ahora ?? DateTime.now();
  if (mesesEntre(d, hoy) < meses) return null;
  return tr('Sin actualizar desde {x}', {'x': haceTiempo(d, hoy)});
}
