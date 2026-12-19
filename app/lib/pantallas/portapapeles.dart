// TotalTeca 2026 – copiar, cortar y pegar en el árbol (Ctrl+C, Ctrl+X, Ctrl+V), como en el
// Explorador: se copia o corta un grupo, una unidad o una carpeta y se pega en el catálogo, en un
// grupo o en «Sin grupo» (de este u otro catálogo abierto). Pegar siempre pregunta antes, igual que
// al arrastrar; los archivos de los discos nunca se tocan.
import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import 'acciones.dart';
import 'arrastrar.dart';
import 'destino.dart';
import 'juntar.dart' show unidadConNombre;
import '../nucleo/modelos.dart' show Unidad;
import '../idioma/idioma.dart';

/// Lo copiado o cortado (hasta que se pegue lo cortado, o se copie o corte otra cosa).
class Portapapeles {
  const Portapapeles(this.que, {required this.cortar});
  final Arrastre que;
  final bool cortar;
}

Portapapeles? portapapeles;

void _aviso(BuildContext context, String texto) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));
}

/// Lo elegido ahora: [nodo] (desde un menú) o la carpeta marcada en la lista o, si no, lo elegido
/// en el árbol.
Arrastre? _elegido(EstadoApp e, [Nodo? nodo]) {
  // Sin nada elegido en el árbol (Esc), no se copia lo que estaba elegido antes y ya no se ve.
  if (nodo == null && e.sinSeleccion) return null;
  final s = e.sesion;
  final marcada = e.entradaMarcada;
  final Nodo n = nodo ?? (marcada != null && marcada.esCarpeta ? NodoCarpeta(marcada) : e.seleccion);
  switch (n) {
    case NodoGrupo(:final id):
      final g = s.grupo(id);
      return g == null ? null : Arrastre(s, n, g.padre, g.nombre);
    case NodoUnidad(:final id):
      final u = s.unidad(id);
      if (u == null) return null;
      final en = s.grupos.where((g) => g.unidadesDirectas.contains(id)).firstOrNull?.id;
      return Arrastre(s, n, en, u.nombre);
    case NodoCarpeta(:final carpeta):
      return Arrastre(s, n, null, carpeta.nombre);
    default:
      return null;
  }
}

/// Ctrl+C (o, con [cortar], Ctrl+X): recuerda lo elegido para pegarlo después.
Future<void> copiarElegido(BuildContext context, EstadoApp e, {bool cortar = false, Nodo? nodo}) async {
  final a = _elegido(e, nodo);
  if (a == null) {
    final marcada = e.entradaMarcada;
    _aviso(
      context,
      marcada != null && !marcada.esCarpeta
          ? cortar
                ? tr('Los archivos sueltos no se pueden cortar: elige su carpeta, su unidad o un grupo.')
                : tr('Los archivos sueltos no se pueden copiar: elige su carpeta, su unidad o un grupo.')
          : tr('Elige primero un grupo, una unidad o una carpeta.'),
    );
    return;
  }
  portapapeles = Portapapeles(a, cortar: cortar);
  e.avisar();
  final que = a.nodo is NodoGrupo
      ? tr('el grupo «{texto}»', {'texto': a.texto})
      : a.nodo is NodoCarpeta
      ? tr('la carpeta «{texto}»', {'texto': a.texto})
      : comillas(a.texto);
  _aviso(
    context,
    tr(
      '{x}: {que}. Elige el catálogo, un grupo o «Sin grupo» (también de otro '
      'catálogo abierto) y pulsa Ctrl+V para pegarlo.',
      {'x': cortar ? tr('Cortado') : tr('Copiado'), 'que': que},
    ),
  );
}

/// Dónde se pega: el catálogo, un grupo o «Sin grupo»; con una unidad o carpeta elegida, el grupo en
/// el que está esa unidad.
Nodo _destino(EstadoApp e, [Nodo? en]) {
  final s = e.sesion;
  final n = en ?? e.seleccion;
  int? grupoDeUnidad(int u) => s.grupos.where((g) => g.unidadesDirectas.contains(u)).firstOrNull?.id;
  return switch (n) {
    NodoUnidad(:final id) => grupoDeUnidad(id) == null ? const NodoSinGrupo() : NodoGrupo(grupoDeUnidad(id)!),
    NodoCarpeta(:final carpeta) =>
      grupoDeUnidad(carpeta.unidad) == null ? const NodoSinGrupo() : NodoGrupo(grupoDeUnidad(carpeta.unidad)!),
    _ => n,
  };
}

/// Ctrl+V: pega lo copiado o cortado donde esté lo elegido, tras preguntar.
Future<void> pegar(BuildContext context, EstadoApp e, {Nodo? en}) async {
  // Con el árbol sin nada elegido (tras pulsar Esc), primero hay que elegir dónde pegar.
  if (en == null && e.sinSeleccion) {
    _aviso(context, tr('Elige primero en el árbol dónde pegar: un grupo, una unidad o una carpeta.'));
    return;
  }
  final pp = portapapeles;
  if (pp == null) {
    _aviso(
      context,
      tr('No hay nada copiado ni cortado: elige un grupo, una unidad o una carpeta y pulsa Ctrl+C o Ctrl+X.'),
    );
    return;
  }
  final o = pp.que;
  // Si el catálogo de lo copiado se cerró, ya no se puede pegar.
  if (!e.sesiones.any((s) => identical(s, o.sesion)) || o.sesion.catalogo == null) {
    portapapeles = null;
    _aviso(context, tr('El catálogo de lo copiado ya no está abierto.'));
    return;
  }
  final s = e.sesion;
  final destino = _destino(e, en);
  final mismo = identical(o.sesion, s);
  if (!pp.cortar && mismo && (o.nodo is NodoUnidad || o.nodo is NodoGrupo)) {
    await _duplicar(context, e, o, destino);
    return;
  }
  if (zonaPermitida(o, s, destino, null, Zona.dentro) == null) {
    _aviso(
      context,
      mismo && o.nodo is NodoUnidad && grupoDestino(destino) == o.enGrupo
          ? tr('«{texto}» ya está en {x}.', {'texto': o.texto, 'x': nombreDestino(s, destino)})
          : tr('No se puede pegar en {x}: elige el catálogo, un grupo o «Sin grupo».', {
              'x': nombreDestino(s, destino),
            }),
    );
    return;
  }
  await soltar(context, e, o, s, destino, null, Zona.dentro, cortado: pp.cortar);
  // Lo cortado se pega una sola vez (como en el Explorador).
  if (pp.cortar) {
    portapapeles = null;
    e.avisar();
  }
}

/// Copiar y pegar una unidad o un grupo en el mismo catálogo: hace una copia (con «Nombre (2)» si
/// el nombre ya está en el destino).
Future<void> _duplicar(BuildContext context, EstadoApp e, Arrastre o, Nodo destino) async {
  final c = o.sesion.catalogo!;
  final donde = nombreDestino(o.sesion, destino);
  final grupo = grupoDestino(destino);
  final esGrupo = o.nodo is NodoGrupo;
  final que = esGrupo ? tr('el grupo «{texto}»', {'texto': o.texto}) : comillas(o.texto);
  if (destino is NodoSinGrupo && esGrupo) {
    _aviso(context, tr('Un grupo no puede ir en «Sin grupo»: elige el catálogo u otro grupo.'));
    return;
  }
  // Una unidad con el mismo nombre ya en el destino (p. ej. al pegar dos veces): se ofrece juntarla con
  // la existente o hacer la copia con otro nombre.
  Unidad? juntarCon;
  var nombreCopia = esGrupo ? '' : o.texto;
  if (!esGrupo && unidadConNombre(c, grupo, o.texto) != null) {
    final r = await nombreSinChoque(context, c, grupo, o.texto, donde, juntar: true, salvo: (o.nodo as NodoUnidad).id);
    if (r == null || !context.mounted) return;
    juntarCon = r.juntarCon;
    nombreCopia = r.nombre;
  } else if (!await confirmar(
    context,
    tr('Pegar una copia'),
    tr('¿Copiar {que} en {donde}?\n\nSe crea una copia en el catálogo; los archivos de tus discos no se tocan.', {
      'que': que,
      'donde': donde,
    }),
    si: tr('Copiar'),
  )) {
    return;
  }
  if (!context.mounted) return;
  if (juntarCon != null) {
    final id = (o.nodo as NodoUnidad).id;
    final en = juntarCon;
    try {
      await e.enTarea(
        tr('Juntando {que} con la existente…', {'que': que}),
        () => c.agrupar(
          tr('Juntar {que} con «{nombre}»', {'que': que, 'nombre': en.nombre}),
          () => c.juntarEn(c, id, en: en.id),
        ),
      );
    } catch (err) {
      if (context.mounted) await mostrarError(context, err);
      return;
    }
    e.recargarSesion(o.sesion, conservarCarpeta: true);
    if (context.mounted) {
      _aviso(
        context,
        tr('Hecho: {que} juntada con «{nombre}» en {donde} (sin guardar todavía).', {
          'que': que,
          'nombre': en.nombre,
          'donde': donde,
        }),
      );
    }
    return;
  }
  try {
    if (esGrupo) {
      final g = o.sesion.grupo((o.nodo as NodoGrupo).id);
      if (g == null) return;
      var nombre = g.nombre;
      for (var n = 2; grupoConNombre(c, grupo, nombre) != null; n++) {
        nombre = '${g.nombre} ($n)';
      }
      await e.enTarea(
        tr('Copiando {que}…', {'que': que}),
        () => copiarArbolDeGrupo(o.sesion, g, c, grupo, nombre: nombre),
      );
    } else {
      final nombre = nombreCopia;
      final id = (o.nodo as NodoUnidad).id;
      await e.enTarea(
        tr('Copiando {que}…', {'que': que}),
        () => c.agrupar(tr('Copiar {que}', {'que': que}), () => c.copiarA(c, id, grupo: grupo, nombre: nombre)),
      );
    }
  } catch (err) {
    if (context.mounted) await mostrarError(context, err);
    return;
  }
  e.recargarSesion(o.sesion, conservarCarpeta: true);
  if (context.mounted) {
    _aviso(context, tr('Hecho: copia de {que} en {donde} (sin guardar todavía).', {'que': que, 'donde': donde}));
  }
}
