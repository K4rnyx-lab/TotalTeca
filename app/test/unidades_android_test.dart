// Android: el número de serie que da el sistema, escrito como Windows, para reconocer la misma unidad en los dos.
import 'package:flutter_test/flutter_test.dart';
import 'package:totalteca/util/unidades_android.dart';

void main() {
  test('número de serie como en Windows', () {
    expect(serieComoWindows('1234-abcd'), '1234ABCD'); // FAT32 y exFAT
    expect(serieComoWindows('0123456789ABCDEF'), '89ABCDEF'); // NTFS: Windows da los 8 últimos
    expect(serieComoWindows(''), '');
    expect(serieComoWindows('UsbDriveA'), 'USBDRIVEA'); // lo que no es un número se deja
  });
}
