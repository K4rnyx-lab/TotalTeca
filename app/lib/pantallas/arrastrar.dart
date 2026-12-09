// TotalTeca 2026 – arrastrar en el árbol: mover grupos y unidades a otro grupo, copiar o mover
// unidades y carpetas a otro catálogo abierto, y ordenar a mano (con el orden «Manual»).
// Mover o copiar pide confirmación DESPUÉS de soltar (decisión del usuario); ordenar, no.
import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import '../util/formato.dart';
import '../util/orden_arbol.dart';
import 'acciones.dart';

/// Lo que se arrastra: un grupo, una unidad o una carpeta de un catálogo abierto.
class Arrastre {
  const Arrastre(this.sesion, this.nodo, this.enGrupo, this.texto);
  final SesionCatalogo sesion;
  final Nodo nodo;

  /// Grupo en el que se ve la fila (padre del grupo, o grupo de la unidad); null = primer nivel / sin grupo.
  final int? enGrupo;
  final String texto;
}

/// Dónde se suelta respecto a la fila de destino.
enum Zona { antes, dentro, despues }

/// Lo que haría soltar [o] en la fila [destino] (de [s], dentro de [enGrupo]) en la zona [z]
/// según la posición del ratón; null si ahí no se puede soltar.
Zona? zonaPermitida(Arrastre o, SesionCatalogo s, Nodo destino, int? enGrupo, Zona z) {
  final mismo = identical(o.sesion, s);
  final manual = SesionCatalogo.orden == OrdenArbol.manual;
  final origen = o.nodo;
  // Catálogos: solo se suben o bajan, soltándolos encima o debajo de otro catálogo.
  if (origen is NodoRaiz) {
    if (destino is! NodoRaiz || mismo) return null;
    return z == Zona.despues ? Zona.despues : Zona.antes;
  }
  if (mismo && origen.clave == destino.clave) return null;
  switch (destino) {
    case NodoRaiz():
      if (origen is NodoGrupo) return mismo && o.enGrupo != null ? Zona.dentro : null;
      if (origen is NodoUnidad) return mismo && o.enGrupo == null ? null : Zona.dentro;
      if (origen is NodoCarpeta) return Zona.dentro;
      return null;
    case NodoSinGrupo():
      if (origen is NodoUnidad && mismo && o.enGrupo != null) return Zona.dentro;
      return null;
    case NodoGrupo(:final id):
      if (origen is NodoGrupo) {
        if (!mismo) return null;
        // Ordenar entre grupos del mismo nivel (con el orden manual), por el borde de la fila.
        if (manual && z != Zona.dentro && o.enGrupo == enGrupo) return z;
        if (o.enGrupo == id || _dentroDe(s, id, origen.id)) return null;
        return Zona.dentro;
      }
      if (origen is NodoUnidad) return mismo && o.enGrupo == id ? null : Zona.dentro;
      if (origen is NodoCarpeta) return Zona.dentro;
      return null;
    case NodoUnidad():
      // Solo para ordenar unidades del mismo grupo (con el orden manual).
      if (origen is NodoUnidad && mismo && manual && o.enGrupo == enGrupo) {
        return z == Zona.antes ? Zona.antes : Zona.despues;
      }
      return null;
    default:
      return null;
  }
}

/// ¿El grupo [id] está dentro de [grupo] (o es él)?
bool _dentroDe(SesionCatalogo s, int id, int grupo) {
  int? g = id;
  while (g != null) {
    if (g == grupo) return true;
    g = s.grupo(g)?.padre;
  }
  return false;
}

String _nombreDestino(SesionCatalogo s, Nodo d) => switch (d) {
  NodoGrupo(:final id) => 'el grupo «${s.grupo(id)?.nombre ?? ''}»',
  NodoSinGrupo() => '«Sin grupo»',
  _ => 'el primer nivel de «${s.catalogo?.nombre ?? 'catálogo'}»',
};

int? _grupoDestino(Nodo d) => d is NodoGrupo ? d.id : null;

/// Suelta [o] en [destino]. Ordenar se hace sin preguntar; mover o copiar, tras confirmarlo.
Future<void> soltar(
  BuildContext context,
  EstadoApp e,
  Arrastre o,
  SesionCatalogo s,
  Nodo destino,
  int? enGrupo,
  Zona z,
) async {
  if (e.tarea != null) return;
  final mismo = identical(o.sesion, s);
  final c = o.sesion.catalogo;
  if (c == null) return;
  try {
    if (o.nodo is NodoRaiz) {
      e.moverSesion(o.sesion, s, antes: z == Zona.antes);
      return;
    }
    if (z != Zona.dentro) {
      _ordenar(o, s, destino, enGrupo, z);
      e.recargarSesion(s, conservarCarpeta: true);
      return;
    }
    final donde = _nombreDestino(s, destino);
    final origen = o.nodo;
    if (mismo && origen is NodoGrupo) {
      if (!await confirmar(context, 'Mover grupo', '¿Mover el grupo «${o.texto}» a $donde?', si: 'Mover')) return;
      c.moverGrupo(origen.id, _grupoDestino(destino));
    } else if (mismo && origen is NodoUnidad) {
      final otros = (o.sesion.grupos.where((g) => g.unidadesDirectas.contains(origen.id)).length > 1)
          ? '\n\nEstá en varios grupos: quedará solo en este.'
          : '';
      if (!await confirmar(context, 'Mover unidad', '¿Mover «${o.texto}» a $donde?$otros', si: 'Mover')) return;
      c.moverUnidad(origen.id, _grupoDestino(destino));
    } else {
      // Unidad a otro catálogo, o carpeta (a este u otro catálogo: pasa a ser una unidad nueva).
      if (!context.mounted) return;
      await _copiarOMover(context, e, o, s, destino);
      return;
    }
    e.recargarSesion(o.sesion, conservarCarpeta: true);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('«${o.texto}» está ahora en $donde (sin guardar todavía).')));
    }
  } catch (err) {
    if (context.mounted) await mostrarError(context, err);
  }
}

void _ordenar(Arrastre o, SesionCatalogo s, Nodo destino, int? enGrupo, Zona z) {
  final c = s.catalogo!;
  final grupos = o.nodo is NodoGrupo;
  final ids = grupos
      ? [for (final g in s.gruposHijos(enGrupo)) g.id]
      : [for (final u in (enGrupo == null ? s.unidadesSinGrupo() : s.unidadesDeGrupo(enGrupo))) u.id];
  final mio = switch (o.nodo) {
    NodoGrupo(:final id) => id,
    NodoUnidad(:final id) => id,
    _ => -1,
  };
  final suyo = switch (destino) {
    NodoGrupo(:final id) => id,
    NodoUnidad(:final id) => id,
    _ => -1,
  };
  ids.remove(mio);
  final i = ids.indexOf(suyo);
  if (i < 0) return;
  ids.insert(z == Zona.antes ? i : i + 1, mio);
  c.ordenar(grupos: grupos, ids: ids);
}

Future<void> _copiarOMover(BuildContext context, EstadoApp e, Arrastre o, SesionCatalogo s, Nodo destino) async {
  final c = o.sesion.catalogo!;
  final dc = s.catalogo!;
  final origen = o.nodo;
  final carpeta = origen is NodoCarpeta ? origen.carpeta : null;
  final unidad = origen is NodoUnidad ? origen.id : carpeta!.unidad;
  final mismo = identical(o.sesion, s);
  final que = carpeta == null ? '«${o.texto}»' : 'la carpeta «${o.texto}»';
  final donde = mismo ? _nombreDestino(s, destino) : '${_nombreDestino(s, destino)} del catálogo «${dc.nombre}»';
  final r = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      title: Text(mismo ? 'Copiar como unidad nueva' : 'Copiar o mover a otro catálogo'),
      content: Text(
        '¿Qué quieres hacer con $que en $donde?'
        '${carpeta == null ? '' : '\n\nLa carpeta, con todo su contenido, pasa a ser una unidad nueva.'}'
        '\n\nLos archivos de tus discos no se tocan.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
        if (!mismo || carpeta != null)
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Mover (quitar de aquí)')),
        FilledButton(onPressed: () => Navigator.pop(d, false), child: const Text('Copiar')),
      ],
    ),
  );
  if (r == null || !context.mounted) return;
  final mover = r;
  final nueva = await e.enTarea(
    '${mover ? 'Moviendo' : 'Copiando'} $que…',
    () => c.copiarA(dc, unidad, carpeta: carpeta?.id, grupo: _grupoDestino(destino), nombre: o.texto),
  );
  if (mover) {
    await e.enTarea('Quitando $que…', () => carpeta == null ? c.eliminarUnidad(unidad) : c.eliminarEntrada(carpeta.id));
  }
  e.recargarSesion(o.sesion, conservarCarpeta: true);
  if (!mismo) e.recargarSesion(s);
  if (!context.mounted) return;
  final u = s.unidad(nueva);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          'Hecho: ${u == null ? que : '«${u.nombre}» con ${cuenta(u.archivos, 'archivo', 'archivos')}'} '
          'en $donde (sin guardar todavía).',
        ),
      ),
    );
}
