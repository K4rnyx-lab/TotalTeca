# Versión portable y dónde se guarda todo

## Versión portable

La versión portable no se instala: descomprime el ZIP en una carpeta (o en un pendrive) y abre **TotalTeca.exe**. Funciona en Windows 10 y 11 de 64 bits.

Mientras el archivo **portable.txt** esté junto al programa:

- Los ajustes se guardan en la carpeta **ajustes**, junto al programa, y no en el PC.
- Los catálogos recientes que estén en el mismo pendrive se recuerdan con rutas relativas, así siguen funcionando aunque el pendrive cambie de letra.
- Las copias de seguridad se guardan en la carpeta **Copias de seguridad**, junto al programa.

Si descomprimes una versión portable nueva al lado de otra carpeta TotalTeca, la nueva hereda sus ajustes.

## Versión instalada

- Ajustes: en la carpeta de datos de tu usuario de Windows.
- Copias de seguridad: **Documentos\TotalTeca\Copias de seguridad**.

## Mientras trabajas

Los catálogos abiertos se usan desde una copia en la carpeta temporal de Windows (**%TEMP%\TotalTeca**). Se borra sola al cerrar.

## Google Drive

Si usas **Google Drive para escritorio**, tu Drive aparece como una unidad más en Windows: puedes abrir y guardar catálogos y archivos .cba directamente allí.
