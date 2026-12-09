# TotalTeca 2026 – Catalogador Y Gestor Multimedia

Aplicación gratuita para uso personal que une en un solo programa el catálogo de
CD Bank Cataloguer, el ripeo y la conversión de Easy CD-DA Extractor y el
etiquetado de Tag&Rename, con mejoras propias, vídeo y juegos.

**Creado por K4rNyX, junto con Claude (Anthropic).**
Versión interna: 1.0.0 (20261207).

TotalTeca no está afiliado a CD Bank Cataloguer, Easy CD-DA Extractor / EZ CD
Audio Converter, Tag&Rename, HandBrake ni Wondershare UniConverter; sus nombres
pertenecen a sus dueños.

## Estado

Fase 1 (catálogo) en desarrollo.

| Parte | Estado |
| --- | --- |
| Núcleo del catálogo (SQLite + búsqueda de texto completo) | Hecho y probado |
| Importación de catálogos de CD Bank (.cba) | Hecho y probado |
| Búsqueda avanzada (frase exacta, excluir, cualquiera, comodín, sin tildes, dentro de una carpeta) | Hecho y probado |
| Guardar el catálogo en un solo formato comprimido (.tteca) | Hecho y probado |
| Leer unidades y carpetas (espejo), sin el fallo de CD Bank con carpetas sueltas | Hecho y probado |
| Informes (HTML, CSV, texto, RTF, Excel, Word, LibreOffice) | Hecho y probado |
| Préstamos, ubicaciones, plantillas y nombres alternativos | Hecho y probado |
| Duplicados, comparar unidades, álbumes incompletos, planificador de copias | Hecho y probado |
| Huellas e integridad de copias; verificación de ROMs (No-Intro/Redump) | Hecho y probado |
| Etiquetado: renombrado, limpieza, numeración, buscar/reemplazar, deshacer (sin leer audio aún) | Hecho y probado |
| Pantallas de Windows 10/11 (Flutter): catálogo, búsqueda, importar CD Bank, añadir/actualizar unidades, informes | Hecho; compilado y probado en GitHub |
| Versión portable (pendrive, sin instalar) | Hecho: la genera GitHub |
| Instalador | Pendiente |
| Pantallas de Android | Pendiente (fase 6) |

## Estructura

```
app/            Pantallas (Flutter): usa el núcleo a través de totalteca.dll
core/           Núcleo común en C++ (lo usan todas las versiones)
  include/      Cabeceras públicas
  src/          Código del núcleo
  tools/ttcli   Herramienta de línea de órdenes para pruebas
  tests/        Pruebas automáticas
.github/        Compilación automática en Windows 64 bits (y pruebas rápidas en Linux)
```

## Compilar el núcleo

Requiere CMake 3.20 o superior y un compilador de C++17. SQLite y zlib se
descargan y se incluyen automáticamente.

```
cmake -S core -B build
cmake --build build --config Release
ctest --test-dir build -C Release
```

## Compilar la aplicación de Windows

Requiere Flutter (canal estable), Visual Studio 2022 con «Desarrollo para el
escritorio con C++» y CMake. La compilación de Flutter compila también el
núcleo y deja `totalteca.dll` junto a `TotalTeca.exe`.

```
cd app
flutter build windows --release
```

El programa queda en `app/build/windows/x64/runner/Release/`. GitHub genera en
cada cambio la **versión portable** (pestaña «Actions», artefacto
«TotalTeca-Windows-x64-portable»): no se instala, funciona desde un pendrive,
lleva dentro las bibliotecas de Visual C++ y, gracias a `portable.txt`, guarda
los ajustes en su propia carpeta. Los catálogos recientes de la misma unidad se
guardan con ruta relativa, así que siguen valiendo aunque cambie la letra.

Pruebas de las pantallas con el núcleo real (en Linux, para desarrollo):

```
cmake -S core -B build -DTT_SYSTEM_DEPS=ON && cmake --build build
cd app && TOTALTECA_LIB=../build/libtotalteca.so flutter test
```

## Probar con un catálogo de CD Bank

```
ttcli importar  "Mi catálogo.cba" mi_catalogo.tteca
ttcli resumen   mi_catalogo.tteca
ttcli buscar    mi_catalogo.tteca "\"super mario 64\""
ttcli buscar    mi_catalogo.tteca "larry -traduccion" --ext zip,7z
ttcli guardar-comprimido mi_catalogo.tteca mi_catalogo.ttecaz
```

## Documentación

- Requisitos aprobados: documento «TotalTeca 2026 – Documento de requisitos».
