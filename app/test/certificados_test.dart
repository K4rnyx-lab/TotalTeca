import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('los certificados raíz del programa se cargan y traen el de Let\'s Encrypt (MusicBrainz)', () {
    final pem = File('assets/certificados/raices.pem').readAsBytesSync();
    expect(String.fromCharCodes(pem).contains('ISRG Root X1'), isTrue);
    expect(() => SecurityContext(withTrustedRoots: false)..setTrustedCertificatesBytes(pem), returnsNormally);
  });
}
