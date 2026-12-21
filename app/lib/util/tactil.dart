// TotalTeca 2026 – pantallas táctiles (Android): qué forma tiene la pantalla y la pulsación larga como botón derecho.
// Diseño aprobado por el usuario el 20/12/2026: móvil = un panel cada vez con la barra de módulos abajo (en
// horizontal, a la izquierda); tableta = módulos en una columna a la izquierda, árbol y lista a la vez.
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

enum Forma { escritorio, tableta, movil }

/// Forma de la pantalla: en Windows, escritorio; en Android, tableta si el lado corto mide 600 o más.
Forma formaPantalla(BuildContext context) {
  if (!esTactil(context)) return Forma.escritorio;
  return MediaQuery.sizeOf(context).shortestSide >= 600 ? Forma.tableta : Forma.movil;
}

/// En Android (táctil): mantener pulsado hace lo que el botón derecho en Windows.
bool esTactil(BuildContext context) => Theme.of(context).platform == TargetPlatform.android;

Offset _ultimoToque = Offset.zero;
bool _vigilando = false;

/// Apunta dónde se toca la pantalla, para abrir el menú de una pulsación larga en ese sitio.
void vigilarToques() {
  if (_vigilando) return;
  _vigilando = true;
  GestureBinding.instance.pointerRouter.addGlobalRoute((e) {
    if (e is PointerDownEvent) _ultimoToque = e.position;
  });
}

/// Para el `onLongPress` de un InkWell: llama a lo que haría el botón derecho, en el sitio donde se pulsó.
/// Fuera de Android no hace nada (con el ratón, mantener pulsado no abre menús).
VoidCallback? pulsacionLarga(BuildContext context, GestureTapDownCallback? botonDerecho) {
  if (botonDerecho == null || !esTactil(context)) return null;
  return () => botonDerecho(TapDownDetails(globalPosition: _ultimoToque, kind: PointerDeviceKind.touch));
}

/// En táctil no hay teclado: quita de un texto de ayuda los atajos «(Ctrl+Z)», «(F5)», «(Supr)»…
String sinAtajos(BuildContext context, String texto) => esTactil(context)
    ? texto.replaceAll(RegExp(r' ?\((?:Ctrl|Mayús|Alt|Shift|F\d|Supr|Del|Esc|Intro|Enter)[^)]*\)'), '')
    : texto;
