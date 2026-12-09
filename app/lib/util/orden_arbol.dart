// TotalTeca 2026 – orden de grupos y unidades en el árbol (alfabético, manual, tamaño, fecha o tipo).
import '../nucleo/modelos.dart';

enum OrdenArbol {
  nombre('Por nombre (A-Z)'),
  manual('Manual (arrastrando)'),
  tamano('Por tamaño (mayor primero)'),
  fecha('Por fecha (más reciente primero)'),
  tipo('Por tipo de soporte');

  const OrdenArbol(this.texto);
  final String texto;
}

int _nombre(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());

/// Lo que tiene orden manual va primero, en ese orden; lo demás, detrás por nombre.
int _manual(int oa, int ob) {
  if (oa > 0 && ob > 0) return oa.compareTo(ob);
  if (oa > 0) return -1;
  if (ob > 0) return 1;
  return 0;
}

String _fechaUnidad(Unidad u) => u.modificada.isNotEmpty ? u.modificada : u.catalogada;
String _fechaGrupo(Grupo g) => g.modificado.isNotEmpty ? g.modificado : g.creado;

void ordenarUnidades(List<Unidad> l, OrdenArbol o) {
  l.sort((a, b) {
    final c = switch (o) {
      OrdenArbol.nombre => 0,
      OrdenArbol.manual => _manual(a.orden, b.orden),
      OrdenArbol.tamano => b.usado.compareTo(a.usado),
      OrdenArbol.fecha => _fechaUnidad(b).compareTo(_fechaUnidad(a)),
      OrdenArbol.tipo => a.tipoSoporte.compareTo(b.tipoSoporte),
    };
    return c != 0 ? c : _nombre(a.nombre, b.nombre);
  });
}

/// [bytes] da el tamaño de un grupo (con sus subgrupos) para ordenar por tamaño.
void ordenarGrupos(List<Grupo> l, OrdenArbol o, int Function(Grupo) bytes) {
  final tam = o == OrdenArbol.tamano ? {for (final g in l) g.id: bytes(g)} : const <int, int>{};
  l.sort((a, b) {
    final c = switch (o) {
      OrdenArbol.manual => _manual(a.orden, b.orden),
      OrdenArbol.tamano => tam[b.id]!.compareTo(tam[a.id]!),
      OrdenArbol.fecha => _fechaGrupo(b).compareTo(_fechaGrupo(a)),
      _ => 0,
    };
    return c != 0 ? c : _nombre(a.nombre, b.nombre);
  });
}
