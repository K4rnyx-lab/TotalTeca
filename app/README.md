# TotalTeca 2026 – pantallas (Flutter)

Aplicación de Windows 10/11 que usa el núcleo (`../core`) a través de
`totalteca.dll` (`core/include/totalteca/capi.h`). Ver el README principal para
compilar y probar.

- `lib/nucleo/` enlace con el núcleo (dart:ffi) y la clase `Catalogo`.
- `lib/estado.dart` estado de la ventana (árbol, selección, ajustes).
- `lib/pantallas/` ventana principal, Catálogo, Buscar, Informes y diálogos.
