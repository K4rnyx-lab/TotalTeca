// TotalTeca 2026 – arrastrar en el árbol (decisión del usuario, 14/12/2026): arrastrar sin más solo cambia
// el orden (se suelta en el borde de otra fila del mismo nivel, y el orden pasa a «Manual»); con Mayús pulsada
// al soltar se mueven grupos y unidades a otro grupo, o se copian o mueven unidades y carpetas a otro catálogo
// abierto. Mover o copiar pide confirmación DESPUÉS de soltar; ordenar, no.
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/formato.dart';
import '../util/orden_arbol.dart';
import 'acciones.dart';
import 'destino.dart';
import 'juntar.dart';
import '../idioma/idioma.dart';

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
///
/// Sin [mover] (arrastrar sin Mayús) solo se ordena: encima o debajo de otra fila del mismo nivel
/// (grupos entre grupos, unidades entre unidades del mismo grupo, catálogos entre catálogos).
Zona? zonaPermitida(Arrastre o, SesionCatalogo s, Nodo destino, int? enGrupo, Zona z, {bool mover = true}) {
  if (!mover) return _zonaOrdenar(o, s, destino, enGrupo, z);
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
      // Un grupo de otro catálogo se copia (o mueve) con sus subgrupos y unidades.
      if (origen is NodoGrupo) return !mismo || o.enGrupo != null ? Zona.dentro : null;
      if (origen is NodoUnidad) return mismo && o.enGrupo == null ? null : Zona.dentro;
      if (origen is NodoCarpeta) return Zona.dentro;
      return null;
    case NodoSinGrupo():
      if (origen is NodoUnidad && (!mismo || o.enGrupo != null)) return Zona.dentro;
      return null;
    case NodoGrupo(:final id):
      if (origen is NodoGrupo) {
        if (!mismo) return Zona.dentro;
        // Ordenar entre grupos del mismo nivel (con el orden manual), por el borde de la fila.
        if (manual && z != Zona.dentro && o.enGrupo == enGrupo) return z;
        if (o.enGrupo == id || _dentroDe(s, id, origen.id)) return null;
        return Zona.dentro;
      }
      if (origen is NodoUnidad) return mismo && o.enGrupo == id ? null : Zona.dentro;
      if (origen is NodoCarpeta) return Zona.dentro;
      return null;
    case NodoUnidad():
      // Ordenar unidades del mismo grupo (con el orden manual).
      if (origen is NodoUnidad && mismo && manual && o.enGrupo == enGrupo) {
        return z == Zona.antes ? Zona.antes : Zona.despues;
      }
      // Soltar sobre una unidad de otro grupo = soltar en su grupo (al desplegarse el grupo solo,
      // el ratón suele quedar encima de sus unidades).
      return zonaPermitida(o, s, grupoDeFila(enGrupo), null, Zona.dentro) == null ? null : Zona.dentro;
    default:
      return null;
  }
}

/// Solo ordenar: encima o debajo de otra fila del mismo nivel y del mismo catálogo (en la mitad de arriba de
/// la fila, antes; en la de abajo, después).
Zona? _zonaOrdenar(Arrastre o, SesionCatalogo s, Nodo destino, int? enGrupo, Zona z) {
  final origen = o.nodo;
  final mismo = identical(o.sesion, s);
  if (z == Zona.dentro) return null;
  if (origen is NodoRaiz) return destino is NodoRaiz && !mismo ? z : null;
  if (!mismo || origen.clave == destino.clave || o.enGrupo != enGrupo) return null;
  if (origen is NodoGrupo && destino is NodoGrupo) return z;
  if (origen is NodoUnidad && destino is NodoUnidad) return z;
  return null;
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

String nombreDestino(SesionCatalogo s, Nodo d) => switch (d) {
  NodoGrupo(:final id) => tr('el grupo «{x}»', {'x': s.grupo(id)?.nombre ?? ''}),
  NodoSinGrupo() => tr('«Sin grupo»'),
  _ => tr('el primer nivel de «{x}»', {'x': s.catalogo?.nombre ?? tr('catálogo')}),
};

int? grupoDestino(Nodo d) => d is NodoGrupo ? d.id : null;

/// Nodo del grupo en el que se ve una fila de unidad ([enGrupo]; null = «Sin grupo»).
Nodo grupoDeFila(int? enGrupo) => enGrupo == null ? const NodoSinGrupo() : NodoGrupo(enGrupo);

/// «a» delante del destino, con contracción: «al grupo «Fotos»», «a «Sin grupo»».
String alDestino(String donde) =>
    enIngles ? 'to $donde' : (donde.startsWith('el ') ? 'al ${donde.substring(3)}' : 'a $donde');

/// Suelta [o] en [destino]. Ordenar se hace sin preguntar; mover o copiar, tras confirmarlo.
/// [cortado]: viene de pegar lo cortado (Ctrl+X), que solo se mueve.
Future<void> soltar(
  BuildContext context,
  EstadoApp e,
  Arrastre o,
  SesionCatalogo s,
  Nodo destino,
  int? enGrupo,
  Zona z, {
  bool cortado = false,
}) async {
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
      // El orden que se ve queda guardado tal cual, con lo arrastrado en su sitio nuevo: pasa a «Manual».
      if (e.ajustes.ordenArbol != OrdenArbol.manual) e.cambiarOrdenArbol(OrdenArbol.manual);
      e.recargarSesion(s, conservarCarpeta: true);
      return;
    }
    // Suelto encima de una unidad: va al grupo en el que está esa unidad.
    if (destino is NodoUnidad) destino = grupoDeFila(enGrupo);
    final donde = nombreDestino(s, destino);
    final origen = o.nodo;
    if (mismo && origen is NodoGrupo) {
      final ok = await confirmar(
        context,
        tr('Mover grupo'),
        tr('¿Mover el grupo «{texto}» {donde}?', {'texto': o.texto, 'donde': alDestino(donde)}),
        si: tr('Mover'),
      );
      if (!ok) return;
      await c.agrupar(
        tr('Mover el grupo «{texto}»', {'texto': o.texto}),
        () => c.moverGrupo(origen.id, grupoDestino(destino)),
      );
    } else if (mismo && origen is NodoUnidad) {
      // Mover / Copiar / Cancelar, preguntado después de soltar.
      final otros = (o.sesion.grupos.where((g) => g.unidadesDirectas.contains(origen.id)).length > 1)
          ? tr('\n\nEstá en varios grupos: al moverla quedará solo en este.')
          : '';
      // Lo cortado (Ctrl+X) solo se mueve.
      // Con if/else y no con «? :»: el análisis de Flutter 3.32 (Android 5) ve mal dos await en una expresión.
      final bool? mover;
      if (cortado) {
        mover =
            await confirmar(
              context,
              tr('Mover unidad'),
              tr('¿Mover «{texto}» {donde}?{otros}', {'texto': o.texto, 'donde': alDestino(donde), 'otros': otros}),
              si: tr('Mover'),
            )
            ? true
            : null;
      } else {
        mover = await mostrarDialogo<bool>(
          context: context,
          builder: (d) => AlertDialog(
            scrollable: true,
            title: Text(tr('Mover o copiar unidad')),
            content: Text(
              tr(
                '¿Qué quieres hacer con «{texto}» en {donde}?\n\n'
                'Mover: la unidad pasa a ese grupo.\nCopiar: se crea una copia de la unidad en ese grupo '
                'y la original se queda donde está.{otros}\n\nLos archivos de tus discos no se tocan.',
                {'texto': o.texto, 'donde': donde, 'otros': otros},
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
              TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Copiar'))),
              FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('Mover'))),
            ],
          ),
        );
      }
      if (mover == null || !context.mounted) return;
      if (!mover) {
        await _copiarOMover(context, e, o, s, destino, decidido: false);
        return;
      }
      final hasta = destino;
      await c.agrupar(tr('Mover «{texto}»', {'texto': o.texto}), () => c.moverUnidad(origen.id, grupoDestino(hasta)));
    } else if (origen is NodoGrupo) {
      // Grupo a otro catálogo, con sus subgrupos y unidades.
      if (!context.mounted) return;
      await _copiarGrupo(context, e, o, s, destino);
      return;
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
        ..showSnackBar(
          SnackBar(
            content: Text(
              tr('«{texto}» está ahora en {donde} (sin guardar todavía).', {'texto': o.texto, 'donde': donde}),
            ),
          ),
        );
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

/// [decidido]: ya se eligió (true = mover, false = copiar) y no se vuelve a preguntar.
Future<void> _copiarOMover(
  BuildContext context,
  EstadoApp e,
  Arrastre o,
  SesionCatalogo s,
  Nodo destino, {
  bool? decidido,
}) async {
  final c = o.sesion.catalogo!;
  final dc = s.catalogo!;
  final origen = o.nodo;
  final carpeta = origen is NodoCarpeta ? origen.carpeta : null;
  final unidad = origen is NodoUnidad ? origen.id : carpeta!.unidad;
  final mismo = identical(o.sesion, s);
  final que = carpeta == null ? comillas(o.texto) : tr('la carpeta «{texto}»', {'texto': o.texto});
  final donde = mismo
      ? nombreDestino(s, destino)
      : tr('{x} del catálogo «{nombre}»', {'x': nombreDestino(s, destino), 'nombre': dc.nombre});
  final r =
      decidido ??
      await mostrarDialogo<bool>(
        context: context,
        builder: (d) => AlertDialog(
          scrollable: true,
          title: Text(mismo ? tr('Copiar como unidad nueva') : tr('Copiar o mover a otro catálogo')),
          content: Text(
            tr(
              '¿Qué quieres hacer con {que} en {donde}?'
              '{x}'
              '\n\nLos archivos de tus discos no se tocan.',
              {
                'que': que,
                'donde': donde,
                'x': carpeta == null ? '' : tr('\n\nLa carpeta, con todo su contenido, pasa a ser una unidad nueva.'),
              },
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
            if (!mismo || carpeta != null)
              TextButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('Mover (quitar de aquí)'))),
            FilledButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Copiar'))),
          ],
        ),
      );
  if (r == null || !context.mounted) return;
  final mover = r;
  // Si en el destino ya hay una unidad con ese nombre, se pregunta qué hacer (también juntarlas).
  final choque = await nombreSinChoque(
    context,
    dc,
    grupoDestino(destino),
    o.texto,
    donde,
    juntar: true,
    salvo: mismo && carpeta == null ? unidad : null,
  );
  if (choque == null || !context.mounted) return;
  final nombre = choque.nombre;
  if (choque.juntarCon != null) {
    final en = choque.juntarCon!;
    final paso = tr('{x} y juntar {que}', {'x': mover ? tr('Mover') : tr('Copiar'), 'que': que});
    ({int anadidos, int sustituidos, int iguales})? res;
    Future<void> juntarYQuitar() async {
      res = await e.enTarea(
        tr('Juntando {que}…', {'que': que}),
        () => dc.agrupar(paso, () => c.juntarEn(dc, unidad, carpeta: carpeta?.id, en: en.id)),
      );
      if (mover) {
        await e.enTarea(
          tr('Quitando {que}…', {'que': que}),
          () => c.agrupar(paso, () => carpeta == null ? c.eliminarUnidad(unidad) : c.eliminarEntrada(carpeta.id)),
        );
      }
    }

    mismo ? await c.agrupar(paso, juntarYQuitar) : await juntarYQuitar();
    e.recargarSesion(o.sesion, conservarCarpeta: true);
    if (!mismo) e.recargarSesion(s);
    if (!context.mounted || res == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            tr('Juntado en «{nombre}»: {x} (sin guardar todavía).', {'nombre': en.nombre, 'x': resumenJuntar(res!)}),
          ),
        ),
      );
    return;
  }
  // En el mismo catálogo, copiar y quitar se deshacen de una vez.
  final paso =
      '${mover ? tr('Mover') : tr('Copiar')} ${carpeta == null ? comillas(o.texto) : tr('la carpeta «{texto}»', {'texto': o.texto})}';
  Future<int> hacer() async {
    final nueva = await e.enTarea(
      '${mover ? tr('Moviendo') : tr('Copiando')} $que…',
      () => dc.agrupar(
        paso,
        () => c.copiarA(dc, unidad, carpeta: carpeta?.id, grupo: grupoDestino(destino), nombre: nombre),
      ),
    );
    if (mover) {
      await e.enTarea(
        tr('Quitando {que}…', {'que': que}),
        () => c.agrupar(paso, () => carpeta == null ? c.eliminarUnidad(unidad) : c.eliminarEntrada(carpeta.id)),
      );
    }
    return nueva;
  }

  final nueva = mismo ? await c.agrupar(paso, hacer) : await hacer();
  e.recargarSesion(o.sesion, conservarCarpeta: true);
  if (!mismo) e.recargarSesion(s);
  if (!context.mounted) return;
  final u = s.unidad(nueva);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          tr(
            'Hecho: {x} '
            'en {donde} (sin guardar todavía).',
            {
              'x': u == null
                  ? que
                  : tr('«{nombre}» con {x}', {'nombre': u.nombre, 'x': cuenta(u.archivos, 'archivo', 'archivos')}),
              'donde': donde,
            },
          ),
        ),
      ),
    );
}

/// Nombre con el que copiar una unidad en [grupo] de [dc]: el mismo si está libre; si ya hay una
/// con ese nombre, se pregunta: cambiarlo a «Nombre (2)», juntarla con la que ya está (si [juntar])
/// o cancelar. null = cancelar. [salvo]: la unidad que se pega, si está en [dc] (al pegarla en su
/// mismo grupo no se ofrece juntarla consigo misma, solo con otra del mismo nombre).
Future<({String nombre, Unidad? juntarCon})?> nombreSinChoque(
  BuildContext context,
  Catalogo dc,
  int? grupo,
  String nombre,
  String donde, {
  bool juntar = false,
  int? salvo,
}) async {
  final libre = nombreLibreUnidad(dc, grupo, nombre);
  if (libre == nombre) return (nombre: nombre, juntarCon: null);
  final existente = juntar ? unidadConNombre(dc, grupo, nombre, salvo: salvo) : null;
  final r = await mostrarDialogo<String>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      title: Text(tr('Ya hay una unidad con ese nombre')),
      content: Text(
        tr(
          'En {donde} ya hay una unidad llamada «{nombre}».'
          '{x}',
          {
            'donde': donde,
            'nombre': nombre,
            'x': existente == null
                ? ''
                : tr('\n\nJuntar con la existente: {explicacionJuntar}', {'explicacionJuntar': explicacionJuntar}),
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
        if (existente != null)
          TextButton(
            onPressed: () => Navigator.pop(d, 'nombre'),
            child: Text(tr('Cambiar el nombre a «{libre}»', {'libre': libre})),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(d, existente != null ? 'juntar' : 'nombre'),
          child: Text(
            existente != null ? tr('Juntar con la existente') : tr('Cambiar el nombre a «{libre}»', {'libre': libre}),
          ),
        ),
      ],
    ),
  );
  return switch (r) {
    'nombre' => (nombre: libre, juntarCon: null),
    'juntar' => (nombre: nombre, juntarCon: existente),
    _ => null,
  };
}

/// Copia o mueve un grupo entero (con sus subgrupos y unidades) a otro catálogo abierto.
Future<void> _copiarGrupo(BuildContext context, EstadoApp e, Arrastre o, SesionCatalogo s, Nodo destino) async {
  final c = o.sesion.catalogo!;
  final dc = s.catalogo!;
  final g = o.sesion.grupo((o.nodo as NodoGrupo).id);
  if (g == null) return;
  final dentro = grupoDestino(destino);
  final donde = tr('{x} del catálogo «{nombre}»', {'x': nombreDestino(s, destino), 'nombre': dc.nombre});
  final unidades = o.sesion.unidadesDeGrupo(g.id, conSubgrupos: true).length;
  final mover = await mostrarDialogo<bool>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      title: Text(tr('Copiar o mover a otro catálogo')),
      content: Text(
        tr(
          '¿Qué quieres hacer con el grupo «{nombre}» (con sus subgrupos y '
          '{x}) en {donde}?\n\nLos archivos de tus discos no se tocan.',
          {'nombre': g.nombre, 'x': cuenta(unidades, 'unidad', 'unidades'), 'donde': donde},
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
        TextButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('Mover (quitar de aquí)'))),
        FilledButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Copiar'))),
      ],
    ),
  );
  if (mover == null || !context.mounted) return;
  // Si ya hay un grupo con ese nombre en el destino: juntarlos, cambiar el nombre o cancelar.
  var juntar = false;
  String? nombre;
  if (grupoConNombre(dc, dentro, g.nombre) != null) {
    var n = 2;
    while (grupoConNombre(dc, dentro, '${g.nombre} ($n)') != null) {
      n++;
    }
    final otro = '${g.nombre} ($n)';
    final r = await mostrarDialogo<String>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: Text(tr('Ya hay un grupo con ese nombre')),
        content: Text(
          tr(
            'En {donde} ya hay un grupo llamado «{nombre}».\n\n'
            'Juntar: lo de este grupo se añade al que ya existe (los subgrupos con el mismo nombre también se '
            'juntan, y una unidad con un nombre que ya esté pasa a llamarse «Nombre (2)»).',
            {'donde': donde, 'nombre': g.nombre},
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
          TextButton(
            onPressed: () => Navigator.pop(d, 'nombre'),
            child: Text(tr('Cambiar el nombre a «{otro}»', {'otro': otro})),
          ),
          FilledButton(onPressed: () => Navigator.pop(d, 'juntar'), child: Text(tr('Juntar con el existente'))),
        ],
      ),
    );
    if (r == null || !context.mounted) return;
    juntar = r == 'juntar';
    if (!juntar) nombre = otro;
  }
  await e.enTarea(
    tr('{x} el grupo «{nombre}»…', {'x': mover ? tr('Moviendo') : tr('Copiando'), 'nombre': g.nombre}),
    () => copiarArbolDeGrupo(o.sesion, g, dc, dentro, juntar: juntar, nombre: nombre),
  );
  if (mover) {
    await e.enTarea(
      tr('Quitando el grupo «{nombre}»…', {'nombre': g.nombre}),
      () => c.eliminarGrupo(g.id, conUnidades: true),
    );
  }
  e.recargarSesion(o.sesion, conservarCarpeta: true);
  e.recargarSesion(s);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          tr('Hecho: el grupo «{nombre}» en {donde} (sin guardar todavía).', {'nombre': g.nombre, 'donde': donde}),
        ),
      ),
    );
}
