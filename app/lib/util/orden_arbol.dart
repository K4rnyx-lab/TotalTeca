// TotalTeca 2026 – orden de grupos y unidades en el árbol (alfabético, manual, tamaño, fecha o tipo).
import '../nucleo/modelos.dart';
import 'formato.dart';
import '../idioma/idioma.dart';

enum OrdenArbol {
  nombre(/*tr*/ 'Por nombre (A-Z)'),
  manual(/*tr*/ 'Manual (arrastrando)'),
  tamano(/*tr*/ 'Por tamaño (mayor primero)'),
  fecha(/*tr*/ 'Por fecha (más reciente primero)'),
  tipo(/*tr*/ 'Por tipo de soporte');

  const OrdenArbol(this._texto);
  final String _texto;

  String get texto => tr(_texto);
}

int _nombre(String a, String b) => compararNombres(a, b);

/// Lo que tiene orden manual va primero, en ese orden; lo demás, detrás por nombre.
int _manual(int oa, int ob) {
  if (oa > 0 && ob > 0) return oa.compareTo(ob);
  if (oa > 0) return -1;
  if (ob > 0) return 1;
  return 0;
}

String fechaUnidad(Unidad u) => u.modificada.isNotEmpty ? u.modificada : u.catalogada;
String fechaGrupo(Grupo g) => g.modificado.isNotEmpty ? g.modificado : g.creado;

/// [inverso]: al revés del orden normal (Z-A, menor primero, más antigua primero…); no cambia el manual.
void ordenarUnidades(List<Unidad> l, OrdenArbol o, {bool inverso = false}) {
  final signo = inverso && o != OrdenArbol.manual ? -1 : 1;
  l.sort((a, b) {
    final c = switch (o) {
      OrdenArbol.nombre => 0,
      OrdenArbol.manual => _manual(a.orden, b.orden),
      OrdenArbol.tamano => b.usado.compareTo(a.usado),
      OrdenArbol.fecha => fechaUnidad(b).compareTo(fechaUnidad(a)),
      OrdenArbol.tipo => a.tipoSoporte.compareTo(b.tipoSoporte),
    };
    return signo * (c != 0 ? c : _nombre(a.nombre, b.nombre));
  });
}

/// [bytes] da el tamaño de un grupo (con sus subgrupos) para ordenar por tamaño.
void ordenarGrupos(List<Grupo> l, OrdenArbol o, int Function(Grupo) bytes, {bool inverso = false}) {
  final signo = inverso && o != OrdenArbol.manual ? -1 : 1;
  final tam = o == OrdenArbol.tamano ? {for (final g in l) g.id: bytes(g)} : const <int, int>{};
  l.sort((a, b) {
    final c = switch (o) {
      OrdenArbol.manual => _manual(a.orden, b.orden),
      OrdenArbol.tamano => tam[b.id]!.compareTo(tam[a.id]!),
      OrdenArbol.fecha => fechaGrupo(b).compareTo(fechaGrupo(a)),
      _ => 0,
    };
    return signo * (c != 0 ? c : _nombre(a.nombre, b.nombre));
  });
}
