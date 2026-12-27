// TotalTeca 2026 – elegir dónde va algo: en qué catálogo (el abierto, uno reciente,
// otro o uno nuevo) y en qué grupo (o uno nuevo, dentro de otro si se quiere).
// Lo usan «Añadir unidad» y «Copiar / Mover a…».
//
// Si el destino es otro catálogo, se abre aparte (en su propia copia de trabajo) y,
// al terminar, se guarda y se cierra: el que tienes abierto no cambia.
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import '../util/elegir_archivo.dart';
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/formato.dart';
import 'acciones.dart';
import 'emoji.dart';
import '../idioma/idioma.dart';
import '../util/tactil.dart' show esTactil;

const _otro = '\u0000otro';
const _nuevo = '\u0000nuevo';
const _grupoNuevo = -2;

class Destino extends ChangeNotifier {
  Destino(this.estado, {int? grupoInicial, this.sinActual = false}) : grupo = grupoInicial;
  final EstadoApp estado;

  /// No se ofrece el catálogo activo (al pasar lo de la sesión rápida a un catálogo de verdad): hay que
  /// elegir otro antes de seguir ([listo]).
  final bool sinActual;

  /// Ya se puede seguir: hay un catálogo elegido y no se está abriendo.
  bool get listo => !cargando && (!sinActual || esOtro);

  /// Otro catálogo (null = el activo en la ventana).
  Catalogo? otro;

  /// Si ese otro catálogo también está abierto en la ventana, su sesión: entonces se usa
  /// el mismo (no se abre aparte), no se guarda solo y se refresca su árbol al terminar.
  SesionCatalogo? abierta;
  bool cargando = false;
  String? error;

  int? grupo;
  String nombreGrupoNuevo = '';
  int? padreGrupoNuevo;

  /// Grupo que se propone para no dejar lo añadido en «Sin grupo» (p. ej. «Discos duros», según el
  /// tipo de disco): se elige si ya existe en el catálogo de destino o, si no, se propone crearlo.
  String? sugerencia;

  /// El grupo elegido es la sugerencia (no lo ha cambiado el usuario).
  bool grupoSugerido = false;

  void aplicarSugerencia() {
    final s = sugerencia;
    if (s == null || grupo != null) return;
    // «Juegos › PlayStation 2»: se baja por los que ya existen y se crean los que faltan.
    final partes = s.split(' › ').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
    int? padre;
    var i = 0;
    for (; i < partes.length; i++) {
      final ya = grupos.where((g) => g.padre == padre && g.nombre.toLowerCase() == partes[i].toLowerCase()).firstOrNull;
      if (ya == null) break;
      padre = ya.id;
    }
    if (i == partes.length && padre != null) {
      grupo = padre;
    } else {
      grupo = _grupoNuevo;
      nombreGrupoNuevo = partes.skip(i).join(' › ');
      padreGrupoNuevo = padre;
    }
    grupoSugerido = true;
  }

  bool get creaGrupo => grupo == _grupoNuevo;

  /// Al elegir «Grupo nuevo…» a mano con el nombre vacío: el que se propone por lo que tiene el disco («Música»…)
  /// y dentro del grupo que ya exista de su ruta («Juegos › PC» con «Juegos» ya hecho → «PC» dentro de «Juegos»).
  /// Si ya existe entero no se rellena: sería otro grupo con el mismo nombre (pedido por el usuario, n276).
  void rellenarGrupoNuevo() {
    final s = sugerencia;
    if (s == null || nombreGrupoNuevo.trim().isNotEmpty) return;
    final partes = s.split(' › ').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
    int? padre;
    var i = 0;
    for (; i < partes.length; i++) {
      final ya = grupos.where((g) => g.padre == padre && g.nombre.toLowerCase() == partes[i].toLowerCase()).firstOrNull;
      if (ya == null) break;
      padre = ya.id;
    }
    if (i == partes.length) return;
    nombreGrupoNuevo = partes.skip(i).join(' › ');
    padreGrupoNuevo = padre;
  }

  bool get esOtro => otro != null;
  Catalogo get catalogo => otro ?? estado.catalogo!;
  List<Grupo> get grupos => abierta?.grupos ?? otro?.grupos() ?? (sinActual ? const [] : estado.grupos);

  /// Con [grupo] (un grupo de ese catálogo), se elige ese grupo en vez del propuesto.
  Future<void> elegirOtro(String ruta, {int? grupo}) async {
    cargando = true;
    error = null;
    notifyListeners();
    try {
      final ya = estado.sesionDe(ruta);
      final c = ya?.catalogo ?? await Catalogo.abrir(ruta);
      _soltar();
      otro = c;
      abierta = ya;
      this.grupo = null;
      if (grupo != null && grupos.any((g) => g.id == grupo)) {
        this.grupo = grupo;
        grupoSugerido = false;
      } else {
        aplicarSugerencia();
      }
    } catch (e) {
      error = '$e';
    } finally {
      cargando = false;
      notifyListeners();
    }
  }

  /// Deja el otro catálogo (si se abrió aparte, se cierra sin guardar).
  void _soltar() {
    if (abierta == null) otro?.cerrar();
    otro = null;
    abierta = null;
  }

  void elegirActual() {
    _soltar();
    grupo = null;
    aplicarSugerencia();
    notifyListeners();
  }

  /// Crea el grupo nuevo si se pidió y devuelve el grupo final (null = sin grupo).
  int? grupoFinal() {
    if (!creaGrupo) return grupo;
    final nombre = nombreGrupoNuevo.trim();
    if (nombre.isEmpty) throw tr('Escribe el nombre del grupo nuevo.');
    // «Juegos › PlayStation 2»: un grupo dentro de otro.
    var padre = padreGrupoNuevo;
    for (final parte in nombre.split(' › ').map((x) => x.trim()).where((x) => x.isNotEmpty)) {
      padre = catalogo.crearGrupo(parte, padre: padre);
    }
    return padre;
  }

  /// Tras la operación: si era otro catálogo, se guarda y se cierra.
  Future<void> terminar() async {
    final c = otro;
    if (c == null) return;
    final s = abierta;
    if (s != null) {
      // Abierto en la ventana: queda con cambios sin guardar, como el activo.
      otro = null;
      abierta = null;
      estado.recargarSesion(s, conservarCarpeta: true);
      return;
    }
    await c.guardar();
    c.cerrar();
    otro = null;
    estado.ajustes.anotarReciente(c.ruta);
  }

  /// Si se cancela: se cierra el otro catálogo sin guardar.
  void descartar() => _soltar();

  String get nombreCatalogo => esOtro ? p.basename(otro!.ruta) : tr('este catálogo');
}

/// Los grupos en orden de árbol, con su nivel (para sangrarlos en las listas).
List<(Grupo, int)> gruposEnArbol(List<Grupo> grupos) {
  final out = <(Grupo, int)>[];
  void anadir(int? padre, int nivel) {
    final hijos = grupos.where((g) => g.padre == padre).toList()..sort((a, b) => compararNombres(a.nombre, b.nombre));
    for (final g in hijos) {
      out.add((g, nivel));
      anadir(g.id, nivel + 1);
    }
  }

  anadir(null, 0);
  return out;
}

class SelectorDestino extends StatefulWidget {
  const SelectorDestino({super.key, required this.destino});
  final Destino destino;
  @override
  State<SelectorDestino> createState() => _SelectorDestinoState();
}

class _SelectorDestinoState extends State<SelectorDestino> {
  Destino get d => widget.destino;
  late final _nombreGrupo = TextEditingController(text: d.nombreGrupoNuevo);

  @override
  void dispose() {
    _nombreGrupo.dispose();
    super.dispose();
  }

  Future<void> _elegirCatalogo(String? v) async {
    if (v == null) return;
    if (v.isEmpty) return d.elegirActual();
    var ruta = v;
    if (v == _otro) {
      final f = await abrirUnArchivo(
        acceptedTypeGroups: [
          XTypeGroup(label: tr('Catálogos de TotalTeca (*.tteca)'), extensions: extensionesCatalogo),
          tipoTodos,
        ],
      );
      if (f == null) return setState(() {});
      ruta = f.path;
    } else if (v == _nuevo) {
      final f = await dondeGuardar(
        acceptedTypeGroups: [
          XTypeGroup(label: tr('Catálogo de TotalTeca (*.tteca)'), extensions: ['tteca']),
          tipoTodos,
        ],
        suggestedName: tr('Catálogo nuevo{extCatalogo}', {'extCatalogo': extCatalogo}),
        confirmButtonText: tr('Crear'),
      );
      if (f == null) return setState(() {});
      ruta = conExtensionCatalogo(f.path);
    }
    if (d.estado.sesion.esDe(ruta)) {
      if (d.sinActual) return setState(() {});
      return d.elegirActual();
    }
    await d.elegirOtro(ruta);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: d,
      builder: (context, _) {
        final actual = d.estado.catalogo!;
        // Primero los otros catálogos abiertos en la ventana; luego los recientes.
        final abiertos = [
          for (final s in d.estado.sesiones)
            if (!identical(s, d.estado.sesion)) s.catalogo!.ruta,
        ];
        final recientes = [
          for (final r in d.estado.ajustes.recientes)
            if (!p.equals(p.absolute(r), p.absolute(actual.ruta)) &&
                d.estado.sesionDe(r) == null &&
                File(r).existsSync())
              r,
        ];
        final valorCatalogo = d.otro?.ruta ?? (d.sinActual ? null : '');
        // La sesión rápida no tiene archivo: se ve por su nombre.
        String nombre(String r) {
          final x = d.estado.sesionDe(r);
          if (x?.esConsulta ?? false) return '${x!.catalogo!.nombre} (consulta)';
          return x?.rapida ?? false ? EstadoApp.nombreRapida : p.basename(r);
        }

        final grupos = d.cargando ? <(Grupo, int)>[] : gruposEnArbol(d.grupos);
        // El nombre del grupo nuevo puede venir de la sugerencia (al cambiar de catálogo).
        if (_nombreGrupo.text != d.nombreGrupoNuevo) _nombreGrupo.text = d.nombreGrupoNuevo;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              key: ValueKey(valorCatalogo),
              initialValue: valorCatalogo,
              isExpanded: true,
              hint: Text(tr('Elige el catálogo')),
              decoration: InputDecoration(labelText: tr('Catálogo')),
              items: [
                if (!d.sinActual)
                  DropdownMenuItem(value: '', child: Text(tr('Este catálogo · {ruta}', {'ruta': nombre(actual.ruta)}))),
                for (final r in abiertos)
                  DropdownMenuItem(
                    value: r,
                    child: Text(tr('Abierto · {r}', {'r': nombre(r)}), overflow: TextOverflow.ellipsis),
                  ),
                if (d.otro != null && !recientes.contains(d.otro!.ruta) && !abiertos.contains(d.otro!.ruta))
                  DropdownMenuItem(value: d.otro!.ruta, child: Text(p.basename(d.otro!.ruta))),
                for (final r in recientes)
                  DropdownMenuItem(
                    value: r,
                    child: Text('${p.basename(r)}  ·  ${carpetaVisible(r)}', overflow: TextOverflow.ellipsis),
                  ),
                DropdownMenuItem(value: _otro, child: Text(tr('Otro catálogo…'))),
                DropdownMenuItem(value: _nuevo, child: Text(tr('Catálogo nuevo…'))),
              ],
              onChanged: d.cargando ? null : _elegirCatalogo,
            ),
            if (d.cargando) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
            if (d.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(d.error!, style: TextStyle(color: cs.error)),
              ),
            if (d.esOtro)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  d.abierta != null
                      ? tr(
                          'Ese catálogo está abierto: los cambios se verán en su árbol y se guardan al pulsar Guardar en él.',
                        )
                      : tr('Ese catálogo se guardará al terminar; el que tienes abierto no cambia.'),
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              key: ValueKey('g${valorCatalogo ?? ''}'),
              initialValue: d.grupo,
              isExpanded: true,
              decoration: InputDecoration(labelText: tr('Grupo')),
              items: [
                DropdownMenuItem(value: null, child: Text(tr('Sin grupo'))),
                for (final (g, nivel) in grupos)
                  DropdownMenuItem(value: g.id, child: Text('${'      ' * nivel}${g.nombre}')),
                DropdownMenuItem(value: _grupoNuevo, child: Text(tr('＋ Grupo nuevo…'))),
              ],
              onChanged: d.cargando
                  ? null
                  : (v) => setState(() {
                      d.grupo = v;
                      d.grupoSugerido = false;
                      if (v == _grupoNuevo) d.rellenarGrupoNuevo();
                    }),
            ),
            if (d.grupoSugerido)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  d.creaGrupo
                      ? tr(
                          'Propuesto por el tipo de disco y lo que tiene (se crea al añadir). Puedes cambiarle el nombre o elegir otro grupo.',
                        )
                      : tr('Propuesto por el tipo de disco y lo que tiene. Puedes elegir otro grupo.'),
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ),
            if (d.creaGrupo) ...[
              const SizedBox(height: 12),
              // En el móvil en vertical, uno debajo del otro: lado a lado se cortaba «Nombre del grupo nu…» (A55).
              LayoutBuilder(
                builder: (context, lim) {
                  final nombre = TextField(
                    controller: _nombreGrupo,
                    autofocus: !d.grupoSugerido && !esTactil(context),
                    decoration: InputDecoration(labelText: tr('Nombre del grupo nuevo')),
                    onChanged: (v) => d.nombreGrupoNuevo = v,
                  );
                  final dentro = DropdownButtonFormField<int?>(
                    initialValue: d.padreGrupoNuevo,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: tr('Dentro de')),
                    items: [
                      DropdownMenuItem(value: null, child: Text(tr('Primer nivel'))),
                      for (final (g, nivel) in grupos)
                        DropdownMenuItem(value: g.id, child: Text('${'    ' * nivel}${g.nombre}')),
                    ],
                    onChanged: (v) => d.padreGrupoNuevo = v,
                  );
                  if (lim.maxWidth < 420) {
                    return Column(children: [nombre, const SizedBox(height: 8), dentro]);
                  }
                  return Row(
                    children: [
                      Expanded(child: nombre),
                      const SizedBox(width: 12),
                      Expanded(child: dentro),
                    ],
                  );
                },
              ),
            ],
          ],
        );
      },
    );
  }
}

// --- copiar / mover ----------------------------------------------------------------

/// Copiar (o mover) una unidad, o una carpeta suya, a otro catálogo o grupo.
/// Mover = copiar y, después, quitarla de aquí (con confirmación).
Future<void> copiarOMover(BuildContext context, EstadoApp e, Unidad u, {Entrada? carpeta, required bool mover}) async {
  final c = e.catalogo;
  if (c == null || e.tarea != null) return;
  final que = carpeta == null ? comillas(u.nombre) : tr('la carpeta «{nombre}»', {'nombre': carpeta.nombre});
  final destino = Destino(e);
  final nombre = TextEditingController(text: carpeta?.nombre ?? u.nombre);
  var quitarOrigen = mover; // se puede cambiar en el cuadro: mover = copiar y quitar del origen
  final ok = await mostrarDialogo<bool>(
    context: context,
    builder: (dlg) => StatefulBuilder(
      builder: (dlg, setD) => AlertDialog(
        title: Text('${quitarOrigen ? tr('Mover') : tr('Copiar')} $que a…'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (carpeta != null)
                  Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(tr('La carpeta, con todo su contenido, pasa a ser una unidad nueva en el destino.')),
                  ),
                TextField(
                  controller: nombre,
                  decoration: InputDecoration(labelText: tr('Nombre en el destino')),
                ),
                const SizedBox(height: 12),
                SelectorDestino(destino: destino),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: quitarOrigen,
                  onChanged: (v) => setD(() => quitarOrigen = v ?? false),
                  title: Text(
                    tr('Quitar {x} del origen (mover)', {'x': carpeta == null ? tr('la unidad') : tr('la carpeta')}),
                  ),
                  subtitle: Text(
                    tr('Sin marcar, se copia y se mantiene también aquí. Los archivos de tus discos no se tocan.'),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dlg, false), child: Text(tr('Cancelar'))),
          ListenableBuilder(
            listenable: destino,
            builder: (_, _) => FilledButton.icon(
              icon: Icono(quitarOrigen ? Icons.drive_file_move_outline : Icons.copy_all_outlined),
              onPressed: destino.cargando ? null : () => Navigator.pop(dlg, true),
              label: Text(quitarOrigen ? tr('Mover') : tr('Copiar')),
            ),
          ),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) {
    destino.descartar();
    return;
  }
  final eraOtro = destino.esOtro;
  final otroAbierto = destino.abierta != null;
  final nombreDestino = destino.nombreCatalogo;
  int? nueva;
  try {
    // El grupo nuevo (si se crea) y la copia se deshacen de una vez.
    nueva = await destino.catalogo.agrupar(tr('Copiar {que}', {'que': que}), () {
      final grupo = destino.grupoFinal();
      return e.enTarea(
        '${quitarOrigen ? tr('Moviendo') : tr('Copiando')} $que…',
        () => c.copiarA(destino.catalogo, u.id, carpeta: carpeta?.id, grupo: grupo, nombre: nombre.text.trim()),
      );
    });
    if (eraOtro) await e.enTarea(tr('Guardando {nombreDestino}…', {'nombreDestino': nombreDestino}), destino.terminar);
  } catch (err) {
    destino.descartar();
    if (context.mounted) await mostrarError(context, err);
    return;
  }
  e.recargar(conservarCarpeta: true);
  if (!context.mounted) return;
  final dondeTexto = eraOtro ? tr('en {x}', {'x': nombreDestino}) : tr('en este catálogo');
  if (quitarOrigen) {
    final quitar = await confirmar(
      context,
      tr('Quitar de aquí'),
      tr(
        'Ya se ha copiado {dondeTexto}. ¿Quitar ahora {que} de este catálogo?\n\n'
        'Solo se quita del catálogo: los archivos de tus discos no se tocan.',
        {'dondeTexto': dondeTexto, 'que': que},
      ),
      si: tr('Quitar'),
      no: tr('Dejarla también aquí'),
    );
    if (quitar && context.mounted) {
      try {
        await e.enTarea(
          tr('Quitando {que}…', {'que': que}),
          () => c.agrupar(
            tr('Quitar {que}', {'que': que}),
            () => carpeta == null ? c.eliminarUnidad(u.id) : c.eliminarEntrada(carpeta.id),
          ),
        );
      } catch (err) {
        if (context.mounted) await mostrarError(context, err);
      }
      e.recargar(conservarCarpeta: true);
    }
  }
  if (!eraOtro && nueva != null) {
    e.desplegarHasta(e.rutaUnidad(nueva));
    e.seleccionar(NodoUnidad(nueva));
  }
  if (!context.mounted) return;
  final nu = eraOtro || nueva == null ? null : e.unidad(nueva);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          nu == null
              ? tr('Hecho: {que} está ahora {dondeTexto}{x}.', {
                  'que': que,
                  'dondeTexto': dondeTexto,
                  'x': otroAbierto ? tr(' (sin guardar todavía)') : ' (guardado)',
                })
              : tr('Hecho: «{nombre}» con {x} {dondeTexto}.', {
                  'nombre': nu.nombre,
                  'x': cuenta(nu.archivos, 'archivo', 'archivos'),
                  'dondeTexto': dondeTexto,
                }),
        ),
      ),
    );
}

/// Copia o mueve varias unidades a la vez (p. ej. todas las de «Sin grupo») a otro catálogo o grupo.
/// Con [grupo], copia ese grupo entero: sus subgrupos (con la misma estructura) y sus unidades.
Future<void> copiarOMoverVarias(
  BuildContext context,
  EstadoApp e,
  List<Unidad> us, {
  required String que,
  Grupo? grupo,
}) async {
  final c = e.catalogo;
  if (c == null || e.tarea != null || us.isEmpty) return;
  final destino = Destino(e);
  var quitarOrigen = false;
  final ok = await mostrarDialogo<bool>(
    context: context,
    builder: (dlg) => StatefulBuilder(
      builder: (dlg, setD) => AlertDialog(
        title: Text('${quitarOrigen ? tr('Mover') : tr('Copiar')} $que a…'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  grupo == null
                      ? tr('{x}, cada una con su nombre.', {'x': cuenta(us.length, 'unidad', 'unidades')})
                      : tr('El grupo «{nombre}» con sus subgrupos y {x}.', {
                          'nombre': grupo.nombre,
                          'x': cuenta(us.length, 'unidad', 'unidades'),
                        }),
                ),
                const SizedBox(height: 12),
                SelectorDestino(destino: destino),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: quitarOrigen,
                  onChanged: (v) => setD(() => quitarOrigen = v ?? false),
                  title: Text(tr('Quitarlas del origen (mover)')),
                  subtitle: Text(
                    tr('Sin marcar, se copian y se mantienen también aquí. Los archivos de tus discos no se tocan.'),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dlg, false), child: Text(tr('Cancelar'))),
          ListenableBuilder(
            listenable: destino,
            builder: (_, _) => FilledButton.icon(
              icon: Icono(quitarOrigen ? Icons.drive_file_move_outline : Icons.copy_all_outlined),
              onPressed: destino.cargando ? null : () => Navigator.pop(dlg, true),
              label: Text(quitarOrigen ? tr('Mover') : tr('Copiar')),
            ),
          ),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) {
    destino.descartar();
    return;
  }
  final eraOtro = destino.esOtro;
  final otroAbierto = destino.abierta != null;
  final nombreDestino = destino.nombreCatalogo;
  try {
    await destino.catalogo.agrupar(tr('Copiar {que}', {'que': que}), () async {
      final dentro = destino.grupoFinal();
      // Un grupo no puede ir dentro de sí mismo (ni de uno de sus subgrupos) en el mismo catálogo.
      if (grupo != null && !eraOtro && dentro != null) {
        for (int? g = dentro; g != null; g = e.grupo(g)?.padre) {
          if (g == grupo.id) {
            throw tr('No se puede poner el grupo «{nombre}» dentro de sí mismo.', {'nombre': grupo.nombre});
          }
        }
      }
      await e.enTarea('${quitarOrigen ? tr('Moviendo') : tr('Copiando')} $que…', () async {
        if (grupo == null) {
          for (final u in us) {
            await c.copiarA(destino.catalogo, u.id, grupo: dentro, nombre: u.nombre);
          }
          return;
        }
        await copiarArbolDeGrupo(e.sesion, grupo, destino.catalogo, dentro);
      });
    });
    if (eraOtro) await e.enTarea(tr('Guardando {nombreDestino}…', {'nombreDestino': nombreDestino}), destino.terminar);
  } catch (err) {
    destino.descartar();
    if (context.mounted) await mostrarError(context, err);
    return;
  }
  e.recargar(conservarCarpeta: true);
  if (!context.mounted) return;
  final dondeTexto = eraOtro ? tr('en {x}', {'x': nombreDestino}) : tr('en este catálogo');
  if (quitarOrigen) {
    final quitar = await confirmar(
      context,
      tr('Quitar de aquí'),
      tr(
        'Ya se han copiado {dondeTexto}. ¿Quitar ahora {que} de este catálogo?\n\n'
        'Solo se quitan del catálogo: los archivos de tus discos no se tocan.',
        {'dondeTexto': dondeTexto, 'que': que},
      ),
      si: tr('Quitar'),
      no: tr('Dejarlas también aquí'),
    );
    if (quitar && context.mounted) {
      try {
        await e.enTarea(
          tr('Quitando {que}…', {'que': que}),
          () => c.agrupar(tr('Quitar {que}', {'que': que}), () async {
            if (grupo != null) return c.eliminarGrupo(grupo.id, conUnidades: true);
            for (final u in us) {
              await c.eliminarUnidad(u.id);
            }
          }),
        );
      } catch (err) {
        if (context.mounted) await mostrarError(context, err);
      }
      e.recargar(conservarCarpeta: true);
    }
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          tr(
            'Hecho: {x} {dondeTexto}'
            '{x2}.',
            {
              'x': cuenta(us.length, 'unidad', 'unidades'),
              'dondeTexto': dondeTexto,
              'x2': eraOtro ? (otroAbierto ? tr(' (sin guardar todavía)') : ' (guardado)') : '',
            },
          ),
        ),
      ),
    );
}

/// Nombre libre para una unidad en [grupo] de [destino] (null = sin grupo): «USBDISK», o
/// «USBDISK (2)», «USBDISK (3)»… si ya hay una con ese nombre.
String nombreLibreUnidad(Catalogo destino, int? grupo, String nombre) {
  final usados = _nombresUnidades(destino, grupo);
  if (!usados.contains(nombre.toLowerCase())) return nombre;
  for (var n = 2; ; n++) {
    final otro = '$nombre ($n)';
    if (!usados.contains(otro.toLowerCase())) return otro;
  }
}

Set<String> _nombresUnidades(Catalogo destino, int? grupo) {
  final us = destino.unidades();
  if (grupo == null) {
    final conGrupo = {for (final g in destino.grupos()) ...g.unidadesDirectas};
    return {
      for (final u in us)
        if (!conGrupo.contains(u.id)) u.nombre.toLowerCase(),
    };
  }
  final ids = destino.grupos().where((g) => g.id == grupo).expand((g) => g.unidadesDirectas).toSet();
  return {
    for (final u in us)
      if (ids.contains(u.id)) u.nombre.toLowerCase(),
  };
}

/// ¿Hay ya en [destino], dentro de [padre], un grupo llamado [nombre]? Devuelve su id.
int? grupoConNombre(Catalogo destino, int? padre, String nombre) {
  for (final g in destino.grupos()) {
    if (g.padre == padre && g.nombre.toLowerCase() == nombre.toLowerCase()) return g.id;
  }
  return null;
}

/// Copia el grupo [grupo] de [origen] (con sus subgrupos y unidades, con la misma estructura) dentro
/// de [dentro] en [destino]. Con [juntar], los grupos que ya existan con el mismo nombre se
/// aprovechan (se juntan) y las unidades con el nombre repetido pasan a «Nombre (2)».
/// [nombre] cambia el nombre del grupo de arriba. Devuelve el id del grupo de arriba en el destino.
Future<int> copiarArbolDeGrupo(
  SesionCatalogo origen,
  Grupo grupo,
  Catalogo destino,
  int? dentro, {
  bool juntar = false,
  String? nombre,
}) async {
  // Todo el grupo se deshace de una vez (Ctrl+Z) en el catálogo de destino.
  return destino.agrupar(
    tr('Copiar el grupo «{x}»', {'x': nombre ?? grupo.nombre}),
    () => _copiarArbolDeGrupo(origen, grupo, destino, dentro, juntar: juntar, nombre: nombre),
  );
}

Future<int> _copiarArbolDeGrupo(
  SesionCatalogo origen,
  Grupo grupo,
  Catalogo destino,
  int? dentro, {
  required bool juntar,
  String? nombre,
}) async {
  final c = origen.catalogo!;
  // Se lee todo antes de crear nada (por si el destino es este mismo catálogo).
  final arbol = <(int, int?)>[]; // (grupo de origen, su padre de origen)
  void recorrer(int id, int? padre) {
    arbol.add((id, padre));
    for (final h in origen.gruposHijos(id)) {
      recorrer(h.id, id);
    }
  }

  recorrer(grupo.id, null);
  final directas = {
    for (final (id, _) in arbol) id: [for (final u in origen.unidadesDeGrupo(id)) (u.id, u.nombre)],
  };
  final nombres = {for (final (id, _) in arbol) id: origen.grupo(id)!.nombre};
  final nuevo = <int, int>{};
  for (final (id, padre) in arbol) {
    final padreNuevo = padre == null ? dentro : nuevo[padre];
    final n = padre == null ? (nombre ?? nombres[id]!) : nombres[id]!;
    final existente = juntar ? grupoConNombre(destino, padreNuevo, n) : null;
    nuevo[id] = existente ?? destino.crearGrupo(n, padre: padreNuevo);
    for (final (u, nu) in directas[id]!) {
      final libre = existente == null ? nu : nombreLibreUnidad(destino, nuevo[id], nu);
      await c.copiarA(destino, u, grupo: nuevo[id], nombre: libre);
    }
  }
  return nuevo[grupo.id]!;
}
