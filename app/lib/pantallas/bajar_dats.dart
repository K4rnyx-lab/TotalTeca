// TotalTeca 2026 – ventana «Bajar o actualizar los DAT».
//
// Lista los DAT de No-Intro (cartuchos) y Redump (discos) de libretro-database con una casilla por consola, su
// tamaño y si ya está al día; baja los marcados que faltan o han cambiado a la carpeta de los DAT.
import 'package:material_ui/material_ui.dart';

import '../idioma/idioma.dart';
import '../util/dats.dart';
import '../util/formato.dart';
import '../util/tactil.dart';
import '../util/unidades_android.dart' show rutaLegible;
import 'dialogo_movible.dart';
import 'emoji.dart';

/// Abre la ventana para bajar los DAT a [carpeta]. Devuelve cuántos se han bajado.
Future<int> bajarDats(BuildContext context, String carpeta) async =>
    await mostrarDialogo<int>(
      context: context,
      builder: (_) => DialogoBajarDats(carpeta: carpeta),
    ) ??
    0;

class DialogoBajarDats extends StatefulWidget {
  const DialogoBajarDats({super.key, required this.carpeta});
  final String carpeta;

  @override
  State<DialogoBajarDats> createState() => _DialogoBajarDatsState();
}

class _DialogoBajarDatsState extends State<DialogoBajarDats> {
  List<DatRemoto>? _lista;
  final _estados = <DatRemoto, EstadoDat>{};
  final _marcados = <DatRemoto>{};
  String _error = '';
  final _filtro = TextEditingController();

  // Mientras baja.
  bool _bajando = false, _parar = false;
  int _hechos = 0, _total = 0;
  String _actual = '';
  String? _resumen;
  final _fallos = <String>[];
  int _bajados = 0;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _filtro.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    setState(() {
      _lista = null;
      _error = '';
    });
    try {
      final l = await listaDatsRemotos();
      final indice = IndiceDats.de(widget.carpeta);
      if (!mounted) return;
      setState(() {
        _lista = l;
        _estados
          ..clear()
          ..addEntries(l.map((d) => MapEntry(d, indice.estado(d))));
        // De entrada se marcan los que ya se tienen y han cambiado (para actualizarlos).
        _marcados
          ..clear()
          ..addAll(l.where((d) => _estados[d] == EstadoDat.nuevo));
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  List<DatRemoto> get _porBajar => [
    for (final d in _lista ?? const <DatRemoto>[])
      if (_marcados.contains(d) && _estados[d] != EstadoDat.alDia) d,
  ];

  Future<void> _bajar() async {
    final cola = _porBajar;
    setState(() {
      _bajando = true;
      _parar = false;
      _hechos = 0;
      _total = cola.length;
      _fallos.clear();
      _resumen = null;
    });
    var bajados = 0;
    for (final d in cola) {
      if (_parar || !mounted) break;
      setState(() => _actual = d.consola);
      try {
        await bajarDat(widget.carpeta, d);
        bajados++;
        _estados[d] = EstadoDat.alDia;
      } catch (e) {
        _fallos.add('$e');
      }
      if (mounted) setState(() => _hechos++);
    }
    if (!mounted) return;
    final yaAlDia = _marcados.length - cola.length;
    setState(() {
      _bajando = false;
      _bajados += bajados;
      _resumen = [
        tr('Bajados: {n}.', {'n': bajados}),
        if (yaAlDia > 0) tr('Ya estaban al día: {n}.', {'n': yaAlDia}),
        if (_parar && _hechos < _total) tr('Parado antes de terminar: faltan {n}.', {'n': _total - _hechos}),
      ].join(' ');
    });
  }

  String _textoEstado(EstadoDat e) => switch (e) {
    EstadoDat.falta => '',
    EstadoDat.alDia => tr('Al día'),
    EstadoDat.nuevo => tr('Hay versión nueva'),
  };

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final tam = MediaQuery.sizeOf(context);
    final lista = _lista;
    final f = _filtro.text.trim().toLowerCase();
    final visibles = [
      for (final d in lista ?? const <DatRemoto>[])
        if (f.isEmpty || d.consola.toLowerCase().contains(f)) d,
    ];
    final porBajar = _porBajar;
    final bytes = porBajar.fold<int>(0, (s, d) => s + d.tamano);

    Widget cabecera(ColeccionDats c) {
      final deEsta = visibles.where((d) => d.coleccion == c).toList();
      final todos = deEsta.isNotEmpty && deEsta.every(_marcados.contains);
      return Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 2),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(switch (c) {
              ColeccionDats.noIntro => tr('No-Intro (cartuchos y consolas sin disco)'),
              ColeccionDats.redump => tr('Redump (discos)'),
            }, style: t.textTheme.titleSmall),
            TextButton(
              key: ValueKey('dats-todos-${c.name}'),
              onPressed: _bajando || deEsta.isEmpty
                  ? null
                  : () => setState(() => todos ? _marcados.removeAll(deEsta) : _marcados.addAll(deEsta)),
              child: Text(todos ? tr('Desmarcar todos') : tr('Marcar todos')),
            ),
          ],
        ),
      );
    }

    Widget fila(DatRemoto d) {
      final e = _estados[d] ?? EstadoDat.falta;
      return CheckboxListTile(
        key: ValueKey('dat-${d.relativa}'),
        dense: !esTactil(context),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _marcados.contains(d),
        onChanged: _bajando ? null : (v) => setState(() => v == true ? _marcados.add(d) : _marcados.remove(d)),
        title: Text(d.consola),
        subtitle: Text(
          [tamanoLegible(d.tamano), if (e != EstadoDat.falta) _textoEstado(e)].join(' · '),
          style: e == EstadoDat.nuevo ? TextStyle(color: t.colorScheme.tertiary, fontWeight: FontWeight.w600) : null,
        ),
      );
    }

    final Widget cuerpo;
    if (_error.isNotEmpty) {
      cuerpo = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _error,
            key: const ValueKey('dats-error'),
            style: TextStyle(color: t.colorScheme.error),
          ),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _cargar, child: Text(tr('Volver a intentarlo'))),
        ],
      );
    } else if (lista == null) {
      cuerpo = Row(
        children: [
          const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: 12),
          Expanded(child: Text(tr('Mirando la lista en GitHub…'))),
        ],
      );
    } else {
      cuerpo = Scrollbar(
        thumbVisibility: true,
        child: ListView(
          primary: true,
          padding: const EdgeInsets.only(right: 12),
          children: [
            for (final c in ColeccionDats.values)
              if (visibles.any((d) => d.coleccion == c)) ...[
                cabecera(c),
                for (final d in visibles.where((d) => d.coleccion == c)) fila(d),
              ],
            if (visibles.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(tr('Ninguna consola con ese nombre.'), textAlign: TextAlign.center),
              ),
          ],
        ),
      );
    }

    return AlertDialog(
      icon: const Icono(Icons.download_outlined),
      title: Text(tr('Bajar o actualizar los DAT')),
      content: SizedBox(
        width: anchoAviso(context, 620),
        height: (tam.height * 0.62).clamp(220.0, 640.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr(
                'De libretro-database (GitHub), siempre al día: No-Intro para cartuchos y Redump para discos. Marca '
                'las consolas que tengas; solo se baja lo que falta o ha cambiado.',
              ),
              style: t.textTheme.bodySmall,
            ),
            Text(tr('Carpeta: {c}', {'c': rutaLegible(lugarVisible(widget.carpeta))}), style: t.textTheme.bodySmall),
            if (lista != null) ...[
              const SizedBox(height: 6),
              TextField(
                key: const ValueKey('dats-filtro'),
                controller: _filtro,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icono(Icons.search),
                  hintText: tr('Buscar una consola (p. ej. «Game Boy»)'),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 4),
            Expanded(child: cuerpo),
            if (_bajando) ...[
              const SizedBox(height: 6),
              LinearProgressIndicator(value: _total == 0 ? null : _hechos / _total),
              Text(
                tr('Bajando «{dat}» ({i} de {n})…', {'dat': _actual, 'i': _hechos + 1, 'n': _total}),
                key: const ValueKey('dats-progreso'),
              ),
            ] else if (_resumen != null) ...[
              const SizedBox(height: 6),
              Text(
                _resumen!,
                key: const ValueKey('dats-resumen'),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              for (final e in _fallos.take(3)) Text(e, style: TextStyle(color: t.colorScheme.error)),
            ] else if (lista != null) ...[
              const SizedBox(height: 6),
              Text(
                porBajar.isEmpty
                    ? tr('Nada que bajar: marca las consolas que quieras.')
                    : tr('Se bajarán {n} ({tam}).', {'n': porBajar.length, 'tam': tamanoLegible(bytes)}),
                key: const ValueKey('dats-cuenta'),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (_bajando)
          TextButton(onPressed: _parar ? null : () => setState(() => _parar = true), child: Text(tr('Parar')))
        else
          TextButton(onPressed: () => Navigator.pop(context, _bajados), child: Text(tr('Cerrar'))),
        FilledButton.icon(
          key: const ValueKey('dats-bajar'),
          onPressed: _bajando || porBajar.isEmpty ? null : _bajar,
          icon: const Icono(Icons.download_outlined),
          label: Text(porBajar.isEmpty ? tr('Bajar') : tr('Bajar ({n})', {'n': porBajar.length})),
        ),
      ],
    );
  }
}
