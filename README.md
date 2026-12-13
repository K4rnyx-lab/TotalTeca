# TotalTeca 2026 – Catalogador Y Gestor Multimedia

Programa gratuito para uso personal, para Windows 10 y 11 de 64 bits, que guarda en un **catálogo** la lista de todo
lo que tienes en tus discos duros, pendrives, tarjetas, CD, DVD y Blu-ray: carpetas, archivos, tamaños, fechas y, en
la música y los vídeos, sus datos. Así sabes qué hay en cada disco y encuentras cualquier archivo aunque ese disco no
esté conectado. Solo **lee** tus discos: nunca borra, mueve ni cambia nada en ellos.

**Creado por KnX & Claude (Anthropic).** Versión 1.0.0.

## Qué hace

- Catálogos en un solo archivo comprimido (`.tteca`); varios abiertos a la vez.
- Importa catálogos de **CD Bank** (`.cba`) con sus grupos, unidades y archivos.
- Añade discos, pendrives, CD, DVD y Blu-ray enteros o solo las carpetas que elijas; los vuelve a leer para
  ponerlos al día y avisa al conectar una unidad o meter un disco.
- CD de audio con datos y carátulas de MusicBrainz; música y vídeos con duración, calidad, códecs y etiquetas.
- Grupos, arrastrar y ordenar; etiquetas de colores, valoración con estrellas y notas.
- **Buscar** con filtros y búsquedas guardadas, **Duplicados**, **Estadísticas** con gráficos y **Préstamos** y
  ubicaciones.
- Informes en Excel, Word, Texto, CSV, HTML, RTF y LibreOffice (Writer y Calc).
- Deshacer y rehacer, copia de seguridad al guardar, tema claro u oscuro.
- Visita guiada la primera vez, ayuda con F1 en cada pantalla y manual en PDF.

Todo esto, con los requisitos, la versión portable y los primeros pasos, está explicado para quien usa el programa en
[`distribucion/Léeme.txt`](distribucion/Léeme.txt), que va junto al programa.

## Descargar

En la [página de versiones](https://github.com/K4rnyx-lab/TotalTeca/releases/latest) (sin cuenta de GitHub), elige una:

- **TotalTeca 2026 1.0 - Instalador (Windows 64 bits).exe**: lo instala en la carpeta o unidad que elijas, solo para
  ti o para todos los usuarios, con acceso en el menú Inicio y doble clic en los catálogos.
- **TotalTeca 2026 1.0 - Portable (Windows 64 bits).zip**: sin instalar; vale en un pendrive.

Si Windows dice «Windows protegió su PC», pulsa «Más información» → «Ejecutar de todas formas» (el programa no lleva
firma digital). Las compilaciones de prueba de cada cambio siguen en la pestaña «Actions».

## Estado

Versión 1.0 de Windows (catálogo) publicada el 13/12/2026, con instalador y portable. Más adelante: versión en inglés,
versión para Android y «TotalTeca 2026 Multimedia Suite» (ripeo, conversión, etiquetado, vídeo y juegos), del mismo
código.

TotalTeca no está afiliado a CD Bank Cataloguer, Easy CD-DA Extractor / EZ CD Audio Converter, Tag&Rename, HandBrake
ni Wondershare UniConverter; sus nombres pertenecen a sus dueños.

## Para desarrolladores

### Estructura

```
app/            Pantallas (Flutter): usa el núcleo a través de totalteca.dll
core/           Núcleo común en C++ (lo usan todas las versiones)
  include/      Cabeceras públicas
  src/          Código del núcleo
  tools/ttcli   Herramienta de línea de órdenes para pruebas
  tests/        Pruebas automáticas
.github/        Compilación automática en Windows 64 bits (y pruebas rápidas en Linux)
```

### Compilar el núcleo

Requiere CMake 3.20 o superior y un compilador de C++17. SQLite y zlib se
descargan y se incluyen automáticamente.

```
cmake -S core -B build
cmake --build build --config Release
ctest --test-dir build -C Release
```

### Compilar la aplicación de Windows

Requiere Flutter (canal estable), Visual Studio 2022 con «Desarrollo para el
escritorio con C++» y CMake. La compilación de Flutter compila también el
núcleo y deja `totalteca.dll` junto a `TotalTeca.exe`.

```
cd app
flutter build windows --release
```

El programa queda en `app/build/windows/x64/runner/Release/`. GitHub genera en
cada cambio la **versión portable** (pestaña «Actions», artefacto
«TotalTeca-versión-fecha-nNNN-Windows-x64-portable», con el manual en PDF y `distribucion/Léeme.txt`): no se instala, funciona desde un pendrive,
lleva dentro las bibliotecas de Visual C++ y, gracias a `portable.txt`, guarda
los ajustes en su propia carpeta. Los catálogos recientes de la misma unidad se
guardan con ruta relativa, así que siguen valiendo aunque cambie la letra.

En la misma compilación sale el **instalador** (artefacto «…-Windows-x64-instalador»), hecho con Inno Setup a partir
de `distribucion/TotalTeca.iss` con los mismos archivos que la portable, sin `portable.txt`. Para publicar una versión
en la página de versiones: pestaña «Actions» → «Compilar y probar» → «Run workflow» con «Publicar» marcado (crea la
etiqueta `vX.Y.Z` con la portable, el instalador y `distribucion/notas-version.md`).

Pruebas de las pantallas con el núcleo real (en Linux, para desarrollo):

```
cmake -S core -B build -DTT_SYSTEM_DEPS=ON && cmake --build build
cd app && TOTALTECA_LIB=../build/libtotalteca.so flutter test
```

### Probar con un catálogo de CD Bank

```
ttcli importar  "Mi catálogo.cba" mi_catalogo.tteca
ttcli resumen   mi_catalogo.tteca
ttcli buscar    mi_catalogo.tteca "\"super mario 64\""
ttcli buscar    mi_catalogo.tteca "larry -traduccion" --ext zip,7z
ttcli guardar-comprimido mi_catalogo.tteca mi_catalogo.ttecaz
```

### Documentación

- Requisitos aprobados: documento «TotalTeca 2026 – Documento de requisitos».
