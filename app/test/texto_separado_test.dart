import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:totalteca/pantallas/texto_separado.dart';

void main() {
  test('dos trozos cortos en la misma línea van separados por tabulador', () {
    expect(separadorEntre(const Rect.fromLTWH(0, 0, 80, 20), const Rect.fromLTWH(100, 2, 200, 20)), '\t');
  });
  test('una viñeta junto a un párrafo largo sigue en la misma línea', () {
    expect(separadorEntre(const Rect.fromLTWH(0, 0, 10, 20), const Rect.fromLTWH(20, 0, 600, 120)), '\t');
  });
  test('dos columnas altas una al lado de otra van en líneas distintas', () {
    expect(separadorEntre(const Rect.fromLTWH(0, 0, 300, 400), const Rect.fromLTWH(320, 0, 300, 300)), '\n');
  });
  test('trozos a distinta altura van en líneas distintas', () {
    expect(separadorEntre(const Rect.fromLTWH(0, 0, 80, 20), const Rect.fromLTWH(0, 30, 80, 20)), '\n');
  });
}
