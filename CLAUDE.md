# TotalTeca 2026 – notas para continuar el proyecto

Proyecto personal y gratuito de **K4rNyX** (usuario de GitHub K4rnyx-lab; en el programa, manual y archivos
firma como **«KnX»**, decidido el 09/12/2026), creado
junto con Claude. Toda la comunicación con el usuario es en **castellano**.

## Qué es

TotalTeca 2026 – Catalogador Y Gestor Multimedia: une el catálogo de CD Bank
Cataloguer, el ripeo/conversión de Easy CD-DA Extractor y el etiquetado de
Tag&Rename, más vídeo (estilo HandBrake/UniConverter) y juegos/ROMs
(ScreenScraper, No-Intro/Redump, RetroBat).

Requisitos aprobados por el usuario el 07/12/2026 en el documento
«TotalTeca 2026 – Documento de requisitos» (enlace privado: en la memoria del proyecto).

## Decisiones fijas

- Núcleo común en C++17 (`core/`), SQLite con FTS5 y zlib incluidos.
- Interfaz: Flutter (Windows 10/11 x64 y ARM, Android APK).
- Descartado el 07/12/2026 para acortar el desarrollo: edición clásica (Qt, Windows 7/8 y 32 bits), versión para Linux y versión web para iPhone/iPad. Sin Windows XP/Vista/7/8 ni 32 bits.
- Linux solo se usa como entorno de desarrollo y pruebas del núcleo, no como producto.
- Windows: instalador y versión portable (el usuario prefiere «portable», no «portátil»).
- Interfaz amigable al estilo Easy CD-DA, no al de CD Bank.
- Icono (opción 7, elegida por el usuario el 11/12/2026): cuadrado redondeado verde azulado con degradado (#14928A→#0B5D57),
  disco claro con brillo, «T» ámbar (#F59E0B) con relieve y, abajo a la derecha, círculo rojo teja (#B5574E) con aro claro y
  triángulo de reproducir blanco (se ve también a 16 px). Original: `app/assets/totalteca.svg`; de él salen el .ico, Android,
  `assets/totalteca.png` (portada del manual) y `pantallas/logo.dart` (mismo dibujo en CustomPaint).
- Extensión de catálogo: solo .tteca, comprimido con zstd (decisión del 09/12/2026, que sustituye a la del 08/12 con
  .ttecadb sin comprimir); el formato se reconoce por el contenido y se siguen abriendo los .tteca antiguos (zlib).
- Versión: TotalTeca 2026, versión interna 1.0.0 (20261207).
- No se incluye descifrado de DVD/Blu-ray protegidos ni se recomiendan programas para ello: solo aviso y alternativas legales.
- Desarrollo en 6 fases: 1 catálogo · 2 etiquetado · 3 audio · 4 juegos · 5 vídeo · 6 móvil y extras.

## Estado (07/12/2026)

Núcleo de la fase 1 terminado: base de datos, importación de CD Bank (.cba),
búsqueda avanzada, guardado .tteca/.ttecaz, lectura de unidades (espejo por unidad +
ruta), informes en 8 formatos, préstamos/ubicaciones/plantillas/alias,
duplicados y planificador de copias, huellas e integridad. Adelantado de fases
2 y 4: herramientas de etiquetado (sin leer audio) y verificación de ROMs con
DAT. Pantallas de Windows (Flutter, en `app/`) hechas el 07/12/2026: ventana al
estilo Easy CD-DA (barra de módulos; árbol de grupos/unidades/carpetas, lista y
ficha rápida), búsqueda avanzada, importar CD Bank, añadir/actualizar unidades
(localiza la unidad conectada por número de serie), nuevo grupo, informes en 8
formatos (orden: Excel, Word, Texto, CSV, HTML, RTF, LibreOffice; la «Lista de archivos»
con subcarpetas sale en árbol por niveles o como lista con columna «Carpeta»), iconos y
colores de texto por tipo de archivo, tema claro/oscuro, atajos de teclado. Botón derecho en
grupos/unidades/carpetas/archivos: cambiar nombre (F2 o clic sobre lo ya seleccionado, en la misma fila como en Windows), mover a otro grupo, eliminar del catálogo
(Supr, siempre con confirmación) y Propiedades (Alt+Intro); guardado manual
(decisión del usuario, 07/12/2026: se trabaja en una copia en %TEMP%\TotalTeca y el catálogo
solo cambia al pulsar Guardar; al cerrar pregunta (en Windows, el runner intercepta WM_CLOSE y pregunta por
el canal «totalteca/ventana», porque el aviso de cierre de Flutter no llegaba); «Guardar como» pasa a ese archivo, como Word);
limpieza de recientes.
Añadir: se elige catálogo (este, otro o uno nuevo) y grupo (o se crea uno); con casillas se
eligen una o varias carpetas de la unidad (cada una con todo su contenido), como una sola unidad
que recuerda la selección (formato v3, `units.only_paths`; «Actualizar» relee solo esas) o una
unidad por carpeta. Copiar/mover unidades o carpetas a otro catálogo o grupo.
Aviso al conectar una unidad o meter un disco (ver/actualizar si ya está, o añadirla), desactivable
en el menú de tema. Al leer una unidad se anota el soporte (extraíble, disco duro, CD/DVD). GitHub compila la versión
portable de Windows (con bibliotecas de Visual C++ y `portable.txt`: ajustes en
`ajustes\` junto al .exe y recientes relativos). Pendiente de la fase 1: instalador; mejoras posibles:
progreso real de lectura (el núcleo tiene ScanOptions.progress, falta en capi.h),
varios catálogos en pestañas, tutorial inicial; excluir del aviso de unidad conectada las unidades
en la nube (Google Drive para escritorio y similares), pedido por el usuario el 07/12/2026.

Desarrollo en este entorno: sqlite.org está bloqueado, así que el núcleo se
compila con `-DTT_SYSTEM_DEPS=ON` (libsqlite3-dev, zlib1g-dev). Flutter se instala
en /opt/flutter (no persiste entre sesiones). La app usa `package:material_ui`
(Flutter 3.50 marca obsoleto `package:flutter/material.dart`). Tamaños en
pantalla en unidades decimales, igual que los informes del núcleo.

Trabajo en paralelo: el usuario aceptó usar ayudantes para partes
independientes, avisándole antes con el gasto estimado (medidas en la memoria del proyecto).

Bloque 1 de correcciones (08/12/2026): aviso de unidad persistente (también en Inicio), abrir el último
catálogo al arrancar (desactivable), botón «Inicio» siempre disponible, menú de la raíz (cambiar nombre,
cerrar, eliminar el archivo a la papelera con doble confirmación), informes con carpeta elegida y diálogo
«Informe creado», carpetas en negrita en informes en lista, copiar/mover con casilla «Quitar del origen»,
fechas en Propiedades, nombre sugerido para discos sin etiqueta. El ZIP portable lleva versión, fecha y
número de compilación en el nombre; la portable nueva hereda los ajustes de la carpeta TotalTeca* vecina.
Plan acordado: bloque 2 arrastrar y ordenar (alfabético, manual, tamaño, fecha, tipo); bloque 3 varios
catálogos en el mismo árbol; bloque 4 expulsar/quitar con seguridad e iconos por tipo de disco; bloque 5
mejoras (consultar antes). El usuario pide que se le consulte paso a paso qué probar y cada propuesta.

Bloque 1b (08/12/2026, tras las pruebas del usuario): esquema v4 (`entries.duration`, `entries.comment`);
SetErrorMode para que un lector sin disco no bloquee; en la lista de la derecha un clic selecciona y doble
clic entra (el árbol sigue igual); más fechas en Propiedades («Sin fecha (importado de CD Bank)» si falta);
barra grande de progreso al abrir (se mantiene la copia de trabajo: el usuario dijo NO a la apertura rápida);
Audio CD (soporte 5) y CD mixto (6) con pistas y duración en vez de .cda (sin CD-Text ni MusicBrainz: eso es
del módulo de ripeo); aviso de disco en blanco (luego ofrecerá «Grabar…»); panel «Unidades conectadas» bajo el
árbol y en Inicio con Añadir/Actualizar/Ver/Expulsar o quitar con seguridad; «Todos los archivos (*.*)» en
todos los diálogos; columnas de la lista al estilo Easy CD-DA (ordenar con un clic, menú del encabezado con
casillas por grupos Básicas/Ubicación/Multimedia/Del catálogo, anchos guardados); selección múltiple con el
botón «Seleccionar» (casillas solo en ese modo), Ctrl+clic, Mayús+clic y botón derecho, e informe «Lo que
elijas» (`tt_report_selection`, varios catálogos, contenedores en negrita con «Catálogo:/Grupo:/Unidad:/Carpeta:»).
Pendiente de respuesta del usuario: pasos del fallo del grupo que desaparece y el punto de USBDISK.
Mejora futura acordada (08/12/2026): un tercer modo de casillas como «Casillas de elementos» del Explorador
de Windows (la casilla sale al pasar el ratón por la fila o en las filas ya marcadas).
Decisión del usuario (08/12/2026): dos versiones compiladas del mismo código. «TotalTeca 2026» pasa a ser la
versión de solo catalogación; la completa (ripeo, conversión, etiquetado, juegos, vídeo) se llamará
«TotalTeca 2026 Multimedia Suite». Sin macOS. Propuesto, pendiente de confirmar: inglés tras los arreglos del bloque actual,
Linux como tercer sistema y Android empezando por consultar y buscar.
Decisiones del 08/12/2026 (pruebas de 13 puntos): .tteca = comprimido (el .ttecadb sin comprimir se quitó el
09/12/2026); el formato se reconoce por el contenido. CD de audio: datos de MusicBrainz (título, artista, año,
pistas, código de barras, carátula) automáticos y desactivables; solo los discos que estén en su base. Sin
aviso al conectar un lector vacío. El bloque 3 (varios catálogos en el árbol) se adelanta tras los arreglos.
Nombre de la versión completa, elegido por el usuario: «TotalTeca 2026 Multimedia Suite».
Idioma: se elige en el primer arranque y se cambia en Inicio, junto con el color del tema; inglés antes que Android.
Mejoras aceptadas por el usuario (08/12/2026): copia de seguridad automática al guardar (hecha: 3 últimas en
«Copias de seguridad de TotalTeca» junto al catálogo); estadísticas con gráficos; aviso de unidades sin actualizar
hace tiempo al conectarlas; búsquedas guardadas. En las búsquedas deben salir todas las copias de un archivo
(ya salen; se marcan con «N copias»). También aceptada la pantalla de duplicados (con informe).
Pedido por el usuario (08/12/2026): al catalogar vídeos, leer sus propiedades (duración, códecs usados, etc.)
para las columnas Multimedia: el núcleo lee solo la cabecera (MP4/MOV, MKV/WebM, AVI): duración, resolución, códecs
de vídeo y audio, canales, bitrate; desactivable al añadir. También para audio (MP3, FLAC, M4A…): duración, bitrate,
frecuencia y canales (las etiquetas siguen siendo del módulo de Etiquetado). Aprobado por el usuario.

Bloque 1d (08/12/2026, pruebas de 20 puntos): copias de seguridad 1 por defecto, ajustable 0-3 en el menú de tema;
módulos de la versión completa ocultos (`--dart-define=SUITE_MULTIMEDIA=true` los muestra; `nombrePrograma`);
unidad elegida resaltada en el panel; desmarcar algo dentro de una carpeta marcada (se marcan por separado las demás);
cancelar la importación de CD Bank; ayuda al pasar el ratón junto al cursor (`AyudaRaton`, como Windows);
todas las columnas (también «Nombre» y la lista de grupos) se estrechan y ajustan con doble clic; selección como
Windows (clic simple o en el hueco desmarca, Mayús reemplaza, botón derecho fuera de lo marcado lo deja solo);
Buscar con tabla `Tabla<T>` (ordenar, ajustar columnas, Ubicación/Unidad/Tipo/Extensión/Copias) y botones Limpiar/Cerrar;
«Lo que elijas» hasta archivos, casillas a medias, columnas ajustables y alto fijo.

## Formato .cba de CD Bank (resumen)

zlib → contenedor «CBA This file is a cdbank archive.» con archivos internos
(nombre Pascal de 24 bytes + uint32). Cada .dat es una tabla autodescrita:
"Ver" + double + nº de campos + (uint32 tamaño, uint16 tipo, uint16 long. nombre,
nombre) y registros. Cadenas: uint32 longitud + bytes cp1252. Resto: 1 byte de
presencia + valor de tamaño fijo (ocupa su tamaño aunque esté vacío). Fechas:
tipo 9 = ordinal de días; tipo 11 = milisegundos desde 01/01/0001 (día 1).
Ver `core/src/cdbank.cpp`.

## Notas

- Los catálogos reales del usuario contienen datos personales: nunca se suben al repositorio (.gitignore).
- macOS no está en la compilación automática (no hay versión Mac y cuesta 10× minutos).

Bloque 1e (08/12/2026, pruebas de 21 puntos): copias de seguridad junto al programa (portable: `Copias de seguridad`
en la carpeta del programa; instalada: `Documentos\TotalTeca\Copias de seguridad`); al importar un .cba con un
catálogo del mismo nombre se pregunta (Cancelar / Añadir igualmente / Reemplazar, el antiguo a la papelera) y se
importa en un catálogo temporal (cancelar no deja nada); Buscar: X dentro de la barra para limpiar, Esc no borra
nada, lista desplegable de las 50 últimas búsquedas bajo la barra (X a la derecha de cada una, sin confirmar, como Amazon; «Borrar el historial de
búsquedas» con confirmación), como Chrome/Explorador/Spotify; informe «Lo que elijas» con niveles de carpeta en negrita.
Bloque 3 hecho (08/12/2026): varios catálogos abiertos a la vez (`SesionCatalogo` en estado.dart; EstadoApp
reenvía al activo). Abrir, crear o importar no cierra los demás; todos salen en el árbol (nombre en negrita,
«sin guardar»); clic en una fila de otro catálogo lo hace el activo; al salir pregunta por cada uno con cambios;
al arrancar se abren todos los que estaban abiertos; informes «Lo que elijas» con marcas de todos (botones por
catálogo); Copiar/Mover y Añadir a otro catálogo abierto usan el mismo (sin guardar solo); unidades conectadas se
buscan en todos. Buscar sigue siendo del catálogo activo. Prueba: app/test/varios_catalogos_test.dart.
Decisión del usuario (08/12/2026): todo lo pendiente (propuestas 1-7, mejoras aceptadas, MusicBrainz, bloques 2 y 4,
inglés) entra ANTES de la versión 1.0. Orden: terminar todo → portable para pruebas (no pasar enlaces de prueba
hasta entonces) → cuando pase las pruebas, instalador. Audio/vídeo: también etiquetas (título, artista, álbum,
año, género) como el Explorador de Windows; núcleo en `core/include/totalteca/media.hpp` (en curso).
Hecho 08/12/2026 (tarde): iconos y colores por soporte (Blu-ray solo en pantalla, `soporteVisible`), aviso «Casi
lleno» y orden por espacio libre en Unidades conectadas; núcleo: lectura de cabeceras de audio/vídeo y etiquetas
(`media.cpp`, esquema v5 `entries.media` "clave=valor" por líneas, `tt_set_read_media`, JSON "media"; prueba
test_media con archivos de tests/media). En Flutter: `Entrada.multimedia`, columnas Multimedia (Título, Artista,
Álbum, Año, Género, Resolución, Códec de vídeo/audio, Bitrate, Frecuencia, Canales), recuadro al pasar el ratón,
Propiedades y, al añadir, lista «Archivos de audio y vídeo» de 3 niveles (`ajustes.nivelMultimedia`: 0 nada, 1 duración
y calidad, 2 también etiquetas; núcleo `read_media(..., level)`, que salta carátulas y tablas grandes, 11/12/2026).
Descartado por el usuario (08/12/2026): miniaturas de imágenes (propuesta 3), porque el catálogo crecería mucho.
Pantalla de duplicados hecha (08/12/2026): módulo «Duplicados» con informe (núcleo `tt_duplicates`/`tt_report_duplicates`). Decidido 08/12/2026: Buscar y Duplicados usan unidades decimales (1 MB = 1000 KB), como pantalla e informes. El punto de USBDISK queda cerrado (detecta bien las unidades).
Apuntado (pedido por el usuario el 08/12/2026, sobre todo para Android, pero para todos los sistemas): abrir e importar
catálogos de TotalTeca (.tteca) y de CD Bank (.cba) guardados en Google Drive (cuentas de Gmail). En Windows ya
sirve Google Drive para escritorio (letra de unidad); en Android, selector de archivos del sistema (Drive aparece en él)
y, si hace falta, acceso directo a Drive con la cuenta de Google. Consultar con el usuario antes de hacerlo.
Aclarado por el usuario: se trata de abrir/importar ARCHIVOS de catálogo guardados en Drive (botón tipo «Abrir desde
Google Drive»), no de catalogar Drive como unidad. El acceso directo con la cuenta necesita registrar el programa en
Google Cloud (identificador de cliente OAuth y API de Drive): pendiente de decidir con el usuario.
Decidido (08/12/2026): 1.0 de Windows con Google Drive para escritorio (ya funciona). Android: selector de archivos del
sistema, que usa la app de Google Drive ya instalada y con sesión iniciada (sin registro en Google). Si más adelante se
quiere el botón con cuenta dentro del programa, el registro en Google Cloud se hace UNA vez (el usuario, guiado paso a
paso); quien use el programa solo inicia sesión.
MusicBrainz hecho (08/12/2026): el núcleo calcula el identificador del disco (`musicbrainz_disc_id` en optical.cpp,
probado con el ejemplo oficial de libdiscid; `tt_disc_id`); al añadir/actualizar un CD de audio o mixto, la ventana
busca en musicbrainz.org (casilla «Buscar los datos del disco en MusicBrainz», `ajustes.musicBrainz`), elige edición si
hay varias, sugiere «Artista - Álbum» como nombre y al terminar pone en cada «Pista NN» título, artista, álbum, año,
género y `mb`=id de la edición (`tt_set_media`), y el código de barras (`tt_unit_set_barcode`). La carátula no se
guarda: Propiedades la muestra desde coverartarchive.org si hay conexión. (musicbrainz.org está bloqueado en este
entorno: solo se puede probar en el PC del usuario.)
Búsquedas guardadas y aviso de unidades sin actualizar hechos (08/12/2026): Buscar con «Guardar búsqueda…» y menú
«Búsquedas guardadas (N)» (`util/busquedas_guardadas.dart`, ajustes `busquedas_guardadas`); aviso «Sin actualizar desde
hace…» en el aviso de conexión y en el panel (`util/antiguedad.dart`; menú de tema: Nunca/1/3/6 (defecto)/12 meses y
casilla para las unidades sin fecha, desactivada). Arreglado: buscar sin texto solo con filtros ya no da error.
Estadísticas hechas (08/12/2026): módulo «Estadísticas» (pantallas/estadisticas.dart, núcleo stats.cpp `tt_stats_detail`
y `tt_report_stats` en 8 formatos): totales, anillo por tipo, extensiones, soportes (Blu-ray aparte), grupos, años y
unidades más grandes; selector Archivos/Tamaño; CustomPaint con paleta apta para daltonismo.
Etiquetas, estrellas y notas hechas (08/12/2026, esquema v6): tablas tags/entry_tags/unit_tags, rating en units y entries,
notas = units.description; botón derecho «Etiquetas»/«Valoración» (también varios marcados), columnas, Propiedades
(pantallas/marcas.dart), filtros en Buscar; copiar/mover y actualizar los conservan. Las búsquedas
guardadas recuerden también las etiquetas (por nombre) y la valoración mínima (hecho).
Apuntado (pedido por el usuario el 08/12/2026, antes de la 1.0): ayuda completa dentro del programa, como en los programas
profesionales (índice, buscar en la ayuda, ayuda de cada pantalla con F1), y un manual en PDF con todas las funciones que
se incluya con el programa (portable e instalador).
Apuntado para Android (08/12/2026, pedido por el usuario): la pantalla debe adaptarse al tamaño y la proporción de cada
aparato (móvil vertical/horizontal, tableta). Las pantallas actuales están pensadas para escritorio (árbol + lista lado a
lado, botón derecho, ayuda al pasar el ratón): en móvil, un panel cada vez con navegación hacia atrás; en tableta, dos
paneles; pulsación larga en vez de botón derecho; menús y tablas adaptados al dedo.
Regla del usuario (08/12/2026), para todas las pantallas, menús y sistemas: ningún elemento puede quedarse fuera de la
pantalla ni dejar de aparecer: todo tiene que verse o poderse alcanzar (como pasó en Inicio con muchos recientes y unidades conectadas). Soluciones aceptadas por el usuario: barras de desplazamiento,
agrupar en secciones plegables o pestañas, «Ver todo (N)…» en listas largas y menús que se desplazan. Todo lo que pueda crecer va en zonas con
desplazamiento; los menús y diálogos se ajustan al alto/ancho disponible. Antes de la portable de pruebas: revisar todas
las pantallas con ventana pequeña (p. ej. 1024×600 y 800×600) y con muchos elementos.
Préstamos y ubicaciones hechos (08/12/2026): módulo «Préstamos» (pantallas/prestamos.dart: Ubicaciones/Préstamos/Personas),
botón derecho de unidad «Prestar…/Devolver» y «Ubicación ▸», aviso al abrir si hay vencidos; exportar/importar a .xlsx y
CSV con vista previa (core/src/loans_io.cpp; unidades por nombre); «Comparar con lo catalogado…» (pantallas/comparar.dart,
`tt_compare_unit`, sin cambiar el catálogo).
Bloque 2, pedido por el usuario (08/12/2026): al soltar algo arrastrado en otro sitio (grupo, catálogo…), pedir
confirmación DESPUÉS del arrastre («¿Mover X a Y?», con Mover / Copiar si es otro catálogo / Cancelar); cancelar no cambia nada.
Bloque 2 hecho (09/12/2026): esquema v7 (`sort_order` en groups y units, `tt_set_order`); menú «Ordenar» encima del
árbol (util/orden_arbol.dart: nombre, manual, tamaño, fecha, tipo; ajustes `orden_arbol`); arrastrar en el árbol
(pantallas/arrastrar.dart): grupo/unidad a otro grupo, a «Sin grupo» o a la raíz (confirmación tras soltar), unidad o
carpeta a otro catálogo abierto (Copiar / Mover / Cancelar), carpeta a un grupo = copia como unidad nueva; con orden
«Manual», soltar en el borde superior/inferior de otra fila del mismo nivel la coloca (sin preguntar).
Pedido por el usuario: candado (ajuste `arrastrar`, fijado por defecto) en la barra del árbol y en el panel con orden
manual: solo desbloqueado se puede arrastrar. Con él abierto también se suben/bajan los catálogos abiertos
(`moverSesion`, guarda el orden en `abiertos`) y las unidades conectadas (orden «Manual», asa ⠿, `orden_conectadas`
por número de serie o letra).
Revisión «nada fuera de pantalla» hecha (09/12/2026): prueba app/test/pantallas_pequenas_test.dart (800×600 y
1024×600, texto 1,0 y 1,3, fuente Roboto real; muchos recientes, 14 unidades conectadas y sus avisos, 5 catálogos,
árbol desplegado, resultados de Buscar y Duplicados, diálogos de Propiedades/Mover/Eliminar/Etiquetas); falla si algo
se desborda. Capturas para revisar a ojo: `--dart-define=CAPTURAS=true --update-goldens` (app/test/capturas, no se sube).
Arreglos: `BarraAdaptable` (pantallas/adaptable.dart: texto arriba y botones debajo si no caben) en los pies de Buscar,
Duplicados, Estadísticas e Informes; avisos de unidades en una zona con desplazamiento (máx. 1/3 de la ventana) con
«Cerrar todos»; panel de unidades y ficha rápida encogen con poco alto; barra de módulos se estrecha y, si no cabe,
se desplaza con barra visible y rueda (`DesplazableHorizontal`); diálogos con `scrollable: true` o alto según la ventana;
historial de Buscar no pasa del borde inferior.
Decisiones del usuario (09/12/2026): copias de seguridad al guardar: 2 por defecto (hecho; ajustable 0-3). Un solo
formato de guardado, el comprimido (.tteca), hecho: sin .ttecadb ni extensiones antiguas en los diálogos; siempre se
añade .tteca; la copia de trabajo en %TEMP% es .db. El usuario no necesita abrir los archivos de prueba de TotalTeca
anteriores (solo sus .cba de CD Bank). Compresión elegida por el usuario (09/12/2026), hecha: zstd nivel 9 ("TTCZ0002", core/src/archive.cpp) y sin el índice
FTS, que se rehace al abrir (decompress_catalog). Medido con 171.000 archivos: 2,66 MB frente a 4,09 MB con zlib 6
(−35 %), guardar 0,42 s frente a 0,62 s, abrir 0,13 s. Se siguen abriendo los "TTCZ0001" (zlib). zstd se descarga de
GitHub (FetchContent, v1.5.6) o del sistema con TT_SYSTEM_DEPS (libzstd-dev).
Apuntado para Android (09/12/2026): al importar (.cba) o abrir (.tteca) desde Drive con el selector del sistema, el
archivo se descarga de forma temporal o permanente (a elegir); todo lo que genere la app (importaciones, descargas,
informes, exportaciones, copias de seguridad) puede guardarse en el almacenamiento interno o en medios extraíbles
(microSD), y las opciones ofrecen elegir las carpetas que necesite cada función.
Siguiente sesión (orden): ayuda completa y manual PDF → portable de pruebas con lista paso a paso (incluir las decisiones de los ayudantes:
préstamos por nombre de unidad, etiquetas no heredadas por el contenido, estadísticas: Documentos incluye textos).
Ayuda hecha (09/12/2026): un solo texto en `app/assets/ayuda/NN-id.md` (Markdown sencillo, `lib/ayuda/texto_ayuda.dart`)
para la ventana de ayuda (F1 = tema de la pantalla, botón ?, índice, buscador; `pantallas/ayuda.dart`) y para el manual
«Manual de TotalTeca 2026.pdf» (`dart run tool/manual_pdf.dart`, lo mete la compilación en la portable). Capturas en
`assets/ayuda/capturas`, con datos inventados: `flutter test test/capturas_ayuda_test.dart --dart-define=CAPTURAS_AYUDA=true
--update-goldens` (crea «/Discos de ejemplo» y usa /dev/shm). Las pruebas de pantalla van ahora como Windows
(`debugDefaultTargetPlatformOverride`) con Roboto en lugar de Segoe UI (`test/fuentes_prueba.dart`). zstd se compila desde
sus fuentes (su CMake rompía la instalación en Windows).
Antes de cada portable: rehacer la ayuda, el manual PDF y las capturas con todo lo cambiado (recordado por el usuario).
Plan hasta la 1.0 (decidido por el usuario el 09/12/2026): 1) pruebas de la portable (lista en docs/pruebas-portable.md) y
arreglos; 2) en el mismo paso: inglés (programa, ayuda y manual; idioma en el primer arranque y en Inicio), retoques de la
ayuda, casillas al pasar el ratón (como el Explorador) y tutorial inicial; 3) instalador.
Catálogo grande del usuario (medidas en la memoria del proyecto): guardar tardaba demasiado; objetivo < 10 s sin que
crezca el archivo (mejorado el 09/12/2026; medido por el usuario el 17/12/2026 con la n263: 3 s con 2,6 M de archivos).
Repositorio público desde el 09/12/2026 (minutos gratis de GitHub Actions): no subir nada personal del usuario.
Apuntes del usuario (11/12/2026, documento «A mandar para instalable y APK de Android»):
- Instalador de Windows: que se pueda instalar en CUALQUIER carpeta o unidad, sin depender de carpetas del sistema
  (Archivos de programa, Windows…), y que lleve dentro todo lo que necesite (bibliotecas de Visual C++, etc.).
- Android: que sirva desde Android 5.0 hasta el más actual. OJO: Flutter 3.50 solo admite Android 7.0 (API 24) o
  superior (`flutter.minSdkVersion` = 24): Android 5.0 obligaría a una versión antigua de Flutter solo para Android.
  Respuesta del usuario (11/12/2026): Android 5.0 SÍ es importante: sus tabletas principales (grandes, gama alta) siguen
  con Lollipop. Plan: la APK se hará con una versión de Flutter que aún admita API 21; decidir los detalles al llegar a Android.
Ideas nuevas del usuario (11/12/2026), «acciones rápidas» de consulta e informes SIN añadir nada a ningún catálogo
(apuntadas; consultar con el usuario cómo hacerlas antes de empezar):
1. Apertura o importación rápida de un catálogo (.tteca o .cba de CD Bank) solo para consultar: sin convertir ni guardar
   (al cerrar no queda nada; recordar que el 08/12 dijo NO a la apertura rápida para el trabajo normal: esto es aparte).
2. Informes rápidos de una unidad, una carpeta o una lista de carpetas (con sus archivos, etc.) leídos al momento.
3. Información de un CD de audio u otro disco multimedia metido en el lector, o buscado a mano (p. ej. en MusicBrainz),
   solo para ver sus datos y poder sacar informes con ellos.
Hecho (11/12/2026): Propiedades con carátula fija a la izquierda; Estadísticas con casillas «Apartados» (ajuste
`apartados_estadisticas`) e informe con esos apartados y columna «Gráfico» de barras (`ReportTable::row_bar`,
`tt_report_stats_ex`; Excel/Calc/CSV solo cifras); al añadir un disco óptico se propone «Música», «Películas» o
«Datos» según lo que tiene (opción b del usuario; discos duros y pendrives, por tipo), icono de película en discos de
vídeo (`video_disc` en tt_units) y nota musical en las pistas de CD de audio.
Notas nuevas del usuario (12/12/2026), apuntadas para consultar antes de hacerlas:
- Al guardar, ofrecer también guardarlo en la ubicación de Google Drive de donde se abrió (en Windows, con Drive para
  escritorio, ya es la misma carpeta; importa sobre todo en Android, donde se abre con el selector del sistema).
- Reconocer discos con una foto o escaneo (cámara del aparato o imagen cargada) de la carátula, la parte trasera y el
  código de barras (el código de barras sirve para buscar la edición en MusicBrainz; la carátula, por imagen).
Arreglos de la n201 hechos (12/12/2026, noche; puntos 21-30 de docs/pendiente-1.0.md): Propiedades con todo el texto
seleccionable y desplazar arrastrando desde un hueco (`DesplazableArrastrando`, pantallas/desplazar_arrastrando.dart),
CD de audio en tres columnas, «Guardar carátula…» (pantallas/caratula.dart, Cover Art Archive front-500/1200/original,
JPG o PNG con el paquete image); menús de columnas con `CasillaMenu` (no se cierran al marcar); columnas de la lista de un
grupo (`columnasUnidades`, util/columnas.dart); `abrirInforme` común a Informes/Estadísticas/Duplicados; manual con
marcadores (`pw.Outline` con nombre propio, pageMode outlines); aviso «Conserva tus catálogos originales» al arrancar
(`avisoOriginales`) y «Copia con fecha» (`guardarCopiaConFecha`, «Nombre (dd-mm-aaaa).tteca»; luego se trabaja en la copia).
Siguiente: el usuario prueba la portable («Portable con los arreglos de la n201», final de docs/pruebas-portable.md).
Decisión del usuario (12/12/2026, cambiada el mismo día): el inglés NO entra en la 1.0; se hará más tarde, en versiones
duales (español/inglés) de Windows y de Android. La 1.0 de Windows: arreglos de la n220, tutorial e instalador.
Hecho (12/12/2026, noche): Propiedades con todo el texto en un `SelectionArea` (arrastrar desde la carátula desplaza),
carátula «Artista - Álbum - Año (Tamaño)» con tamaño y formato recordados, texto de la ayuda seleccionable y casillas al
pasar el ratón (menú del tema, ajuste `casillas_raton`, solo en las listas; prueba test/casillas_raton_test.dart).
Arreglos de la n220 (12/12/2026): al copiar, `TextoSeparado` (pantallas/texto_separado.dart) separa con tabulador lo
de la misma línea y con salto lo demás; enlaces de la ayuda como TextSpan (mano y se copian); carátula con mayúscula en
cada palabra (`mayusculaCadaPalabra`); casillas al pasar el ratón: el clic en el nombre suma; `FilaFormatos` (una fila,
nombres cortos) en Informes/Estadísticas/Duplicados y lista de Informes con alto según la ventana (sin barra a 1536×800).
Regla del usuario (12/12/2026): ningún separador ↕ ↔ puede llevar un panel más allá del borde de su ventana o del programa (prueba app/test/divisores_borde_test.dart).
Hecho (11-12/12/2026, noche): carpetas del sistema (System Volume Information, papeleras…) no se leen salvo casilla
«Incluir las carpetas del sistema» (`tt_set_include_system`, ajuste `incluir_sistema`); informes de Estadísticas con los
gráficos de la pantalla como imágenes en Word/Writer/RTF/HTML (`tt_report_stats_img`, `dibujarGraficosEstadisticas`);
ayuda reescrita paso a paso (con ejemplos y nombres de botones comprobados) y capturas rehechas; prueba de Comparar más
estable en Windows. Siguiente: el usuario prueba la portable (docs/pruebas-portable.md, «Portable del 12/12/2026», 22
puntos); luego inglés, casillas al pasar el ratón, tutorial e instalador, cada bloque en una sesión nueva (ahorra uso).
Tutorial inicial hecho (12/12/2026, decisiones en docs/pendiente-1.0.md): visita guiada de 10 pasos sobre la ventana
real (`pantallas/tutorial.dart`: velo con hueco y halo, recuadro siempre en el centro con flecha curva ámbar hacia la zona,
pasos 2 y 3 en dos tiempos (recuadro y luego la zona con mensaje, «Volver a leer»), sin desplazamiento: si un recuadro no
cabe, todos se reducen con la misma escala; zonas marcadas con
`zonaVisita('id', …)`; si se envuelve un botón de la barra, `anchoBarra` mira dentro del KeyedSubtree). Sale sola si no
había ajustes (`tutorial_visto`; `Ajustes.enMemoria` = ya visto) y con «Ver el tutorial» en Inicio y en la Ayuda. Sin
catálogo, usa `assets/tutorial/Catálogo de ejemplo.tteca` (datos inventados; se rehace con test/ejemplo_tutorial_test.dart
y `--dart-define=EJEMPLO_TUTORIAL=true`; excepción en .gitignore), abierto como `SesionCatalogo.ejemplo` (sin recientes,
abiertos ni preguntar al cerrar). Prueba: app/test/tutorial_test.dart. Siguiente: instalador (Inno Setup).
Esc (12/12/2026, pedido por el usuario): fuera del catálogo quita las marcas y luego vuelve al catálogo; en el catálogo quita las marcas,
luego cada Esc sube un nivel plegando el árbol (`recogerUnNivel`) hasta dejar solo los catálogos plegados, y otro deja el árbol sin nada
elegido (`sinSeleccion`). La flecha «Subir un nivel» no pliega.
Confirmado por el usuario (12/12/2026): sin Windows 7 ni XP, tampoco como edición aparte en el futuro; solo Windows 10/11.
Esc con «Seleccionar» pulsado: lo apaga antes que nada en cualquier pantalla (salvo cambiando un nombre). El programa empieza maximizado (12/12/2026).
Pruebas de la portable cerradas con la n230 (12/12/2026). Siguiente: tutorial inicial y luego instalador, en una sesión nueva.
Pruebas del tutorial y del Léeme cerradas con la n237 (12/12/2026, todo bien). Siguiente: instalador (Inno Setup), en una sesión nueva.
Crédito (12/12/2026, pedido por el usuario): «Creado por KnX & Claude (Anthropic)» en todas partes. Léeme.txt (distribucion/) va en la portable.
Instalador hecho (12/12/2026, noche): Inno Setup (distribucion/TotalTeca.iss), compilado por GitHub tras la portable
(artefacto «…-Windows-x64-instalador»); una sola copia del programa por carpeta (runner/una_copia.cpp: el doble clic en
un .tteca con TotalTeca abierto lo abre en esa ventana, método «abrir» del canal «totalteca/ventana»). Publicar la 1.0:
Actions → «Compilar y probar» → Run workflow con «Publicar» (solo cuando el usuario apruebe las pruebas del instalador).
Pruebas del instalador cerradas con la n240 (13/12/2026, todo bien). Arreglos: Documentos real (util/documentos.dart,
SHGetFolderPathW; el usuario tiene Documentos en D:) y sin acceso «Desinstalar» en el menú Inicio (Windows lo oculta;
botón derecho → Desinstalar). Colecciones (.ttcol) también asociadas. 1.0 publicada en Releases (etiqueta v1.0.0).
Plan tras la 1.0 (13/12/2026): 1.1 = acciones rápidas + inglés dual (un bloque; el usuario NO revisa la traducción
en persona: comprobarla nosotros con pruebas y una segunda pasada) → 2.0 bloque Android (unidos Android, reconocer
discos por foto y guardar en Drive). Detalle en docs/pendiente-1.0.md, apartado E.
Acciones rápidas (1.1), decididas por el usuario el 13/12/2026: una sola «Sesión rápida» temporal que no deja rastro,
con franja ámbar, «Pasar a un catálogo…» y «Buscar disco en MusicBrainz» (también en los catálogos de verdad). Detalle
en docs/pendiente-1.0.md, apartado E.
Sesión rápida hecha (13/12/2026): `pantallas/rapida.dart` (Consulta rápida, consultar catálogos .tteca/.cba/.ttcol,
leer varias unidades/carpetas/discos, Pasar a un catálogo con `Destino(sinActual: true)`, cerrar preguntando, FranjaRapida);
`Catalogo.temporal()` (copia de trabajo «rapida-*.db» sin archivo; `esTemporal`: no guarda ni marca cambios;
`borrarRapidasViejas()` al arrancar); `SesionCatalogo.rapida`, `EstadoApp.abrirRapida()/sesionRapida` (la primera del
árbol; fuera de abiertos, recientes, colecciones e historial de Buscar). Tarjeta «Consulta rápida» en Inicio, botón
«Rápido» en la barra, menú propio de la raíz; ayuda `06-rapida.md` (temas renumerados). Prueba: test/sesion_rapida_test.dart.
Inicio 1.1 (13/12/2026, opción A elegida por el usuario): «Consulta rápida» estrecha a la derecha de las cuatro tarjetas,
con la distribución exacta de la 1.0 (las cuatro de la 1.0, invisibles, fijan el alto; prueba test/inicio_como_10_test.dart).
Ayuda: «Añadir un CD desde MusicBrainz» en 07-anadir.md y captura `rapida.png`. Pruebas de la parte 1: final de
docs/pruebas-portable.md. «Exportar a CD Bank…» entra en la 1.1 (decidido 13/12/2026): tras las pruebas de la Consulta rápida y antes del inglés
(docs/pendiente-1.0.md, apartado E; falta el .cba de muestra creado en CD Bank por el usuario).
Árbol con columnas (13/12/2026, pedido por el usuario tras la n245): «Nombre» y las elegidas con el botón derecho en
los títulos (Tamaño y Unidades por defecto; Fecha y Tipo de soporte; ajuste `columnas_arbol`, anchos `a.<id>` en
`anchos_columnas`), arrastrar el borde y doble clic para ajustar, clic en el título = orden del árbol, barra a los
lados si no caben; «sin guardar»/«consulta» junto al nombre del catálogo; árbol de 360 px de entrada. Prueba:
app/test/columnas_arbol_test.dart. Consultas de .tteca/.cba: cada una es un catálogo aparte (`Catalogo.consulta`).
Arrastrar en el árbol (decidido por el usuario el 14/12/2026): sin más, solo ordena (borde de otra fila del mismo nivel,
el orden pasa a «Manual»); con Mayús al soltar, mueve o copia a otro grupo o catálogo (`zonaPermitida(..., mover:)`).
Rayas de columna con `BordeColumna` (pantallas/borde_columna.dart): siguen al ratón y el doble clic tolera temblores.
Arreglos de la n250 (14/12/2026): orden natural por nombre en todo (regla del usuario: 2 antes que 10, 1 = 01; núcleo
`natural_compare`/COLLATE TTNATURAL en text.cpp, Dart `compararNombres` en util/formato.dart); unidades de MusicBrainz
siempre «Artista - Álbum - Año» con mayúscula en cada palabra (`nombreUnidadMB`; regla del usuario); grupo «Grupo
nuevo…» con nombre al añadir desde MusicBrainz; al leer un CD en la sesión rápida, primero se ven los datos
(`verDatosDiscoMB`: Añadir / No añadirlo / Otra edición) y «Ver los datos del disco…» al añadir a un catálogo;
«Consulta rápida…» en el aviso de unidad conectada; reintentos ante 503/429 de MusicBrainz (2, 4 y 8 s); al arrancar
se borra lo que quedó en %TEMP%\TotalTeca (`Catalogo.limpiarTemporales`; lo que está en uso, Windows no deja borrarlo).
Cerrar una consulta no pregunta a propósito; la sesión rápida sí, si tiene algo.
Exportar los datos de un disco de MusicBrainz (pedido por el usuario el 14/12/2026): botón «Exportar»
(`BotonExportarDisco`, pantallas/exportar_disco.dart) en la ventana de datos (`verDatosDiscoMB`) y en el paso 2 de
Buscar disco: todo como informe en los 8 formatos (`tablaDiscosMB` → `TablaInforme` util/tabla_informe.dart →
`tt_report_table` del núcleo, tabla cualquiera con imagen; carátula de 500 px dentro en Word/Writer/RTF/HTML), copiar
todo, copiar lo seleccionado (SelectionArea + TextoSeparado) y guardarlo como .txt.
Menús de unidades (15/12/2026, pedido por el usuario): menú de unidad conectada común (`opcionesUnidadConectada`/
`mostrarMenuUnidadConectada` en panel_unidades.dart) en el panel y con botón derecho en los avisos; con CD de audio
«Datos del disco en MusicBrainz…» (`datosDiscoDelLector` en rapida.dart: buscar a mano si no está; leerlo en la sesión
rápida), «Consulta rápida: leerla sin añadirla…», «Crear informe de esta unidad…» y «Propiedades en el catálogo». En el
árbol, CD de audio catalogado: «Datos del disco en MusicBrainz…» (`datosDiscoCatalogado`: lector o id `mb` de las pistas).
Propiedades de un CD con pistas lleva «Exportar». Vídeo (DVD/Blu-ray): MusicBrainz no lo cubre; otra base (p. ej. TMDb)
necesitaría registro. Decidido por el usuario (15/12/2026): películas con TMDb en la 1.1, tras exportar a CD Bank y antes
del inglés (detalle en docs/pendiente-1.0.md, apartado E).
Arreglos de la n256 (15/12/2026): nombre del catálogo entero al ajustar «Nombre» del árbol (el estado ya no se queda
la mitad), segundo clic en un título del árbol = al revés (`orden_arbol_inverso`, `SesionCatalogo.inverso`), Exportar
sin «lo seleccionado» (basta Ctrl+C) y limpieza de «Visita guiada» en %TEMP%. Regla del usuario: no compilar portables
hasta tener sus resultados completos de cada tanda (commits con [skip ci]).
Recuentos en caché (16/12/2026, punto 5 de la n256): `tt_units`/`tt_stats` reutilizan archivos/carpetas por unidad,
totales y discos de vídeo mientras `sqlite3_total_changes` no cambie; las órdenes que no tocan `entries` llevan
`MismasEntradas` (capi.cpp) y deshacer/rehacer miran `UndoLog::toco_entradas()`. Ordenar con 2,6 M de archivos: 3,6 s → 0,001 s. tt_undo_begin/tt_undo_pause también llevan `MismasEntradas` (17/12/2026: apuntar el paso de deshacer escribía en el registro y obligaba a recontar: 3 s en cada acción con 2,6 M).
Unidades conectadas (16/12/2026, pedido por el usuario): un clic elige la unidad y el botón derecho abre su menú (antes
el clic abría el menú); sigue elegida al cerrarlo.
Columnas (16/12/2026, regla del usuario): el doble clic en la raya de un título ajusta la columna a lo más largo entre su
título (con la flecha del orden) y lo escrito, en todas las listas (`anchoJusto`, `Tabla._ajustar`, Informes, árbol); con
barra a los lados, el árbol deja sitio a la derecha para que la barra vertical no tape la raya de la última columna.
Menús: en todo elemento con menú, el clic izquierdo solo elige y el botón derecho lo elige y abre el menú (regla del usuario).
MusicBrainz por carpetas (16/12/2026, pedido por el usuario): botón derecho en una carpeta con audio → «Buscar el disco en
MusicBrainz…» (pantallas/comparar_carpeta_mb.dart, util/carpeta_mb.dart): artista/álbum/año del nombre, busca sola,
`DialogoDiscoMusicBrainz(carpeta:)` sin añadir nada y «Comparar con los archivos de la carpeta» (✔ ⚠ ✖ ＋, exportable con
`BotonExportarTabla`). Solo consulta.
TMDb hecho (16/12/2026): util/tmdb.dart y pantallas/pelicula_tmdb.dart; búsqueda por título (`consultaDeNombre` limpia
nombres de archivos), ficha en castellano, Exportar, Guardar el póster; solo consulta («Guardar en el catálogo» quitado por el usuario
tras la n257). Búsqueda flexible si no sale nada (`variantesTitulo`: pegadas, sin palabras de etiqueta, menos palabras;
orden por `parecidoTmdb`). Menús según el tipo: CD de audio → MusicBrainz; DVD/Blu-ray (`discoVideo`, `esDiscoVideoConectado`),
carpeta con vídeos o archivo de vídeo → TMDb; también en la Consulta rápida. Clave: secreto TMDB_TOKEN de GitHub
(cuenta «TotalTeca» del usuario en TMDb, uso personal/no comercial) → `--dart-define`; si falta o da 401, se pide y se
guarda en ajustes `tmdb_token` (menú de opciones «Clave de TMDb (películas)…»). Mención de TMDb en la ventana y en la ayuda;
`LogoTmdb` = logotipo oficial «Alt short (blue)» (assets/logos/tmdb.svg, mandado por el usuario el 16/12/2026).
SIGUIENTE SESIÓN (pedido por el usuario el 16/12/2026, noche): LO PRIMERO, cuando esté en el PC, pedirle y guiarle paso
a paso para «Exportar a CD Bank»: crear las unidades de prueba (pendrives UNIDAD1 y UNIDAD2) y crear en CD Bank, desde
cero, el .cba de muestra (con préstamos y comentarios). Luego: rehacer ayuda/capturas/manual y compilar la n258 (lista
«Arreglos de la n257» al final de docs/pruebas-portable.md).
Exportar a CD Bank hecho (17/12/2026; muestra creada por el usuario en CD Bank, saneada en core/tests/cdbank/muestra.cba;
formato en docs/formato-cba.md): botón «Exportar a CD Bank…» en Inicio (pantallas/exportar_cdbank.dart), se marcan uno o
varios catálogos y sale un .cba por catálogo, «Nombre (CDBANK).cba» (decisión del usuario); núcleo cdbank_export.cpp
(`tt_export_cdbank`, informa de lo que se pierde). La importación trae ahora alias, personas, préstamos, ubicaciones;
ejemplares y grupos extra van a las notas de la unidad en líneas propias que la exportación devuelve a su sitio.
Esquema v8: `loans.direction` (1 = «Me lo prestaron», préstamo «de» de CD Bank; `tt_loan_set_direction`).
v.dat se escribe sin datos de registro (C=0): falta que el usuario confirme que CD Bank lo abre (pruebas de la n258).
Filtro de archivos como en Windows (18/12/2026, pedido por el usuario: «*.extensión» en todo lo que se pueda): núcleo
`patterns.hpp/.cpp` (`NameFilter`, `parse_name_filter`, `take_name_patterns`, función SQL `tt_fold`), `tt_set_name_filter`
por catálogo (la ventana lo pone y lo quita con `Catalogo.conFiltroArchivos`). Buscar: patrones en la barra (`*.mp3`,
`queen*.flac`, `-*.tmp`, `*.mp?`, `*.` = sin extensión) y campo «Extensiones o nombres»; categorías O campo. Duplicados,
Estadísticas e Informes (Lista de archivos y Lo que elijas): campo «Qué archivos» (`pantallas/campo_archivos.dart`).
Solo filtra archivos. Pruebas: core/tests/test_patrones.cpp y app/test/catalogo_test.dart.
Arreglos de la n264 (18/12/2026): Propiedades compacta (dos columnas si hay muchos datos), menús compactos (filas de 30 px,
sin «Crear informe de esta unidad/carpeta»), rayas de columna con zona a los dos lados (`BordeColumna.zonaDerecha/Izquierda`),
orden al revés invierte también carpetas/subgrupos (como el Explorador), ventanas movibles (`mostrarDialogo` en
pantallas/dialogo_movible.dart en lugar de showDialog: el título mueve siempre y, con el ratón, cualquier hueco; sobre texto
seleccionable, selecciona), «Ver cuáles…» a todo el alto, pistas .cda al exportar a CD Bank, MusicBrainz con cuenta atrás
(`esperaMB`, reintentos 2+4+8+16 s) y el año escrito ordena, y «Reparar nombres mal leídos» (menú de la raíz; núcleo
repair.cpp, `tt_name_repairs`/`tt_repair_names`; la importación de .cba guarda 0x81/0x8D/0x8F/0x90/0x9D como U+0081…).
Pruebas: final de docs/pruebas-portable.md (F1-F12 del filtro y 12 puntos).
Arreglos de la n265 (18-19/12/2026): barras de desplazamiento a la vista y menú «Columnas» (botón derecho en los títulos,
`menu_columnas.dart`, ajuste `columnas_ocultas`) en todas las tablas, también Duplicados; Buscar con «Ver todos»/«Todos»
(`limite_buscar`, hasta 500.000) y mucha menos memoria; barra de módulos por grupos con rayita ámbar; «Otro nombre…» al
exportar a CD Bank; doble clic en «Nombre» del árbol cuenta el margen derecho; rayas de columna y separadores se quedan
el arrastre (EagerGestureRecognizer: no mueven la ventana); .cda también en pistas sin ext de CD de audio antiguos.
Pruebas: final de docs/pruebas-portable.md («Portable n266»).
Arreglos de la n266 (19/12/2026): aviso de reparar con «Deshacer» que se va solo (`persist: false`); Buscar: «Ver todos»
solo en esa búsqueda (`_limiteUsado`) y «Ver solo los N primeros»; Duplicados ordena por todas las columnas
(`ordenInverso`, copias ordenadas por Unidad/Ubicación/Fecha); `repair_mojibake` repite mientras quede otra capa (`queda_otra_capa`: «Ã»/«Â» delante,
secuencia de 3-4 bytes o control U+0080–U+009F; n267: «◁» y tildes sueltas de Mac). Pruebas: final de docs/pruebas-portable.md («Portable n267»).
Pruebas de la portable cerradas con la n268 (19/12/2026, todo bien). Siguiente, según el plan: inglés dual (1.1).
Inglés dual en la 1.1 (decidido por el usuario el 19/12/2026): inglés de Estados Unidos; fechas y números según el idioma
(12/19/2026, 1,234.5 MB); las carpetas fijas conservan su nombre en castellano en los dos idiomas («Copias de seguridad»…)
y los archivos nuevos (informes, manual) se nombran en el idioma elegido; el primer arranque propone el idioma de Windows
(se elige en una ventana bilingüe y se cambia en Inicio y en el menú del tema). «Reparar nombres» sigue siendo manual (no
se ofrece al importar). Hecho: ventana entera (`tr('castellano')` con la tabla `lib/idioma/en.dart`, prueba
test/idioma_test.dart) y núcleo (`tr`/`trf` de core/include/totalteca/idioma.hpp, tabla src/idioma_en.inc, prueba
core/tests/test_idioma.cpp; `tt_set_language`, `Catalogo.idioma`; préstamos exportados en inglés se importan en los dos
idiomas). No se traducen los textos que se comparan («Lectura cancelada.», «Pistas de audio», «Pista NN»).
Ayuda en inglés en `app/assets/ayuda/en/` (mismos archivos, ids, enlaces y capturas; las capturas en `en/capturas`, si
falta una se usa la de castellano; prueba en test/ayuda_test.dart). Capturas en inglés: añadir
`--dart-define=CAPTURAS_EN=true`; datos de ejemplo de los dos idiomas en test/datos_ejemplo.dart; visita guiada con
«Sample catalog.tteca» (`--dart-define=EJEMPLO_EN=true`). Manual: `dart run tool/manual_pdf.dart --en` → «TotalTeca 2026
Manual.pdf» (la compilación hace los dos). Readme.txt en inglés junto al Léeme. Instalador bilingüe (Inno Setup: pregunta el idioma al empezar,
con el de Windows marcado (decidido en la n269); deja idioma.ini junto al programa y el primer arranque trae marcado ese idioma (n270); accesos al manual y Léeme del idioma). Porcentajes «12.5%» en inglés (`conPorcentaje`).
Hecho (19/12/2026): segunda pasada de la traducción y versión 1.1.0 (pubspec 1.1.0+2, agente de MusicBrainz, tt_version, instalador, notas-version.md bilingüe). Falta: revisión con ventana pequeña en inglés, lista de pruebas y, antes de la portable, ayuda, capturas y manuales rehechos.
1.1 publicada en Releases (20/12/2026, etiqueta v1.1.0, compilación n271). Siguiente, según el plan: 2.0 bloque Android.
Apuntado para Android (20/12/2026, pregunta del usuario): lectores USB de CD/DVD por OTG (con hub alimentado). Android no los monta; la app puede hablarles por USB host (órdenes MMC/SCSI). Fase posterior: 1) consultar y buscar; 2) pendrives/microSD; 3) prueba de CD de audio por OTG (tabla de pistas → disc id de MusicBrainz) en las tabletas del usuario; 4) si funciona, discos de datos (leer ISO 9660/UDF nosotros).
Decisión del usuario (20/12/2026): primera versión de Android = consultar y buscar en los catálogos + añadir/actualizar pendrives, microSD y discos duros portátiles; lectores de CD/DVD por OTG en espera (standby). Ojo: Android lee FAT32/exFAT; NTFS no en muchos aparatos (probar en las tabletas del usuario); discos giratorios pueden necesitar hub alimentado.
Requisito del usuario (20/12/2026): TotalTeca para Android debe llevar el máximo de opciones de la de Windows, también
trabajar con catálogos y archivos de CD Bank y TotalTeca en Google Drive, OneDrive y las nubes más habituales, más lo
que vaya surgiendo o propongamos. Aparatos de prueba: Galaxy Note 10.1 2014 SM-P600 y SM-P605 (Android 5.1.1, API 22,
32 bits) y Galaxy A55 5G (actual, 64 bits): la APK lleva armeabi-v7a y arm64-v8a. APK instalada a mano (sin Google
Play), firmada con una clave propia guardada como secreto de GitHub. Compilación mixta: aquí para probar (entorno
«totalteca» con dl.google.com) y GitHub para la APK oficial en Releases.
Comprobado (20/12/2026) en el código de cada Flutter: 3.32.8 (Dart 3.8.1) es la ÚLTIMA con minSdk 21; 3.35 y 3.38 ya
exigen 24. `material_ui` necesita Flutter ≥ 3.35 (todas sus versiones), así que en Android se usa `flutter/material.dart`.
Código único Windows/Android (20/12/2026, opción A elegida): `compat_android/` (LEEME.md) con un sustituto de
`material_ui` para Flutter 3.32 (RadioGroup, Radio/RadioListTile, DropdownButtonFormField(initialValue:),
SnackBar(persist:), ReorderableListView(onReorderItem:), GlobalMaterialLocalizations) y `pubspec_overrides.yaml`
(versiones de paquetes para 3.32) que copia `compat_android/preparar.sh` a app/ (ignorado en git). app/pubspec.yaml
pide `sdk: ^3.8.0`: nada del lenguaje posterior a Dart 3.8. Comprobado: `flutter analyze` sin avisos con 3.50.3 y
3.32.8; pruebas con 3.50.3: 247 bien; con 3.32.8: 214 bien y 33 fallan por diferencias de las propias pruebas
(variable de depuración que la 3.32 vigila antes del tearDown, FilledButton.icon que en 3.32 es otra clase) y el
catálogo de ejemplo del tutorial, que no se abre (mirar al hacer las pantallas de Android).
Paso 2 de Android (20/12/2026): app/android rehecho con la plantilla de Flutter 3.32.8 (AGP 8.7.3, Gradle 8.12, Kotlin 2.1);
minSdk 21, armeabi-v7a + arm64-v8a, NDK r28.2 (bibliotecas alineadas a 16 KB, comprobado), núcleo con
externalNativeBuild (core/CMakeLists.txt, CMake 3.31.6 del SDK: la 3.22 no entiende DOWNLOAD_EXTRACT_TIMESTAMP),
libtotalteca.so + libc++_shared.so. Ajustes en Android: carpeta privada de la app (`_carpetaAjustes`). Compilar aquí:
SDK/NDK en el scratchpad (sdkmanager desde dl.google.com; entorno «totalteca» con www.sqlite.org permitido),
`compat_android/preparar.sh` y `flutter build apk --release` con Flutter 3.32.8. APK de prueba 1 (firma de depuración):
26,3 MB, mandada al usuario para ver si se instala y abre en la P600/P605 y el A55.
Resultado de la APK de prueba 1 en el A55 (20/12/2026): se instala (Play Protect: «Instalar sin analizar») y arranca.
Arreglado: recuadro gris en Inicio en vertical (tarjeta «Consulta rápida» sin límite de alto: floor(∞); prueba
test/inicio_vertical_test.dart). Pedido por el usuario: pantalla completa en Android activada por defecto (immersiveSticky;
ajuste `pantalla_completa`, casilla en el menú de la paleta solo en Android) y SafeArea siempre en Android (barras y
cámara de la pantalla). OJO: la APK 1 no llevaba «Catálogo de ejemplo.tteca» (mi copia se saltó los archivos con tildes;
copiar con `git -c core.quotepath=off ls-files -z`). Con eso, en 3.32 el tutorial pasa; quedan 28 fallos de pruebas
por diferencias del propio marco de pruebas. Pendiente: resultados en la P600/P605 antes de la APK 2.
Resultados de la APK 2 (20/12/2026): A55 y P600 bien (pantalla completa, barras al deslizar, menú, ayuda, tutorial); P605
instala y va fluida (sin carga para probar la 2). Arreglado: ventana del idioma descentrada (DialogoMovible vuelve al
centro si cambia el tamaño de la zona), bocadillo del tutorial con los botones debajo si es estrecho, y regla del usuario:
avisos y mensajes completos sin barra siempre que se pueda: `mostrarDialogo(encajar: true)` (`Encajar`, reduce la ventana
entera hasta 0,7 mirando su alto intrínseco; solo para ventanas sin listas) y `anchoAviso` (más ancho en móvil apaisado);
puesto en idioma, «Conserva tus catálogos originales», Consulta rápida, confirmar y mostrarError
(test/avisos_encajados_test.dart). Botón Atrás de Android (decidido por el usuario el 20/12/2026): hace lo que Esc
(`_hacerEsc` en ventana.dart); cuando ya no hace nada, vuelve a Inicio, y en Inicio el primer Atrás avisa «Pulsa Atrás otra vez para salir» y el segundo (antes de 2 s) sale
preguntando por los cambios sin guardar (`_atras`, PopScope; prueba test/boton_atras_test.dart).
Paso 3 de Android, diseño de pantallas táctiles aprobado por el usuario el 20/12/2026 (lienzo «TotalTeca Android – diseño de
pantallas táctiles» en sus artefactos): móvil = un panel cada vez con Atrás, módulos abajo (Inicio, Catálogo, Buscar,
Informes, Más) y en horizontal a la izquierda; pulsación larga = menú (hoja desde abajo); Buscar con tarjetas y filtros
en botones; Propiedades a pantalla completa; tableta = columna de módulos a la izquierda, árbol y lista con filas altas.
Hecho 3a (APK 3): `util/tactil.dart` (`formaPantalla`: escritorio/tableta (lado corto ≥ 600)/móvil; `pulsacionLarga`
en las filas del árbol, lista, tablas, Duplicados e Informes; en táctil, tocar lo ya elegido no cambia el nombre),
`BarraModulosTactil` en ventana.dart (NavigationBar/NavigationRail, «Más» con Duplicados, Estadísticas, Préstamos,
opciones y ayuda), menú del tema en `opcionesDelTema`/`alElegirOpcion`. Prueba: test/modulos_tactil_test.dart.
Falta: 3b catálogo del móvil en un panel, 3c Buscar con tarjetas, 3d Propiedades a pantalla completa, menús como hoja
desde abajo, y el tutorial en el móvil (sus zonas «buscar»/«ayuda» no existen en la barra de abajo).
Compilar la APK aquí: con LC_ALL=C.UTF-8 (si no, Gradle no encuentra «Catálogo de ejemplo.tteca»).
Pruebas de la APK 3 en el A55 (20/12/2026, grabaciones), apuntado para la APK 4: Consulta rápida en vertical no cabe
(hay que desplazar); Ayuda en vertical apretada (índice y texto lado a lado; pie cortado): en móvil, índice y luego el tema
a pantalla completa; tutorial en el móvil: textos de PC («conectados al PC», Ctrl+D, Esc, F1, «arriba… a la derecha»),
paso 3 marca el panel de unidades medio fuera de la pantalla, pasos 7 y 9 (barra de herramientas desplazable) el botón
marcado sale en blanco, pasos 8 y 10 sin zona (Buscar abajo, Ayuda en «Más»); panel «Unidades conectadas» del catálogo
en vertical tan estrecho que parte las palabras letra a letra (lo resuelve 3b). Al terminar el tutorial el catálogo de
ejemplo se cierra (es lo previsto): para probar el catálogo, el usuario pasa al móvil una copia de un catálogo de prueba.
Pruebas en el A55 con el catálogo grande del usuario (20/12/2026, 2,6 M de archivos; el original es .tteca en Download/Telegram, pero la copia que hace el selector de Android
en la caché sale como «….bin» (nombre por tipo MIME): en Android usar el nombre de origen (XFile.name / DISPLAY_NAME)):
abre bien (copia en la caché de la app), árbol, lista, pulsación larga (menús de Windows), Buscar, Informes, Estadísticas,
Duplicados y Préstamos funcionan. Fallos: «Añadir carpetas…» de la Consulta rápida no hace nada (`getDirectoryPaths` no
existe en file_selector_android; además Android da un content:// y no una ruta: es el paso del almacenamiento);
la ficha muestra la ruta de la caché (/data/user/0/…/cache/…): en Android mostrar el nombre del archivo de origen;
en vertical, Buscar/Duplicados con el panel de opciones al lado parten las palabras (van a 3c: opciones en botones u hoja).
P600 se cerraba al abrir el catálogo de 50 MB (20/12/2026): file_selector_android lee el archivo entero en un byte[]
y lo manda por el canal. Hecho: selector propio (MainActivity.kt, canal «totalteca/archivos», ACTION_OPEN_DOCUMENT) que
copia a trozos a cache/abiertos/<n>/<nombre real> (arregla también el «.bin»); `util/elegir_archivo.dart`
(`abrirUnArchivo`/`abrirVariosArchivos`) en lugar de openFile/openFiles en todo. APK de prueba 4 = solo este arreglo (21/12/2026: A55 bien (nombre .tteca, doble Atrás); P600 ya no se cierra: abre el catálogo de 2,6 M en ~1 min, ~45 s parado en 98 % = rehacer el índice de búsqueda (`rebuild_search_index` en archive.cpp). Propuesta: texto «Preparando la búsqueda…» en ese tramo y medir hacerlo en segundo plano o al primer uso de Buscar)
y el doble Atrás. Pendiente: limpiar cache/abiertos (ojo: los catálogos abiertos se reabren desde ahí) y guardar de vuelta
en el original (paso del almacenamiento).
Apuntado (pedido por el usuario el 21/12/2026): opción para ver siempre la barra de navegación de Android (▢ ○ ‹) con la
ventana del programa subida para dejarle sitio, como otras apps. Propuesta: la casilla «Pantalla completa» pasa a tres
opciones: Pantalla completa (como ahora) / Solo la barra de navegación (SystemUiMode.manual con
overlays [SystemUiOverlay.bottom]; SafeArea ya deja el hueco) / Ninguna oculta (barras de estado y navegación).
Apuntado (pedido por el usuario el 21/12/2026), para Android: en toda zona con desplazamiento, barra visible mientras se
desliza y el contenido siguiendo al dedo (ahora en algunas no se desplaza y en otras va al revés: pedir grabación de dónde);
y los separadores/rayas de ajuste (↕ ↔ de paneles y columnas) donde los hay en Windows, con asa grande para el dedo.
APK de prueba 5 (21/12/2026): índice de búsqueda en segundo plano al abrir (`tt_open_compressed_ex(...,1)` +
`tt_rebuild_index_at` en un Isolate; Buscar espera con «Preparando la búsqueda…»; busy_timeout 10 min); nubes por el
selector del sistema (Drive, OneDrive, Dropbox, MEGA, Box, pCloud, Nextcloud…): copia en files/abiertos/<n>/ con `.uri`,
Guardar la devuelve a su sitio (`Catalogo.despuesDeEscribir` → canal «devolver»), «Guardar como»/informes/exportar con
`dondeGuardar` (CREATE_DOCUMENT), recientes con el origen (`carpetaVisible`/`rutaVisible`), limpieza de copias sin uso;
barras del sistema en 3 opciones (`barras_sistema`); móvil: catálogo en un panel (pestañas Árbol/Contenido/Unidades,
`PanelMovil`, Atrás vuelve), menús como hoja desde abajo, Buscar/Duplicados con opciones plegables, Propiedades y Ayuda a
pantalla completa, Consulta rápida compacta; filas de 40 px; barra de desplazamiento al deslizar (`ComportamientoDesplazamiento`,
no arrastrable: hay listas que comparten controlador); separadores con asa ↕↔ grande (`_AsaTactil`); visita guiada táctil
de 8 pasos (sin unidades conectadas ni Añadir unidad; zonas en la barra de abajo; prueba en test/tutorial_test.dart);
«Aún no en Android» al añadir unidades (falta el paso del almacenamiento).
Grabación de la APK 5 en el A55 (21/12/2026, vertical y horizontal): todo fluido. Arreglado para la APK 6 (sin compilar):
Informes en vertical con la lista de tipos plegable («Tipo de informe: …»; antes partía las palabras), Préstamos con
título y botones en dos líneas y Ubicaciones con la lista arriba y sus unidades debajo, Ayuda a pantalla completa con
SafeArea (el pie quedaba bajo la barra de navegación), pestaña «Abiertos» de Inicio con el origen y no /data/user/0/…,
textos «Toca…» en vez de «Doble clic…» en Buscar y Duplicados (prueba test/movil_vertical_test.dart). Pendiente de
mirar: botones de formato de Informes muy pequeños para el dedo.
APK 5 en el A55 (21/12/2026, 2.ª grabación): abrir desde Google Drive un .tteca de 49,7 MB (2,6 M de archivos) junto a
otro ya abierto tarda unos 6-9 s hasta ver el árbol; Recientes muestra «Google Drive» / «En este aparato». Falta probar
guardar de vuelta en Drive.
Aviso de subida (pedido por el usuario el 21/12/2026, para la APK 6): tras guardar en un original que está en una nube,
`devolverAlOriginal` muestra «Guardado. {nube} lo está subiendo a la nube: con poca conexión puede tardar unos minutos»
(`nubeDeOrigen`, `avisosGlobales` = scaffoldMessengerKey). Guardar en Drive: TotalTeca escribe bien; Drive se quedaba en
«Subiendo» por el wifi del usuario (las capturas tampoco subían por wifi).
Deshacer en Android (21/12/2026): botones ↶ ↷ de la barra de arriba (mantener pulsado = qué deshace); en táctil las ayudas de los botones van sin atajos de teclado (`sinAtajos` en util/tactil.dart).
Pruebas de la APK 5 (21/12/2026, noche): «Guardar como» y «Exportar a CD Bank» en Drive bien desde el A55; Crear informe
bien. Arreglado para la APK 6: sin rutas internas (/data/user/0/…) en avisos de Guardar como, Exportar a CD Bank,
Informe creado y Préstamos (`lugarVisible`: «Google Drive (Nombre.tteca)»), sin «Mostrar en la carpeta»/«Abrir carpeta»
en Android (`hayCarpetas`) y «Abrir informe» abre el original con otra app (canal «ver», ACTION_VIEW); girar el aparato
ya no rehace las pantallas (`_claveResto`, GlobalKey en ventana.dart: antes Informes volvía a «Informe por unidades»);
Informes en horizontal con poco alto: el pie va al final del panel y todo se desplaza junto (`corto`), para llegar a
«Incluir subcarpetas»; separador ↕ de Unidades conectadas: con unidades, el panel ocupa el alto elegido (`altoElegido`);
tutorial: lo señalado bajaba lo que mide la barra de estado en las tabletas (coordenadas relativas a la visita; prueba
con `FakeViewPadding`; el SafeArea mira `defaultTargetPlatform`). P600: abrir el catálogo de 2,6 M desde Drive ~30 s, de
ellos ~17 s parado en 98 % = escribir las páginas de ceros que deja quitar el índice; ahora se saltan (`SalidaDispersa`
en archive.cpp; con 1,5 M de prueba, 137 → 103 MB escritos).
Barras del sistema en la P600 (Android 5): la opción 2 usaba edgeToEdge, que es de Android 10+ y no hacía nada; ahora SystemUiMode.manual con las dos barras. La opción 1 en aparatos con botones físicos no muestra nada (no hay barra de navegación en pantalla).
APK de prueba 6 compilada y mandada (21/12/2026, 26,5 MB): todo lo arreglado tras las pruebas de la APK 5 (rutas visibles, Abrir informe, girar, Informes en horizontal, tutorial en tabletas, separador de unidades, apertura sin ceros, barras en Android 5, Propiedades en horizontal, flecha de la Ayuda, aviso de subida, Toca…, atajos).
Pruebas de la APK 6 en el A55 (22/12/2026): informes bien. Arreglado para la APK 7: la flecha de la Ayuda (y de MusicBrainz/TMDb) no
respondía porque la franja invisible para mover la ventana (`DialogoMovible`) la tapaba: en táctil ya no hay franja y en
escritorio es translúcida (prueba en test/movil_vertical_test.dart); Propiedades del catálogo sin ruta interna
(`lugarVisible`, también al eliminar el catálogo y en carátula/póster guardados); flecha Atrás en Propiedades a pantalla
completa; Informes en horizontal del móvil solo con el nombre de cada tipo (la explicación se partía palabra a palabra);
aviso de subida a la nube flotante y con icono (salía apagado detrás de «Informe creado»).
También para la APK 7: textos resumidos de los tipos de informe en el móvil (`_textoCorto`, pedido por el usuario) y panel de
Unidades conectadas que sube con el separador aunque no haya unidades, como mucho hasta la mitad de la columna («pero no mucho»).
Pruebas de la APK 6 en la P600 (22/12/2026): tutorial centrado bien; abrir el catálogo de 2,6 M desde Drive ~23 s, aún ~16 s
quieto en 98 %: eran los recuentos por unidad del árbol (`tt_units`) en el hilo de la pantalla. Arreglado para la APK 7: un
solo recorrido sin GROUP BY y con los totales a la vez (`Catalog::unit_counts(&totales)`; 1,5 M: 0,70 → 0,25 s) y hechos
en el hilo de la apertura (`_prepararTrabajo` llama a `units`; el núcleo los guarda en caché). Barras: la P600 tiene
botones físicos, así que Android no dibuja barra de navegación en ninguna opción; la de estado sale con «Ninguna oculta».
Punto 5 en la P600 (APK 6): tras «Guardar» en Drive solo salía «Guardado en…»: ese aviso quitaba el de la subida
(hideCurrentSnackBar). Arreglado: `avisoGuardado` (acciones.dart, Guardar y Guardar como) une los dos en uno usando
`tomarNubeAvisada()` de util/elegir_archivo.dart.
P605 con la APK 6 (22/12/2026): abrir ~25 s (≈18 s en 98 %, como la P600), tutorial, barras (igual que la P600), separadores,
guardar en Drive y uso normal bien. «No se puede conectar con MusicBrainz» en la sesión rápida: Android 5 no trae los
certificados raíz recientes (ISRG Root X1 de Let's Encrypt). Arreglado para la APK 7: `assets/certificados/raices.pem`
(Mozilla, paquete certifi, MPL-2.0) en util/red.dart (`clienteHttp`, y `prepararRed` pone `HttpOverrides.global` en
Android para que también las imágenes de red los usen); MusicBrainz, TMDb y carátulas. Prueba: test/certificados_test.dart.
Pruebas de la APK 6 cerradas en los tres aparatos. Siguiente: APK 7.
APK de prueba 7 compilada y mandada (22/12/2026, 26,6 MB).
A55 con la APK 7 (22/12/2026): Ayuda, Propiedades bien; «Duplicados» en Informes: texto largo en vertical y partido en horizontal: arreglado para la APK 8 (texto corto y sin flecha en la columna estrecha).
MusicBrainz tampoco conectaba en el A55 (APK 7): la APK de release no tenía el permiso INTERNET (la plantilla de Flutter
solo lo pone en debug/profile). Añadido en app/android/app/src/main/AndroidManifest.xml para la APK 8. TMDb pide la clave
en las APK de prueba porque aquí se compilan sin `--dart-define=TMDB_TOKEN` (el secreto solo está en GitHub).
APK de prueba 8 compilada y mandada (22/12/2026, 26,6 MB; permiso INTERNET comprobado con aapt). Se prueba en los tres aparatos en lugar de la 7.
A55 con la APK 8: tarjeta de Duplicados bien. Para la APK 9: texto de Duplicados y de Buscar sin resultados con margen y centrado (pegado al borde en el móvil).
Pruebas de la APK 8 (22-23/12/2026): A55 bien (Duplicados, MusicBrainz, TMDb, flechas); P600 MusicBrainz, TMDb y aviso de
subida bien (los certificados propios funcionan en Android 5). Arreglado para la APK 9: abrir el catálogo grande seguía
~12 s en 98 % en la P600 (recorrido de recuentos): ahora el .tteca guarda los recuentos (tabla `tt_recuentos`, fila -1 =
totales; `sql_recuentos` en tt_save_as y `cargar_recuentos` en tt_open_compressed_ex; 1,5 M: 0,175 → 0 s). Solo vale
para catálogos guardados con esta versión (los antiguos se cuentan como antes). Buscar ya no pone el foco en la barra al
entrar en Android (el teclado salía solo); tocar fuera de un campo de texto lo deja (Actions con
EditableTextTapOutsideIntent en main.dart, solo Android); columna de módulos con zona más alta (padding vertical 6: 64 → 76 px por módulo).
TMDb: la clave va dentro en las compilaciones de GitHub (Windows y la APK oficial); solo las APK de prueba hechas aquí la piden.
P600 con la APK 8: el separador de unidades sube bien; para la APK 9 en Android como mucho un tercio de la columna (Windows sigue con la mitad).
Indicación del usuario (23/12/2026): las pruebas de tableta, en la P605 salvo que se pida otra (tiene el OTG por micro-USB que funciona, para las unidades conectadas); el móvil, el A55.
Unidades en Android hechas (23/12/2026, APK 9): canal «totalteca/unidades» (Unidades.kt: volúmenes montados con ruta,
nombre, uuid, extraíble, capacidad; permiso READ_EXTERNAL_STORAGE hasta Android 10 y MANAGE_EXTERNAL_STORAGE desde 11;
requestLegacyExternalStorage; «ajustes» abre Almacenamiento para expulsar). Dart: util/unidades_android.dart
(`volumenesAndroid` pasa al núcleo nombre y serie con `tt_set_volume_hints`, que volume_of usa en esa raíz; serie como
Windows: «1234-ABCD» → «1234ABCD», NTFS los 8 últimos), VigilanteUnidades/Conectadas los usan (sin letra en Android),
pantallas/carpetas_android.dart (`asegurarPermisoUnidades`, `elegirCarpeta`/`elegirVariasCarpetas` con explorador propio,
`expulsarEnAndroid`); Añadir, Actualizar, Consulta rápida (unidades y «Añadir carpetas…») ya funcionan; discos (CD/DVD) en espera.
APK de prueba 9 compilada y mandada (23/12/2026, 26,6 MB).
A55 con la APK 9: teclado (10), permiso «Acceso a todos los archivos» (11) y textos centrados (12) bien; detecta su microSD («Tarjeta SD») y la memoria. Para la APK 10: sin «Abrir en el Explorador» en el menú de unidad conectada en Android.
Expulsar en Android (23/12/2026, pedido por el usuario): el botón abre directamente los ajustes de Almacenamiento, sin ventana de aviso, con un mensaje flotante de qué tocar (Android no deja expulsar a las apps). Para la APK 10. El A55 ya detecta pendrives por OTG.
Títulos de columnas en Android (23/12/2026, pregunta del usuario): tocar un título ordena (otro toque, al revés) como en Windows; mantener pulsado abre el menú de columnas (lista del catálogo, árbol, tablas comunes, Duplicados e Informes; antes solo con botón derecho). La hoja desde abajo hace de menú para la accesibilidad (Semantics role menu). Para la APK 10.
Arrastrar en el árbol con el dedo (23/12/2026, pregunta del usuario): sin Mayús en táctil, el asa ⠿ en el borde de otra fila del mismo nivel coloca y encima de un grupo o catálogo mueve o copia (con la confirmación al soltar); `_zonaSoltar` en catalogo_vista.dart, prueba en test/arrastrar_arbol_test.dart. Para la APK 10.
P605 con la APK 9 (23/12/2026): puntos 1-4 bien (pendrive por OTG en el panel y aviso, permiso, Añadir con «Almacenamiento USB» de 10.071 elementos, Actualizar); 5 bien (pendrive catalogado en Windows como «UNIDAD1» reconocido por el número de serie: «En el catálogo: «UNIDAD1»» y aviso de Actualizar); 8: el catálogo grande abre en ~15 s (antes ~25). Android no da la etiqueta del volumen (sale «Almacenamiento USB»/«Tarjeta SD»): para leerla haría falta acceso al disco en bruto (root).
P605 APK 9: punto 6 (Consulta rápida «Leer unidades» con el pendrive: sesión rápida con franja ámbar, 1.206 carpetas) y 7 (Quitar con seguridad) bien. Falta «Añadir carpetas…» y el punto 9.
P605 APK 9: punto 9 bien (separador hasta un tercio; tocar el nombre del módulo cambia de pantalla; el círculo de pulsación solo se dibuja en el icono, es de Flutter). Pendiente solo «Añadir carpetas…» de la Consulta rápida.
Columna de módulos propia (23/12/2026, P605 con la APK 9: en la NavigationRail de Flutter 3.32 solo respondía el dibujo): `ColumnaModulos` en ventana.dart, rectángulos enteros de 64 px que responden y se iluminan (pedido por el usuario: como los botones de Windows). Prueba en test/modulos_tactil_test.dart. «Añadir carpetas…» de la Consulta rápida bien en la P605. Pruebas de la APK 9 cerradas. Siguiente: APK 10.
APK de prueba 10 compilada y mandada (23/12/2026, 26,6 MB).
Arreglado para la APK 11 (23/12/2026). A55 en vertical: el aviso de unidad conectada partía el texto letra a letra; ahora,
si es estrecho, los botones van debajo (prueba en test/movil_vertical_test.dart). Expulsar en el A55: la unidad USB no sale
en Ajustes › Almacenamiento, pero su notificación lleva «Expulsar». Canal «expulsar» (Unidades.kt): hasta Android 10 abre
Almacenamiento; desde Android 11 abre la persiana de notificaciones (permiso EXPAND_STATUS_BAR) con su mensaje. P605 con la
APK 10: el punto 1 (rectángulos de los módulos) va bien. En el punto 2, mantener pulsado el asa abría el menú de la fila:
ahora es LongPressDraggable (¼ s, asa de 32 px, sin globo). Punto 3: en los títulos del árbol salía el globo «otro clic…»;
ahora mantener pulsado abre el menú de columnas (Tooltip manual en táctil; prueba en test/columnas_arbol_test.dart).
Pruebas de la APK 10 cerradas (23/12/2026): P605, puntos 1 y 4 bien (expulsar abre Almacenamiento); A55, el menú de la
unidad sale sin «Abrir en el Explorador». Al conectar una unidad, las tabletas Samsung con Android 5 abren solas su
explorador encima de TotalTeca; el A55 pregunta si se abre CX Explorador. Hecho para la APK 11 (pedido por el usuario):
opción «Volver a TotalTeca al conectar una unidad» (ajuste `volver_al_conectar`, activada por defecto; en el menú de la
paleta solo si `puedeVolverAlConectar`, es decir, hasta Android 9). Canal «volverAlConectar» de Unidades.kt: un receptor
de ACTION_MEDIA_MOUNTED mira a los 1,2, 2,5, 4 y 6 s y, si TotalTeca no está a la vista, la pone delante con
moveTaskToFront (permiso REORDER_TASKS). Desde Android 10 una app no puede ponerse delante sola.
APK de prueba 11 compilada y mandada (23/12/2026, 26,6 MB).
A55 con la APK 11 (23/12/2026): puntos 5 (aviso en vertical) y 6 (expulsar por la persiana) bien. En la persiana, la
notificación sale plegada: el mensaje dice ahora «Toca la flecha ˅ de la notificación… y luego «Expulsar»» (para la APK 12).
P605 con la APK 11 (23/12/2026): puntos 1 y 2 bien (con la opción marcada el explorador ni se llega a ver; desmarcada,
«Mis Archivos» se queda delante). Barras del sistema (pedido por el usuario, para la APK 12): en aparatos sin barra de
navegación en pantalla (botones físicos: P600/P605) el menú ofrece solo «Pantalla completa» y «Barra de estado a la vista»
(`hayBarraNavegacion`, canal «barraNavegacion»: sin barra si hay teclas físicas BACK y HOME; si no, config_showNavigationBar).
P605 con la APK 11: punto 4 bien (menú de columnas al mantener pulsado un título del árbol). Punto 3: el menú seguía
quedándose la pulsación del asa. Hecho para la APK 12 (idea del usuario): en táctil y con el candado abierto, mantener
pulsada la fila entera (asa o nombre) la coge para moverla (`_filaArrastrable`, LongPressDraggable de 300 ms) y no sale
el menú; con el candado cerrado, mantener pulsado abre el menú (prueba en test/arrastrar_arbol_test.dart).
APK de prueba 12 compilada y mandada (23/12/2026).
Pruebas de la APK 12 cerradas (23/12/2026): A55 (tres opciones de barras, mensaje de expulsar) y P605 (mover filas con el
candado abierto, también al centro de un grupo con su pregunta; menú con el candado cerrado; dos opciones de barras).
Pedido por el usuario: el menú «Tema y avisos» no se cierra al marcar una opción (`OpcionMenu` en casilla_menu.dart, que
se redibuja con EstadoApp; prueba test/menu_tema_test.dart). APK de prueba 13 compilada y mandada (23/12/2026).
APK 13 en el A55 bien (23/12/2026: el menú del tema sigue abierto, marcas al momento, cierre tocando fuera o con Atrás).
Decidido por el usuario: en Android, «Casillas al pasar el ratón por la lista (con un ratón conectado)» sale en gris salvo
con un ratón conectado (`RendererBinding.instance.mouseTracker.mouseIsConnected`); en Windows, igual que antes.
Lista de lo que falta en Android dada al usuario (23/12/2026): A arreglos pequeños (botones de formato de Informes, rutas
«Almacenamiento USB › Carpeta»), B pruebas pendientes (OneDrive/Dropbox, importar .cba, microSD y disco USB/NTFS, copias de
seguridad, exportar/importar préstamos, inglés, tutorial en instalación limpia), C revisión «nada fuera de pantalla» en
móvil y tableta, D ayuda y manual para Android, E publicar la 2.0 (clave de firma propia, APK oficial en Releases).
APK de prueba 14 (23/12/2026): botones de formato de Informes/Estadísticas/Duplicados/Exportar de tamaño normal en táctil
(Wrap, en varias filas); rutas legibles en Android («Almacenamiento USB › Carpeta», `rutaLegible` en util/unidades_android.dart)
en Consulta rápida «Añadir carpetas…» y al añadir/actualizar; copias de seguridad en Android en Documentos/TotalTeca/Copias de
seguridad de la memoria (se ven con Mis archivos; `carpetaCopiasAndroid`, se mira en cada guardado; sin permiso, en
Android/data/es.k4rnyx.totalteca/files; permiso WRITE_EXTERNAL_STORAGE hasta Android 10); revisión «nada fuera de pantalla»
también en Android (test/pantallas_pequenas_test.dart: 411×891, 891×411, 800×1280, 1280×800): `AltoMinimo` (adaptable.dart)
en Estadísticas, Duplicados y Préstamos y franja de la sesión rápida que parte la frase. El tutorial de instalación limpia
no necesitaba cambios (sin ajustes → idioma y visita guiada táctil).
A55 con la APK 14 (23/12/2026): puntos 1 (botones de formato) y 3 (Estadísticas, Duplicados y Préstamos en horizontal) bien.
Para la APK 15: «Unidades (2)» del catálogo del móvil en una línea (FittedBox), en Inicio «Abiertos» con solo la flecha
en el móvil (el nombre se partía en cuatro líneas) y pestaña «Recientes» en el móvil (se cortaba «Catálogos recien…»).
A55 con la APK 14 (grabación): puntos 2 (rutas «UNIDAD1 › (1975) - Qu…»; el A55 sí da la etiqueta del pendrive) y 4 (franja
ámbar en vertical) bien. Para la APK 15: en el explorador de carpetas, la flecha en la lista de unidades vuelve a la ventana
anterior (estaba apagada) y el botón Atrás de Android sube una carpeta (PopScope en carpetas_android.dart).
P605 con la APK 14 (grabaciones): punto 5 bien (ruta y etiqueta «Almacenamiento USB» al añadir). La flecha del explorador
en la lista de unidades no volvía a «Leer unidades o carpetas»: ya arreglado para la APK 15. También para la 15: al añadir
una unidad en táctil el campo del nombre ya no coge el foco solo (el teclado tapaba media ventana).
P605 con la APK 14: punto 6 bien (formatos en vertical y horizontal). En táctil los botones de formato van sin la ✓
(`showCheckmark: false`): al marcar uno se ensanchaba y movía a los demás. Estadísticas del catálogo de 2,6 M en la P605: ~65 s.
P605 con la APK 14: B4 bien (2 copias en Documents/TotalTeca/Copias de seguridad en Android 5).
A55 con la APK 14: B1 bien con Dropbox (abrir desde el selector, origen «Dropbox» en Abiertos, Guardar devuelve el archivo y Dropbox lo marca «modificado hace 1 segundos»; aviso de subida correcto).
A55 con la APK 14: B2 bien (importar el .cba de muestra desde Drive: grupos con subgrupo, alias, persona, 2 préstamos,
ubicación, código, código de barras, precio, notas con ejemplares y grupos extra; Buscar «ñandu» encuentra «ñandú»).
Arreglado para la APK 15: Propiedades no enseñaba «Prestada» (en Windows tampoco): «Archivo más reciente» ocupaba el
catálogo antes de mirar el préstamo; ahora se mira antes (prueba en test/propiedades_movil_test.dart). Al guardar en Drive
con un nombre que ya existe, Drive crea otro archivo con el mismo nombre (no es de TotalTeca).
A55 con la APK 14: B3 microSD bien («Tarjeta SD» en Unidades, Añadir con ruta/etiqueta/serie 61326535 y 410 elementos, 388 archivos en 22 carpetas, grupo propuesto «Pendrives y tarjetas», Buscar en esa unidad). Arreglado para la APK 15: Propiedades decía «Conectada ahora: No (no se encuentra su número de serie)» con la tarjeta puesta: en Android `rutaConectadaAsync` usa las raíces del sistema (`Catalogo.raicesConSerie` = `volumenesAndroid`, puesto en estado.dart).
Decidido por el usuario (23/12/2026): las pruebas de discos duros externos grandes y de lectores de discos se dejan para el final (los aparatos están en el escritorio del portátil).
A55 con la APK 14: B5 prestar y exportar a Excel en Drive bien (aviso «Exportado» con «Google Drive (…xlsx)», aviso de subida, Abrir con OfficeSuite). Para la APK 15: «Sin devolver»/«Vencidos»/«Todos (historial)» de Préstamos en una línea y sin ✓ en táctil (se partía y cortaba; prueba en test/movil_vertical_test.dart).
A55 con la APK 14: B5 devolver y vista previa de importar bien («7 ya están igual», Importar en gris; importar no deshace una devolución). Para la APK 15: el mensaje de una tabla vacía (p. ej. «Todo está ya igual.») va centrado en lo que se ve (en el móvil quedaba fuera; prueba en test/tabla_barra_test.dart).
A55 con la APK 14: B5 cerrado (eliminar del historial con confirmación, importar «Se añaden 1 · 6 ya están igual», «Importado: 1 añadido, 0 actualizados.»).
A55 con la APK 14: B6 inglés bien (Inicio, catálogo, Buscar, Informes, Estadísticas, Duplicados, Ayuda, menú del tema). Para la APK 15: los pasos de deshacer se ven en el idioma actual (`enIdiomaActual` en idioma.dart: se guardan en el de cuando se hicieron), textos táctiles en Buscar (etiquetas), Informes (Qué listar) y ficha rápida (mantener pulsado en vez de botón derecho/F2) y «Press “Calculate”». «Memoria de dispositivo»/«Tarjeta SD» los da Android en el idioma del aparato (no es fallo). La ayuda en el móvil aún habla de clic/doble clic (bloque D).
A55 con la APK 14: B7 bien (instalación limpia: idioma con Castellano marcado, visita guiada de 8 pasos con las zonas bien señaladas, «Conserva tus catálogos originales», Inicio vacío). Para la APK 15: ese aviso dice en táctil «en el menú del catálogo (mantenlo pulsado)» en vez de «botón derecho». Pruebas B de la APK 14 cerradas en el A55 (quedan los discos duros externos grandes y lectores, al final).
APK de prueba 15 compilada y mandada (23/12/2026, 26,6 MB; 315 pruebas bien con 3.50 y analyze limpio con 3.32).
A55 con la APK 15: «Unidades (2)» del catálogo en una línea bien. Para la APK 16: la flecha del botón redondo «Continuar» de Abiertos en el móvil salía oscura sobre el verde (en Flutter 3.32 la fila le pasaba su color): color onPrimary puesto a mano (prueba en test/inicio_completo_test.dart).
A55 con la APK 15: punto 3 bien (Propiedades de UNIDAD2 muestra «Prestada: A Persona Prueba desde el 17/12/2026; devolver el 16/01/2027»).
Para la APK 16 (pedido por el usuario, A55 con la APK 15): la flecha de desplegar del árbol solo respondía en el dibujo de 18 px; ahora en táctil el hueco es de 36 px a todo el alto de la fila e icono de 24 (prueba en test/movil_vertical_test.dart).
A55 con la APK 15: punto 4 bien (Propiedades de la Tarjeta SD: «Conectada ahora» con la ruta). Para la APK 16: en Android dice «Sí (Tarjeta SD)» en lugar de «/storage/6132-6535» (rutaLegible).
A55 con la APK 15: punto 5 bien (Añadir sin teclado solo). Para la APK 16: en la ventana de añadir, en el móvil en vertical «Nombre del grupo nuevo» y «Dentro de» van uno debajo del otro (se cortaba «Nombre del grupo nu…»; tampoco coge el foco solo en táctil) y la ayuda de «Archivos de audio y vídeo» en hasta 3 líneas (prueba en test/anadir_sin_desplazamiento_test.dart).
A55 con la APK 15: puntos 6 (filtros de Préstamos en una línea; «No hay préstamos vencidos.» centrado y a la vista) y 7 (vista previa de importar: «Se añade» la persona y «No se importa» el préstamo de una unidad que no está en ese catálogo, con el detalle al deslizar a la derecha) bien.
A55 con la APK 15: puntos 8 (↶ y «Undone:» en inglés; «Press “Calculate”») y 9 (etiquetas de Buscar con «manteniendo pulsadas») bien; pruebas del A55 de la APK 15 cerradas. Para la APK 16 (pedido por el usuario): los pasos de deshacer con datos («Cambiar el nombre a «UNIDAD2P»») también se ven en el idioma actual: `tr` apunta cada texto con datos hecho → (plantilla, datos) en `_hechos` (tope 20.000) y `enIdiomaActual` lo rehace.
Para la APK 16 (el usuario: el círculo verde de Abiertos desentonaba): botón «Continuar» del móvil con el verde claro de lo elegido (IconButton.filledTonal, compacto) y flecha onSecondaryContainer.
P605 con la APK 15 (23/12/2026): punto 10 bien con la flecha ← en todos los niveles (también en la lista de unidades, vuelve a «Leer unidades o carpetas»); falta probar el botón Atrás físico. Arreglado para la APK 16: al cancelar una lectura quedaba vacío el grupo creado para ella («Pendrives y tarjetas» en la sesión rápida; también el «Grupo nuevo…» al añadir): `quitarGrupoVacio` en acciones.dart (prueba en test/sesion_rapida_test.dart).
P605 con la APK 15: punto 10 cerrado (el botón Atrás físico sube una carpeta, de la lista de unidades vuelve a «Leer unidades o carpetas» y luego cierra la ventana). Para la APK 16 (recordado por el usuario): en táctil las ventanas se mueven arrastrando con el dedo desde cualquier hueco, como con el ratón en Windows (`DialogoMovible`, PanGestureRecognizer con touch; las listas de dentro siguen ganando sus arrastres; prueba en test/dialogo_movible_test.dart).
P605 con la APK 15: punto 11 bien en Informes (los formatos no se mueven); en Estadísticas los «Apartados» con ✓ cambiaban de ancho y saltaban de fila: para la APK 16 en táctil sin ✓ (también Categorías y Etiquetas de Buscar). Duplicados: la flecha de un grupo (20 px, y el doble toque de la fila retrasaba el toque) no siempre plegaba: para la APK 16, en táctil hueco de 36 px a todo el alto, filas de 40 px y tocar un grupo lo pliega al momento (sin doble toque); prueba en test/duplicados_test.dart. Punto 12 bien (sin teclado; «Nombre del grupo nuevo: Pendrives y tarjetas» y «Dentro de» enteros; añadido en «Pruebas» con 8.865 archivos y deshecho).
Descartado por el usuario (24/12/2026): el botón de Google Drive con cuenta dentro del programa (registro en Google Cloud). Basta lo de ahora: Drive para escritorio en Windows y el selector del sistema en Android (Drive, Dropbox, OneDrive…).
Estadísticas más rápidas (24/12/2026, para la APK 16): `detailed_stats` (stats.cpp) hace una sola pasada por `entries` (por unidad, extensión y año a la vez, con `anio_utc` en lugar de strftime) en vez de tres GROUP BY que ordenaban todo: 2,6 M de archivos de prueba, 9,2 → 0,57 s, mismo JSON byte a byte (en la P605 tardaba ~65 s). Prueba de los años en core/tests/test_estadisticas.cpp.
Reconocer el disco con fotos (24/12/2026, para la APK 16; pedido por el usuario: código de barras, texto de la trasera y portada): botón «Desde una foto…» en «Buscar disco en MusicBrainz» → `pantallas/foto_disco.dart` (`reconocerDiscoConFotos`: Hacer una foto (solo Android) / Elegir imágenes, campos Código, Número de catálogo, Artista, Álbum, líneas leídas que se pueden usar, casilla «Portada»). Código de barras: `util/codigo_barras.dart` con zxing_lib (Dart puro; zxing2 solo lee QR), en un Isolate. Texto: Android con ML Kit (`com.google.mlkit:text-recognition:16.0.1`, modelo dentro de la APK, minSdk 21; APK 26,6 → 36,8 MB) en `Fotos.kt` (canal «totalteca/fotos»: camara con FileProvider en cache/fotos, galeria, texto, limpiar; fotos reducidas a 2000 px y derechas); Windows con Windows.Media.Ocr (C++/WinRT, `runner/texto_imagen.cpp`, método «texto» del canal «totalteca/ventana» en otro hilo; windowsapp.lib; SIN PROBAR: aquí no hay Windows). `util/foto_disco.dart`: `analizarTexto` (código escrito con cifra de control, nº de catálogo, canciones, letras más grandes = artista/álbum), búsquedas en cadena (código → catno → artista/álbum → al revés), `consultaCodigoBarras` busca UPC-A y EAN-13 con 0 a la vez, y parecido de la portada con las carátulas de Cover Art Archive (huella de forma 8×8 + color, recortes del centro) para poner primero la más parecida. Pruebas: codigo_barras_test, foto_disco_test, foto_disco_pantalla_test. Ayuda: «Buscarlo con fotos del disco» en 07-anadir.md (y en inglés).
APK de prueba 16 compilada y mandada (24/12/2026, 38,6 MB; minSdk 21; ML Kit añade ACCESS_NETWORK_STATE, sin permiso CAMERA). Después de sus pruebas: datos de juegos (ScreenScraper como base principal, Redump/No-Intro por huella; registro del usuario guiado), luego discos NTFS y lectores, ayuda/manual de Android y publicar la 2.0.
Datos de juegos, pedido por el usuario el 24/12/2026 (después de las pruebas de la APK 16): reconocer también con una foto del cartucho, del disco o de la caja (código de barras, texto y parecido de la imagen, como con los CD); buscar en TODAS las bases importantes (ScreenScraper, IGDB, TheGamesDB, GameTDB, Redump/No-Intro por huella…) aunque pidan registro o clave, guardada en el programa como la de TMDb (secretos de GitHub; si falta, se pide y se guarda en ajustes). Búsqueda en cadena: en cuanto una base lo encuentra con seguridad, se para; solo sigue con las demás si se le pide («Buscar en más bases»).
Pruebas de la APK 16 en el A55 (24/12/2026): puntos 1 (Continuar), 2 (flecha del árbol), 3 («Sí (Tarjeta SD)») y 5 (deshacer en el idioma actual) bien. Para la APK 17: «%» con espacio de no separación en castellano (`conPorcentaje`): en Propiedades «(94 %)» partía el «%)» a la línea siguiente.
A55 con la APK 16: punto 4 bien (sin teclado al abrir; «Nombre del grupo nuevo» y «Dentro de» uno debajo del otro; ventana movible con el dedo). Para la APK 17: opciones de «Archivos de audio y vídeo» con margen en el menú (en dos líneas quedaban pegadas; en el campo, una línea con `selectedItemBuilder`) y la búsqueda desde fotos sigue, si artista+álbum no dan nada, con cada dato por su lado (como título y como artista) para dar siempre una lista donde elegir.
Búsqueda con fotos para todos los medios (pedido por el usuario el 24/12/2026): música, películas (TMDb) y juegos, también en la Consulta rápida; aunque no reconozca título, autor o año (o falte alguno), debe dar resultados para elegir, como la búsqueda a mano. Películas: falta «Desde una foto…» en la ventana de TMDb (hacerlo con los juegos).
Libros y publicaciones, pedido por el usuario el 24/12/2026 para la siguiente APK de pruebas: la misma búsqueda que música/películas y en los mismos sitios (también Consulta rápida), por foto, a mano o ambas; reconocimiento sobre todo por ISBN (ISBN-10, ISBN-13, código de barras EAN 978/979; revistas por ISSN/EAN 977) en las principales bases (propuestas: Open Library, Google Books, BNE (Biblioteca Nacional), ISSN Portal…). En cuanto una lo da completo, se para; botón para buscar en más bases.
Libros y publicaciones hechos (24/12/2026, para la APK 17): util/libros.dart (ISBN-10/13, EAN 978/979, ISSN y EAN 977 con suplemento, `codigosEnTexto` para el texto de las fotos; Open Library por ISBN (/api/books jscmd=data) y por título/autor (search.json), Google Books (volumes, q=isbn:/issn:/intitle:+inauthor:, clave opcional `GOOGLE_BOOKS_KEY` o ajuste `google_books_clave`; 429/403 = `limiteGoogle`); `buscarLibros` para en cuanto hay libro completo (con código) o lista (sin código), «Buscar en más bases» = `anterior:`; `completarLibro` completa la ficha por ISBN). pantallas/libro.dart: `buscarLibro` (Consulta rápida «Buscar un libro o una revista…», menú de la sesión rápida, «Buscar el libro…» en libros electrónicos/cómics y carpetas con ellos, `extensionesLibro`), ficha con Exportar y Guardar la portada, `pedirClaveGoogleBooks` (menú de opciones «Clave de Google Books (libros)…»). Fotos: `reconocerConFotos(medio: MedioFoto.libro/pelicula)` (misma ventana que los discos); TMDb con «Desde una foto…» y póster más parecido primero. BNE no está: sus webs están bloqueadas aquí y su API no se pudo comprobar. Pruebas: libros_test, libro_pantalla_test. Sin comprobar contra las webs reales (bloqueadas aquí): probar en el aparato.
Libros con datos reales (24/12/2026, entorno con openlibrary.org y catalogo.bne.es permitidos): Open Library comprobado; si /api/books no tiene la edición o su portada, `_olBuscarIsbn` usa search.json?isbn= (con la edición de ese ISBN). Añadida la Biblioteca Nacional de España (`BaseLibros.bne`, entre Open Library y Google Books): SRU de catalogo.bne.es/view/sru/34BNE_INST (alma.isbn, alma.issn, alma.title/alma.creator por palabras, alma.all_for_ui), fichas MARC 21 leídas con expresiones regulares (`_bneDeFicha`; sin portadas; primero las ediciones en el idioma del programa). datos.bne.es da 403. Google Books sin clave da 429 desde aquí.
Permiso de la cámara (24/12/2026, pedido por el usuario): CAMERA en el manifiesto (cámara no obligatoria) y pedido al tocar «Hacer una foto» (Fotos.kt `conPermisoCamara`; en Android 11+ sale «Mientras se usa la app / Solo esta vez / No permitir»); si se niega, aviso; si Android ya no lo pregunta, ventana con «Abrir los ajustes» (canal «ajustesApp»). Ojo: con CAMERA en el manifiesto, ACTION_IMAGE_CAPTURE falla sin el permiso concedido.
Depósito Legal de discos (24/12/2026, pedido por el usuario: muchos discos españoles no traen código de barras): la BNE guarda discos, vídeos (DVD/VHS), juegos (CD-ROM, cartuchos) y libros con su D.L. (campo MARC 017; 028 = sello: número de catálogo; 024 = código de barras). `normalizarDepositoLegal` («M-24.507-93» → «M 24507-1993», siglas de provincia), `depositoLegalEnTexto` (solo tras «D.L.»/«Dep. Legal»/«Depósito legal»), `buscarDiscoPorDepositoLegal` (alma.all_for_ui="M 24507-1993") en util/libros.dart. MusicBrainz: tercer modo «Depósito legal»; desde fotos el orden es código → catálogo → D.L. (BNE → código/catálogo/artista+título en MusicBrainz) → artista y álbum; si MusicBrainz no la tiene, ficha de la BNE con Exportar (`tablaDiscoBne`). Pedido después: lo mismo para películas, juegos y papel.
Depósito Legal también en libros (campo «ISBN, ISSN o depósito legal», `CodigoDepositoLegal`, solo la BNE) y películas (desde la foto: título y año de la BNE, `buscarPorDepositoLegal(tipos: 'g')`, en TMDb), 24/12/2026. Galería de fotos arreglada: Fotos.kt usaba los códigos 4721/4722 de Unidades.kt (ahora 4731-4733). MusicBrainz: reintenta 2 veces los fallos de red (`esperasFalloRedMB`) y el mensaje dice el motivo (o que no se ha sabido leer la respuesta). Fallos de conexión con MusicBrainz en el A55 (24/12/2026) sin explicar: probar con datos móviles.
Duplicados más rápidos (24/12/2026, P605 tardaba ~50 s con 2,6 M): `same_size_groups` (analysis.cpp) lee primero solo (tamaño, id) y luego, de los tamaños repetidos, los datos con una huella del nombre plegado (`folded_hash`, sin guardar los nombres); los nombres se leen al final solo de los grupos devueltos; con límite de grupos se recortan por el camino (`trim`, mismo orden que stable_sort); `fold_name` con atajo ASCII. 2,7 M de prueba (peor caso): 5,1 → 2,7 s. Estadísticas: «Marcar todos / Desmarcar todos» en Apartados (`_eligiendo`: la pantalla no cambia hasta marcar uno); Buscar: «Desmarcar todas» en Categorías y Etiquetas (pedido por el usuario). P605 con la APK 16: puntos 9-13 bien (13.3: «Grupo nuevo…» «Prueba cancelar» y Cancelar a los 500 elementos: sin grupo nuevo y «Lectura cancelada. El catálogo no ha cambiado.»).
P605 con la APK 16 (24/12/2026): también «No se puede conectar con MusicBrainz» (como el A55, misma red del usuario; fotos bien leídas). Certificados descartados (raices.pem = certifi 2026.11.20). Para la APK 17: 15 s para conectar con MusicBrainz (antes 8), 2 reintentos y el motivo en el mensaje; el teclado se esconde al tocar Buscar (MusicBrainz, fotos, TMDb, libros). Pedido al usuario: abrir musicbrainz.org en el navegador de la tableta y probar con datos móviles.
MusicBrainz saturado (24/12/2026, comprobado desde aquí con musicbrainz.org permitido en el entorno): la mitad de las peticiones daban 503 y la otra mitad cortaban la conexión a los 15-20 s; la app acababa en «No se puede conectar». Para la APK 17: `_pedir` reintenta con la misma cuenta atrás los 503/429 y los cortes, y si antes dijo «ocupado» da el mensaje de ocupado; 30 s para la respuesta; agente «TotalTeca/1.1.0 ( https://github.com/K4rnyx-lab/TotalTeca )», como piden sus normas.
APK de prueba 17 compilada y mandada (24/12/2026, 38,7 MB; 347 pruebas bien con 3.50 y analyze limpio con 3.32).
P605 con la APK 17: punto 6 bien (Duplicados del catálogo de 2,6 M: ~32 s, antes ~50; 5.000 grupos, 23.419 copias). Punto 7 bien (Buscar: «Desmarcar todas» quita Imágenes y Documentos; Estadísticas: Desmarcar/Marcar todos los Apartados).
P605 con la APK 17 (24/12/2026): en horizontal, al tocar un campo de las ventanas de libros/MusicBrainz/TMDb el teclado se escondía solo: con el teclado la ventana se quedaba baja (< 380/330 px) y pasaba a la lista con todo junto, que rehacía el campo y perdía el foco. Para la APK 18: la cabecera con los campos lleva una GlobalKey (`_claveCabecera`) en las dos formas (prueba en test/libro_pantalla_test.dart, falla sin el arreglo). La P605 tampoco leyó el ISBN de una foto (pedida la foto al usuario para ver si falla el código de barras o el texto).
Foto de libro en la P605 (APK 17): el código de barras se leía bien (3549540087654, de una partitura con «Ref. 8765»), pero no es ISBN (978/979) ni ISSN (977) y el campo quedaba vacío sin explicar. Para la APK 18: aviso «El código de barras … no es de un libro…» en la ventana de fotos (`_codigoNoLibro`, clave codigo-no-libro; prueba en test/libro_pantalla_test.dart).
Buscar con fotos (decidido por el usuario el 24/12/2026, para la APK 18; las tres partes): «Buscar con fotos…» en la Consulta rápida y en el menú de la sesión rápida (pantallas/buscar_con_fotos.dart: `buscarConFotos`, `abrirConFoto` → libros, TMDb o MusicBrainz en la sesión rápida). `adivinarMedio` (util/foto_disco.dart, local y al momento): ISBN/ISSN = libro; palabras de película o de disco (y canciones con duración) = lo que más pese; otro código sin más pistas = producto, se prueba como disco. La ventana de fotos (`reconocerConFotos(medio: null)`) pasa sola al tipo reconocido mientras no se elija a mano; botones Disco/Película/Libro o revista arriba en todas (`cambiar`; sin EstadoApp en MusicBrainz, sin ellos); en las de un tipo, «Las fotos parecen de: …» con «Buscarlo como…», y en libros con código de producto, «Buscarlo como disco/película». `ResultadoFotoDisco.medio`; cada ventana acepta `foto:` y busca al abrir. Ayuda: «Buscar con fotos» en 06-rapida.md (y en inglés). Pruebas: foto_disco_test, foto_disco_pantalla_test.
P605 con la APK 17: punto 8 cerrado (24/12/2026): libro con ISBN por cámara y por galería y CD por cámara: lee bien el código de barras y encuentra libros y discos; MusicBrainz tarda mucho (sigue saturado). Pruebas de la P605 de la APK 17 cerradas; faltan las del A55 (1-5).
A55 con la APK 17, punto 1 (24/12/2026): galería bien (CD de Pavarotti: código 028945210025, artista y álbum leídos; MusicBrainz dio 4 ediciones). Permiso de la cámara: al cerrar la pregunta de Android con Atrás sin elegir, salía «Android ya no vuelve a preguntarlo» (sin explicación tras cerrar también parecía «nunca»). Para la APK 18: «siempre» solo si antes de preguntar había explicación y después no, o si ya se apuntó (`camara_nunca` en SharedPreferences «totalteca_fotos», se borra al tener el permiso); Fotos.kt.
A55 con la APK 17: punto 1 cerrado (permiso dado en Ajustes › Permisos › Cámara «Permitir solo mientras se usa la app»; la cámara se abre, foto de la trasera y el código 028945210025 pasa a la búsqueda).
A55 con la APK 17: punto 2 cerrado (24/12/2026): con MusicBrainz saturado sale «No contesta MusicBrainz; reintento 1 de 2… / 2 de 2… Puedes cerrar la ventana si no quieres esperar» y al final llegan los resultados (código 028945210025: 4 ediciones; «Beatles»: 3.446 ediciones, las 50 primeras). No se llegó a ver el mensaje final de fallo porque acabó conectando.
A55 con la APK 17, punto 3: en la ventana de libros en vertical el teclado se escondía al tocar un campo (mismo fallo que la P605 en horizontal: con el teclado el alto baja de 380 y la cabecera se rehacía). Ya arreglado para la APK 18 con `_claveCabecera`; prueba nueva «móvil en vertical (A55)» en test/libro_pantalla_test.dart (falla sin la clave). La grabación del usuario no llegó.
A55 con la APK 17 (24/12/2026, grabaciones): en vertical, libros y películas (TMDb) imposibles de escribir porque el teclado se cerraba solo (ya arreglado para la APK 18 con `_claveCabecera`; pruebas «móvil en vertical (A55)» de libros y TMDb en test/libro_pantalla_test.dart, y de discos en test/disco_musicbrainz_test.dart, donde no pasaba: su cabecera no cambia de forma). Pedido por el usuario: cancelar «Buscar un disco en MusicBrainz…» o una lectura de la Consulta rápida ya no deja una «Sesión rápida» vacía en el árbol si se abrió para eso (`EstadoApp.quitarRapidaVacia`, vuelve al catálogo y la pantalla de antes; prueba en test/sesion_rapida_test.dart).
A55 con la APK 17: punto 4 bien (24/12/2026): Depósito Legal leído con la cámara en la cara impresa del propio CD («Depósito legal: B-22649-1993» → «B 22649-1993»); la BNE dio la ficha (Milladoiro, «Vía Láctea», Discmedi DM516CD, 1993) con Exportar. MusicBrainz estaba saturado: para la APK 18, la ficha dice «No se ha podido mirar en MusicBrainz…» en vez de «MusicBrainz no tiene esta edición» y el aviso de ocupado no va en rojo si hay ficha (prueba en test/foto_disco_pantalla_test.dart). Recordado por el usuario: el D.L. puede estar en la trasera, en el interior (libreto, página de créditos) o impreso sobre el disco: se lee en cualquier foto que lleve «D.L.»/«Depósito legal».
A55 con la APK 17: punto 5 bien (24/12/2026): libros a mano («los mejores versos» + «gloria fuertes» → Open Library), por la foto del código de barras de la contracubierta (978-84-305-2403-7, ficha con portada, Exportar, Guardar la portada) y por la página de créditos: el ISBN escrito se leyó mal («845/35331») pero el D.L. «Z 3080-98» → BNE dio «La gaita de boto aragonesa» (ISBN 8487333311, completada con Open Library). Para la APK 18: las líneas de créditos («SBN:», «D.L.: …», números sueltos) ya no se proponen como título/autor ni salen entre las líneas para tocar en libros (`esLineaDeCreditos`/`sinLineasDeCreditos` en util/foto_disco.dart; antes el título quedaba «SBN:»). Pruebas de la APK 17 cerradas en los dos aparatos.
APK de prueba 18 compilada y mandada (24/12/2026, 38,8 MB; 362 pruebas bien con 3.50 y analyze limpio con 3.32).
A55 con la APK 18 (24/12/2026, grabación): punto 1 bien en TMDb en vertical (el teclado sigue abierto al escribir «hulk» y busca; en MusicBrainz también); falta verlo en libros. Punto 2 bien: tras cancelar «Buscar un disco en MusicBrainz…» (la franja decía «Sesión rápida (no se guarda) · 0 unidades») vuelve a Inicio con «Abiertos (1)» y sin sesión rápida.
A55 con la APK 18, punto 3 (24/12/2026): disco y libro reconocidos solos; un DVD con solo su código de barras (8436027571421, «min aprox. - DVD9») se buscaba en MusicBrainz. Para la APK 19: `_rePelicula` reconoce DVD5/DVD9/DVD-10…, «min aprox.», BD-25/50, zona, idiomas, versión original, tráiler, escenas, «mayores de N», calificada, pantalla ancha, 2,35:1…; un código de producto sin más pistas se mira en la BNE (`tipoPorCodigoBarras` en util/libros.dart, letra de tipo de la cabecera MARC → `medioDeTipoBne`: j/i disco, g película, a/t/c/d libro) con el aviso «Mirando el código de barras en la Biblioteca Nacional…»; y si MusicBrainz no encuentra nada con lo de las fotos, «¿No es un disco?» con «Buscarlo como película» / «como libro o revista» (`_fotoUsada`, `ResultadoFotoDisco.como`). Pruebas en foto_disco_test y foto_disco_pantalla_test.
A55 con la APK 18, punto 4 bien (créditos de «La gaita de boto aragonesa»: D.L. «Z 3080-98» → ficha). El usuario recuerda que la cámara debe dejar hacer zoom y usar los modos de foto (macro): con ACTION_IMAGE_CAPTURE la cámara de Samsung sale en modo simple (sí hay zoom .5/1x/2, no hay macro).
A55 con la APK 18, punto 5 bien (cerrar la pregunta del permiso con Atrás: «Sin permiso… vuelve a tocar», Android vuelve a preguntar; «Mientras se usa la aplicación» abre la cámara). Pruebas del A55 de la APK 18 cerradas; faltan las de la P605 (6-8).
Cámara con todos sus modos (pedido por el usuario el 24/12/2026, para la APK 19): botón «Cámara con todos sus modos» en la ventana de fotos (solo Android, `hayCamaraCompleta`): canal «camaraCompleta» de Fotos.kt abre INTENT_ACTION_STILL_IMAGE_CAMERA (la cámara normal con macro, zoom…; sin permiso CAMERA) con un Toast «Haz la foto y vuelve a TotalTeca con Atrás…»; al volver abre la galería (ACTION_PICK, recientes primero; si no hay, GET_CONTENT) y la foto elegida se lee como las demás. Ayuda en 07-anadir.md (y en inglés). Kotlin compilado (APK sin mandar).
Aviso «es de otro tipo» (pedido por el usuario el 24/12/2026, para la APK 19): `AvisoOtroTipo` (pantallas/otro_tipo.dart) en MusicBrainz, TMDb y libros. 1) Por el código, al momento: ISBN/ISSN en discos o películas → «Este código es un ISBN: es un libro.» con «Buscarlo en libros»; código de producto en libros → «no es de un libro…» con «Buscarlo como disco/película». 2) Con un código de producto o un Depósito Legal, la BNE a la vez que la búsqueda (`fichaPorCodigoBarras`/`buscarPorDepositoLegal`, caché, espera 0,5 s `esperaOtroTipo`): si es de otro tipo, «Según la Biblioteca Nacional de España, esto es una película: «Título» (año).» con el botón a su ventana y el título de la BNE (TMDb no busca por código). 3) Sin resultados: «¿No es un disco?» con «Buscarlo como…» los otros dos y «Buscar con fotos…». Pasar cierra la ventana actual y abre la otra con `abrirConFoto` (ResultadoFotoDisco como portador de datos); sin EstadoApp solo se dice qué es. `sinResultadosTmdb` en util/tmdb.dart. Ayuda «Si buscas algo de otro tipo» en 06-rapida.md (y en inglés). Prueba test/otro_tipo_test.dart.
P605 con la APK 18 (24/12/2026, grabaciones): punto 6 bien (teclado en horizontal en libros, MusicBrainz y TMDb; TMDb pedía la clave porque las APK de prueba van sin ella).
P605 con la APK 18, punto 7 bien (24/12/2026): la foto de un libro-disco de una editorial musical (código 3549540087654) da el aviso «no es de un libro» con «Buscarlo como disco/película». Al probar «como película», el título propuesto era «ReT. 080» (la «Ref.» leída) y TMDb dio una película sin relación. Para la APK 19: «Ref.»/«Re. 080» son líneas de créditos (`esLineaDeCreditos`) y en películas el título y las líneas para tocar van sin las de créditos, como en libros.
P605 con la APK 18, punto 8 bien (24/12/2026): Depósito Legal B-22649-1993 con MusicBrainz ocupado: «No se ha podido mirar en MusicBrainz. Datos de la Biblioteca Nacional de España:» y el aviso de ocupado sin rojo. Pruebas de la APK 18 cerradas en los dos aparatos.
APK de prueba 19 compilada y mandada (24/12/2026, 38,8 MB; 369 pruebas bien con 3.50 y analyze limpio con 3.32): cámara con todos sus modos, DVD reconocido («DVD9», BNE por código), aviso «es de otro tipo», «Ref.» fuera del título.
Lo que falta para la 2.0 de Android (dicho al usuario el 24/12/2026): juegos (siguiente bloque), ayuda y manual para el táctil (D), discos duros grandes/NTFS y lectores por OTG (al final), y publicar (E: clave de firma propia como secreto, APK oficial en GitHub con la clave de TMDb, versión 2.0.0, notas). Ojo: el lector de texto de Windows (runner/texto_imagen.cpp) está sin compilar ni probar: hay que compilar y probar la portable de Windows antes de publicar.
A55 con la APK 19, punto 1 bien (24/12/2026): «Cámara con todos sus modos» abre la cámara normal con el aviso, zoom en el código de barras, Atrás → Android pregunta con qué app elegir (Galería, Fotos…: ACTION_PICK) → la foto se lee y MusicBrainz busca.
A55 con la APK 19, punto 2 (24/12/2026): DVD con solo su código de barras (8436027571421): la BNE no lo tiene y TMDb (solo busca por título) buscaba «edia s.» (de «media s.l.»). Hecho para la APK 20 (aprobado por el usuario): `util/codigo_producto.dart` (`buscarProductoPorCodigo`: BNE → UPCitemdb trial (gratis, sin clave, 100/día por conexión) → Discogs con clave personal (`Authorization: Discogs token=`; ajuste `discogs_token`, constante `DISCOGS_TOKEN` (secreto opcional en compilar.yml), `pedirClaveDiscogs` en pantallas/clave_discogs.dart, menú «Clave de Discogs (códigos de barras)…»); en cuanto una lo tiene, se para; da título, artista, año, tipo y base). Ventana de fotos: el título y el tipo salen de ahí («Según UPCitemdb, el código de barras … es: «…»»); en películas, si ninguna lo tiene, «no está en las bases… haz también una foto de la portada». `AvisoOtroTipo` usa la misma cadena. `esLineaDeCreditos`: nombres de empresa («media s.l.», «edia s.», S.A., S.L.U., Ltd, Inc, GmbH). Desde aquí UPCitemdb da 429 (IP del proxy compartida): probar en el aparato. Pruebas: test/codigo_producto_test.dart, foto_disco_pantalla_test, otro_tipo_test.
P605 con la APK 19, punto 4 (24/12/2026): bien (ISBN en MusicBrainz → «Buscarlo en libros» → ficha; el DVD 8436027571421 en MusicBrainz → «¿No es un disco?» → «Buscarlo como película»). Pedido por el usuario: en TMDb no se podía escribir el código de barras. Para la APK 20: campo «Código de barras (opcional)» en la ventana de TMDb (`codigoTmdb`): al buscar, su título sale de la cadena BNE → UPCitemdb → Discogs (si el título está vacío o salió de otro código); si ninguna lo tiene, lo dice (`codigo-tmdb-no`). Pasar a TMDb desde otra ventana o desde fotos lleva el código.
P605 con la APK 19, punto 5 bien (24/12/2026): «zzzz qqqq» en libros → «¿No es un libro o una revista?» con los botones a MusicBrainz, TMDb y «Buscar con fotos…».
P605 con la APK 19, punto 6 (24/12/2026): el libro de la editorial de material musical y educativo (código 3549540087654, no es partitura; recordado por el usuario) seguía con el título «KeT. 080» (TMDb daba una película sin relación): el lector lo leía seguramente con los ceros como letra O. Para la APK 20: línea con cifras y sin ninguna palabra de 4 letras o más = referencia (`esLineaDeCreditos`). Pruebas de la APK 19 cerradas en los dos aparatos.
APK de prueba 20 compilada y mandada (24/12/2026, 38,8 MB): películas por código de barras (BNE → UPCitemdb → Discogs), campo de código en TMDb, «media s.l.»/«KeT. 080» fuera del título, clave de Discogs.
A55 con la APK 20, puntos 1-2 (24/12/2026, grabación): el DVD 8436027571421 no está en la BNE ni en UPCitemdb (o UPCitemdb no contestó); el título propuesto seguía siendo «edia s.I.» (la «l» leída como «I») y TMDb buscaba con él («Edia's Dividuals»); avisos en rojo demasiado largos. Para la APK 21: «s.I.»/«S.I.» también son nombre de empresa; avisos cortos («El código … no está en las bases consultadas. Haz una foto de la portada o escribe el título.»), y si una base no contestó o se pasó el límite del día se dice así y no se guarda como «no está» (`productoSinComprobar`); aviso de libros más corto.
A55 con la APK 20, punto 3 (24/12/2026): con su token de Discogs el DVD 8436027571421 tampoco sale (en la APK 20 no se distingue si Discogs rechazó la clave). Para la APK 21: si Discogs da 401, «Discogs no acepta la clave guardada…» (`discogsRechazaClave`). Pedido un código seguro para probar Discogs: 5099750442227 (Thriller, edición especial europea).
A55 con la APK 20 (24/12/2026, grabación): con 5099750442227 escrito en TMDb, «Según UPCitemdb, esto es un disco: «Thriller»» (UPCitemdb contesta en el aparato; a Discogs no se llegó). La ventana de fotos de películas no tenía campo para el código de barras y los campos no salían hasta hacer una foto (el usuario lo escribió en «Depósito legal»). Para la APK 21: campo «Código de barras (EAN o UPC)» en películas (con la foto se rellena), campos a la vista desde el principio cuando ya se sabe el tipo, y 12-13 cifras escritas en el Depósito Legal se toman como código.
P605 con la APK 20, punto 4 bien (25/12/2026): en «Película» el título queda vacío (sin «KeT. 060») y el aviso dice que el código no está en las bases. En «Disco» «KeT. ö60» salía como artista: para la APK 21 artista y álbum del disco sin líneas de créditos (`sinLineasDeCreditos(musica: true)`, que conserva nombres de una palabra con cifras como «U2» o «UB40»). Pruebas de la APK 20 cerradas.
APK de prueba 21 compilada y mandada (25/12/2026, 38,8 MB; 381 pruebas bien con 3.50 y analyze limpio con 3.32).
P605 con la APK 21, punto 5 bien (25/12/2026): libro de la editorial musical (3549540087654): en «Disco» artista y álbum vacíos (sin «KeT. 060») y el código en su campo; en «Película» el código en su campo, título vacío y el aviso corto «no está en las bases consultadas». Faltan los puntos 1-4 del A55.
A55 con la APK 21, punto 1 bien (25/12/2026): campos a la vista sin fotos en «Película»; 5099750442227 → TMDb con «Según UPCitemdb, esto es un disco: «Thriller»» → «Buscarlo en MusicBrainz» → tras los reintentos por saturación, «Michael Jackson - Thriller (special edition)», 2001, Epic.
A55 con la APK 21, puntos 2-3 (25/12/2026, grabación): con «Hacer una foto» el código de barras del DVD (8436027571421) no se leyó (6 líneas de texto, título «ameo.en», TMDb dio «Brasil, Ame-o ou Chore»). Punto 3 bien (5099750442227 en «Depósito legal» → TMDb con el código y «Thriller»); al pegar el código en «Título» se buscaba como título. Para la APK 22: si no se lee el código de barras se usan sus cifras escritas, también en trozos («8», «436027», «571421»: `analizarTexto`) y pasan al campo del código; «ameo.en» y direcciones web fuera del título; 12-13 cifras en «Título» (fotos y TMDb) pasan al código. Pedida la foto del DVD para probar el lector de códigos.
A55 con la APK 21 (25/12/2026, grabación): con «Cámara con todos sus modos» (foto en la galería) el código 8436027571421 sí se lee (con «Hacer una foto» no se leyó). Título propuesto «BCN» (de «08021 - BCN»), TMDb dio «BCN Knockout!». Para la APK 22: en las fotos con código de barras, las líneas de menos de 4 letras no se proponen como título de película (`_sinPalabrasCortas`).
A55 con la APK 21, punto 4 (25/12/2026): con su token, 8436027571421 → «no está en las bases consultadas» (Discogs consultado y clave aceptada, pero el aviso no lo decía y el usuario pensó que no se miraba). Para la APK 22: el aviso nombra las bases (`avisoProductoNoEsta`: «…no está en la Biblioteca Nacional, UPCitemdb ni Discogs»; sin clave, lo dice y cómo añadirla). Pruebas de la APK 21 cerradas. APK de prueba 22 compilada y mandada (25/12/2026; 383 pruebas bien).
P605 con la APK 22, punto 2 (25/12/2026): con «Hacer una foto» el código del DVD se lee (8436027571421, 15 líneas), pero el título era «Calvet 30 08021• BCN» (la dirección junto a las barras); con zoom solo al código, título vacío y aviso de bases: bien. Para la APK 23: líneas con código postal de 5 cifras, @ o «+34» son créditos (`esLineaDeCreditos`).
A55 con la APK 22, punto 1 bien (25/12/2026): 8436027571421 en TMDb → «Mirando en las bases (Biblioteca Nacional, UPCitemdb…) qué es…» y «…no está en la Biblioteca Nacional, UPCitemdb ni Discogs».
A55 con la APK 22, punto 3 (25/12/2026): foto de toda la trasera del DVD con «Hacer una foto»: código 8436027571421 leído (57 líneas), aviso de bases bien, pero el título era «Duración: 92 min aprox. - DVDg - Color» y TMDb dio «Duración (1970)». Para la APK 23: las líneas técnicas de película (`esLineaTecnicaPelicula`: palabras de `_rePelicula`, «Duración», «Audio», «Formato», «Disco - La película», «Extras», «Contenido»…) no se proponen como título.
A55 con la APK 22, punto 4 bien (25/12/2026): 5099750442227 pegado en «Título» pasa al código y sale «Thriller» con «Según UPCitemdb, esto es un disco». Pruebas de la APK 22 cerradas. APK de prueba 23 compilada y mandada (25/12/2026; 383 pruebas bien): solo A55.
A55 con la APK 23 (25/12/2026, grabación, «Los chicos del coro»): trasera: código y D.L. «B 20278-2005» leídos, título «Cuaderno de música: "Canto contracampo ,» (lista de extras), TMDb daba «El cuaderno». La BNE sí tiene ese D.L. («Los chicos del coro», Cameo Media 0180), pero su título solo se usaba si con el leído no salía nada. Portada: «LOS CHICOSDELCORO» (palabras juntas) → TMDb sin resultados; con espacios, «Los chicos del coro (2004)». Para la APK 24: el título de la BNE por el D.L. manda (si no da nada, el leído); líneas con comillas o que acaban en coma no son título; `variantesTitulo` separa artículos y preposiciones pegados (`_partirPegadas`).
APK de prueba 24 compilada y mandada (25/12/2026, 38,8 MB; 383 pruebas bien): solo A55 («Los chicos del coro»: trasera con D.L. → BNE; portada con palabras pegadas).
A55 con la APK 24 (25/12/2026): punto 2 bien (portada «LOS CHICOSDELCORO» sin corregir → «Los chicos del coro (2004)»). Punto 1: en esa foto el código de barras salía cortado por el borde y no se leyeron ni el código ni el D.L., así que la BNE no se consultó; título «Andio: V.O. Francés ESTÉREO» (TMDb dio «Modelo Estéreo»). Para la APK 25: líneas de sonido e idiomas (ESTÉREO, MONO, 5.1, DTS, V.O., Dolby…) no son título. Pedido al usuario repetir el punto 1 con el código entero y la línea del Depósito Legal bien visibles.
A55 con la APK 24, punto 1 repetido bien (25/12/2026): foto de la mitad de abajo de la trasera → código 8436027571421 y D.L. «B 20278-2005»; en TMDb el título pasa solo a «Los chicos del coro» (BNE), año 2005, y sale «Los chicos del coro (2004)». En la ventana de fotos el título propuesto era «Para todos los públhcos.»: para la próxima APK, «Para todos…»/«públicos» son líneas técnicas. Pruebas de la APK 24 cerradas. Siguiente: juegos.
Datos de juegos hechos (25/12/2026, sin compilar en APK; las webs de juegos no se alcanzan aquí: formato de su
documentación, probado con respuestas simuladas en test/juegos_test.dart y test/juego_pantalla_test.dart). Núcleo:
`tt_rom_hashes` (CRC32/MD5/SHA-1; .zip por su cabecera; más de max_bytes = solo tamaño) y `tt_dat_find` (DAT .dat/.xml
de No-Intro y Redump de una carpeta, en caché por fecha y tamaño; core/tests/test_capi_juegos.cpp). util/juegos.dart:
`Plataforma`/`plataformas` (alias, extensiones, id de ScreenScraper solo los seguros), `plataformaDeTexto`,
`consultaJuegoDeNombre` (quita las marcas de No-Intro), `buscarJuegos` en cadena: huellas (ScreenScraper jeuInfos) →
Depósito Legal (BNE, tipo «m») → código de barras (BNE o UPCitemdb da el título) → título en ScreenScraper, IGDB
(token de Twitch en caché), TheGamesDB, RAWG y BNE; se para en la primera que da algo (la BNE sola no para: sin
carátula); `anterior:` = «Buscar en más bases»; `completarJuego` (ficha de RAWG y las demás bases). Claves: secretos
opcionales SCREENSCRAPER_DEVID/DEVPASSWORD, IGDB_CLIENT_ID/SECRET, THEGAMESDB_KEY, RAWG_KEY (compilar.yml) o ajustes
`claves_juegos` (cada base con las del usuario si las puso; `clavesJuegosDe` en estado.dart) y carpeta de DAT
`carpeta_dats`. pantallas/juego.dart: `buscarJuego` (Consulta rápida «Buscar un juego…», menú de la sesión rápida,
«Buscar el juego…» en ROM y carpetas con ROM), `DialogoJuego` (título, consola con lista, código o D.L., «Desde una
foto…», «Archivo de la ROM…» con huellas y DAT), ficha con Exportar y «Guardar la carátula…», `pedirClavesJuegos`
(menú de opciones «Claves de las bases de juegos y DAT…», con los pasos de cada base). Fotos: `MedioFoto.juego`
(`_reJuego` en adivinarMedio, BNE «m», UPCitemdb «video games»; título sin `esLineaTecnicaJuego`: consola, PEGI…).
Ayuda «Datos de juegos» en 07-anadir.md (y en inglés). GameTDB no tiene API: no está. Pendiente: que el usuario
consiga las claves (guía paso a paso) y probarlo en los aparatos en la próxima APK.
Decidido por el usuario (25/12/2026): la 2.0 sale a la vez en Windows y Android, solo cuando esté todo cerrado en los dos
sistemas (juegos con sus claves, ayuda y manual táctiles, portable de Windows con el lector de texto de las fotos probado,
NTFS/OTG, instalador y APK oficial). Claves pedidas: ScreenScraper y TheGamesDB (textos en inglés dados al usuario); RAWG e
IGDB se sacan al momento con el usuario.
Claves de juegos (25/12/2026): RAWG_KEY, IGDB_CLIENT_ID e IGDB_CLIENT_SECRET guardadas por el usuario como secretos de GitHub
(app de Twitch «TotalTeca», http://localhost, Confidencial). ScreenScraper y TheGamesDB: pidiéndolas en sus foros.
Capturas de la ayuda (castellano e inglés) rehechas para la portable de Windows y la APK 25.
Claves de juegos completas (25/12/2026): también SCREENSCRAPER_DEVID/DEVPASSWORD (cuenta de desarrollador creada al
momento por su robot; devid = nombre de usuario; 1 hilo, 20.000 búsquedas/día) y THEGAMESDB_KEY (1.000 peticiones al mes
para todos). La ficha de ScreenScraper exige guardar en el aparato lo descargado: caché `util/cache_juegos.dart`
(respuestas de las bases en «cache juegos» junto a los ajustes, sin claves en la clave de la caché; 90 días, «no está» 7;
carátulas 365 días con `imagenJuego` en pantallas/juego.dart). APK 25 y portable de Windows con todo lo de la 2.0.
Portable n273 compilada (25/12/2026; la n272 falló: test_idioma y coroutine experimental de VS 2026 en texto_imagen.cpp, ahora en C++20). APK de prueba 25 mandada (39,1 MB). Lista de pruebas: final de docs/pruebas-portable.md.
Para la APK 26 (25/12/2026): los DAT se buscan también en subcarpetas (hasta 3 niveles); arcade y Neo Geo por el nombre corto
de MAME (pedido por el usuario): `nombreCortoArcade` («mslug.zip» o título corto con consola Arcade/Neo Geo) → ScreenScraper
jeuInfos con romnom y systemeid 75 (MAME) o 142 (Neo Geo), y su título completo para las demás bases; consola por las carpetas
(`plataformaDeCarpetas`: «MAME», «FBNeo», «Recreativas», «Neo Geo»…); «Buscar el juego…» en .zip/.7z de esas carpetas.
DAT de libretro (formato clrmamepro) comprobados con tt_dat_find. Los DAT de MAME no se usan (sets de varios archivos).
A55 con la APK 25: punto 1 bien (claves y carpeta de DAT en la microSD). Para la APK 26: la carpeta de los DAT se ve como «Tarjeta SD › DAT» (rutaLegible).
A55 con la APK 25: puntos 2 y 4 bien (Super Mario World con carátulas; «Buscar en más bases» 30 → 83 resultados con IGDB, TheGamesDB y RAWG; ficha completada con las cuatro bases y la clasificación). Sin consola salía primero un pirata de Mega Drive de 1996: para la APK 26, a igualdad de puntos, primero el más antiguo (`_ordenar`).
A55 con la APK 25: punto 3 bien (Exportar a Word en Drive con la carátula; Guardar la carátula). Al terminar se abría solo «Abrir con» de Android (opción «Abrir el informe al terminar», marcada de entrada): para la APK 26, en Android desmarcada de entrada y casilla «Abrir el informe al terminar» también en las ventanas de exportar discos, películas, libros y juegos (exportar_disco.dart).
A55 con la APK 25, punto 5 (25/12/2026): 30 resultados con carátulas al momento, pero el wifi seguía encendido con el modo avión (Samsung lo deja): falta repetirlo con el wifi apagado.
A55 con la APK 25, punto 5 bien (25/12/2026): con modo avión y el wifi apagado, «Super Mario World» da al momento los 30 resultados con carátulas y la ficha completa (caché de juegos).
A55 con la APK 25, punto 6 (25/12/2026, trasera entera de un juego de PC con Guybrush Threepwood): reconocido como juego, pero el código de barras (0 23272 00388 3, torcido y en la esquina) no se leyó y el título salió del texto curvo de colores («prÓtna Avemiuwa de Guybrush Threepwood!»); la búsqueda seguía girando a los 40 s sin decir qué base miraba. Pendiente: repetir con la foto solo del código y mirar la espera.
A55 con la APK 25, punto 6 repetido (25/12/2026): foto solo del código (023272003883, juego de PC): leído bien, pero sin pistas en el texto se tomó por disco y fue a MusicBrainz. Para la APK 26 (pedido por el usuario): botón «Juego» arriba en la ventana de fotos (MedioFoto.ordenBotones; en el móvil estrecho sin iconos) y «Buscarlo como juego» en libros con código de producto; la búsqueda de juegos dice «Mirando en {base}…» (alMirar de buscarJuegos) y cada base espera como mucho 12 s + 20 s.
A55 con la APK 25, punto 6 a mano (25/12/2026): «Buscar un juego…» con el código 023272003883 solo: ninguna base lo tiene y decía «No se ha podido buscar: … (o pon las claves…)» con las claves puestas: para la APK 26, «El código … no está en la Biblioteca Nacional ni en UPCitemdb. Escribe el título o haz una foto de la portada.». Con «la fuga de monkey island» y PC: «Escape from Monkey Island» (IGDB, por su nombre en castellano), ficha con carátula. Punto 6 cerrado.
A55 con la APK 25, punto 7 bien (25/12/2026): trasera de «Los chicos del coro»: código y D.L. «B 20278-2005» leídos, TMDb con «Los chicos del coro» (BNE) y 2005 → «Los chicos del coro (2004)». Para la APK 26: «N° Expediente 1CIC» (y PAL, NTSC, ICAA) son líneas técnicas (salía como título en la ventana de fotos), y en TMDb el código que nadie tiene no se avisa en rojo si ya hay título (escrito o de la BNE). Pruebas del A55 de la APK 25 cerradas.
P605 con la APK 25: punto 8 bien (25/12/2026; claves de las bases de juegos y carpeta de DAT).
ROM en .7z (25/12/2026, pedido por el usuario, para la APK 26): `sevenzip_members` (core/src/sevenzip.cpp) lee el índice del .7z con el LZMA SDK 24.09 (dominio público, core/third_party/lzma-sdk, biblioteca `tt_lzma`) sin descomprimir; con una sola ROM dentro se toman su CRC32, tamaño y nombre, como en los .zip (`make_rom_candidate`, `tt_rom_hashes`, `verify_roms`). Pruebas con .7z inventados en core/tests/7z. «Buscar el juego…» también en .zip/.7z de cualquier carpeta con nombre de consola (`esJuegoComprimido`).
P605 con la APK 25: con TotalTeca en segundo plano, conectar un USB la ponía delante. Para la APK 26: «Volver a TotalTeca al conectar» solo si estaba a la vista al conectar o el explorador la acaba de tapar (< 2,5 s; `dejoDeVerseEn` en Unidades.kt).
Nombres cortos de arcade sin conexión (25/12/2026, pedido por el usuario tras «thoop.zip» en la P605 con la APK 25): assets/juegos/arcade.tsv.gz (19.000 juegos, 257 KB: MAME 2017 de libretro-database y FinalBurn Neo de libretro/FBNeo; corto, título, año, fabricante, N = Neo Geo), util/nombres_arcade.dart (`juegoArcade`, `tituloArcadeLimpio`). Se usa con el archivo de la ROM, con «Buscar el juego…» de un .zip/.7z y en `buscarJuegos` (paso 1b, `baseNombresArcade`); el nombre escrito a mano sin consola no (sonic, mario… también son cortos de MAME).
P605 con la APK 25, punto 10 bien (25/12/2026, grabación): pendrive leído en la sesión rápida → mantener pulsada «Magical Quest Starring Mickey Mouse» (.sfc) → «Buscar el juego…» con título y Super Nintendo → ScreenScraper da el juego → ficha con carátula y descripción → «Buscar en más bases» la completa con IGDB, TheGamesDB y RAWG. Falta el punto 11 (ventana en horizontal y vertical).
P605 con la APK 25, punto 11 bien (26/12/2026, dos grabaciones): ventana «Buscar un juego» en vertical y horizontal (campos enteros, teclado abierto en Título y la ventana encima, se mueve con el dedo), «sonic» → 23 resultados de IGDB con carátulas, lista desplazable, ficha con Exportar, Guardar la carátula, Buscar en más bases y Atrás. Pruebas de la APK 25 cerradas. Siguiente: APK 26.
APK de prueba 26 compilada y mandada (26/12/2026, 39,4 MB; 412 pruebas bien con 3.50 y analyze limpio con 3.32): .7z, nombres de arcade sin conexión, DAT en subcarpetas, botón «Juego» en fotos, «Mirando en…», USB en segundo plano, abrir el informe desmarcado en Android y los demás arreglos de las pruebas de la APK 25.
Claves personales (26/12/2026, pregunta del usuario): lo puesto en los menús de opciones se queda en los ajustes del aparato y no va en las compilaciones; los secretos de GitHub (claves del programa) sí van dentro. Pedido al usuario que mire si tiene DISCOGS_TOKEN (clave personal) en los secretos y la quite.
Google Books (26/12/2026): el usuario no tenía DISCOGS_TOKEN en los secretos (bien). compilar.yml pasa ahora el secreto opcional GOOGLE_BOOKS_KEY (clave de API del programa, proyecto «TotalTeca» en Google Cloud con la Books API, restringida a esa API); guiado para crearla.
Pendiente (26/12/2026, el usuario lo hará al día siguiente desde el portátil): crear la clave de Google Books en Google Cloud y guardarla como secreto GOOGLE_BOOKS_KEY (pasos dados en la conversación: proyecto TotalTeca, Books API, clave restringida a esa API).
A55 con la APK 26, punto 1 bien (26/12/2026, grabación): el código 023272003883 (también con PC y como 0023272003883) da «El código … no está en la Biblioteca Nacional ni en UPCitemdb. Escribe el título o haz una foto de la portada.», sin hablar de claves, con «¿No es un juego?» y sus botones.
A55 con la APK 26, punto 2 bien (26/12/2026, grabación): foto solo del código (023272003883) con «Cámara con todos sus modos»: botones Disco/Película/Libro/Juego arriba; en «Juego» busca como juego con «Mirando en ScreenScraper… / IGDB…». Pero el título propuesto era «s0 personal.» (letra pequeña cortada junto a las barras: «los términos», «len utilizarse», «rcas»…) y salían juegos de «Persona»; con «la fuga de monkey island» a mano, «Escape from Monkey Island». Para la APK 27: líneas que empiezan en minúscula o hablan de condiciones de uso (términos, reservados, prohibido…) son créditos (`esLineaDeCreditos`), y en discos solo se conservan palabras cortas que empiezan en mayúscula o cifra (U2, UB40).
A55 con la APK 26, punto 3 bien (26/12/2026): «super mario world» sin consola → 30 resultados; primero el de 1991 (Nintendo Classics, Nintendo), luego Super Nintendo 1992, NES 1995 (J.Y. Company) y el pirata de Mega Drive de 1996 ya en cuarto lugar.
A55 con la APK 26, punto 4 (26/12/2026, grabación): exportar juego y película a Word en Drive sin abrir «Abrir con» al terminar, aviso «Informe creado» y de subida bien; pero en el juego la casilla «Abrir el informe al terminar» salía marcada (sus ajustes de APK anteriores ya guardaban «true»; el usuario la desmarcó y en la película ya salía desmarcada). Para la APK 27: en Android la casilla se guarda como `abrir_informe_android`, así que en las instalaciones de antes empieza desmarcada.
A55 con la APK 26, punto 5 bien (26/12/2026): la carpeta de los DAT se ve como «Tarjeta SD › DAT» (sus DAT están sueltos, sin subcarpetas: lo de las subcarpetas queda probado solo con las pruebas automáticas).
A55 con la APK 26, punto 6 bien (26/12/2026, dos grabaciones): TMDb con «los chicos del coro» y el código 8436027571421 → «Los chicos del coro (2004)» sin aviso en rojo; sin título, el aviso rojo «El código … no está en la Biblioteca Nacional, UPCitemdb ni Discogs. Haz una foto de la portada o escribe el título.». Pruebas del A55 de la APK 26 cerradas; faltan las de la P605 (7-11).
P605 con la APK 26, punto 7 bien (26/12/2026, grabación): «Archivo de la ROM…» → thoop.zip (2,90 MB, CRC32 AE2A07D3): «Según la lista de MAME y FinalBurn Neo: «Thunder Hoop (ver. 1, checksum 02a09f7d)» (Gaelco, 1992)», Título «Thunder Hoop», consola Arcade, «Mirando en ScreenScraper…» y la ficha de ScreenScraper con carátula y descripción en castellano. No probó otro .zip ni Neo Geo.
P605 con la APK 26, punto 7 (2.º zip, 26/12/2026): otra recreativa de Gaelco («World Rally», 1993) también se reconoce (antes no). Pedido por el usuario: la ficha decía «Plataforma: Gaelco» sin decir que es arcade. Para la APK 27: las placas de recreativa de ScreenScraper (Gaelco, CPS-1/2/3, Naomi, Atomiswave, Model 1-3, System 16…, Taito, Konami, Cave, PGM, Neo-Geo MVS…) salen como «Arcade (Gaelco)» (`esPlacaArcade` en util/juegos.dart).
P605 con la APK 26, punto 8 bien (26/12/2026, grabación): pendrive en la sesión rápida → carpeta «Arcade» → mantener pulsado el .zip de World Rally → «Buscar el juego…» con «World Rally Championship» y Arcade → ScreenScraper no lo da por título, IGDB sí: «World Rally» (Arcade, 1993, Gaelco) el primero y su ficha. Para la APK 27: desde el menú se pasa también el nombre del .zip (`DialogoJuego.nombreArchivo`), así ScreenScraper lo busca por el nombre corto como con «Archivo de la ROM…».
P605 con la APK 26, punto 9 bien (26/12/2026, dos grabaciones): wrally2.7z (recreativa) por «Archivo de la ROM…» → «World Rally 2 - Twin Racing» (Gaelco, 1995) de ScreenScraper con ficha; y desde el menú de la carpeta «Arcade» de la sesión rápida → «Buscar el juego…» con «World Rally 2: Twin Racing» y Arcade → ScreenScraper. Sin probar un .7z de consola con una sola ROM (cubierto por las pruebas automáticas).
P605 con la APK 26, punto 10 bien (26/12/2026, grabación): con TotalTeca en segundo plano (botón Inicio), al conectar el pendrive solo se abre «Mis Archivos» de Samsung y TotalTeca no se pone delante.
P605 con la APK 26, punto 11 bien (26/12/2026, grabación): con TotalTeca a la vista y «Volver a TotalTeca al conectar una unidad» marcada, al conectar el pendrive TotalTeca sigue delante y sale el aviso de unidad conectada. Pruebas de la APK 26 cerradas en los dos aparatos.
APK de prueba 27 compilada y mandada (26/12/2026, 39,4 MB; 414 pruebas bien con 3.50 y analyze limpio con 3.32): letra pequeña fuera del título, «Abrir el informe» desmarcado en Android (`abrir_informe_android`), «Arcade (Gaelco)», «Buscar el juego…» de un .zip con el nombre corto. Se prueba al día siguiente.
Consulta rápida entera sin desplazar (pedido por el usuario el 26/12/2026, ya no se añaden más opciones tras la de juegos): opciones en 1, 2 o 3 columnas según el ancho (`_OpcionRapida` en rapida.dart), márgenes menores en pantallas bajas y sin la explicación de arriba si el alto es < 480 (móvil en horizontal). Prueba test/consulta_rapida_cabe_test.dart (10 tamaños de móvil, tableta y PC, castellano e inglés). Para la APK 28.
Pregunta abierta al usuario (26/12/2026): «incorporar los juegos a un catálogo como el resto». Hoy solo los CD de MusicBrainz se añaden como unidad; películas (TMDb, quitado por el usuario en la n257) y libros son solo consulta.
Añadir al catálogo y «¿Añadir otra?» (decidido por el usuario el 26/12/2026, grupos por tipo): juegos físicos y libros o revistas EN
PAPEL se añaden desde su ficha («Añadir al catálogo…», solo si la ventana no se abrió desde un archivo del catálogo ni con
«Archivo de la ROM…»: `anadible`); las ROM/ISO y libros electrónicos ya están como archivos. Núcleo `tt_add_item` (unidad sin
archivos, soporte 8 = Juego, 9 = Libro o revista; CD Bank los exporta como 0); pantallas/anadir_objeto.dart (`ObjetoFisico`,
`crearObjeto` en un paso de deshacer, grupo propuesto «Juegos › Consola», «Libros» o «Revistas» (solo ISSN), creado si falta;
datos en las notas con `notasDeFicha`, carátula/portada como «Carátula: url» que Propiedades enseña (`imagenDeNotas`); ISBN o
código al campo de código de barras). Sin Actualizar/Comparar/Juntar (`esObjetoFisico`). Después de añadir, «¿Añadir otro?»
(`preguntarAnadirOtro`) en juegos (misma consola), libros y CD de MusicBrainz a mano (mismo catálogo y grupo). Unidades y
discos: `DialogoAnadirOtra` en acciones.dart (mismo catálogo y grupo, también otro catálogo con `Destino.elegirOtro(grupo:)`):
con lector espera el siguiente disco (huella de Conectadas) y lo lee solo; si no, lista de unidades conectadas; sin avisos de
unidad conectada mientras está abierta (`anadiendoSeguido`). Prueba: test/anadir_objeto_test.dart y core test_capi_cd_audio.
Películas en físico al catálogo (pedido por el usuario el 26/12/2026, grupos por formato): «Añadir al catálogo…» en la ficha de
TMDb solo si se buscó a mano, con fotos o desde la Consulta rápida (`DialogoPeliculaTmdb.anadible`: sin archivo, carpeta,
unidad ni disco del lector). Soporte 10 = Película (`soportePelicula`, icono movie_outlined añil; `tt_add_item` acepta 8-10).
`ObjetoFisico.formatos` (`formatosPelicula`: DVD, Blu-ray, 4K Ultra HD, VHS, Otro) → desplegable «Formato» (recordado);
`conFormato` añade el formato al grupo («Películas › Blu-ray») y «Formato: …» a las notas («Otro» no). «¿Añadir otra?» con
«Añadir otra película». Póster en las notas como «Póster: url» (`imagenDeNotas`).
A55 con la APK 27, punto 1 (26/12/2026, grabación): foto solo del código 023272003883 con «Cámara con todos sus modos»: código bien, pero el
título seguía siendo «SO personal.» (el lector lo leyó en mayúsculas). Para la APK 28: en las fotos con código de barras que no son
portada, para título/artista/autor solo cuentan las líneas de letras grandes (`soloLetrasGrandes`: ≥ 1,6 × la línea mediana de la
foto; en un primer plano del código no queda ninguna), y hasta tres palabras acabadas en punto son letra pequeña (`esLineaDeCreditos`).
A55 con la APK 27, punto 1 repetido (26/12/2026, foto macro solo del código): código 023272003883 leído y título vacío (bien);
la búsqueda dice que no está en la BNE ni en UPCitemdb, pero «Buscar en más bases» no hacía nada (las bases que faltan solo
buscan por título y no había). Para la APK 28: `BusquedaJuegos.quedanBases` exige título, así que el botón no sale sin él.
A55 con la APK 27, punto 2 bien (26/12/2026, grabación): «Abrir el informe al terminar» sale desmarcada al exportar un juego y no se abre solo «Abrir con». Pruebas del A55 de la APK 27 cerradas; faltan las de la P605 (3-4).
P605 con la APK 27, punto 3 bien (26/12/2026, grabación): «Archivo de la ROM…» con el .7z de World Rally → ficha de ScreenScraper con «Plataforma: Arcade (Gaelco)». Falta el punto 4.
P605 con la APK 27, punto 4 bien (26/12/2026, grabación): «Buscar el juego…» desde el menú del .zip de World Rally en la sesión rápida → ScreenScraper (por el nombre corto). Pruebas de la APK 27 cerradas en los dos aparatos. Siguiente: APK 28.
APK de prueba 28 compilada y mandada (26/12/2026, 39,5 MB; 443 pruebas bien con 3.50 y analyze limpio con 3.32): Consulta rápida sin desplazar, añadir juegos/libros/películas en físico, «¿Añadir otra?», título solo de letras grandes en fotos con código, sin «Buscar en más bases» sin título.
A55 con la APK 28, punto 1 bien (26/12/2026, grabación): la Consulta rápida cabe entera sin desplazar en vertical y en horizontal.
A55 con la APK 28, punto 2 bien (26/12/2026, grabación): foto del código 023272003883 con texto de alrededor: título vacío (solo letras grandes), aviso de que no está en la BNE ni en UPCitemdb y sin «Buscar en más bases».
A55 con la APK 28, punto 3 bien (26/12/2026, grabación: juego añadido con carátula). Hecho para la APK 29 (pedido por el usuario):
en vertical, la ventana «Añadir al catálogo» casi a todo el ancho, nombre en varias líneas y grupo entero; Propiedades con la
carátula arriba y los datos debajo si es estrecho (antes «Muestr / a CD / Bank…»; prueba en test/propiedades_movil_test.dart);
el catálogo siempre a la vista (también con uno solo) con «Abrir otro catálogo…» y «Catálogo nuevo…» (se abren en la ventana y
quedan elegidos; sin catálogo abierto ya no da error). Menú del catálogo y de los grupos: «Añadir disco, película, libro o
juego…» (pantallas/anadir_articulo.dart, en lugar de «Añadir disco desde MusicBrainz…»): pregunta qué y abre su búsqueda; la
ventana de añadir trae ese catálogo y grupo (`destinoPedido` en anadir_objeto.dart). Todo es código común: va igual en Windows.
A55 con la APK 28, punto 4 bien (26/12/2026, grabación): libro 9788430524037 añadido en «Libros» con su código de barras. Propiedades en vertical partía la columna de arriba a la derecha (Grupo, Añadido, Código de barras): es lo ya arreglado para la APK 29 (carátula arriba y datos debajo).
A55 con la APK 28, punto 5 bien (26/12/2026, grabación): «Los chicos del coro» con Formato DVD → «Películas › DVD (nuevo)»; «Añadir otra película» → «Amelie (2001)» con DVD ya elegido y grupo «Películas › DVD»; las dos en el árbol con el icono de película. Visto en la grabación: el campo «Título» de TMDb en vertical es estrecho (se ve «chicos del coro» cortado por delante).
A55 con la APK 28, punto 6 bien (26/12/2026, grabación): guardar en Drive con el aviso de subida; Propiedades de «Amelie» y «Los chicos del coro» con el póster y «Formato: DVD» al principio de las notas (la columna de arriba a la derecha aún partida en la APK 28: arreglado para la 29). Para la APK 29 (pedido por el usuario): en la ventana de TMDb, si es estrecha (< 480 px), el título va solo a lo ancho y debajo el año y Buscar (prueba en test/libro_pantalla_test.dart).
P605 con la APK 28, punto 7 bien (26/12/2026, grabación): la Consulta rápida cabe entera sin desplazar.
P605 con la APK 28, punto 8 bien (26/12/2026, grabación): pendrive añadido desde el panel de Inicio en «Grupo B» → «Añadido al catálogo» con la lista de unidades (Memoria, Tarjeta SD y el pendrive con «ya está en el catálogo») → Tarjeta SD con «Este catálogo» y «Grupo B» ya elegidos → añadida; las dos «En el catálogo» en el panel. No se probó sacar y meter el pendrive con la ventana abierta (sin aviso).
P605 con la APK 28, prueba de sacar y meter el pendrive con «Añadido al catálogo» abierta (26/12/2026, grabación): no sale el aviso (bien), pero la ventana encogía y se recentraba a saltos, y al cerrarla el aviso de esa unidad ya no salía. Para la APK 29: `AltoQueNoBaja` (adaptable.dart: la ventana no encoge mientras está abierta) y los avisos de lo conectado con ella abierta se guardan (`_avisosAplazados` en ventana.dart) y salen al cerrarla (`EstadoApp.alTerminarSeguido`), salvo la unidad elegida para añadir a continuación (pruebas en test/anadir_objeto_test.dart y test/movil_vertical_test.dart).
P605 con la APK 28, punto 9 bien (26/12/2026, grabación): la ficha de World Rally abierta desde el .zip de la sesión rápida no trae «Añadir al catálogo…» y la buscada a mano sí. Pero con «world rally» a mano no salía el de recreativa (ScreenScraper por título da Pac-Man World Rally, ZX Spectrum…): para la APK 29, con la consola Arcade o Neo Geo (o sin consola) el título escrito se busca en la lista de MAME y FinalBurn Neo (`cortoArcadeDeTitulo` en util/nombres_arcade.dart: título justo y, con la consola elegida, el más corto que empieza por él: «World Rally» → «World Rally Championship», wrally) y ScreenScraper lo da por el nombre corto; sin consola va entre los demás resultados (`arcadeSinConsola`), y con Arcade las placas («Arcade (Gaelco)») puntúan como Arcade en el orden. El usuario dice que mantener pulsado un campo no deja pegar: en las pruebas (Flutter 3.50 y 3.32) sale «Pegar» y pega; pedido dónde le pasa. La ventana «en blanco» de la grabación es la cámara, que quema la pantalla.
Pegar en el Título de «Buscar un juego» (P605, 26/12/2026): no salía «Pegar»; probablemente el portapapeles estaba vacío (con el campo vacío y nada copiado, Android y Flutter no enseñan menú). Pedido al usuario repetirlo copiando antes un texto.
Decidido por el usuario (26/12/2026): NTFS y lectores de CD/DVD por OTG se adelantan (antes de la ayuda táctil). Los lectores se implementan aunque no vayan en sus tabletas antiguas (pueden ir en aparatos y consolas Android actuales). NTFS: se prueba con un pendrive formateado en NTFS en Windows, con la APK 28.
Lectores de CD/DVD/Blu-ray por USB en Android hechos (26/12/2026, para la APK 29; sin probar con un lector de verdad): núcleo disc_fs.cpp (ISO 9660 con Joliet y Rock Ridge, UDF 1.02-2.60 con metadatos de Blu-ray y VAT; número de serie de Windows en ISO como Wine y en UDF como el winserialnum de udfinfo; imágenes de prueba en core/tests/discos) y usb_drive.cpp (Bulk-Only/SCSI sobre usbdevfs con el fd de UsbDeviceConnection: INQUIRY, TUR, READ TOC, GET CONFIGURATION, READ DISC INFORMATION, READ CAPACITY, READ(10), expulsar; el disco queda como disco virtual (set_virtual_disc) y TOC virtual: volume_of, scan, tt_disc_id lo usan como montado; tt_usb_drive_attach/detach, tt_usb_test_attach con imagen para pruebas, tt_video_disc_kind). Android: LectoresUsb.kt (canal «totalteca/lectores»: candidatos de almacenamiento USB, solo se prueban los que tienen nombre de lector o que Android no montó en 8 s; permiso del sistema; claimInterface) y util/lectores_usb.dart (Conectadas lo mira cada vuelta; raíz «/lector-usb/<id>»). Película por VIDEO_TS/BDMV/HVDVD_TS/VCD o archivos de vídeo (pedido por el usuario: TMDb aunque el lector lo vea como datos; también en Windows). Pruebas: core test_disco y test_lector_usb, app test/lector_usb_test.dart. Ayuda «Lectores de CD, DVD y Blu-ray por USB en Android» en 07-anadir.md (y en inglés).
LOST.DIR (carpeta de Android para restos de archivos dañados) se salta como carpeta del sistema salvo con «Incluir las carpetas del sistema» (pedido por el usuario el 26/12/2026, para la APK 29); las demás que crea Android al montar (Android, DCIM, Music…) se siguen leyendo.
NTFS en el A55 con la APK 28 bien (26/12/2026, grabación): pendrive NTFS1 formateado en Windows (16 GB, serie 00DE74CF) sale en el aviso y en Unidades conectadas; añadido con 143 archivos en 10 carpetas y 2,56 GB, igual que Windows (143 archivos, 10 carpetas, 2.563.985.706 bytes); tildes y ñ bien («Álbum Ñandú»); Android no creó carpetas en él. También reconoce su segunda partición «UEFI_NTFS» (1,03 MB, la que deja Rufus en los pendrives de arranque). Falta la P605 (Android 5).
NTFS en la P605 (Android 5.1.1) con la APK 28 (26/12/2026): Android no monta la partición NTFS; solo la pequeña FAT «UEFI_NTFS» de Rufus (con EFI, README.txt y la LOST.DIR que crea Android), que TotalTeca ve como «Almacenamiento USB · 1,03 MB». Es de Android, no de TotalTeca. Propuesta al usuario: leer NTFS (y exFAT) nosotros por USB, como los lectores de discos (claimInterface + READ(10) + MBR/GPT + NTFS propio), solo cuando Android no monte la partición.
NTFS y exFAT propios en Android (26/12/2026, para la APK 29; pedido por el usuario tras ver que la P605 no monta NTFS): núcleo disk_fs.cpp (tabla de particiones MBR con extendidas o GPT, sin tabla también; NTFS: recorre la $MFT entera con sus trozos y extensiones, nombres largos, $STANDARD_INFORMATION, tamaño de $DATA, etiqueta de $Volume, libre por $Bitmap, serie = 32 bits bajos como Windows; exFAT: carpetas con o sin cadena de FAT, etiqueta, libre por el mapa de bits, serie de 32 bits). usb_drive: los discos (tipo 0 en INQUIRY) con algún volumen NTFS o exFAT se apuntan; cada volumen es un disco virtual perezoso (`set_virtual_disc_lazy`: el contenido se lee la primera vez), raíces /lector-usb/<id>, -2…; extraíble (3) o disco duro (4) según el bit RMB; READ(16) pasados 2 TB; quitar = soltarlo. API: tt_usb_disk_volumes, tt_list_virtual_dir (elegir carpetas), tt_usb_test_attach_disk. Dart: Conectadas añade `Catalogo.discosUsb()`, conectar en un Isolate, `LectoresUsb.soltar` al quitar con seguridad, elegir_carpetas con `Catalogo.listarVirtual`, raicesConSerie con los discos USB. Kotlin: no prueba lo que Android ha montado (particiones vold de número mayor 8 en /proc/mounts, también en Android 5). Sin duración ni etiquetas de audio/vídeo en estos volúmenes. Imágenes de prueba con tests/discos/hacer_ntfs_exfat.sh; pruebas core test_disco_ntfs y app test/lector_usb_test.dart. Ayuda «Pendrives y discos en NTFS o exFAT que Android no lee» en 07-anadir.md (y en inglés).
P605 con la APK 28, punto 10 bien (26/12/2026, grabación): dos juegos de Mega Drive añadidos con «Añadir otro juego» y carátula; el primer título no lo encontró (el usuario probó otro; mensaje ilegible en la grabación) y salieron también de bases distintas de ScreenScraper. Pegar en el Título funciona (el portapapeles estaba vacío). Pruebas de la APK 28 cerradas. Siguiente: APK 29.
Para la APK 29 (foto del usuario tras el punto 10): un juego de varias plataformas («Streets of Rage (Arcade, Linux, Wii, Mega Drive, …, 1991)») se añade con la consola buscada en el nombre y el grupo, o con la primera si no se buscó ninguna (`plataformaParaAnadir` en util/juegos.dart; prueba en test/juegos_test.dart).
P605 con la APK 29, punto 1 (26/12/2026, grabación): pendrive NTFS1 (solo la partición NTFS): sale la pregunta de permiso USB de Android, NTFS1 en Unidades conectadas (Extraíble · 16,0 GB), añadido entero en «Pendrives y tarjetas» (2,56 GB, «En el catálogo «NTFS1»») y otra vez con «Elegir carpetas» en un grupo de prueba (2,51 GB); carpetas y archivos se ven en el árbol y la lista (Fotos, Video…). Faltan: recuentos exactos, «Álbum Ñandú» y Quitar con seguridad.
P605 con la APK 29, punto 1 cerrado (26/12/2026, foto y dos grabaciones): Propiedades de NTFS1 con serie B3F5BD68, NTFS, 16,0 GB, 2.563.985.706 bytes usados (igual que Windows), 9 carpetas y 143 archivos (la carpeta «Álbum Ñandú» ya no está en el pendrive); tildes y ñ bien («Ñandú JáJóJúJé.txt», «Comerás flores - Lucía…»); Quitar con seguridad → «Ya puedes quitar «NTFS1» con seguridad» y sale del panel. Arreglado para la APK 30: Propiedades decía «Conectada ahora: No (no se encuentra su número de serie)» con el NTFS1 puesto (`rutaConectadaAsync` miraba la carpeta en el sistema de archivos; ahora las raíces /lector-usb/ se miran en el núcleo; prueba en test/lector_usb_test.dart) y `rutaLegible` muestra esas raíces con la etiqueta («NTFS1 › Fotos»).
P605 con la APK 29, punto 2 (26/12/2026, grabación): «world rally» con Arcade → «World Rally» (Arcade (Gaelco), 1993, ScreenScraper) solo y primero, ficha con «Plataforma: Arcade (Gaelco)». Sin consola no salía el de recreativa (30 resultados: ZX Spectrum, WRC…): sin consola solo valía el título exacto de la lista de MAME («World Rally Championship»). Para la APK 30: también sin consola el título que empieza por lo escrito (`empiezaPor: true`), añadido a los demás; prueba en test/juegos_test.dart.
P605 con la APK 29, punto 3 bien (26/12/2026, grabación): menú de «Grupo B» → «Añadir disco, película, libro o juego…» → Juego → «golden axe» con Mega Drive (IGDB: Linux, Wii, Mega Drive, PC, Mac) → «Añadir al catálogo…» trae el catálogo y «Grupo B» → añadido como «Golden Axe (Mega Drive, 1989)» dentro de Grupo B (solo la consola buscada en el nombre).
P605 con la APK 29, punto 4 (26/12/2026, dos grabaciones): con «Añadido al catálogo» abierta la ventana ya no encoge ni salta; con un pendrive FAT normal (Almacenamiento USB, 61,9 GB) sale en la lista de la ventana y, al tocar Terminar, su aviso de unidad conectada. La primera vez ese pendrive normal pidió el permiso USB como si fuera NTFS: Android 5 lo comprueba (fsck) antes de montarlo y pasaban los 8 s. Para la APK 30 (LectoresUsb.kt): mientras Android lo comprueba (ACTION_MEDIA_CHECKING sin montaje después) no se prueba; con ACTION_MEDIA_NOFS/UNMOUNTABLE (NTFS en Android 5) se prueba al momento; si no hay ninguna señal, a los 15 s (y como mucho a los 90 s). Con el NTFS1 sale encima la pregunta de permiso de Android (es del sistema).
P605 con la APK 29, punto 5 bien (26/12/2026, grabación): con «Incluir las carpetas del sistema» marcada sale LOST.DIR; deshecho y añadido sin marcarla, no sale.
A55 con la APK 29, punto 6 bien (26/12/2026, grabación): menú de «Grupo B» → «Añadir disco, película, libro o juego…» (¿Qué quieres añadir? con las cuatro opciones) → libro «los mejores versos»/«gloria fuertes» (Open Library) → «Añadir al catálogo» casi a todo el ancho, nombre en dos líneas, catálogo a la vista, «Grupo B» ya elegido y lista de grupos entera → «Añadido al catálogo» con «Añadir otro libro o revista»; Propiedades en vertical con la portada arriba y los datos debajo sin partir. No se desplegó el campo Catálogo (falta ver «Abrir otro catálogo…»/«Catálogo nuevo…»). Visto: en Propiedades en vertical el recuadro de Notas es estrecho (a la derecha de su título).
A55 con la APK 29, punto 7 bien (26/12/2026, grabación): título de TMDb solo a lo ancho y Año/Buscar debajo; «Los chicos del coro» → «Añadir al catálogo…» → Catálogo con «Abrir otro catálogo…» y «Catálogo nuevo…» → «Catálogo nuevo…» pide dónde guardarlo (Drive, «Pruebas Catalogos.tteca»: en TotalTeca un catálogo es un archivo, como en Windows) → queda elegido con «Películas › DVD (nuevo)» → añadida y el catálogo nuevo en el árbol. Para la APK 30: desde la ventana de añadir, abrir o crear un catálogo ya no pregunta «Ya hay catálogos abiertos» (se abre junto a los demás: cerrar los abiertos quitaría el catálogo de donde se venía; `nuevoCatalogo(junto:)`); Notas de Propiedades a todo el ancho debajo de su título en el móvil (`_fila(arribaSiEstrecho:)` en marcas.dart); y, pedido por el usuario, la ventana de añadir un disco de MusicBrainz también tiene el campo Catálogo con «Abrir otro catálogo…» y «Catálogo nuevo…» (`_campoCatalogo`, `EleccionDiscoMB.catalogo`), como películas, libros y juegos (las unidades ya lo tenían con «Otro catálogo…»/«Catálogo nuevo…»). Pruebas de la APK 29 cerradas.
APK de prueba 30 compilada y mandada (26/12/2026, 39,7 MB; 451 pruebas bien con 3.50 y analyze limpio con 3.32): «Conectada ahora» y rutas de NTFS1, «world rally» sin consola, sin pedir permiso USB mientras Android comprueba un pendrive, catálogo nuevo al añadir discos de MusicBrainz, sin «Ya hay catálogos abiertos» desde la ventana de añadir, Notas a todo el ancho.
P605 con la APK 30, punto 1 bien (26/12/2026, grabación): NTFS1 añadido otra vez entero en «Pendrives y tarjetas» (9 carpetas, 143 archivos, 2.563.985.706 bytes); Propiedades con «Conectada ahora: Sí (NTFS1)».
P605 con la APK 30, punto 2 (26/12/2026, grabación): en «Añadir carpetas…» de la Consulta rápida NTFS1 no salía (solo Tarjeta SD y Memoria de dispositivo: el explorador de carpetas_android.dart solo listaba lo que monta Android); leer la unidad entera sí va (sesión rápida con sus carpetas). Para la APK 31: el explorador lista también los discos USB que lee TotalTeca (`Catalogo.discosUsb`, con etiqueta y capacidad) y entra en sus carpetas con `listarVirtual` en un Isolate (prueba test/explorador_usb_test.dart).
P605 con la APK 30, punto 3 bien (26/12/2026, grabación): Quitar con seguridad → «Ya puedes quitar «NTFS1» con seguridad» y sale de Unidades conectadas; al volver a enchufarlo, pregunta de permiso USB de Android → NTFS1 otra vez en el panel («Extraíble · 16,0 GB · En el catálogo: «NTFS1»»). En la grabación no se ve el aviso flotante de unidad conectada.
P605 con la APK 30, punto 3: el aviso flotante de unidad conectada (Ver en el catálogo, Actualizar…) también sale al volver a enchufar NTFS1 (confirmado por el usuario).
Recordado por el usuario (26/12/2026): el «pendrive normal» de 61,9 GB de sus pruebas es exFAT (no FAT32). La P605 (Samsung, Android 5) lo monta ella misma como «Almacenamiento USB»; si Android no lo montara (NOFS), TotalTeca lo leería por USB con su lector exFAT y entonces sí pediría el permiso.
P605 con la APK 30, punto 4 bien (26/12/2026, grabación): pendrive exFAT de 61,9 GB enchufado varias veces sin la pregunta de permiso USB; sale como «Almacenamiento USB» (Android 5 no da la etiqueta de lo que monta él; leerla por USB obligaría a quitárselo a Android).
P605 con la APK 30, punto 5 bien (26/12/2026, grabación): «world rally» sin consola → «World Rally» (Arcade (Gaelco), 1993, ScreenScraper) el segundo de 31, con su ficha. Pedido por el usuario: al tocar Buscar no se notaba que buscaba. Para la APK 31: `BotonBuscar` (pantallas/boton_buscar.dart) en juegos, MusicBrainz, TMDb y libros: mientras busca sigue de color, con ruedecita y «Buscando…» (tocarlo no lanza otra búsqueda); prueba test/boton_buscar_test.dart.
A55 con la APK 30, punto 6 (26/12/2026, grabación): «Beatles»/«Abbey Road» (97 ediciones; MusicBrainz ocupado, reintentos hasta 4 de 4) → campo Catálogo con los abiertos, «Abrir otro catálogo…» y «Catálogo nuevo…» bien. «Pruebas Catalogos.tteca» (creado en el punto 7 de la APK 29) pesaba 0 kB en Drive y al abrirlo salía «No es un catálogo comprimido de TotalTeca»: el catálogo nuevo solo se escribía en la copia del aparato hasta Guardar. Con otro catálogo («Prueba CD») el disco se añadió bien en «Música (grupo nuevo)». Para la APK 31: un catálogo nuevo se lleva ya a su original (`despuesDeEscribir` en `Catalogo.abrir`), un .tteca de 0 bytes se abre como catálogo nuevo vacío (una consulta dice «El archivo está vacío…» sin escribir nada), no se abre dos veces el mismo original de Drive (`_sesionDelMismoOrigen` en estado.dart, por `origenDe`) y el campo Catálogo vuelve a enseñar el que había si se cancela o falla (`_vueltas` en la clave, ventanas de MusicBrainz y de añadir objetos). Prueba en test/catalogo_test.dart.
A55 con la APK 30, punto 7 bien (26/12/2026, foto): Propiedades de «Los chicos del coro (2004)» en vertical con el póster arriba, los datos debajo y «Notas» con su recuadro a todo el ancho debajo del título («Formato: DVD», título original, año, duración, géneros, dirección, guion). El recuadro llega como mucho a 8 líneas y el resto se ve desplazando dentro (propuesto al usuario que crezca entero en el móvil).
Para la APK 31 (pedido por el usuario tras el punto 7): en el móvil las Notas de Propiedades salen enteras (sin tope de 8 líneas; la ventana se desplaza). Prueba en test/propiedades_movil_test.dart. Pruebas: 454 bien con 3.50.
APK de prueba 31 compilada y mandada (26/12/2026, 39,7 MB; 454 pruebas bien con 3.50 y analyze limpio con 3.32): NTFS1 en «Añadir carpetas…», «Buscando…» en el botón, catálogo nuevo escrito ya en Drive y .tteca de 0 bytes, campo Catálogo que vuelve al anterior, notas enteras en el móvil.
A55 con la APK 31, prueba 1 bien (26/12/2026, grabación): «Buscar un juego…» con «world rally»: el botón sigue verde con la ruedecita y «Buscando…» (Desde una foto y Archivo de la ROM apagados, «Mirando en ScreenScraper…» debajo) y vuelve a «Buscar» con los 31 resultados; en MusicBrainz («beatles»/«abbey road», 97 ediciones) contestó enseguida. Al cancelar, la sesión rápida vacía se quita (Inicio con Abiertos (3)).
A55 con la APK 31, prueba 2 bien (26/12/2026, tres grabaciones): A) «Pruebas Catalogos.tteca» de 0 B en Drive se abre sin error como catálogo vacío y Drive lo deja en 2,0 KB; B) «Catálogo nuevo…» desde «Añadir al catálogo» de TMDb → «Prueba 31.tteca» en Drive, elegido con «Películas › DVD (nuevo)», añadida «Los chicos del coro (2004)» (2 KB en Drive); C) «Abrir otro catálogo…» cancelado: el campo vuelve al catálogo que había. Pero el grupo pedido («Grupo B», abierto desde su menú) pasaba al propuesto («Películas › DVD»): para la APK 32 se queda el grupo si sigue el mismo catálogo (prueba en test/anadir_objeto_test.dart; MusicBrainz ya lo hacía). Prueba 3 bien: Notas enteras en Propiedades del móvil.
P605 con la APK 31, prueba 4 bien (26/12/2026, grabación): permiso USB de Android → Consulta rápida › Leer unidades o carpetas › «Añadir carpetas…» → NTFS1 en la lista (con Tarjeta SD y Memoria de dispositivo) → sus carpetas (Arcade, DAT, Documentos, Fotos, Música…) → Fotos («No hay carpetas dentro. Puedes elegir esta.») → «NTFS1 › Fotos» marcada → Leer → sesión rápida con «Pendrives y tarjetas › Fotos» (4 imágenes, 28,7 MB). Pruebas de la APK 31 cerradas en los dos aparatos.
Clave de Google Books hecha (26/12/2026, guiado con el usuario): proyecto «TotalTeca» en Google Cloud (creado con Edge: en Firefox no se creaba), Books API habilitada, una sola clave «TotalTeca Books» sin restricción de aplicaciones y limitada a Books API, guardada como secreto GOOGLE_BOOKS_KEY en GitHub (compilar.yml ya lo pasa; la APK oficial también tendrá que pasarlo). Siguiente (pedido por el usuario): disco NTFS de más de 500 GB con alimentación, SSD de 1 TB sin alimentación y lector de DVD, con la APK 31.
P605 con la APK 31, prueba D1 bien (26/12/2026, grabación): disco mecánico de 3,5" con alimentación propia, NTFS, «LECTURA_BLUSENS» (750 GB): permiso USB → en Unidades conectadas como «Disco duro · 750 GB» → Añadir en «Prueba discos» (20.074 elementos, lectura muy rápida según el usuario) → Propiedades igual que Windows: serie EE12B276, 763 carpetas, 19.311 archivos, 522.065.234.114 bytes, «Conectada ahora: Sí (LECTURA_BLUSENS)»; carpetas y archivos (cbr, epub, pdf) bien; Guardar en Drive y «Ya puedes quitar «LECTURA_BLUSENS» con seguridad».
P605 con la APK 31, prueba D2 (26/12/2026, grabación): SSD Crucial X8 de 1 TB en exFAT, SIN alimentación externa (OTG directo): Android 5 no lo montó y salió la pregunta de permiso USB, así que lo leyó el lector exFAT propio (etiqueta «Crucial_X8», serie C0FC52E6, «Disco duro · 1,00 TB»). Examinar 205.234 elementos ~1 min 50 s y luego leer; Propiedades: 7.021 carpetas, 198.213 archivos, 649.785.875.668 bytes, «Conectada ahora: Sí (Crucial_X8)»; Guardar en Drive bien. Windows (Explorador, Ctrl+A) daba 7.020 carpetas, 198.210 archivos, 649.785.875.484 bytes: 1 carpeta, 3 archivos y 184 bytes de diferencia, seguramente ocultos que el Explorador no cuenta (pedido al usuario `dir /s /a` para comprobarlo). El usuario tuvo que probar el orden de conexión (micro-USB a la tableta o USB-C al disco primero) porque tardaba más que otras unidades.
D2 comprobado con la consola (26/12/2026): `dir /s` en Windows da 198.217 archivos, 649.785.876.051 bytes y 7.025 carpetas; TotalTeca 4 archivos, 383 bytes y 4 carpetas menos, que son las carpetas del sistema que se saltan sin «Incluir las carpetas del sistema» (System Volume Information, $RECYCLE.BIN y lo que llevan dentro). El Explorador contaba aún menos porque no puede entrar en ellas. SSD exFAT cerrado.
P605 con la APK 31, prueba D3 bien (26/12/2026, grabación): disco de 2,5" WD de 5 TB en NTFS («WD5TB», serie A8DA62A1), SIN alimentación externa: permiso USB → «Disco duro · 5,00 TB» → examinar 524.500 elementos ~2 min 15 s y leer ~1 min → Propiedades: 24.578 carpetas, 500.000 archivos, 4.542.156.739.432 bytes, «Conectada ahora: Sí (WD5TB)». Windows (`dir /s`): 24.581 carpetas, 500.001 archivos, 4.542.156.739.561 bytes: la diferencia (3 carpetas, 1 archivo de 129 bytes = desktop.ini de la papelera) son las carpetas del sistema. Más de 2 TB (READ(16)) comprobado. Capacidad 5.000.945.204.736 (Windows 5.000.945.201.152, 3.584 bytes menos) y libre 456.696.119.296 (Windows 456.691.924.992, 4 MB menos): diferencias pequeñas de cómo cuenta Windows. «Archivo más reciente: 01/01/2098» (algún archivo con fecha errónea en el disco). Tildes, vídeos y carpetas bien; Guardar en Drive y Quitar con seguridad bien.
P605 con la APK 31, prueba D4 (26/12/2026, grabación): lector de DVD USB ASUS SDRW-08D2S-U (un solo cable mini-USB, sin
alimentación propia), conectado directo a la tableta. Vacío y cerrado lo reconoce («Lector de CD/DVD · Sin disco · ASUS
SDRW-08D2S-U») y «Expulsar» lo abre. Con un DVD o un CD de audio dentro hace ruidos, sale DOS veces seguidas la pregunta
de permiso USB de Android, el lector aparece un momento («Unidades conectadas (3)») y desaparece («(2)»): el lector se
desconecta y se vuelve a conectar él solo al girar el disco (Android solo vuelve a preguntar el permiso si el aparato es
nuevo para él), seguramente por falta de corriente al arrancar el motor. TotalTeca no le hace ningún reinicio USB.
Pendiente: repetirlo con un hub con alimentación (o en el A55) antes de tocar el código.
P605 con la APK 31, D4 con el hub con alimentación (26/12/2026, grabación): permiso USB una sola vez y el DVD sale en
Unidades conectadas como «LOS_CHICOS_DEL_CORO_SCN · DVD · DVD-ROM · 7,83 GB · No está en el catálogo» (capacidad igual que
Windows, 7.830.947.840): confirmado que sin hub era falta de corriente. Siguen: Propiedades, Añadir, TMDb, expulsar y CD de audio.
P605 con la APK 31, D5 parte A (26/12/2026, grabación; con hub): DVD «LOS_CHICOS_DEL_CORO_SCN» añadido (53 elementos, grupo
propuesto «Películas»; también en «Prueba discos»): Propiedades con serie C25AE2FA, UDF, 2 carpetas y 51 archivos, usado
7.830.241.280 bytes (igual que Windows; capacidad 7.830.949.888, 2 KB más que Windows), AUDIO_TS y VIDEO_TS en el árbol, menú
con «Datos de la película en TMDb…». Arreglado para la APK 32: «Conectada ahora: No (no se encuentra su número de serie)»
con el DVD puesto (`raicesConSerie` en estado.dart añade los discos de los lectores USB, en un Isolate) y la lista de
catálogos de la ventana de añadir (destino.dart) y las colecciones de Inicio enseñaban «/data/data/es.k4rnyx…» (ahora
`carpetaVisible`: «Google Drive», «En este aparato»…).
P605 con la APK 31, D5 parte B bien (26/12/2026, grabación): menú del DVD en Unidades conectadas → «Datos de la película en
TMDb…» con el título «Los Chicos Del Coro Scn» (de la etiqueta) → 1 película, «Los chicos del coro (2004)», ficha con
póster, reparto, Exportar y Guardar el póster.
P605 con la APK 31, D5 parte C bien (26/12/2026): Expulsar abre la bandeja y el lector queda «Sin disco».
P605 con la APK 31, D5 parte D bien (26/12/2026, grabación; con hub): CD de audio «Audio CD · 12 pistas · 52:48»; «Datos del
disco en MusicBrainz…» (MusicBrainz ocupado: reintentos 1-4 de 4) → «Elige la edición» (3) → «Hevia - Al otro lado: Al otru
llau» (2000, ES, código 724352929023, carátula, 12 pistas) → «Leerlo en la sesión rápida» → pistas con título y artista →
«Pasar a un catálogo» a «Prueba discos › Música» como «Hevia - Al Otro Lado: Al Otru Llau - 2000» (559 MB). Expulsar desde
Inicio bien. Desde esa ventana solo se puede leer en la sesión rápida (luego pasar a un catálogo). «Pasar a un catálogo»
también enseñaba «/data/data/…» en la lista (es destino.dart: ya arreglado para la APK 32). Pedido por el usuario: que se
avise en algún sitio cuando un lector o disco necesita alimentación externa (propuesta pendiente de respuesta).
A55 con la APK 31 sin alimentación externa (26/12/2026, tres grabaciones; lector ASUS por OTG USB-C, sin hub): CD de audio
(Hevia, MusicBrainz, añadido en «Música»), DVD «LOS_CHICOS_DEL_CORO_SCN» (TMDb, añadido en «Películas» con AUDIO_TS/VIDEO_TS)
y el CD 1 de «La fuga de Monkey Island» (PC, «Monkey4_cd1», 357 archivos en 16 carpetas) bien: el A55 da corriente de sobra.
Para la APK 32 (pedido por el usuario el 26/12/2026): aviso de falta de corriente (`LectoresUsb.revisarReconexiones`: un
aparato que se va y vuelve con otro id en < 20 s, sin «Quitar con seguridad» → `avisarFaltaCorriente`, como mucho cada 2 min);
«Leyendo el disco…» mientras el disco arranca (núcleo: TUR con 02/04 → espera 1 s hasta 3 veces y deja `preparing`;
`Lector.preparando`, `UnidadConectada.preparando`); capacidad del disco según su sistema de archivos (ISO: tamaño del
volumen del PVD; UDF con puente ISO: el del PVD; sin él, fin de la última partición; `DiscFiles.capacity`), como Windows;
título de TMDb sin coletillas de la etiqueta (`sinColetillasEtiqueta`: SCN, DVD9, PAL, ES, DISC 1, D2…; `deEtiqueta`);
añadir el disco del lector sin pasar por la sesión rápida (`anadirDiscoACatalogo` en acciones.dart): «Añadir a un catálogo…»
en la ventana de MusicBrainz (con la edición ya elegida, `anadirUnidad(datos:)`), «Añadir el disco al catálogo…» en las fichas
de TMDb y de juegos abiertas desde el lector (con el nombre de la película o «Juego (Consola, año)»); discos de juegos
(núcleo `game_disc_kind`/`tt_game_disc_kind`, `Catalogo.tipoDiscoJuego`: PlayStation 1/2 por SYSTEM.CNF y su serie
SLES_012.34, PS2 si es DVD o lleva .IRX, PS3, PSP, Neo Geo CD (IPL.TXT), Saturn/Mega-CD/Dreamcast/3DO/GameCube/Wii por el
primer sector de datos, que el lector USB guarda con `set_virtual_disc(..., boot)`; «PC» = CD/DVD con .exe en los tres
primeros niveles y sin VIDEO_TS/BDMV, pedido por el usuario): grupo propuesto «Juegos › consola» (`grupoPorContenido`;
`Destino.aplicarSugerencia` y `grupoFinal` admiten rutas «A › B» y crean los que faltan), «Datos del juego (consola)…» en el
menú del disco y «Datos del juego…» en el aviso; los demás discos de datos tienen «Buscar el juego…». Pruebas: core
test_disco (juegos, capacidad), app test/disco_lector_extras_test.dart.
APK de prueba 32 compilada y mandada (26/12/2026, 39,7 MB; 457 pruebas bien con 3.50 y analyze limpio con 3.32): lectores USB (corriente, «Leyendo el disco…», capacidad, juegos y Juegos › PC, añadir sin sesión rápida, título sin SCN), «Conectada ahora» del DVD, rutas visibles en las listas de catálogos y el grupo pedido al añadir. Se prueba en el A55 (la P605 solo para el aviso de corriente, opcional).
A55 con la APK 32, punto 2 bien (27/12/2026, grabación): sin hub, «Leyendo el disco…» al meter el CD 1 de «La fuga de Monkey Island»; aviso con «Datos del juego…»; Añadir propone «Grupo nuevo… Juegos › PC»; menú «Datos del juego (PC)…» con título «Monkey4» (de la etiqueta: solo da juegos sin relación, Magic…) → «escape from monkey island» → ScreenScraper (PC, 2000, LucasArts) → «Añadir el disco al catálogo…» → «Escape from Monkey Island (PC, 2000)» en Juegos › PC (creados los dos), 16 carpetas y 357 archivos; Propiedades «Conectada ahora: Sí (Monkey4_cd1)», capacidad 633.315.328 bytes.
A55 con la APK 32 (27/12/2026, grabaciones): el DVD «Los chicos del coro» sin hub sale «Leyendo el disco…» y el lector (TSST SE5084D por dentro) se desconecta y vuelve solo; el aviso de falta de corriente sale bien. Batería 33 %, sin ahorro de energía; con la APK 31 el mismo DVD iba en el A55 sin hub. El CD de audio de Hevia sin hub aparece y se queda; «Datos en MusicBrainz…» → edición → botones «Leerlo en la sesión rápida» y «Añadir a un catálogo…» a la vista. Pendiente: el DVD con el hub en el A55 para saber si es corriente o la APK 32.
A55 con la APK 32: con el hub el DVD se queda (es corriente: el A55 a 33 % no da bastante para arrancar un DVD; el CD sí). Punto 3 bien (27/12/2026, grabación, con hub): «Datos en TMDb…» con el título «Los Chicos Del Coro» (sin Scn) → «Los chicos del coro (2004)» → «Añadir el disco al catálogo…» → nombre «Los chicos del coro (2004)», grupo Películas, 51 archivos en 2 carpetas; el aviso pasa a «Ya está en el catálogo como «Los chicos del coro (2004)»»; Propiedades «Conectada ahora: Sí (LOS_CHICOS_DEL_CORO_SCN)». La capacidad sigue en 7.830.949.888 (Windows 7.830.947.840, un sector menos): el PVD/READ CAPACITY dan un sector más que Windows; pendiente comparar con Windows la del CD de Monkey Island (TotalTeca 633.315.328) para saber la regla.
Capacidad en Windows del CD de Monkey Island: 633.315.328 bytes, igual que TotalTeca (ISO: tamaño del volumen del PVD). Para la APK 33: en UDF la capacidad es el final de la partición (fin_particion) y el puente ISO solo si no hay partición (el último sector de un DVD-Vídeo, con el ancla, queda fuera: así Windows da 7.830.947.840 y el PVD 7.830.949.888); sin comprobar aún con el disco.
A55 con la APK 32, punto 4 bien (27/12/2026, grabación): CD de Hevia → «Datos en MusicBrainz…» → «Hevia - Al otro lado: Al otru llau» → «Añadir a un catálogo…» → nombre «Hevia - Al Otro Lado: Al Otru Llau - 2000», grupo nuevo «Música» (en ese catálogo no había), casilla de MusicBrainz con esa edición ya elegida (lista de las 3 y «Ver los datos del disco…»); cancelado. Al empezar la grabación salió el aviso de falta de corriente tras sacar y meter el lector a mano (del hub a la toma directa): para la APK 33 solo avisa si el aparato se va como mucho 45 s después de aparecer o de empezar a arrancar un disco (`LectoresUsb.anotarArranque`, que llama Conectadas con «Leyendo el disco…» o un disco nuevo). Pruebas del A55 de la APK 32 cerradas.
APK de prueba 33 compilada y mandada (27/12/2026, 39,7 MB; 457 pruebas bien con 3.50 y analyze limpio con 3.32): capacidad de los DVD (UDF) como Windows y aviso de corriente solo al arrancar un disco. Pruebas: A55 (capacidad del DVD con el hub; sacar y meter el lector a mano sin aviso) y P605 sin hub (el aviso con el DVD).
A55 con la APK 33, punto 1 bien (27/12/2026, grabación, con hub): DVD «Los chicos del coro» añadido de nuevo (el catálogo de Drive no tenía el de la APK 32, que quedó sin guardar): Propiedades «Capacidad 7,83 GB (7.830.947.840 bytes)», igual que Windows; usado 7.830.241.280, «Conectada ahora: Sí».
A55 con la APK 33, punto 2 bien (27/12/2026, grabación): lector con el DVD conectado un rato, sacado y metido a mano: permiso de Android, vuelve «Ya está en el catálogo…» y sin aviso de falta de corriente. Pruebas del A55 de la APK 33 cerradas; falta la P605 sin hub (punto 3).
P605 con la APK 33, punto 3 bien (27/12/2026, grabación): lector ASUS directo a la tableta, sin hub: «Sin disco», al meter el DVD «Leyendo el disco…», el lector desaparece y vuelve, y sale el aviso «TSST Inc SE5084D se ha desconectado y vuelto a conectar solo: seguramente le falta corriente… Conéctalo a un hub USB con alimentación propia o usa un cable en Y.». Pruebas de la APK 33 cerradas. Lectores y discos USB en Android cerrados (Blu-ray y discos de consola sin aparato para probar). Siguiente: ayuda y manual para el táctil (D).
Ayuda y manual para Android hechos (27/12/2026; bloque D). Un solo texto con marcas por sistema (`lib/ayuda/texto_ayuda.dart`):
`::: pc` … `:::` y `::: tactil` … `:::` para bloques, `{{texto de PC|texto táctil}}` dentro de una línea, y `<!-- solo pc -->` /
`<!-- solo tactil -->` en la primera línea para temas enteros (18-atajos y 19-portable solo PC; 21-android solo táctil: instalar
la APK, permisos, nubes, OTG y corriente, NTFS/exFAT, pantalla, Atrás, copias, manual). `paraSistema` quita lo del otro sistema y
vuelve a numerar los pasos; la ayuda táctil sale en Android (`ayudaTactil`). Prueba test/ayuda_test.dart: sin «clic», «botón
derecho», «ratón», «Ctrl+», «Esc», «teclado»… en la ayuda táctil (es y en), enlaces válidos en los dos sistemas. Capturas de
Android (tableta 1280×800 y móvil 411×891, datos inventados) en assets/ayuda/[en/]capturas/android con la prueba «capturas de
la ayuda de Android» de test/capturas_ayuda_test.dart. Manual: `dart run tool/manual_pdf.dart --android [--en]` → «Manual de
TotalTeca 2026 para Android.pdf» / «TotalTeca 2026 Manual for Android.pdf» (~1,5 MB); la compilación de la APK los mete en
app/assets/manual/ (los PDF no se suben) y la ayuda de Android tiene «Guardar el manual en PDF…» (botón PDF junto a la X; sin el
PDF dentro, avisa de que está en GitHub). Para la APK oficial (E): crear los dos manuales antes de `flutter build apk` y subirlos a
Releases junto a la APK. Arreglado también: «Eliminar…» del catálogo en Android ya no usa `gio trash` (borra la copia del aparato y
dice que el original de Drive… no se borra), atajos de teclado fuera de los menús en táctil (`esTactil`).
Siguiente (dicho al usuario el 27/12/2026): APK 34 corta para mirar la ayuda táctil (se puede juntar), luego la portable de
Windows (sobre todo el lector de texto de las fotos, runner/texto_imagen.cpp, nunca probado) y, si hace falta, el instalador.
APK de prueba 34 compilada y mandada (27/12/2026, 43,5 MB: lleva los dos manuales en PDF; 460 pruebas bien con 3.50 y analyze limpio con 3.32): ayuda táctil, capturas de Android y «Guardar el manual en PDF…». Prueba corta en el A55 (y, si se quiere, la P605).
A55 con la APK 34 (27/12/2026): ayuda táctil y manual PDF bien, salvo «reducir la letra con Ctrl + menos» en Preguntas frecuentes (la prueba solo buscaba «Ctrl+» sin espacios). Arreglado para la APK 35: ese texto dice en Android Ajustes › Pantalla › Tamaño de fuente; la prueba busca también «Ctrl +», «Alt +», Intro, tecla, F1-F12, Tab, AvPág (revisadas todas las ayudas táctiles es/en: no quedaba otra); y, como decía la ayuda y no se cumplía, en Android la letra sigue el tamaño de fuente del aparato (main.dart, entre 0,8 y 1,3; antes se ignoraba).
APK de prueba 35 compilada y mandada (27/12/2026, 43,5 MB): ayuda sin «Ctrl + menos» y letra según el tamaño de fuente de Android. Solo A55.
A55 con la APK 35, punto 1 bien (27/12/2026): Preguntas frecuentes dice Ajustes › Pantalla › Tamaño de fuente.
A55 con la APK 35, punto 2 bien (27/12/2026): la letra sigue el tamaño de fuente de Android y crece sin cortarse. Pruebas de la APK 35 cerradas. Siguiente: portable de Windows (lector de texto de las fotos, runner/texto_imagen.cpp) y, si hace falta, el instalador.
Capturas de la ayuda de Windows y Android rehechas (27/12/2026, castellano e inglés) para la portable de la 2.0; compilación de la portable lanzada en GitHub.
La n274 no compiló (27/12/2026): test_lector_usb (optical_drives en Windows da los lectores del sistema) y test/lector_usb_test.dart (lectores y discos USB solo de Android) fallaban en Windows; ahora esa comprobación es solo fuera de Windows y las dos pruebas de la app se saltan en Windows. Lanzada la n275.
La n275 tampoco (27/12/2026): eject_drive de Windows no lleva las raíces /lector-usb/ (en la prueba, usb_eject en Windows) y catalogo_test esperaba que la copia de trabajo se borrara al momento (en Windows el índice en segundo plano la tiene abierta; cerrar() la borra al terminar: la prueba espera). Lanzada la n276.
Portable n276 compilada (27/12/2026; también el instalador; manuales de Windows con 20 temas). Lista de pruebas: «Portable n276» al final de docs/pruebas-portable.md (puntos 1-22 de la n273 y 23-30). Lo primero: lector de texto de las fotos en Windows.
DAT de juegos (decidido por el usuario el 27/12/2026; se hace DESPUÉS de las pruebas de la portable n276): carpeta «DAT»
automática si no se eligió otra (portable: junto al .exe, heredada como los ajustes; instalada: Documentos\TotalTeca\DAT;
Android: Documentos/TotalTeca/DAT de la memoria), creada vacía con un Léeme por el instalador y el ZIP; botón «Bajar o
actualizar los DAT» en «Claves de las bases de juegos y DAT…»: solo No-Intro y Redump de libretro-database (GitHub, descarga
directa, también los grandes como Super Nintendo), lista de consolas con casillas y tamaño, actualizar solo lo cambiado. Se
sigue pudiendo elegir otra carpeta con DAT puestos a mano. No se meten DAT dentro del programa (redistribución, cambian, peso).
Pruebas de la portable n276, puntos 1-30 (27/12/2026, 9 grabaciones y un Word): el lector de texto de Windows funciona
(código de barras y 56 líneas de la trasera de un DVD). Bien: 3, 6, juegos (Super Mario Land, Exportar, carátula, más bases,
wrally.7z), catálogo grande, Estadísticas, Buscar, Préstamos, menú del tema, ayuda de Windows, Consulta rápida sin desplazar,
«world rally», ROM comprimida, añadir libros y películas seguidos, Propiedades con póster, CD de audio y DVD desde el lector.
Arreglado para la siguiente portable: D.L. con la provincia leída como cifra («8-20278-2005» → «B 20278-2005», `_letraProvincia`);
«Texto leído» sin líneas técnicas en películas ni editoras en juegos (`esEditoraJuego`: LUCASARTS…); créditos de libros
(«Colección …, 4», «Fotografías:», «Ilustraciones:»… no son título ni autor); «PC CD-ROM» ya no hace pensar en un disco;
libros: Open Library con otro libro bajo el mismo ISBN no se mezcla (`titulosParecidos` en `completarCon` y `_juntar`) y con un
ISBN español se pregunta también a la BNE y se ordena por votos; MusicBrainz: los reintentos se comparten en una búsqueda en
cadena (`reiniciarReintentosMB` en cada búsqueda del usuario) y sin «no tiene ningún disco» si falló; un ISBN en el campo de
código de MusicBrainz avisa al momento; TMDb: el aviso rojo del código se quita si ya hay título escrito y más corto;
«Añadir al catálogo…» de juegos y libros se ve también mientras se completa la ficha (si se pulsa antes, espera) y un título
nuevo tras «Archivo de la ROM…» ya no se busca como esa ROM (sin botón); ventanas movibles: la franja de mover no tapa botones,
campos ni enlaces (se reconocen por su semántica: en Windows los botones de Flutter ya no ponen la mano) y arrastrar no empieza
en un botón (`_PanFueraDeBotones`); la flecha de la Ayuda en Windows sin tema anterior cierra la ayuda (estaba apagada).
Pruebas: «Añadir otro» tres veces en juegos y libros, franja de mover, D.L., créditos y reintentos. Pendiente de aclarar con el
usuario: dónde salió «Ya hay catálogos abiertos» al crear un catálogo, Ctrl+Z tras crearlo y el lector que «se desconecta» con
«Añadido al catálogo» abierta.
Lector que «se desconecta» (n276, respuesta del usuario el 27/12/2026): solo pasó una vez, con el CD del juego de PC recién
añadido y «Añadido al catálogo» abierta; en las demás pruebas no. El código no expulsa ni lee el disco en bruto en Windows
(`game_disc_kind` solo mira archivos): se vuelve a mirar en la próxima portable (probable falta de corriente del lector USB).
Foto de la trasera del DVD en Windows (n276, recordado por el usuario): código y 56 líneas leídos, pero no el Depósito Legal, que
en Android daba el título por la BNE. Para la siguiente portable: «D.L.» mal leído («0.L.», «D.I.», «Depósito Iegal») y, sin
marca, la forma completa «B-20278-2005» (guiones y año de cuatro cifras; `_reDLCompleto`).
Portable n276, punto 28 A bien (27/12/2026, grabación): pendrive añadido → «Añadido al catálogo» → «Añadir otra» con la lista de unidades conectadas → la segunda unidad se añade en el mismo catálogo y grupo; las dos en el árbol. Falta el 28 B (lector: meter el siguiente disco y que lo lea solo).
Portable n276, punto 28 B (27/12/2026, dos grabaciones): CD de audio y DVD seguidos bien; con el CD-ROM del juego de PC (Monkey4_cd1, muchos .m4b) la unidad E: desaparece de Unidades conectadas durante la lectura y vuelve; la lectura quedaba a medias sin avisar (200 archivos en 10 carpetas, luego 135; en Android 357 en 16) y, al volver el mismo disco, «Añadido al catálogo» lo leía solo otra vez (Actualizar con «Nuevos 211, Quitados 48»). Solo con ese disco (con el DVD y el CD de audio no pasa): rayas o falta de corriente al leer las cabeceras de cientos de .m4b. Arreglado para la siguiente portable: el núcleo cuenta los fallos del recorrido (también el que termina la lectura) y, en discos ópticos o con fallos, mira al acabar si la unidad sigue con el mismo número de serie; si no, «La unidad se ha desconectado durante la lectura…» y si hubo errores en un disco, «No se ha podido leer todo el disco (N errores de lectura)…», sin cambiar el catálogo (`comprobar_lectura_completa` en scanner.cpp); en Windows no se miran las unidades mientras se lee (`enTarea(lectura:)` → `conectadas.sinMirar`, que no espera a la vuelta en marcha: con `enPausa` las pruebas de Windows de la n277 se quedaban esperando); «Añadido al catálogo» no vuelve a leer el disco que se acaba de añadir si reaparece (`_anadido`). Y (pedido por el usuario) «Grupo nuevo…» elegido a mano trae el nombre propuesto por el disco («Música»; `Destino.rellenarGrupoNuevo`, también en «¿Añadir otra?», que conserva el grupo anterior). Prueba test/grupo_nuevo_propuesto_test.dart.
Portable n278 compilada (27/12/2026; la n277 falló: la pausa de Unidades conectadas al leer esperaba a una vuelta que en las pruebas de Windows no acaba; ahora `sinMirar`). Lista de pruebas: «Portable n278» al final de docs/pruebas-portable.md (8 puntos).
Portable n278, punto 1 (27/12/2026, grabación): foto solo del código de barras del DVD «Los chicos del coro» (8436027571421, 1 línea): sin pistas se busca como disco (MusicBrainz ocupado); en «Película» TMDb avisa «no está en la Biblioteca Nacional ni en UPCitemdb» y con «CHICOS DEL CORO» escrito sale «Los chicos del coro (2004)» sin aviso rojo. Según el usuario la trasera no lleva Depósito Legal (en las APK 23-25 se leyó «B 20278-2005» de una foto de la mitad de abajo de la trasera: pedido dónde está impreso).
Portable n278, punto 2 bien (27/12/2026, grabación): flecha ← sin tema anterior cierra la ayuda, «Ver el tutorial» responde y la ventana se mueve desde un hueco. El «?» y «Ayuda de TotalTeca 2026» de la barra solo son el título (y zona para mover la ventana).
Portable n278, punto 3 bien (27/12/2026, dos grabaciones): «Añadir otro» tres veces seguidas en juegos (Super Mario Land, Wario Land 3, Street Fighter II, Game Boy y Super Nintendo, grupos «Juegos › consola» creados) y en libros (Edades de Lulú, Comerás flores, Lolita); «Añadir al catálogo…» en todas las fichas. «Lolita - Vladimir Nabokov (1777)»: el año 1777 viene así de la base (dato erróneo de la ficha), no de TotalTeca.
Portable n278, punto 4 bien (27/12/2026, grabación; MusicBrainz muy ocupado): reintentos compartidos 1-4 de 4, al fallar «muy ocupado» y no «no tiene ningún disco»; ISBN en el código → «Este código es un ISBN» → «Buscarlo en libros». Arreglado para la siguiente portable: sin «0 ediciones encontradas» tras el aviso del ISBN y al pasar a libros con un ISBN no se llevan artista/álbum como título/autor (`_soloCodigo` en otro_tipo.dart).
Pedido por el usuario (portable n278): campo «Depósito legal (opcional)» en la ventana de TMDb (`depositoTmdb`): la BNE da el título y el año (`buscarPorDepositoLegal(tipos: 'g')`); 12-13 cifras escritas ahí pasan al código; prueba en test/otro_tipo_test.dart. Ayuda en 07-anadir.md (es/en).
Regla del usuario (portable n278): en Inicio, «Unidades conectadas» y los cuadros de Abiertos/Recientes tienen siempre el mismo alto (unas cuatro filas, `altoListaInicio` 190), plegados o no y con pocos o muchos elementos; lo que no cabe se desplaza (`PanelUnidades(altoFijo: true)`, plegado = «Lista plegada: pulsa el título para verla.»). Las medidas de test/inicio_como_10_test.dart cambian (todo un poco más arriba) y comprueba que plegar no mueve nada.
Portable n278, punto 6.1 (créditos de un libro): las líneas leídas iban a título/autor equivocados. Pedido por el usuario: con ISBN, ISSN o D.L. leído, título y autor no se proponen del texto (los da la base); solo de una foto marcada «Portada». Punto 6.2 bien (media trasera de «La fuga de Monkey Island»: código 0 23272 00388 3 leído). Punto 7 bien (CD-ROM de Monkey Island, varias pruebas sin la desconexión de la n276).
Portable n278, puntos 5 y 8 bien (27/12/2026, grabaciones). Pedido por el usuario (punto 8): en «Añadido al catálogo» con lector, debajo de la espera salen también las demás unidades conectadas (sin el propio lector) para elegir sin la ventana de carpetas de Windows; el botón es «Otra carpeta…». Visto en la grabación: el CD de audio tras un DVD salía con el grupo «Películas»: si el siguiente disco es de otro tipo (`_tipoDe` = `grupoPorContenido`, guardado en `_Seguido.tipo`), se propone su grupo. Inicio con listas fijas: lado a lado desde 900 px de ancho (antes 1000) y, uno debajo del otro, de 120 px, para que «Ver el tutorial» siga a la vista a 1024×700. Pruebas de la n278 cerradas. Portable n279 compilada para probar («Portable n279» al final de docs/pruebas-portable.md).
Portable n279, punto 1 bien (27/12/2026, grabación): Inicio con tamaño fijo al plegar y desplegar «Unidades conectadas».
Portable n279, punto 2 bien (27/12/2026, grabación): TMDb con el Depósito Legal «B 20278-2005» y sin título → «Los chicos del coro» (BNE) y «Los chicos del coro (2004)».
Portable n279, punto 3 (27/12/2026, grabación): contracubierta con ISBN bien (título y autor vacíos, ficha de Open Library). Página de créditos mal: sin código de barras se marcaba sola como «Portada» y su texto iba a Título/Autor («Valdovinos Villacampa, por los anexos», «Editan: …»). Arreglado para la siguiente portable: una foto con ISBN, ISSN o D.L. escritos no se marca sola como portada (prueba en test/libro_pantalla_test.dart). La búsqueda con el ISBN 9788487333316 dio bien «La gaita de boto aragonesa».
Portable n279, punto 4 bien (27/12/2026, grabación): ISBN en MusicBrainz sin «0 ediciones encontradas» y «Buscarlo en libros» solo con el código.
Portable n279, punto 5 bien (27/12/2026, grabación): «Añadir otra» con el lector enseña las demás unidades y «Otra carpeta…»; CD de audio tras un DVD con «Música», juego de PC con «Juegos › PC», y el pendrive elegido de la lista también con su grupo. Pruebas de la n279 cerradas (solo queda el arreglo de la página de créditos, sin compilar). Siguiente: carpeta y descarga de DAT.
DAT de juegos hechos (27/12/2026, sin compilar): carpeta «DAT» de siempre (`Ajustes.carpetaDatsPorDefecto`: portable junto al .exe, instalada Documentos\TotalTeca\DAT, Android Documents/TotalTeca/DAT con `carpetaDatsAndroid`; `carpetaDatsUsada` = la elegida o esa; `prepararCarpetaDats` la crea con un Léeme del idioma, al arrancar en Windows y al usarla en Android); una portable nueva copia los DAT de la carpeta DAT de la anterior (`_copiarCarpeta` en `_traerAjustesDeOtraVersion`). util/dats.dart: lista de libretro-database con la API de GitHub (contents de metadat/no-intro y metadat/redump: nombre, tamaño, huella git; 114 DAT, 54 MB), baja de raw.githubusercontent.com a «DAT/No-Intro» y «DAT/Redump» (archivo .bajando y luego cambio de nombre) e índice «.totalteca-dats.json» con huella y tamaño (Al día / Hay versión nueva / falta; cambiado a mano o del mismo nombre sin índice = versión nueva). pantallas/bajar_dats.dart: ventana con casillas por consola, tamaño, estado, buscador, «Marcar todos» por colección, «Bajar (N)», progreso y Parar; entra desde «Bajar o actualizar los DAT…» en «Claves de las bases de juegos y DAT…» (con «Elegir otra carpeta…» y «Usar la de siempre»). Sin comprobar contra GitHub de verdad (desde aquí la API de otros repositorios está bloqueada). Pruebas test/dats_test.dart y ajustes_test.dart; ayuda en 07-anadir.md (es/en). El instalador y el ZIP no la crean: la crea el programa al arrancar.
Portable n280 compilada y APK de prueba 36 mandada (27/12/2026, 43,6 MB; solo A55, instalado de cero: el usuario borró datos, la app y Documents/TotalTeca). Lista: «Portable n280 y APK 36» al final de docs/pruebas-portable.md.
Portable n280 compilada y APK de prueba 36 mandada (27/12/2026, 43,6 MB; solo A55, instalado de cero: el usuario borró datos, la app y Documents/TotalTeca). Lista: «Portable n280 y APK 36» al final de docs/pruebas-portable.md.
Arreglos de la APK 36 (27/12/2026, A55): cabecera de las ventanas de juegos, libros, TMDb y MusicBrainz con tope del 60 %
del alto y lista debajo (`cabeceraYLista`, pantallas/cabecera_lista.dart: el aviso de las claves tapaba el pie); «¿No es…?»
con el texto en su línea y los botones debajo; Recientes vacío del móvil con texto corto (no se desplaza); aviso de unidad
conectada en horizontal con los botones en `Flexible`; «Consulta rápida» de Inicio con ancho mínimo según la letra; ruta
«/sdcard» → «Memoria de dispositivo › …»; DAT con reintento y mensajes en castellano (`tardaDats`); errores de las bases sin
«FormatException…» (`motivoLegible` en util/red.dart); títulos de columna en una línea con «…». Comprobación nueva de
palabras partidas (`palabrasPartidas`, test/palabras_partidas.dart) en pantallas_pequenas_test, ventanas_busqueda_movil_test
(juegos y libros sin resultados, 4 tamaños, letra 1,0 y 1,3) e inicio_vacio_movil_test; las tres fallan con el código de la
APK 36. Lista: «Portable n281 y APK 37» al final de docs/pruebas-portable.md.
APK de prueba 37 compilada y mandada (27/12/2026, 43,6 MB; 493 pruebas bien con 3.50 y analyze limpio con 3.32); portable n281 lanzada en GitHub. Pruebas: A55 hoy (1-5), portable el 28/12 (6-10).
A55 con la APK 37 (28/12/2026, dos grabaciones, instalación limpia): puntos 1-5 bien (idioma, visita guiada de 8 pasos, aviso de
originales, Recientes vacío sin desplazar; Consulta rápida en horizontal; aviso de NTFS1 en vertical y horizontal con el permiso USB;
juegos y libros sin claves con «¿No es…?» y el pie a la vista; DAT en «Memoria de dispositivo › Documents › TotalTeca › DAT»,
114 bajados y «Al día»). Para la próxima compilación: en MusicBrainz, con la ventana estrecha (< 480 px), Artista y Álbum a todo el
ancho uno debajo del otro y Buscar debajo (lado a lado se veían unas diez letras); la ventana de libros se titula «Buscar un libro
o una revista» (como en la Consulta rápida). Portable n281 compilada (Windows, puntos 6-10, el 28/12).
Portable n281 (28/12/2026, grabaciones): puntos 6-9 bien (carpeta DAT con Léeme; bajar «Nintendo - Game Boy» → «Al día»; «Archivo de la
ROM…» con el .zip de Super Mario Land → «Está en «Nintendo - Game Boy»» y ficha de ScreenScraper; Inicio a 800×600 con letra al 125 %
sin palabras partidas). Arreglado: la línea de huellas de una ROM dentro de .zip/.7z decía «CRC32 … · SHA-1» vacío (solo hay CRC32).
Buscar «no encuentra nada» (n281, «Muestra CD Bank p600.tteca»): no es un fallo nuevo. Buscar solo mira archivos y carpetas (y sus alias),
nunca los nombres de las unidades; «Calígula (1979)», «Las edades de Lulú (1990)»… son unidades sin archivos (películas y libros
añadidos) y «Dragon Ball» no está en ese catálogo (9 archivos de la muestra de CD Bank). Propuesto al usuario: que Buscar encuentre
también unidades por su nombre (y notas), sobre todo los objetos físicos.
Portable n281, punto 10 bien (28/12/2026: columnas estrechas en una línea con «…», doble clic en la raya las ajusta). Arreglos vistos en las
grabaciones: lista «Una unidad» de Buscar en una línea y «Mostrar como máximo» con la lista a todo el ancho (« resultados» se partía).
Buscar (pedido por el usuario el 28/12/2026): encuentra también unidades y grupos por su nombre (o alias de la unidad), primero y en
negrita (`Entrada.contenedor`, `ClaseResultado`; util/coincide_nombre.dart con las mismas reglas que el índice: palabras por el principio,
"frase", O, -palabra; sin unidades ni grupos con patrones *.ext, extensiones, tamaño o «Solo carpetas/archivos»), y busca en el catálogo
activo, en uno elegido o en todos los abiertos (desplegable `buscar-catalogo`, ajuste `buscar_en_todos`, columna «Catálogo»; doble clic
lleva al catálogo de ese resultado). Prueba test/buscar_varios_test.dart.
Columnas en otro orden (pedido por el usuario el 28/12/2026, en todas las listas con columnas): en Windows se arrastra el título con el ratón
y una raya de color dice dónde queda (`MoverColumna`, pantallas/mover_columna.dart); en Android (arrastrar con el dedo desplaza) y también en
Windows, «Cambiar el orden de las columnas…» en el menú de los títulos abre la ventana «Orden de las columnas» (flechas, asa ⠿, «Orden inicial»).
Tabla común (Buscar, Préstamos…) y Duplicados guardan `orden_columnas[prefijo]`; la lista del catálogo y la de un grupo, el árbol e Informes
(Lo que elijas) cambian su propia lista de columnas; «Nombre» se queda primera salvo en la tabla común. Botones de marcar (categorías y
etiquetas de Buscar, apartados de Estadísticas, «Portada» de las fotos) con la ✓ en un hueco fijo (`ChipMarca`): ya no cambian de ancho ni
saltan de fila al marcarlos; los demás FilterChip/ChoiceChip sin ✓ y todos los SegmentedButton sin icono de elegido (Buscar, Duplicados,
Estadísticas, Préstamos, Informes, Comparar, MusicBrainz; pedido por el usuario: «que no pase con otros botones»). Prueba
test/mover_columnas_test.dart (ratón en Windows, menú en Android, ancho de ChipMarca y repaso de todo lib/ buscando botones con ✓).
501 pruebas bien con 3.50 y analyze limpio con 3.32. Sin compilar: va en la próxima portable y APK.
Portable n282 lanzada en GitHub y APK de prueba 38 (28/12/2026): lista «Portable n282 y APK 38» al final de docs/pruebas-portable.md; capturas de la ayuda rehechas (es/en, Android).
A55 con la APK 38 (28/12/2026, dos grabaciones): Buscar encuentra «Amelie (2001)» y busca en todos los catálogos, pero en el móvil
con las opciones abiertas la lista quedaba en una franja y un toque no llevaba al catálogo (hacía falta doble toque, aunque el texto
dice «Toca uno…»); al abrir un catálogo de Drive no se veía nada mientras se bajaba. Para la APK 39: `DosPaneles(plegar:)` pliega
las opciones al buscar (Buscar y Duplicados); en táctil un toque en un resultado (y en una copia de Duplicados) va al catálogo;
`irA`/`irAGrupo` ponen la pestaña del móvil (unidad o grupo → Árbol; archivo o carpeta → Contenido) y el árbol se desplaza hasta
lo elegido desde fuera (`_ultimaVista`); MainActivity.kt avisa por «copiando» de lo que va de la copia (`copiaEnCurso` en
util/elegir_archivo.dart) y la ventana enseña «Bajando «X» de Google Drive…» con barra. Prueba test/buscar_movil_test.dart.
APK de prueba 39 compilada y mandada (28/12/2026, 43,7 MB; 502 pruebas bien con 3.50 y analyze limpio con 3.32).
A55 con la APK 39 (28/12/2026, grabación): Buscar en el móvil bien (las opciones se pliegan al buscar y «Amelie (2001)» queda a la vista en todos los catálogos). Al intentar arrastrar un título de columna con el dedo sale el menú de columnas (es lo previsto en Android: el orden se cambia con «Cambiar el orden de las columnas…», al final de ese menú; explicado al usuario).
A55 con la APK 39, punto 10 de la lista de la APK 38 bien (28/12/2026, grabación): categorías de Buscar y apartados de Estadísticas con la ✓ en su hueco, sin ensancharse ni saltar de fila; «Orden de las columnas» de Buscar bien (captura).
Columnas con el dedo (pedido por el usuario tras la APK 39, para la APK 40): en táctil, mantener pulsado un título 300 ms (`MoverColumna.esperaTactil`, LongPressDraggable: gana a la pulsación larga de la cabecera) lo coge y se lleva a su sitio; si se suelta sin moverlo, sale el menú de columnas (`MoverColumna.alMenu`, en Tabla, Duplicados, Informes, árbol y lista del catálogo). Deslizar sin esperar sigue desplazando. En «Orden de las columnas» los nombres en hasta 2 líneas. Prueba en test/mover_columnas_test.dart; 503 pruebas bien con 3.50.
A55 con la APK 39, punto 9 de la lista de la APK 38 bien (28/12/2026, grabación): «Cambiar el orden de las columnas…» en el árbol, Informes (Lo que elijas), Buscar, Préstamos y Estadísticas; el usuario lo dejó todo en «Orden inicial». Pruebas de Android de la APK 38/39 cerradas; quedan los puntos 1-7 de la portable n282 en Windows.
La n282 no compiló (28/12/2026): test/dats_test.dart («ventana: marcar, bajar y luego «Al día»») esperaba medio segundo la descarga simulada y en el Windows de GitHub tarda más; ahora espera hasta 10 s y el borrado de la carpeta temporal no falla si Windows aún la tiene abierta. Lanzada la n283 (puntos 1-7 de la n282).
Portable n283 compilada (28/12/2026, también el instalador). Pruebas: puntos 1-7 de «Portable n282 y APK 38» en docs/pruebas-portable.md.
Portable n283 (28/12/2026, dos grabaciones): punto 1: «Amelie» no salía cuando también estaba escrito en el campo «Extensiones o nombres» (ahí una palabra suelta es una extensión: *.amelie). Arreglado para la próxima compilación: ese campo vale también para unidades y grupos (`coincideCampoNombres` en util/coincide_nombre.dart: palabra suelta por el principio, con * o ? el nombre entero, solo extensiones no), solo o junto con la barra (prueba en test/buscar_varios_test.dart). Puntos 2 y 4 bien (columna «Catálogo», doble clic al otro catálogo, mover columnas con el ratón y el orden se guarda). Al reabrir TotalTeca los resultados de la última búsqueda no se conservan (es así desde siempre; consultado al usuario si quiere que se guarden).
Última búsqueda conservada (pedido por el usuario el 28/12/2026, portable n283): cada búsqueda queda en los ajustes (`ultima_busqueda`, una BusquedaGuardada con todos los filtros) y, tras reabrir TotalTeca, la primera vez que se entra en Buscar se repite con sus resultados (`EstadoApp.ultimaBusquedaRepetida`); «Limpiar» la olvida; la sesión rápida no la guarda. Prueba en test/buscar_varios_test.dart. Sin compilar.
Portable n283, puntos 3, 5, 6 y 7 bien (28/12/2026, grabaciones y Word del usuario): «Una unidad» en una línea y «Mostrar como máximo» con su lista a todo el ancho; columnas arrastrando y con «Cambiar el orden de las columnas…»/«Orden inicial»; botones de marcar sin moverse. Pruebas de la n283 cerradas. Siguiente: portable n284 y APK 40 (campo «Extensiones o nombres» con unidades, última búsqueda conservada, columnas con el dedo).
Portable n284 lanzada y APK de prueba 40 (28/12/2026): campo «Extensiones o nombres» con unidades y grupos, última búsqueda conservada, columnas con el dedo; capturas de la ayuda rehechas.
A55 con la APK 40, punto 3 bien (28/12/2026, grabación): en Buscar, mantener pulsado «Tamaño» lo coge (globo con el nombre) y soltarlo delante de «Unidad» lo cambia de sitio con sus datos; mantenerlo pulsado y soltarlo sin moverlo abre el menú de columnas con «Cambiar el orden de las columnas…».
A55 con la APK 40, punto 4 bien (28/12/2026, grabación): columnas movidas con el dedo en la lista de un grupo, el árbol, Duplicados e Informes («Lo que elijas»), en vertical y horizontal; soltar sin mover abre el menú de columnas.
A55 con la APK 40, punto 5 bien (28/12/2026, grabación): «Orden de las columnas» con «Fecha de modificación» en dos líneas; «Amelie» solo en «Extensiones o nombres» → «Amelie (2001)»; tras cerrar TotalTeca del todo, Buscar sale con «Grupo» y sus 4 resultados; tras Limpiar y cerrar, vacío. Visto por el usuario: en Buscar «Nombre» se puede mover (en la tabla común es así a propósito; en las demás listas se queda primera): preguntado si se fija también ahí. Pruebas de la APK 40 cerradas; quedan los puntos 1-2 de la portable n284.
«Nombre» fija la primera también en la tabla común (Buscar, Préstamos…), pedido por el usuario tras la APK 40: no se arrastra (`MoverColumna.fija`), lo soltado delante va detrás y no sale en «Orden de las columnas»; un orden guardado de antes la vuelve a poner primera. Prueba en test/mover_columnas_test.dart. Sin compilar.
Portable n284, puntos 1 y 2 bien (28/12/2026, grabaciones): «Amelie» solo en «Extensiones o nombres» da la unidad; la búsqueda «Grupo» vuelve tras cerrar y abrir TotalTeca, y tras Limpiar sale vacío. Pruebas de la n284 cerradas. Portable n285 lanzada y APK de prueba 41: solo «Nombre» fija la primera en la tabla común.
A55 con la APK 41 bien (28/12/2026, grabación): en Buscar «Nombre» no se coge y lo soltado delante queda detrás; «Orden de las columnas» sin «Nombre»; en Préstamos «Unidad» igual (primera y fuera de la lista). Falta la portable n285.
Portable n285 bien (28/12/2026, grabación): en Buscar «Nombre» no se mueve y «Catálogo» soltado delante queda detrás; «Orden de las columnas» sin «Nombre»; Préstamos igual con «Unidad». Todas las pruebas de la tanda cerradas (portable n285 y APK 41).
Última tanda antes de la 2.0 (decidida por el usuario el 28/12/2026): versión 2.0.0 en todo (pubspec 2.0.0+3, tt_version, Runner.rc, instalador, agentes de las webs, Léeme/Readme con «Novedades de la versión 2.0», notas-version.md con Android y la APK). Portable n286 lanzada y APK de prueba 42 mandada; lista «Última tanda antes de la 2.0» al final de docs/pruebas-portable.md (instalador, inglés de lo nuevo, CD Bank abre el .cba, OneDrive en el A55, repaso en la P605). Pendiente de la publicación: clave de firma propia y paso de la APK en compilar.yml (hoy solo publica portable e instalador).
A55 con la APK 42, punto 1 (OneDrive, 28/12/2026, tres grabaciones): con la app de OneDrive actualizada, el .tteca subido se abre desde el selector (origen «OneDrive» en Abiertos), Guardar lo devuelve con el aviso de subida y OneDrive lo marca «Ahora mismo». «Guardar como» no ofrece OneDrive (el selector solo enseña Drive y Dropbox: la app de OneDrive no deja crear archivos nuevos por el selector de Android). Ayuda corregida (04-catalogos sin OneDrive para crear; nota en 21-android).
P605 con la APK 42, punto 2 (28/12/2026, tres grabaciones): Buscar «Grupo» en «Todos los catálogos abiertos» con la columna «Catálogo» y tocar un resultado lleva a su catálogo; «Orden de las columnas» bien; DAT: «Mirando la lista en GitHub…» unos segundos, Game Boy bajado y «Al día»; «super mario world» con «Buscando…» y ficha; libro «los mejores versos» (24 resultados de Open Library). Sin ver en las grabaciones: ayuda táctil con el botón PDF y la última búsqueda tras cerrar (preguntado al usuario).
P605 con la APK 42: ayuda táctil bien (Buscar habla de tocar) y «Guardar el manual en PDF…» ofrece dónde guardarlo. Falta solo confirmar la última búsqueda tras cerrar.
P605 con la APK 42: la última búsqueda vuelve tras cerrar (con «Preparando la búsqueda…» abajo mientras se rehace el índice). Punto 2 (repaso en la P605) cerrado. Siguiente: instalador n286 en Windows.
Instalador n286 bien (28/12/2026, grabación de Windows): idioma, visita guiada, ayuda con «TotalTeca 2026 · 2.0.0 (20261228)», doble clic en un .tteca lo abre (barra de progreso) y otro .tteca con TotalTeca abierto se abre en la misma ventana (Abiertos (2)), accesos del menú Inicio y Léeme con «Versión 2.0.0» y «NOVEDADES DE LA VERSIÓN 2.0». Punto 1 de la última tanda cerrado. Siguen: inglés de lo nuevo y CD Bank.
Repaso en inglés con el instalador n286 (28/12/2026, grabación): sin castellano en juegos, libros, fotos, claves de juegos y DAT. Arreglado sin compilar: textos ingleses nuevos con «» pasan a “” (12 en en.dart y la ayuda en/06, 07 y 12, como el resto del inglés) y el campo del código de libros tan ancho como su etiqueta (en inglés se cortaba «ISBN, ISSN or legal dep…»). 505 pruebas bien. Siguiente: punto 3 (CD Bank abre el .cba, con un libro añadido a mano).
Punto 3 de la última tanda bien (28/12/2026, grabación de Windows): «Calígula (1979)» añadida a mano (TMDb, DVD) en «Grupo B» de la muestra, exportada a CD Bank y abierta en CD Bank 2.8 sin avisos: grupos, subgrupo, UNIDAD1/UNIDAD2 con sus carpetas y archivos, la película con sus notas y préstamos como estaban. Arreglado sin compilar: en «Atributos del disco» de CD Bank las notas salían seguidas en una línea (solo \n); ahora las notas (memos) se exportan con \r\n (`con_crlf` en cdbank_export.cpp; prueba en test_cdbank). Siguiente: publicar la 2.0 (clave de firma propia, APK en compilar.yml), con la aprobación del usuario.
Clave de firma propia de Android (28/12/2026, creada por el usuario en su PC con keytool del OpenJDK de Microsoft: totalteca.jks, PKCS12, alias «totalteca», RSA 4096, CN=KnX, C=ES; guardada como secretos ANDROID_KEYSTORE (base64 de certutil -encodehex 0x40000001) y ANDROID_KEYSTORE_PASSWORD). build.gradle.kts firma con ella si llegan TT_KEYSTORE y TT_KEYSTORE_PASSWORD (si no, firma de depuración: APK de prueba). compilar.yml: trabajo «android» (ubuntu, Java 17, Flutter 3.32.8, NDK 28.2 y CMake 3.31.6, preparar.sh, manuales de Android con 3.32, claves de las bases, artefacto «TotalTeca-…-Android» con la APK y los dos manuales; el registro enseña el DN y la huella SHA-256 del certificado) y trabajo «publicar» aparte (necesita aplicacion y android; sube portable, instalador, APK y manuales de Android a Releases). Ojo: la APK oficial no se instala encima de las de prueba (otra firma): hay que desinstalar antes.
Compilación n287 bien (28/12/2026): APK firmada con la clave propia (registro: «Firma: clave propia», DN CN=KnX…C=ES, SHA-256 b5d77c72585df5df3bb4f483cb2ac3e32dcd1c309660d733639425bcb976ed28) y todas las claves de las bases incluidas (salvo DISCOGS_TOKEN, que no está a propósito). keytool en castellano falla al listar (error de su traducción: MissingFormatArgumentException); con `-J-Duser.language=en` sí lista.
Huella comprobada por el usuario (28/12/2026): el SHA256 de su totalteca.jks es igual que el de la APK de la n287. Siguiente: probar la APK oficial n287 en el A55 (desinstalando antes la de prueba) y, con su visto bueno, publicar la 2.0.
APK oficial n287 en el A55 bien (28/12/2026, dos grabaciones): desinstalada la de prueba, se instala (Play Protect pide análisis), idioma y visita guiada de 8 pasos, ayuda con «2.0.0 (20261228)» y botón PDF, TMDb busca «Calígula» sin pedir la clave y libros («comerás flores») con resultados de Open Library, BNE y Google Books (clave dentro). Siguiente: publicar la 2.0 con la aprobación del usuario.
Publicación de la 2.0 lanzada por el usuario (28/12/2026): compilación n288 (workflow_dispatch con «Publicar»).
La n288 (publicar) falló (28/12/2026): en las pruebas de Windows dos procesos abrían a la vez «Prueba.tteca» y la copia de trabajo, con solo los milisegundos en el nombre, era la misma («database is locked»). Ahora `rutaTrabajoLibre` (catalogo.dart): proceso, microsegundos y contador, y nunca una que ya exista; también en la sesión rápida, las consultas y la importación. Publicación relanzada.
La 2.0 publicada en Releases (28/12/2026, etiqueta v2.0.0, compilación n289): portable, instalador, APK de Android firmada con la clave propia y los dos manuales de Android.
