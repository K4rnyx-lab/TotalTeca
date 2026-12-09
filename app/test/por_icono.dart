// Busca un icono tanto si se pinta con su dibujo de color (Icono) como con Icon
// (sin contar dos veces el Icon que pinta un Icono sin dibujo).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/pantallas/emoji.dart';

Finder porIcono(IconData icono) => find.byElementPredicate((e) {
  final w = e.widget;
  if (w is Icono) return w.icon == icono;
  if (w is! Icon || w.icon != icono) return false;
  var dentro = false;
  e.visitAncestorElements((a) {
    if (a.widget is Icono) dentro = true;
    return !dentro && a.widget is! Icon;
  });
  return !dentro;
});
