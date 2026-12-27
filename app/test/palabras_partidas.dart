// Busca textos partidos a media palabra: una palabra más ancha que el sitio de su texto (Flutter la corta letra a
// letra, como «Consult / a rápida» o «Se ha cone / ctado» en el A55 en horizontal, APK 36). No cuentan los textos de
// una sola línea con «…» ni las palabras muy largas que no caben nunca (rutas, huellas, direcciones web).
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> palabrasPartidas(WidgetTester tester) {
  final r = <String>{};
  for (final rp in tester.allRenderObjects.whereType<RenderParagraph>()) {
    if (!rp.attached || !rp.hasSize || rp.maxLines == 1 || !rp.softWrap) continue;
    if (!_visible(rp)) continue;
    final ancho = rp.constraints.maxWidth;
    if (!ancho.isFinite || ancho <= 0) continue;
    final todo = rp.text.toPlainText();
    void mirar(InlineSpan s, TextStyle? heredado) {
      if (s is! TextSpan) return;
      final estilo = heredado?.merge(s.style) ?? s.style;
      for (final palabra in (s.text ?? '').split(RegExp(r'\s+'))) {
        if (palabra.isEmpty || palabra.length > 20 || RegExp(r'[/\\@]|\d{5,}').hasMatch(palabra)) continue;
        final tp = TextPainter(
          text: TextSpan(text: palabra, style: estilo),
          textDirection: rp.textDirection,
          textScaler: rp.textScaler,
          locale: rp.locale,
        )..layout();
        if (tp.width > ancho + 0.5) {
          r.add(
            '«$palabra» (${tp.width.round()} px en ${ancho.round()} px) en «${todo.length > 60 ? '${todo.substring(0, 60)}…' : todo}»',
          );
        }
        tp.dispose();
      }
      for (final h in s.children ?? const <InlineSpan>[]) {
        mirar(h, estilo);
      }
    }

    mirar(rp.text, null);
  }
  return r.toList();
}

/// Lo que está debajo de un Opacity a 0 (las tarjetas invisibles de Inicio que fijan el alto) no se ve.
bool _visible(RenderObject o) {
  for (RenderObject? x = o.parent; x != null; x = x.parent) {
    if (x is RenderOpacity && x.opacity == 0) return false;
    if (x is RenderOffstage && x.offstage) return false;
  }
  return true;
}
