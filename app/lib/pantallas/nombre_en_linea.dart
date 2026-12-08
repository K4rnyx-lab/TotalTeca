// TotalTeca 2026 – cambiar un nombre en la misma fila, como en el Explorador de Windows
// (un clic sobre lo que ya está seleccionado, o F2).
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Cuadro de texto que sustituye al nombre mientras se cambia. Intro o hacer clic fuera
/// acepta; Esc cancela. [alTerminar] recibe el nombre nuevo, o null si se canceló o no cambió.
class NombreEnLinea extends StatefulWidget {
  const NombreEnLinea({super.key, required this.inicial, required this.alTerminar, this.sinExtension = false});
  final String inicial;
  final void Function(String? nombre) alTerminar;

  /// Seleccionar el nombre sin la extensión (archivos), como hace Windows.
  final bool sinExtension;

  @override
  State<NombreEnLinea> createState() => _NombreEnLineaState();
}

class _NombreEnLineaState extends State<NombreEnLinea> {
  late final _texto = TextEditingController(text: widget.inicial);
  final _foco = FocusNode();
  bool _terminado = false;

  @override
  void initState() {
    super.initState();
    final punto = widget.inicial.lastIndexOf('.');
    _texto.selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.sinExtension && punto > 0 ? punto : widget.inicial.length,
    );
    _foco.addListener(() {
      if (!_foco.hasFocus) _terminar(_texto.text);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _foco.requestFocus();
    });
  }

  @override
  void dispose() {
    _terminado = true; // si la fila desaparece, no se aplica nada
    _texto.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _terminar(String? nombre) {
    if (_terminado) return;
    _terminado = true;
    final n = nombre?.trim();
    widget.alTerminar(n == null || n.isEmpty || n == widget.inicial ? null : n);
  }

  @override
  Widget build(BuildContext context) => Focus(
    onKeyEvent: (_, ev) {
      if (ev is KeyDownEvent && ev.logicalKey == LogicalKeyboardKey.escape) {
        _terminar(null);
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    },
    child: TextField(
      controller: _texto,
      focusNode: _foco,
      onSubmitted: _terminar,
      style: DefaultTextStyle.of(context).style,
      decoration: const InputDecoration(
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        border: OutlineInputBorder(),
      ),
    ),
  );
}
