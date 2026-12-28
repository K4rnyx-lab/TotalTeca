# TotalTeca 2026 – pruebas de la portable (antes de la versión 1.0)

Descomprime el ZIP en una carpeta nueva. Anota en cada punto **Bien** o lo que falle
(con los pasos para que vuelva a pasar). Usa una **copia** de tus .cba de CD Bank.

## A. Arranque, ayuda y manual

1. Abre TotalTeca.exe. ¿Hereda los ajustes de la portable anterior (carpeta TotalTeca* vecina)?
2. Pulsa **F1** en Inicio, Catálogo, Buscar, Duplicados, Estadísticas, Préstamos e Informes: ¿se abre el tema de esa pantalla?
3. En la ayuda: índice, buscador (prueba «musicbrainz», «candado», «duplicados»), enlaces azules, botón Atrás.
4. Abre «Manual de TotalTeca 2026.pdf» de la carpeta: ¿se lee bien y el índice lleva a cada capítulo?

## B. Formato único y compresión

5. Importa un .cba de CD Bank. Guarda. ¿El archivo es .tteca y ocupa menos que antes (unos −35 %)?
6. Ciérralo y ábrelo: ¿tarda poco y la búsqueda encuentra lo mismo que antes de guardar?
7. Guarda en una carpeta con tildes o eñes (p. ej. «Catálogos de música»): ¿guarda y abre sin error?
8. Copias de seguridad: guarda 3 veces. ¿Hay **2** copias en «Copias de seguridad» junto al programa? Cambia el número (0–3) en el menú de tema.
9. En «Guardar como» y «Abrir» solo debe salir .tteca (y «Todos los archivos»).

## C. Ventana pequeña

10. Pon la ventana muy pequeña (unos 800×600) y con el texto más grande de Windows: en Inicio, Catálogo, Buscar, Duplicados, Estadísticas, Préstamos e Informes, ¿se ve o se alcanza todo (barras de desplazamiento, botones que bajan de línea, barra de módulos que se desplaza)?
11. Conecta varios discos a la vez: los avisos no deben tapar la ventana («Cerrar todos»).

## D. Árbol: ordenar y arrastrar

12. «Ordenar»: nombre, manual, tamaño, fecha, tipo.
13. Con el **candado cerrado** no se puede arrastrar. Ábrelo: arrastra una unidad a otro grupo → pregunta **después** de soltar; Cancelar no cambia nada.
14. Con orden «Manual», suelta en el borde de otra fila para colocarla (sin preguntar).
15. Con dos catálogos abiertos, arrastra una unidad al otro: Copiar / Mover / Cancelar.
16. Sube y baja catálogos abiertos y unidades conectadas (asa de puntos) con el candado abierto.

## E. CD de audio y MusicBrainz (necesita Internet)

17. Mete un CD de audio y añádelo con «Buscar los datos del disco en MusicBrainz»: ¿salen título, artista, pistas y, si hay varias ediciones, te deja elegir?
18. En Propiedades, ¿se ve la carátula?

## F. Decisiones que tomaron los ayudantes (dime si te valen)

19. **Importar préstamos** (Excel/CSV): las unidades se reconocen **por su nombre**.
20. **Etiquetas**: las de una unidad o carpeta **no pasan** a lo que hay dentro.
21. **Estadísticas**: «Documentos» incluye los archivos de texto; una unidad que está en dos grupos cuenta en los dos.
22. Al **actualizar** una unidad se conservan comentarios, etiquetas y valoraciones.
23. Las etiquetas tienen una paleta fija de **8 colores**.

## G. Lo de siempre (que no se haya estropeado)

24. Añadir y actualizar unidades (también solo algunas carpetas), Propiedades, cambiar nombre (F2), mover, eliminar (siempre pregunta).
25. Buscar (historial bajo la barra, búsquedas guardadas, filtros de etiquetas y estrellas), Duplicados, Estadísticas, Préstamos, Informes en los 8 formatos.
26. Cerrar con cambios sin guardar: pregunta por cada catálogo.

## Apuntado durante las pruebas (09/12/2026)

- Inicio: la barra de desplazamiento salía en medio y sin nada que desplazar → arreglado (003716b).
- Catálogo: el título de la lista («Lista de discos 0101…») se corta contra «Seleccionar» sin «…».
- Inicio a pantalla completa: «Unidades conectadas» queda cortado por abajo. Pedido: que quepa todo sin cortar,
  haciendo más compactos el panel de unidades, las tarjetas Nuevo/Abrir/Importar, el logo, etc.
- Ventana pequeña + texto grande: la zona útil se queda muy pequeña (barra de módulos + 2 filas de botones +
  pie de cada pantalla). Informes: los formatos se cortan; Buscar: «Los resultados aparecerán aquí…» cortado a
  lo ancho; Duplicados: el texto de arriba se monta con el pie.
- Apartado F (puntos 19-23): el usuario acepta todas las decisiones de los ayudantes (09/12/2026).
- Punto 24 (09/12/2026): eliminar pregunta (bien). Fallos:
  - Mover/copiar GRUPOS entre catálogos no se puede (solo unidades y carpetas); falla también mover unidades entre
    algunos catálogos.
  - «Sin grupo» (donde caen las unidades copiadas a otro catálogo) solo tiene Añadir/Marcar/Informe/Propiedades:
    no se puede eliminar ni mover lo que contiene de una vez.
  - Pendrive USBDISK añadido antes con algunas carpetas: al añadir otras carpetas del mismo pendrive sale una
    unidad «USBDISK» nueva (4,94 MB) DENTRO del árbol de la primera; el usuario quiere añadirlas a la unidad
    inicial (ampliar su selección) o actualizar lo que elija.
  - «Examinando…» tarda muchísimo con ese pendrive (probado en varios puertos USB).
  - «Sin grupo» no se pudo eliminar desde su menú; desapareció al eliminar la unidad USBDISK copiada.
- Pedido (09/12/2026): atajos de edición en el árbol y la lista: Ctrl+X/Ctrl+C/Ctrl+V (cortar, copiar y pegar
  grupos, unidades y carpetas, también entre catálogos), Ctrl+Z/Ctrl+Y (deshacer/rehacer) y los demás habituales,
  siempre con mensaje de confirmación.
- Punto 26: pregunta por cada catálogo (bien); al volver a abrir salen todos como estaban (bien).
  - Copias de seguridad: las 3 eran de cuando probó con 3; al guardar de nuevo se recortan a 2 (ya lo hace). Con 0 no se borran las que hay.
  - Pedido: poder UNIR catálogos (lo añadido en varios) en un catálogo final, además de guardarlos por separado.
    Aceptado: «Unir catálogos…» lo más completo posible (elegir cuáles, a uno nuevo o a uno de ellos, cada uno como
    grupo o mezclando grupos, confirmación, origen sin tocar salvo «Cerrar los de origen»).

## Resultados del documento PRUEBAS_26_PUNTOS (09/12/2026)

Bien: 1-4, 7, 9, 10, 11 (avisos visibles en todas las pestañas; expulsar funciona), 17, 19-23, 26; Duplicados y
Estadísticas bien.
Por arreglar o mejorar:
- 5/6/8 (catálogo de millones de archivos): importar .cba 25 s + crear .tteca y abrirlo 40 s; abrir .tteca 5 s;
  .tteca 45 MB (el .cba ocupa decenas de MB); CADA GUARDADO 35-38 s: demasiado lento → medir y acelerar (zstd en varios
  hilos, nivel, evitar VACUUM/rehacer índice) y barra de progreso.
- 12: ordenar por fecha/tipo sin columnas para comprobarlo.
- 13/16: en el árbol del catálogo, arrastrar no funciona bien (no pregunta tras soltar, no hay Cancelar); le gusta más
  como en Unidades conectadas, con asa de puntos. El resaltado de la unidad elegida en Unidades conectadas debe quitarse
  al cambiar de pantalla o de sitio.
- 14: orden manual coloca sin preguntar: el usuario confirma que así está bien.
- 15: arrastrar unidad entre catálogos no funciona. Al arreglarlo: si hay otro con el mismo nombre, ofrecer cambiarle
  el nombre al llegar.
- Al arrastrar sobre una rama plegada, debe desplegarse al pasar por encima.
- Botón derecho en el hueco del árbol: menú con Nuevo, Abrir, Importar CD Bank…
- Al importar o abrir: elegir añadirlo debajo de los abiertos o cerrar los abiertos y abrirlo solo; y poder guardar
  el conjunto de catálogos abiertos como una «sesión» con nombre.
- 18: carátula bien, pero no salen los nombres de las pistas (aclarar dónde).
- 25 Buscar: botón Buscar/Filtrar junto a los filtros; botón de flecha en la barra para desplegar las últimas búsquedas.
- 25 Informes: RTF sale en vertical y no cabe a lo ancho (apaisado); todos los tipos de informe con el selector visual
  de «Lo que elijas» para elegir catálogo/grupo/unidad.
- Pedido: en Buscar, Duplicados, Estadísticas, Préstamos e Informes, botón claro de volver al catálogo (además de
  «Cerrar», que ya vuelve al catálogo) y tecla Esc para volver. Propuesto: «← Volver al catálogo» arriba a la
  izquierda; Esc vuelve si no hay un diálogo, menú o lista de historial abiertos (en Buscar, Esc primero cierra el
  historial; sin borrar nada, como se acordó).
- 18 aclarado: los títulos de las canciones de MusicBrainz no salen en NINGÚN sitio (se guardan solo como dato
  «Título» de cada «Pista NN», en una columna Multimedia oculta). Arreglo: nombrar las pistas «01 - Título», mostrar
  Título/Artista/Duración por defecto en los CD de audio y la lista de pistas en Propiedades del CD; comprobar
  también que tt_set_media se guarda de verdad.
- 13 confirmado: en el árbol, al soltar una unidad en otro grupo no pasa nada (ni pregunta ni se mueve); en Unidades
  conectadas sí funciona. Hacer el árbol como Unidades conectadas: asa de puntos ⠿ a la izquierda (candado abierto),
  despliegue al pasar por una rama, Mover/Copiar/Cancelar al soltar. Quitar el resaltado que se queda en Unidades
  conectadas desde que se manipulan, al cambiar de pantalla o hacer clic en otro sitio.
- Conjunto de catálogos abiertos: decidido «Colección» («Guardar colección…», «Abrir colección…», «Colecciones
  recientes» en Inicio; archivo .ttcol con el nombre que elija el usuario, solo apunta a los .tteca).
- Pistas de CD: decidido «01 - Título» con el título de MusicBrainz (sin datos de Internet se quedan «Pista 01»).
- Guardado: con la portable anterior (zlib) el usuario recuerda que tardaba bastante menos → lo ha empeorado el
  formato nuevo. Sospechas: quitar el índice FTS (DROP de tablas grandes) + VACUUM en la copia + zstd 9 en un solo
  hilo. Medir con un catálogo sintético de millones de archivos y elegir la forma más rápida (p. ej. copiar solo
  las tablas sin el índice en vez de borrarlo, zstd en varios hilos o nivel más bajo).
- Aceptado por el usuario (09/12/2026): menú del hueco del árbol; preguntar al abrir/importar (añadir a los abiertos o
  cerrarlos); Buscar con botón bajo los filtros y flecha ▾ del historial; informes apaisados y con árbol visual; «←
  Volver al catálogo» y Esc; Ctrl+C/X/V/Z/Y (deshacer 20 pasos); opciones de «Sin grupo»; ampliar una unidad ya
  catalogada con más carpetas o archivos — para CUALQUIER unidad o carpeta, no solo ese pendrive.
- Aceptadas las pantallas compactas (Inicio que quepa entero a pantalla completa; ventana pequeña: módulos solo con
  iconos, botones solo icono, sin frases de los pies). Inicio sin barra de desplazamiento a pantalla completa (la
  «fantasma» ya se quitó en 003716b); solo aparece con la ventana pequeña si de verdad no cabe. Comprobarlo con una
  prueba a 1920×1000 con 3 unidades conectadas y recientes.

## Hecho después de las pruebas (09/12/2026, noche)

- Guardar: catálogo sintético de millones de archivos (251 MB): de 7,4 s a 2,1 s aquí, mismo tamaño (zstd 9 con
  todos los núcleos; el índice se quita llenando de ceros en vez de compactar otra vez; copia temporal sin esperar al
  disco). Abrir: 4,2 s.
- Pistas de CD con MusicBrainz: se llaman «01 - Título».
- «← Volver al catálogo» al principio de la barra de botones (fuera del catálogo) y Esc para volver (en Buscar, el
  primer Esc cierra el historial). Prueba: app/test/volver_test.dart. Pendiente: columnas Título/Artista visibles por defecto en
  los CD y lista de pistas en Propiedades.
- Título de la lista del catálogo con «…» (nombre entero al pasar el ratón).
- Unidades conectadas: el resaltado de la unidad elegida se quita al cambiar de pantalla, de catálogo o de elemento.
- Inicio compacto: logo más pequeño, tarjetas bajas con el icono al lado, «Continuar» y recientes más finos; a pantalla
  completa (1920×1000, 8 recientes, 6 unidades, un catálogo abierto) cabe sin barra. Prueba: app/test/inicio_completo_test.dart.
- Ventana pequeña: la barra de módulos pasa a solo iconos (el nombre al pasar el ratón); los botones de la barra de
  herramientas también (por debajo de 1150 de ancho); los textos de explicación del pie de Buscar, Duplicados,
  Estadísticas e Informes se ocultan si no caben junto a los botones (los recuentos y avisos se siguen viendo).
- Buscar: botón «Buscar» al final de los filtros y flecha ▾ en la barra para desplegar las últimas búsquedas.
- Árbol ordenado por fecha o por tipo: junto al tamaño se ve la fecha (unidades y grupos) o el tipo de soporte.
- «Sin grupo» (botón derecho): «Mover todas a un grupo…», «Copiar o mover todas a otro catálogo…» (también a un
  grupo de este) y «Eliminar todas del catálogo…» (con confirmación y la lista de unidades). Prueba: app/test/sin_grupo_test.dart.
- Grupos (botón derecho): «Copiar o mover a otro catálogo o grupo…» copia el grupo entero con sus subgrupos (misma
  estructura) y unidades; con «Quitar del origen» se pregunta antes de quitarlo. No deja meter un grupo dentro de sí mismo.
- Arrastrar en el árbol como en «Unidades conectadas»: con el candado abierto sale el asa ⠿ a la izquierda de cada fila
  y se arrastra desde ella (antes se arrastraba la fila entera y no funcionaba); al pasar por una rama cerrada se
  despliega a los 0,7 s. Grupos y unidades se pueden soltar en otro catálogo abierto (también en «Sin grupo»): Copiar /
  Mover / Cancelar. Si ya hay una unidad con ese nombre: «Cambiar el nombre a «USBDISK (2)»» o Cancelar; si ya hay un
  grupo con ese nombre: «Juntar con el existente», «Cambiar el nombre a…» o Cancelar. Prueba: app/test/arrastrar_arbol_test.dart.
  Pendiente: «Juntar» dos UNIDADES con el mismo nombre (mezclar su contenido) necesita cambios en el núcleo.
- «Examinando…» más rápido: al examinar ya no se lee la cabecera de cada archivo de audio o vídeo (solo al añadir),
  que era lo que lo hacía tan lento en pendrives con mucha música o vídeo. Mientras se examina o se lee una unidad sale
  un cuadro en el centro con cuántos elementos van, el tiempo y «Cancelar» (antes solo en la barra de abajo).
- Ampliar una unidad ya catalogada (cualquiera, no solo el pendrive): en «Actualizar», «Elegir qué se lee…» abre las
  casillas con lo que ya tenía marcado; se marcan más carpetas o archivos (o se quitan) y la unidad los recuerda para la
  próxima vez. «Toda la unidad» vuelve a leerla entera. Prueba: app/test/ampliar_unidad_test.dart.
- CD de audio: dentro de un CD la lista tiene sus propias columnas (por defecto Nombre, Título, Artista, Duración y
  Tamaño; se cambian con el botón derecho en los títulos y se recuerdan aparte de las demás). Propiedades del CD:
  «Lista de pistas» con «01 - Título», el artista si no es el del álbum, y la duración.
- Guardar (y «Guardar como»): barra grande en el centro con el porcentaje (la mitad, la copia compacta; la otra mitad,
  la compresión), como al abrir.
- Botón derecho en el hueco del árbol (debajo de las filas): Nuevo catálogo, Abrir catálogo, Abrir reciente ▸, Importar
  de CD Bank y «Guardar todos (N)». «Unir catálogos…» se añadirá cuando esté hecho. Prueba: app/test/menu_hueco_test.dart.
- Informes: decidido por el usuario (09/12/2026) SIEMPRE en A4 vertical (Word, RTF, LibreOffice; Excel al imprimir,
  ajustado al ancho). Cada columna tiene el ancho que necesita; si la tabla no cabe, se estrechan primero las columnas
  con los textos más largos (nombres, carpetas), que pasan a varias líneas, y las cortas (unidad, tamaño, tipo) no se
  parten; con muchas columnas, letra de 8 puntos en vez de 9. Comprobado convirtiendo a PDF con LibreOffice.
- Al abrir, crear o importar (como catálogo nuevo) otro catálogo con alguno abierto, pregunta: «Añadirlo a los
  abiertos» o «Cerrar los abiertos y abrir solo este» (pregunta por los cambios sin guardar de cada uno), con «No
  volver a preguntar». Se cambia en el menú de tema y avisos: «Al abrir otro catálogo: Preguntar / Añadirlo a los
  abiertos / Cerrar los abiertos y abrir solo ese». Prueba: app/test/abrir_otro_test.dart.
- «Unir catálogos…» (botón derecho en el hueco del árbol o en la fila de un catálogo), con los catálogos abiertos: se
  eligen cuáles (casillas), dónde (en uno nuevo o en uno de ellos) y cómo («Cada catálogo como un grupo» o «Juntar sus
  grupos»: los del mismo nombre se juntan y una unidad repetida pasa a «Nombre (2)»), y «Cerrar los de origen al
  terminar»; pide confirmación. Los de origen no cambian; el resultado queda sin guardar. Prueba: app/test/unir_test.dart.

Pendiente antes de la portable siguiente (recordado por el usuario el 09/12/2026): actualizar la ayuda del programa, el
manual PDF y sus capturas con todos estos cambios (Inicio compacto, ventana pequeña con solo iconos, «← Volver al
catálogo» y Esc, Buscar con botón y flecha ▾, pistas «01 - Título», fecha/tipo en el árbol, guardado más rápido) y con
lo que se haga después (arrastrar con asa ⠿, atajos Ctrl+C/X/V/Z/Y, unir catálogos, colecciones, «Sin grupo»…).
  Hecho el 10/12/2026: ayuda (temas 01, 02, 03, 05, 07, 14, 15, 16 y 18), manual PDF (30 páginas) y capturas
  rehechas, con una nueva del botón derecho sobre una unidad (`capturas/menu.png`).
- Iconos de colores (10/12/2026, pedido por el usuario): Fluent Emoji de Microsoft (MIT), uno de Icons8 (MIT) y
  dibujos propios (pendrive, disco duro, dos hojas) en `app/assets/emoji`; widget `Icono` (pantallas/emoji.dart)
  en lugar de Icon. Elegidos por el usuario: pendrive, disco duro, archivador para grupos, reloj (Recientes), dos
  hojas (Duplicados), hojas con pestañas (Informes), libros + (Nuevo catálogo), camión (Mover), puzle (Unir),
  balanza (Comparar), ventana (Programa), consola (Código). Sin cuadrados de fondo. Menú del tema: «Iconos de
  colores» / «Iconos clásicos (de un solo color)» (ajuste `iconos_colores`).
- Colecciones (10/12/2026): `pantallas/colecciones.dart`. Archivo .ttcol (JSON) con la ruta de cada catálogo relativa
  a la colección y la absoluta. «Abrir colección» en Inicio (cuarta tarjeta) y en el menú del hueco del árbol;
  «Colecciones recientes» en Inicio (con nº de catálogos y X con confirmación) y en ese menú; «Guardar los catálogos abiertos
  como colección…» en el menú del hueco y en el de la raíz (los catálogos nuevos sin archivo se guardan antes).
  Al abrirla: pregunta «Añadirla a los abiertos / Cerrar los abiertos y abrir solo esta» (los que están en la colección
  no se cierran); si faltan catálogos, los enseña y ofrece «Quitarlos de la colección» o «Dejarla como está». Un .ttcol
  pasado al programa (doble clic) abre la colección. Prueba: app/test/colecciones_test.dart.
- Deshacer y rehacer (10/12/2026): Ctrl+Z / Ctrl+Y (también Ctrl+Mayús+Z) y botones ↩ ↪ en la barra (el nombre de la
  acción sale al pasar el ratón). Sin preguntar, como en Word (decidido el 10/12/2026): el aviso de abajo
  dice qué se ha deshecho y trae el botón «Rehacer» (tras rehacer, «Deshacer»); se va solo a los 6 s. Hasta
  20 acciones por catálogo, cada catálogo abierto con las suyas; también después de guardar (como Word). El núcleo
  (core/src/undo.cpp) anota cómo volver atrás cada cambio en un archivo junto a la copia de trabajo («.deshacer», se
  borra al cerrar); una unidad añadida o eliminada se deshace de una vez (100.000 archivos: 0,2–0,5 s). Las acciones
  compuestas (añadir con grupo nuevo y MusicBrainz, copiar un grupo, mover una carpeta, eliminar varias, unir
  catálogos) se deshacen de una vez. Escribiendo en una casilla de texto, Ctrl+Z/Y/C/X/V son del texto.
  Pruebas: core/tests/test_capi_deshacer.cpp y app/test/deshacer_test.dart.
- Copiar, cortar y pegar (10/12/2026): Ctrl+C / Ctrl+X / Ctrl+V (y en el botón derecho) con grupos, unidades y
  carpetas, en el catálogo, un grupo o «Sin grupo», también de otro catálogo abierto. Pegar siempre pregunta (igual
  que al arrastrar); copiar y pegar en el mismo catálogo hace una copia («Nombre (2)» si hace falta); cortar y pegar
  mueve. Los archivos sueltos no se copian (se avisa). `pantallas/portapapeles.dart`. En el botón derecho van justo
  encima de «Cambiar nombre», como en el Explorador (10/12/2026).
- Selector en árbol en todos los informes (10/12/2026): «Por unidades» y «Espacio» con el árbol «Qué unidades»
  (catálogo, grupos, unidades; lo marcado es lo mismo que en el catálogo; sin marcar nada entran todas; abajo dice
  cuántas entran; núcleo `tt_report_units`, el subtítulo dice «N de M unidades»). «Lista de archivos» con el árbol
  «Qué listar»: una unidad o carpeta con botón de opción (solo carpetas a la vista; empieza en la abierta en el
  catálogo, ya desplegada); elegirla no marca nada. Con varios catálogos abiertos, botones para elegir cuál se ve.
  Prueba: app/test/informes_arbol_test.dart.
- Apuntado (pedido por el usuario el 10/12/2026): que nada quede en «Sin grupo» sin más. Antes de que algo vaya a
  «Sin grupo» (añadir una unidad sin elegir grupo, importar, pegar o soltar en la raíz), sugerir un nombre de grupo o
  ponerle uno por defecto con otro nombre que no sea «Sin grupo». Decidido (opción 1, la recomendada) y hecho: al
  añadir sin un grupo elegido en el árbol, el grupo sale propuesto según el tipo de disco («Discos duros», «Pendrives y
  tarjetas», «CD y DVD», «CD de audio», «Blu-ray», «Otras unidades»): si existe se elige; si no, «Grupo nuevo» con ese
  nombre (se crea al añadir). Se puede cambiar o elegir «Sin grupo». Prueba: app/test/grupo_sugerido_test.dart.
- «Juntar» dos unidades (10/12/2026): botón derecho de una unidad, «Juntar con otra unidad…» (lista de las demás
  unidades del catálogo, con buscador si hay más de 8; se propone la que tenga el mismo nombre; casilla «Quitar «X» del
  catálogo al terminar», marcada). Y al copiar, mover, pegar o soltar una unidad o carpeta donde ya hay una unidad con
  ese nombre: «Juntar con la existente» (además de «Cambiar el nombre a «X (2)»» y Cancelar). Reglas: carpetas con el
  mismo nombre (sin distinguir mayúsculas) se juntan; de un archivo repetido se queda el más reciente; lo demás se
  añade; «Usado» se pone al día. Se deshace de una vez con Ctrl+Z. Núcleo `tt_merge_unit`
  (core/tests/test_capi_juntar.cpp); ventana `pantallas/juntar.dart` (app/test/juntar_test.dart).

# Portable del 10/12/2026: qué probar

Descomprime el ZIP en una carpeta nueva, junto a la portable anterior (hereda sus ajustes). Usa **copias** de tus
catálogos. En cada punto anota **Bien** o lo que falle, con los pasos para que vuelva a pasar.

## 1. Arranque, iconos y ayuda

1. Inicio a pantalla completa: ¿cabe entero sin barra de desplazamiento (logo, 4 tarjetas, recientes, unidades)?
2. Haz la ventana pequeña: los módulos y botones pasan a solo iconos y el nombre sale al pasar el ratón.
3. Iconos: recorre Inicio, el árbol, el botón derecho y la barra. ¿Se ven todos de colores y se entiende cada uno?
   En el botón de la paleta (Tema y avisos), cambia a «Iconos clásicos» y vuelve a «Iconos de colores».
4. F1 en cada pantalla abre su tema de ayuda; busca «juntar», «colección» y «deshacer» en la ayuda.
5. Abre «Manual de TotalTeca 2026.pdf» de la carpeta: ¿se ve bien, con las capturas nuevas?

## 2. Guardar tu catálogo grande (medir)

6. Abre tu catálogo grande (millones de archivos). Anota cuánto tarda en abrirse.
7. Cambia algo (el nombre de una unidad) y pulsa Guardar. Mide con el reloj cuánto tarda (sale una barra con el %).
   Objetivo: menos de 10 s. Antes tardaba 35–38 s.
8. Mira el tamaño del .tteca antes y después de guardar: no debe crecer (unos 45 MB).

## 3. Colecciones (.ttcol), un ejercicio para entenderlas

Una colección es como una «lista de favoritos» de catálogos: un archivo pequeño que solo apunta a varios .tteca para
abrirlos todos de una vez. No guarda los datos; los catálogos siguen siendo archivos aparte.

9. Abre dos catálogos (por ejemplo, el de Música y el de Películas). Al abrir el segundo, pregunta: elige
   «Añadirlo a los abiertos». Los dos salen en el árbol.
10. Botón derecho en el hueco del árbol (debajo de las filas) → «Guardar los catálogos abiertos como colección…». Ponle de
    nombre «Mis discos de casa» y guárdala junto a los catálogos.
11. Cierra el programa. Ábrelo y, en Inicio, «Abrir colección» → «Mis discos de casa.ttcol»: se abren los dos a la vez.
12. En Inicio, «Colecciones recientes» debe mostrarla con «2 catálogos». Ábrela desde ahí también.
13. Cambia de nombre uno de los dos .tteca en el Explorador de Windows y abre la colección: debe avisar de que falta
    uno y ofrecer «Quitarlo de la colección» o «Dejarla como está».
14. Doble clic en el .ttcol desde el Explorador (si Windows pregunta con qué abrirlo, elige TotalTeca.exe).

## 4. Organizar: copiar, pegar, deshacer, juntar

15. Ctrl+C sobre una unidad y Ctrl+V sobre otro grupo: pregunta y hace una copia («Nombre (2)» si hace falta).
    Ctrl+X y Ctrl+V la mueve.
16. Ctrl+Z deshace el último cambio (sin preguntar). Abajo sale «Deshecho: …» con el botón «Rehacer». Ctrl+Y rehace.
    Prueba a deshacer un borrado de unidad y una unidad recién añadida.
17. Botón derecho en una unidad → «Juntar con otra unidad…»: elige otra; el contenido pasa a ella y la primera se quita
    (casilla). Comprueba que las carpetas iguales se juntan y que el «Usado» cambia. Ctrl+Z lo deshace.
18. Copia o arrastra una unidad a un grupo donde ya hay una con el mismo nombre: debe ofrecer «Juntar con la existente».
19. Arrastrar en el árbol: abre el candado y arrastra desde el asa ⠿ una unidad a otro grupo; al pasar por un grupo
    cerrado se despliega solo; al soltar, Mover / Copiar / Cancelar.
20. «Sin grupo» (botón derecho): mover todas a un grupo, copiarlas a otro catálogo, eliminarlas (con confirmación).
21. «Unir catálogos…» con dos abiertos: en uno nuevo, cada catálogo como un grupo. Los originales no cambian.

## 5. Añadir y actualizar

22. Añade un pendrive sin tener un grupo elegido en el árbol: debe proponer el grupo «Pendrives y tarjetas» (o
    elegirlo si ya existe). Con un disco duro, «Discos duros»; con un CD de audio, «CD de audio».
23. Mientras examina sale un cuadro en el centro con lo que lleva y «Cancelar». ¿Es más rápido que antes con música?
24. «Actualizar» una unidad ya catalogada → «Elegir qué se lee…»: marca una carpeta más y comprueba que la añade.
25. Un CD de audio con conexión: las pistas salen como «01 - Título»; la lista del CD trae Título, Artista y Duración;
    Propiedades del CD tiene la «Lista de pistas».

## 6. Buscar, informes y volver

26. Buscar: botón «Buscar» bajo los filtros, flecha ▾ en la barra con las últimas búsquedas.
27. «← Volver al catálogo» y Esc en Buscar, Duplicados, Estadísticas, Préstamos e Informes.
28. Informes «Por unidades» y «Espacio»: marca solo algunas unidades en «Qué unidades»; el informe dice «N de M
    unidades». Sin marcar nada entran todas.
29. «Lista de archivos»: en «Qué listar» elige una carpeta; el informe sale solo de ella.
30. Abre un informe en Word o RTF: A4 vertical, sin columnas cortadas.

Al terminar, mándame la lista con lo que falle y seguimos con los arreglos, el inglés, las casillas al pasar el ratón y
el tutorial.

## Arreglado tras la primera prueba (10/12/2026, noche)

- Al importar un .cba (y al guardar cualquier catálogo con la barra de progreso) salía «No se ha podido completar …
  object is unsendable» y no quedaba nada importado: la tarea de guardar, que va en otro hilo, arrastraba el reloj
  de la barra. Ahora va en una función aparte (como ya iba la de abrir). Prueba: app/test/guardar_progreso_test.dart.
- Icono nuevo (11/12/2026, elegido por el usuario entre varias propuestas: «opción 7»): fondo verde con degradado, disco
  con brillo, «T» con relieve y círculo rojo teja con aro claro y «play» blanco. En el .exe, la ventana (Inicio), Android,
  la portada del manual y las capturas de la ayuda. Probar: el icono del .exe en el Explorador, en la barra de tareas y en
  Alt+Tab (si Windows enseña el antiguo, es su caché de iconos: se va al reiniciar o cambiando de carpeta).

## Resultados de la portable n139 (11/12/2026, apartado 1)

- 1 Bien. Pedido: sin recientes, «Unidades conectadas» con el mismo tamaño y sitio → hecho: el cuadro «Catálogos
  recientes» sigue en su sitio, vacío y con una explicación. Prueba: app/test/inicio_sin_recientes_test.dart.
- 2 Bien. 3 Bien (iconos clásicos/colores). Pedido: en «Unidades conectadas» un clic no hace nada y la unidad se queda
  marcada: buscarle opciones (menú de acciones, acción directa) o dejarla solo informativa; «lo que más completo veas».
  Elegida la recomendada y hecho: un clic abre el menú de la unidad (resaltada solo mientras está abierto); doble clic
  = verla en el catálogo o añadirla; sin catálogo abierto, «Añadir a un catálogo nuevo…» y «Añadir a un catálogo que
  ya tengo…»; «Propiedades del disco» para todas. Prueba: app/test/panel_clic_test.dart.
- 4 Bien, pero en Inicio F1 solo abre «Bienvenida» (no explica la pantalla de Inicio). Hecho (lo recomendado): tema
  nuevo «La pantalla de Inicio» (assets/ayuda/02-inicio.md; los demás temas se renumeran) y F1 en Inicio lo abre.
- 5 Bien.
- Puntos 6-13 (n142): colecciones bien (recientes, «2 catálogos», abiertos con «Continuar», aviso de catálogo que
  falta). Retoque: con un solo catálogo que falta, el aviso va en singular («Quitarlo de la colección»).

## Resultados de la portable n142 (11/12/2026, puntos 6-21)

- 6 Importar y crear: unos 45 + 5 s; abrir el .tteca: algo menos de 10 s. 7 Guardar un cambio: 3-5 s (antes 35-38).
  8 Tamaño: 45,7 MB, igual tras guardar. Objetivo cumplido.
- 9 Bien (5 s). Fallo: clic en el hueco del árbol no quita el resaltado del último catálogo elegido.
- 10 Bien. Pedido: «Guardar los abiertos como colección…» → «Guardar los catálogos abiertos como colección…».
- 11 Bien (5 s). 12, 13 y 14 Bien.
- 15 Bien, pero el segundo Ctrl+V crea «DISCO320 (2)» directamente, sin ofrecer «Juntar con la existente». 16 Bien.
- 17 «Juntar con otra unidad…»: la lista no distingue catálogos ni deja desplegar → hecho: árbol con todos los
  catálogos abiertos, grupos, unidades y carpetas (se puede juntar dentro de una carpeta). Prueba: juntar_test.dart.
- 18 Igual que 15: crea «(2)» sin ofrecer juntar. Pedido: «Pegar» en el menú del botón derecho tras copiar o cortar.
  Visto: dos menús de botón derecho abiertos a la vez (fila del catálogo y hueco del árbol) → arreglado: el del hueco
  sale al soltar y solo si el clic no fue en una fila.
- 19 Se despliega solo: bien. Fallo: al soltar no pregunta Mover / Copiar / Cancelar.
- 20 Sin probar: no había «Sin grupo».
- 21 Bien. Pedido: el texto «Añadirlo a los abiertos» → hecho: «Abrirlo junto a los abiertos». Al cerrar «Prueba unión» desde Inicio no pidió guardar
  (revisar si ya estaba guardado al crearlo).
- Visto también: arrastrar la barra de desplazamiento de la lista hacía el recuadro de selección (arreglado) y lo
  resaltado se quedaba al hacer clic en otro sitio (arreglado: como en Windows).
- Pedidos ya hechos: separadores arrastrables (↔ ↕) en todas las pantallas con tamaño recordado y doble clic para el
  de serie; barra de herramientas siempre en una línea.
- 17 (n142): la ventana antigua sí elegía la DISCO320 de «Catálogo de pruebas» (la de Pruebas es la de origen y no
  sale en la lista); como eran copias iguales y la casilla «Quitar…» estaba sin marcar, juntar no cambiaba nada a
  la vista. En la nueva se lee «De:» y «A:» con la ruta completa.
- Vídeo del usuario: con el menú de una unidad abierto, otro botón derecho abría encima el menú del hueco del
  árbol → todos los menús del botón derecho pasan por `menuUnico` (no se abre uno si ya hay otro abierto) y el del
  hueco sale al soltar.
- Pedido (n142): en el árbol, los grupos muestran solo el número de unidades → hecho (elegido por el usuario): «3 unid. · 786 GB» en grupos, «Sin grupo» y la fila del catálogo.
- 17 Bien (con la casilla «Quitar…» marcada). 20 Bien: mover todas, copiar al original y deshacer allí, eliminar todas
  (con confirmación) y Ctrl+Z. Al abrir el menú de «Sin grupo» salía primero el del hueco (ya arreglado).
- Pedido: la ayuda tiene que explicarlo todo muy bien y paso a paso (como estas guías). Pendiente antes de la
  próxima portable.
- 21 Bien: con cambios, al cerrar «Prueba unión» desde el árbol y desde la X de Inicio pregunta si se guarda. Estaba vacío porque la vez anterior se cerró sin guardar.
- 22 Bien: con la raíz de CARPETA RAIZ elegida, un pendrive (TRABAJOS, E:) propone «Pendrives y tarjetas».
  Pedidos: la ventana «Añadir unidad o carpeta» debe verse entera sin barra de desplazamiento (se corta por abajo);
  Esc cierra siempre lo que está en primer plano (lista desplegable, ventana, menú), aquí y en todo el programa.
- 22 (paso 4): TRABAJOS entró en «Pendrives y tarjetas». 23: añadir TRABAJOS (unos 20.000 archivos, USBDisk
  DataTraveler lento; bastantes MP3, pero no la mayoría) tarda 2 min con «Leer propiedades de audio y vídeo» y 3 s
  sin ella. Causa: de cada MP3 se leía hasta 1 MB (etiqueta ID3 con carátula), y 2 MB de cada MKV y 256 KB de
  FLAC/WAV/OGG/AVI. Decidido por el usuario (para después de estas pruebas): leer solo lo necesario (saltando
  carátulas) y cambiar la casilla por una lista de 3 niveles: «Nada» / «Solo duración y calidad» (duración,
  bitrate, frecuencia, canales, resolución, códecs) / «Duración, calidad y etiquetas» (título, artista, álbum, año, género).
- 24 Bien: añadir TRABAJOS con 2 carpetas, ampliar a 3 con «Elegir qué se lee…». Fallo: al volver a actualizar
  sin cambios salían «Modificados 1.139» (la fecha de cada archivo variaba un segundo entre lecturas; Comparar sí
  daba «sin diferencias» porque admite 2 s) → arreglado. Pedido: en Comparar, los botones Nuevos/Ya no están/
  Cambiados no se notan y «Iguales» no se pulsa → pestañas claras (elegido): Todas, Nuevos, Ya no están, Cambiados,
  Iguales (con su lista); las de 0 en gris.
- Ficha rápida de TRABAJOS (3 carpetas): ponía a la vez «Ruta de origen: Unidad completa» y «Solo las carpetas…»
  → arreglado: con carpetas elegidas ya no sale «Unidad completa», y «Usado» pasa a «Usado (lo leído)».
- Pedido: la ficha rápida no deja claro a qué se refiere cada dato → elegido: por apartados («Disco», «Lo
  catalogado», «Espacio del disco» con barra ocupado/libre), nombres claros y explicación al pasar el ratón.
- 25 Bien: CD «Artista - Mi canción» (3 ediciones en MusicBrainz, elegida una), grupo nuevo «CD de
  audio» propuesto, pistas con título/artista/álbum/año/duración, Propiedades con carátula, género y código de
  barras. Pedidos: grupos e iconos por tipo de multimedia (CD de audio, películas en DVD/Blu-ray/Video CD,
  datos…; opciones por consultar al hacerlo); las pistas llevan icono de documento (→ nota musical). El menú de
  columnas no salía en el hueco vacío de la cabecera → arreglado. Menú doble del vídeo: ya arreglado (`menuUnico`).
- Pedido: Propiedades de CD de audio y de archivos de audio/vídeo sin desplazamiento: carátula fija (mismo tamaño y
  sitio) a la izquierda y los datos a su derecha, como en los programas de música.
- 26 Bien, salvo la flecha ▾: con «PROYECTOS» escrito no desplegaba nada (la lista se filtraba por lo escrito y quedaba
  vacía) → arreglado: la flecha muestra siempre todas las búsquedas recientes, y otra pulsación o Esc la cierra.
- 27 Bien. Pedido: en Estadísticas, sacar la información tal como está en pantalla en los mismos formatos que los
  informes, y elegir qué apartados salen (en pantalla y en el informe).
- Pedido: Estadísticas (y las pantallas parecidas) no deben calcular nada al entrar: primero se elige qué se quiere
  y se pulsa un botón para hacerlo; otro botón limpia la pantalla. Nada se genera si el usuario no lo pide.
- 28 Bien: «3 de 15 unidades» en Por unidades y Espacio, y sin marcar nada salen las 15. Visto en los informes:
  las filas iban por nombre de unidad y la celda de grupo en blanco (repetido) hacía que SSD512, sin grupo,
  pareciera de «Catálogo de pruebas»; y el CD de audio salía con capacidad y libre «0 B» → arreglado: ordenado por
  grupo, «Sin grupo» escrito y al final, y capacidad/libre en blanco si no se conocen.
- 29 (lista «Qué unidades» de Informes): los grupos no mostraban tamaño; se piden fechas y elegir columnas con el
  botón derecho en la cabecera; el menú de marcar/plegar salía también en la cabecera → hecho: grupos, «Sin grupo»
  y el catálogo con su tamaño, unidades, archivos y fechas; columnas a elegir (Tamaño, Tipo, Unidades, Archivos,
  Añadido, Actualizado) con el botón derecho en la cabecera; el menú de marcar solo en las filas y el hueco.
- 29 Bien: «DISCOEXT:\PROYECTOS 2022 (en árbol, con subcarpetas)», solo esa carpeta (3 carpetas, 22 archivos, 5,76 GB).
- Regla pedida (para todo el programa): lo que se abre con un clic normal (menú, lista desplegable, mensaje) se
  cierra también con otro clic normal, en el mismo botón o fuera, como en la mayoría de programas; y Esc cierra
  siempre lo que está en primer plano.
- 30 Bien: Word y RTF en A4 vertical, márgenes de 2 cm, las 4 columnas ocupan justo el ancho útil (17 cm), carpetas
  en negrita y archivos sangrados. Fin de la lista de la portable n142.
- Pedido (vídeo): en «Lista de archivos» no se podía quitar la carpeta elegida → hecho: botón «Quitar la elección»
  y un clic en la ya elegida la quita. Pedido: en Estadísticas y similares, lo calculado se queda aunque se cambie
  de módulo, hasta «Limpiar» o calcular de nuevo.

# Portable del 12/12/2026: qué probar

Descarga el ZIP más reciente de GitHub (Actions → la última compilación verde → «TotalTeca-portable…») y descomprímelo
en una carpeta nueva junto a la anterior (así hereda tus ajustes). Trabaja con una **copia** de tu catálogo grande.
Anota en cada punto **Bien** o lo que falle, con los pasos para que vuelva a pasar.

## 1. Ayuda y manual

1. Pulsa **F1** en el Catálogo: debe abrirse «La ventana principal». Lee «La tecla Esc y los clics» y comprueba que
   Esc cierra la ayuda.
2. En el índice de la ayuda abre «Organizar el catálogo»: ¿se entienden los pasos (crear grupo, cambiar nombre, mover,
   copiar/pegar, juntar, eliminar, deshacer, arrastrar)? Dime cualquier paso que no coincida con lo que ves.
3. Abre «Manual de TotalTeca 2026.pdf» de la carpeta: ¿salen las capturas nuevas (la ventana de añadir con la casilla
   de las carpetas del sistema y Estadísticas con «Apartados»)?

## 2. Añadir: grupos por contenido, iconos y carpetas del sistema

4. Mete un **CD de audio** y añádelo: el grupo propuesto debe ser **Música** (si no existe, se crea al añadir). Las
   pistas llevan una **nota musical**.
5. Mete un **DVD de película** (o un Blu-ray de película): grupo **Películas**, icono de película en el árbol y la
   lista, y en Propiedades/ficha «DVD-Vídeo» o «Blu-ray (película)». Un DVD de datos debe proponer **Datos**.
6. Añade un pendrive (por ejemplo USBDISK) **sin** marcar «Incluir las carpetas del sistema»: no deben salir
   «System Volume Information» ni «$RECYCLE.BIN». Haz **Actualizar** con la casilla marcada: ahora sí salen.
   Vuelve a desmarcarla para lo demás.
7. En la ventana de añadir, la lista «Archivos de audio y vídeo» (3 niveles): añade una carpeta con canciones con
   «Solo duración y calidad» y comprueba que no salen título ni artista; con el nivel completo, sí.

## 3. Propiedades y ficha rápida

8. **Propiedades** (Alt+Intro) del CD de audio: carátula fija a la izquierda, datos a su derecha y las pistas en su
   propia columna, **sin barra de desplazamiento** con la ventana maximizada.
9. Propiedades de una canción con datos (título, artista…): mismo aspecto.
10. Ficha rápida de una unidad elegida por carpetas (por ejemplo TRABAJOS): apartados **Disco**, **Lo catalogado**
    y **Espacio del disco**, con la explicación al pasar el ratón.

## 4. Estadísticas e informe con gráficos

11. Entra en **Estadísticas**: no debe calcular nada hasta pulsar **Calcular**. Quita «Años» y «Grupos» en
    **Apartados**: desaparecen de la pantalla. El último apartado marcado no se deja quitar.
12. **Crear informe…** en **Word**: deben salir los mismos gráficos de la pantalla (el anillo de colores, las barras
    y las tarjetas de los totales), cada uno bajo su título y con su tabla debajo, y solo los apartados marcados.
13. Repite en **Página web (HTML)** y en **Texto** (barras de caracteres) y en **Excel** (solo cifras).

## 5. Organizar: pegar, juntar y arrastrar

14. Copia una unidad (Ctrl+C) y pégala (Ctrl+V) en el mismo grupo: pregunta antes; ofrece **Juntar con la
    existente** o **Cambiar el nombre a «Nombre (2)»**. Prueba los dos y deshaz con Ctrl+Z.
15. Botón derecho sobre un grupo: debe salir **Pegar** en el menú (con algo copiado).
16. Abre el candado y arrastra una unidad a otro grupo: pregunta **después** de soltar; Cancelar no cambia nada.

## 6. Comparar, buscar e informes

17. **Comparar con lo catalogado…** en una unidad conectada sin cambios: pestañas Todas, Nuevos, Ya no están,
    Cambiados e Iguales; las de 0 en gris. Actualiza otra vez la misma unidad sin cambiar nada: no debe decir
    «Modificados» (antes salían 1.139).
18. En **Buscar**, escribe algo (por ejemplo PROYECTOS) y pulsa la flecha ▾: salen **todas** las búsquedas recientes; otro
    clic o Esc la cierra.
19. **Informes → Lista de archivos**: elige una carpeta (por ejemplo DISCOEXT\PROYECTOS 2022) y quítala con **Quitar la
    elección** o con otro clic sobre ella.
20. **Informes → Informe por unidades**: en «Qué unidades», botón derecho en la cabecera para elegir columnas
    (Tamaño, Tipo, Unidades, Archivos, Añadido, Actualizado); los grupos muestran su tamaño. En el informe, «Sin grupo»
    sale escrito y al final.

## 7. Esc y clics (en todo el programa)

21. Abre el menú de una unidad conectada, el menú Ordenar, el menú de tema y un recuadro de ayuda: cada uno se cierra
    con **Esc** y también con otro clic en el mismo botón o fuera.
22. Guarda tu catálogo grande y anota cuánto tarda (objetivo: menos de 10 s) y cuánto ocupa el archivo.

## Resultados de la portable n201 (12/12/2026)

- Ficha rápida (apartados y explicación al pasar el ratón): **Bien**.
- Regla pedida (para todo el programa): los separadores ↕ ↔ no pueden llevar un panel más allá del borde de su
  ventana ni del programa (se perdería el separador). Revisado: ya tenían límites; se añade la prueba
  `divisores_borde_test.dart` (todos los módulos, 1280×800, 1024×600 y 800×600, letra 1,0 y 1,3, 14 unidades
  conectadas), que arrastra cada separador 3000 px a cada lado. Arreglado lo que se salía por la derecha al
  estrechar mucho: cabecera de la lista (etiqueta y textos de botones pasan a icono), detalle de las filas del
  árbol y barra de espacio de la ficha (se recortan con «…»), y la barra de herramientas con letra grande.
- 17 (Comparar y Actualizar sin cambios, unidad con dos carpetas de un pendrive en otro grupo): **Bien**. Pestañas
  con Nuevos/Ya no están/Cambiados a 0 en gris e Iguales con su lista; Actualizar sin cambios: Modificados 0.
- Documento «PRUEBAS FINALES 22 PUNTOS» (12/12/2026). Abrir dos catálogos grandes: 5 s o menos cada uno. Bien: 1, 2,
  3, 5 (DVD-Vídeo y datos; Blu-ray sin probar), 6, 7, 9, 10, 11, 12, 13, 15, 16, 17, 18, 19, 20, 21, 22 (guardar el
  catálogo grande: 3-4 s, 47,5 MB). Menús del botón derecho: no se solapan y salen todas las opciones.
  Pendiente de arreglar o decidir:
  - 4: el CD de audio propuso «CD de audio» y no «Música» (¿había un grupo elegido en el árbol? Entonces se usa ese).
  - 8: Propiedades del CD de audio maximizada aún saca barra (de «Archivo más reciente» a «Notas»).
  - Pedido: Propiedades y ventanas de información: todo el texto seleccionable (también los nombres de los datos) y
    desplazar arrastrando con el ratón; guardar la carátula en varios formatos y en buena calidad.
  - Pedido: menú de columnas también en la cabecera de la lista de un grupo (lista de unidades).
  - Pedido: los menús con casillas (columnas…) no se cierran al marcar una: se pueden marcar varias seguidas.
  - Pedido: recordar la casilla «Abrir el informe al terminar» (también al cambiar de formato).
  - 14: al pegar una unidad en su mismo grupo se ofrece «Juntar con la existente», que es ella misma, y da error
    «No se puede juntar una unidad consigo misma» → no ofrecer Juntar en ese caso.
  - Pedido: recordar (al empezar o al cerrar) que, para conservar los catálogos originales, se haga una copia o se
    guarde con otro nombre (con fecha).
  - Pedido: manual PDF con marcadores (índice lateral del lector de PDF).
  - Pregunta 20: menú de cabecera que se abre con clic derecho y se cierra con otro clic: es lo correcto.
  Decisiones del usuario (12/12/2026): carátula → botón «Guardar carátula…» en Propiedades, tamaño Mediana (500 px),
  Grande (1200 px) u Original y formato JPG o PNG. Conservar los originales → las dos propuestas: aviso la primera vez
  que se abre el programa (con «No volver a mostrar») y botón «Guardar como copia con fecha…» en la ventana de guardar
  al cerrar (propone «Nombre (12-12-2026).tteca»).
- Fallo visto al arrancar: al volver a abrir los catálogos de la última vez, con el segundo preguntaba «Ya hay catálogos
  abiertos» → arreglado: los de la última vez se abren sin preguntar (un catálogo pasado al programa sí pregunta).
- 4 repetido en un catálogo vacío: **Bien**, propone el grupo nuevo «Música» (antes había un grupo elegido en el
  árbol). Visto en la captura: la lista de ediciones de MusicBrainz corta por abajo el texto en dos líneas
  («código 724352929023») → arreglar (que quepa entero o se recorte con «…»).

- Juntar al pegar con otra unidad: probado por el usuario, «BIEN TODO».
- Fallo arreglado (12/12/2026): las pistas de CD de audio renombradas con MusicBrainz («01 - Título») salían con icono de
  documento porque al cambiar el nombre perdían la extensión «cda». Ahora la conservan; en los catálogos ya afectados se
  reconocen por no tener extensión y sí duración. Volver a mirarlo en la próxima portable.

# Portable con los arreglos de la n201 (12/12/2026, noche): qué probar

Descarga el ZIP más reciente de GitHub (Actions → la última compilación verde → «TotalTeca-portable…») y descomprímelo
en una carpeta nueva junto a la anterior (así hereda tus ajustes). Trabaja con una **copia** de tu catálogo grande.
Anota en cada punto **Bien** o lo que falle, con los pasos para que vuelva a pasar.

## 1. Al arrancar y al guardar (punto 29)

1. Abre TotalTeca.exe: sale **Conserva tus catálogos originales**. Pulsa **Entendido** sin marcar nada, cierra el
   programa y ábrelo otra vez: vuelve a salir. Ahora marca **No volver a mostrar** y pulsa **Entendido**: al abrir
   otra vez ya no sale. Pulsa **Tema y avisos** (arriba a la derecha) y marca **Recordar al arrancar cómo conservar
   los originales**: al abrir otra vez, vuelve a salir.
2. Abre la copia de tu catálogo (por ejemplo «Discos»), cambia algo (el nombre de un grupo) y pulsa **Copia con
   fecha** en la barra de herramientas (icono de calendario, junto a «Guardar como»). Debe proponer «Discos
   (12-12-2026).tteca» en la misma carpeta. Pulsa **Guardar copia**: abajo dice «Copia guardada en…» y en el árbol
   sale el nombre de la copia. Abre «Discos.tteca» desde el Explorador o con Abrir: no tiene el cambio.
3. Repite el paso 2 el mismo día: propone «… (2).tteca».
4. Cambia algo y cierra el programa: en «¿Guardar los cambios…?» está **Guardar como copia con fecha…** (al pasar el
   ratón dice el nombre que propone). Púlsalo y guarda: el programa se cierra y el original queda como estaba.
5. Botón derecho sobre el catálogo en el árbol: está **Guardar como copia con fecha…**.

## 2. Propiedades (puntos 22, 23 y 24)

6. Maximiza la ventana. **Propiedades** (Alt+Intro) del CD de audio con datos de MusicBrainz: los datos en dos
   columnas, las pistas en una tercera y **sin barra de desplazamiento** (antes sobraba desde «Archivo más reciente»
   hasta «Notas»).
7. En Propiedades, pulsa al principio de un nombre de dato (por ejemplo «Código de barras») o de un valor, arrastra
   hasta el final y pulsa Ctrl+C: pégalo en el Bloc de notas. Doble clic elige una palabra.
8. Pon la ventana más pequeña para que salga la barra. **Arrastra desde la carátula** o desde el espacio entre dos
   filas: el contenido se mueve con el ratón. Arrastrar **sobre un texto** lo selecciona y no mueve nada. La rueda y
   la barra funcionan como siempre.
9. **Guardar carátula…** (debajo de la carátula): prueba **Grande** + **JPG** y **Mediana** + **PNG**. Propone
   «Artista - Álbum (Grande).jpg»; ábrela y mira que se ve bien. Prueba **Original** en un disco: puede tardar algo más.
   Desconecta Internet y repite: debe avisar de que no hay conexión.

## 3. Columnas, menús e informes (puntos 25, 26 y 27)

10. Pulsa un **grupo** en el árbol y, en la lista de la derecha, botón derecho sobre los títulos: sale el menú de
    columnas (Básicas, Disco, Del catálogo). Marca **Capacidad**, **Libre** y **Etiquetas** seguidas: el menú **no se
    cierra** al marcar. Ciérralo con Esc o con un clic fuera. Ordena por **Libre** pulsando su título.
11. Haz lo mismo en la lista de archivos de una unidad (Multimedia → Artista y Duración): tampoco se cierra.
12. En **Informes**, desmarca **Abrir el informe al terminar** (abajo, junto a «Crear informe», sin desplazar nada), cambia de formato y de módulo, y cierra el programa: al
    volver sigue desmarcada (también en Estadísticas y Duplicados, que usan la misma casilla). Vuelve a marcarla.

## 4. Pegar, MusicBrainz y manual (puntos 21, 28 y 30)

13. Copia una unidad (Ctrl+C) y pégala (Ctrl+V) en su **mismo grupo**: ya no ofrece «Juntar con la existente» (era
    ella misma); solo **Cambiar el nombre a «Nombre (2)»** o Cancelar. Pegada en otro grupo donde hay **otra** unidad
    con ese nombre, sí ofrece Juntar.
14. Mete un CD de audio con varias ediciones en MusicBrainz (el de «código 724352929023»): en la lista de ediciones
    abierta, cada una se lee entera (en dos líneas si hace falta); cerrada, termina en «…» si no cabe.
15. Abre «Manual de TotalTeca 2026.pdf»: el lector debe abrir el **panel de marcadores** a la izquierda, con un
    marcador por tema y, dentro, uno por apartado; cada uno lleva a su página (antes todos llevaban a la misma).

## 5. Pendiente de otras portables

16. Abre el catálogo donde renombraste pistas de CD de audio con MusicBrainz («01 - Título»): las pistas deben llevar
    la **nota musical**, no el icono de documento (arreglado el 12/12/2026).
17. En la ayuda (F1), busca «carátula» y «copia con fecha»: salen los apartados nuevos, paso a paso.

## Portable con la selección completa y las casillas al pasar el ratón (12/12/2026, noche): qué probar

Repite primero lo que salió mal en la n213 (puntos 7 y 9) y lo que aún no habías visto:

1. **Propiedades** (Alt+Intro) de un CD de audio: pulsa sobre el primer dato (por ejemplo «Álbum») y arrastra hasta
   las pistas o hasta abajo: se selecciona **todo el texto de la ventana a la vez** (nombres y valores). Ctrl+C y
   pégalo en el Bloc de notas. **Ctrl+A** selecciona toda la ventana. Arrastrar desde la carátula sigue desplazando.
2. **Guardar carátula…**: propone «Artista - Álbum - Año (Grande).jpg». Elige Mediana + PNG y guárdala; cierra el
   programa, vuelve a abrir Guardar carátula: siguen marcadas **Mediana** y **PNG**.
3. **Ayuda (F1)**: arrastra sobre un párrafo, Ctrl+C y pégalo en el Bloc de notas. Ctrl+A selecciona todo el tema.
   Los enlaces (palabras subrayadas) se siguen abriendo con un clic. Busca «carátula» y «copia con fecha»: salen los
   apartados nuevos (el punto 17 de la lista anterior).
4. **Casillas al pasar el ratón**: botón del tema (arriba a la derecha) → marca **Casillas al pasar el ratón por la
   lista**. Pulsa un grupo: en la lista no hay casillas hasta pasar el ratón por una fila. Haz un clic normal en un
   disco (se ve su casilla), pasa a otro y marca su casilla: quedan **los dos** marcados. Al apartar el ratón siguen
   viéndose sus casillas; las demás filas, limpias. Un clic normal en otra fila deja solo esa. Repite dentro de una
   unidad, con archivos. Desmárcala en el menú y comprueba que vuelve a ser como antes (el botón **Seleccionar** sigue
   mostrando todas las casillas).
5. Menú del tema: **Recordar al arrancar cómo conservar los originales** vuelve a mostrar el aviso al arrancar.
6. **Informes**: «Abrir el informe al terminar» se ve abajo, junto a «Crear informe», sin desplazar nada.

## Resultados de la n220 (12/12/2026) y arreglos

Todo BIEN salvo estos detalles, ya arreglados para la siguiente portable:

- Copiar (Propiedades y ayuda): el texto salía pegado («ÁlbumThe Wall»). Ahora cada dato o párrafo en su línea y el
  nombre separado del valor por un tabulador (`TextoSeparado`). El formato (negritas, colores) no se copia: solo texto.
- Enlaces de la ayuda: volvía a salir la mano al pasar el ratón (ahora son parte del texto: también se copian).
- Nombre de la carátula con la primera letra de cada palabra en mayúscula (decidido por el usuario).
- Casillas al pasar el ratón: con la opción activa, el clic en el nombre suma o quita (decidido por el usuario); Mayús+clic,
  el recuadro y el botón derecho tampoco desmarcan lo anterior. Para empezar de cero: hueco vacío o «Desmarcar todo».
- Informes (y Estadísticas, Duplicados): formatos en una sola fila con nombre corto; la lista de unidades o carpetas se
  ajusta al alto de la ventana: maximizada (1920×1080 al 125 % o al 100 %) no hay barra de desplazamiento.
- Arrastrar desde la carátula: solo mueve algo cuando la ventana de Propiedades no cabe (programa en ventana pequeña).

## Portable siguiente: qué probar

1. Propiedades de un CD de audio: Ctrl+A, Ctrl+C y pégalo en el Bloc de notas y en Excel: cada dato en su línea, nombre
   y valor separados (en Excel, en dos columnas); las pistas, detrás.
2. Ayuda (F1): copia un trozo con una lista y una tabla (por ejemplo en «Atajos de teclado»): cada línea por separado.
   Pasa el ratón por un enlace subrayado: sale la mano; un clic lo abre.
3. Guardar carátula de un disco con el título en minúsculas: propone cada palabra con mayúscula.
4. Casillas al pasar el ratón (activadas): clic en el nombre de tres discos → los tres marcados; otro clic en uno lo
   quita; Mayús+clic suma un tramo; botón derecho en uno sin marcar no desmarca los otros; clic en el hueco vacío
   desmarca todo.
5. Informes maximizado: los 8 formatos en una fila; en los cuatro tipos de informe, sin barra de desplazamiento a la
   derecha del panel. Pasa el ratón por «Calc (.ods)»: sale «LibreOffice Calc (.ods)». Igual en Estadísticas
   («Crear informe…») y Duplicados.

## Resultados de la n221 (12/12/2026) y arreglos

Todo BIEN salvo dos detalles, arreglados:

- Propiedades: al copiar, la valoración, etiquetas y notas salían pegadas a la última pista (la zona con
  desplazamiento juntaba el texto; ahora `DesplazableArrastrando` lleva dentro un `TextoSeparado`).
- Ayuda: al cambiar de tema se quedaba la selección del anterior (ahora cada tema empieza sin selección).

## Portable siguiente: qué probar

1. Propiedades de un CD de audio: Ctrl+A, Ctrl+C y pégalo en el Bloc de notas: después de la última pista, en
   líneas aparte, Valoración, Etiquetas y Notas.
2. Ayuda (F1): selecciona un trozo, pulsa un enlace o elige otro tema en el índice: el tema nuevo sale sin nada
   seleccionado.

## Resultados de la n223 (12/12/2026)

Todo BIEN (copiar Propiedades con la valoración aparte; la ayuda sin selección al cambiar de tema; Informes). Arreglado:

- Casillas al pasar el ratón: a veces se marcaban dos filas de golpe. Era la última fila pulsada, que seguía «elegida»
  aunque se hubiera desmarcado y se sumaba al siguiente clic con la lista vacía. Ahora el clic marca solo esa fila.
- Esc quita todas las marcas de la lista (pedido por el usuario), con cualquier modo de casillas.

## Resultados de la n224 (12/12/2026) y arreglos

Todo BIEN. Pedidos, hechos:

- Esc en el catálogo quita las marcas en cualquier nivel (también dentro de carpetas) y de todos los catálogos, aunque
  el foco no esté en la lista; pulsado otra vez, deja el árbol sin nada elegido y la lista y la ficha en blanco
  (`sinSeleccion`). Desde otro módulo, el primer Esc vuelve al catálogo. Cambiando un nombre, Esc lo cancela.
- Con «Seleccionar», el clic en el nombre de una fila de la lista también marca o desmarca (en el árbol el clic
  sigue abriendo; allí se marca con la casilla o Ctrl+clic).


## Resultados de la portable n226 (12/12/2026)

- Bien: Esc en niveles por debajo de la unidad; «Seleccionar» con clic en el nombre; Esc varias veces; F2 + Esc; Propiedades + Esc.
- Mal: en Informes, el primer Esc volvía al catálogo y dejaba las marcas. Arreglado: fuera del catálogo, el primer Esc quita las marcas allí mismo y el siguiente vuelve al catálogo.
- Ctrl+V con todo en blanco y nada copiado: salía «No hay nada copiado…». Ahora sale primero «Elige primero en el árbol dónde pegar…».
- Pedido nuevo: en el catálogo, tras quitar las marcas, cada Esc sube un nivel y pliega el árbol hasta dejar solo los catálogos plegados; uno más deja el árbol sin nada elegido. La flecha «Subir un nivel» sigue igual (sube sin plegar).
- Ya probados antes y no se repiten: casillas al pasar el ratón y textos de la ayuda.

## Resultados de la portable n227 (12/12/2026)

- Todo BIEN (Esc en Informes, Esc sube y pliega, flecha sin plegar, Ctrl+V con aviso, copiar la ayuda, fila de Esc).
- Retoque: con nada elegido, la cabecera de la lista (flecha, «Catálogo» y nombre) quedaba visible; ahora queda en blanco
  (solo «Seleccionar»).

## Resultados de la portable n228 (12/12/2026)

- Cabecera en blanco: BIEN.
- Pedido: con «Seleccionar» pulsado, el primer Esc lo apaga en cualquier pantalla; después Esc sigue con lo de siempre. Hecho.
- Pedido: el programa empieza maximizado (runner de Windows, SW_SHOWMAXIMIZED). Hecho.

## Resultados de la portable n230 (12/12/2026)

- Todo BIEN: empieza maximizado; Esc apaga «Seleccionar» antes que nada (también desde otras pantallas), luego
  quita marcas, sube y pliega el árbol y deja todo en blanco; con F2, Esc solo cancela el cambio de nombre.
- Fase de pruebas de la portable CERRADA. Siguiente: tutorial inicial y luego instalador (en una sesión nueva).

## Tutorial inicial y Léeme (12/12/2026): qué probar en la portable siguiente

Visita guiada de 10 pasos (decisiones del usuario en docs/pendiente-1.0.md). Para ver el primer arranque, descomprime
la portable en una carpeta nueva **sin otras carpetas TotalTeca\* al lado** (si no, coge los ajustes de la anterior
y la visita no sale sola, como se decidió).

1. Primer arranque: se oscurece la ventana y sale en el centro «Paso 1 de 10 · Bienvenido a TotalTeca 2026». Después
   de la visita sale el aviso de conservar los originales (como antes).
2. El recuadro de cada paso está SIEMPRE en el centro y no se mueve; la zona explicada se ve con halo naranja y una
   flecha curva naranja que sale del recuadro hacia ella.
3. Pasos 2 y 3 (en dos tiempos): primero el recuadro; con «Siguiente» desaparece y se ven las cuatro tarjetas de
   Inicio (paso 2) o «Unidades conectadas» (paso 3) resaltadas, con un mensaje naranja corto y los botones «Volver a
   leer» (vuelve al recuadro) y «Siguiente».
4. «Siguiente» en el paso 3: se abre «Catálogo de ejemplo» (Fotos y vídeos 2024 elegida). Pasos 4 a 10: barra de
   módulos, árbol, lista y ficha (el 6, en el centro sobre la lista), «Añadir unidad», «Buscar», «Guardar» y el «?».
5. Ventana pequeña (sin maximizar, unos 800×600): todos los recuadros se ven un poco más pequeños, todos igual, sin
   barra de desplazamiento y sin tapar el botón que señalan.
6. «Anterior» y las flechas ← → del teclado; Intro = «Siguiente». Volviendo a Inicio, el ejemplo se cierra. Los clics
   en la ventana no hacen nada mientras dura.
7. Esc en cualquier paso cierra la visita (y el ejemplo, sin preguntar).
8. «Terminar»: el ejemplo se cierra sin preguntar si guardar y no aparece en «Catálogos recientes». Cierra y abre
   el programa: la visita ya no sale sola y el ejemplo no se abre.
9. Con un catálogo tuyo abierto: Inicio → «Ver el tutorial» (abajo, junto a «Creado por KnX & Claude (Anthropic).»).
   Sigue sobre tu catálogo, no abre el ejemplo; al terminar vuelves a él sin cambios sin guardar.
10. F1 → «Ver el tutorial» (arriba a la derecha de la ayuda): se cierra la ayuda y empieza la visita.
11. Ayuda → «Bienvenida» → apartado «El tutorial (visita guiada)» con su captura; lo mismo en el manual PDF.
12. En la carpeta de la portable hay un «Léeme.txt» que se abre bien con el Bloc de notas (acentos y ñ correctos).
13. «Creado por KnX & Claude (Anthropic)» en Inicio, en la cabecera de la Ayuda, en la portada del manual PDF y en
    el Léeme.txt; en el .exe: botón derecho → Propiedades → Detalles → Copyright.

Resultado (12/12/2026, n237): todo bien según el usuario. El punto 9 (tutorial con un catálogo propio abierto) no se probó a mano; lo cubre app/test/tutorial_test.dart.

## Instalador de Windows (12/12/2026): qué probar

Descarga de la compilación nueva (pestaña «Actions») el artefacto «TotalTeca-…-nNNN-Windows-x64-instalador» (la compilación más reciente, n239 o posterior) y
descomprímelo: dentro está el instalador (.exe). Si Windows dice «Windows protegió su PC»: «Más información» →
«Ejecutar de todas formas» (sale porque no lleva firma digital).

**A. Instalar solo para ti**
1. Abre el instalador. Primera ventana: «¿Para quién instalar TotalTeca?», con «Solo para mí (sin administrador,
   recomendado)» y «Para todos los usuarios (necesita administrador)». Elige «Solo para mí»: no pide permisos.
2. Carpeta propuesta: …\AppData\Local\Programs\TotalTeca 2026. Pulsa «Examinar…» y comprueba que puedes elegir otra
   carpeta u otra unidad (por ejemplo D:\Pruebas\TotalTeca 2026). Usa la que quieras.
3. Cuatro casillas marcadas: menú Inicio, escritorio, «Abrir los catálogos de TotalTeca (.tteca) con doble clic» y
   «Abrir las colecciones de catálogos (.ttcol) con doble clic».
   Déjalas marcadas, «Instalar» y «Finalizar» con «Abrir TotalTeca 2026» marcada: el programa se abre maximizado.
4. Como no hay ajustes, sale la visita guiada (es el primer arranque de la versión instalada). Cierra con Esc.
5. Menú Inicio → carpeta «TotalTeca 2026» con: TotalTeca 2026, Manual de TotalTeca 2026, Léeme y Desinstalar
   TotalTeca 2026. Abre el manual y el Léeme. Icono «TotalTeca 2026» en el escritorio con el icono del programa.
6. En la carpeta instalada NO hay «portable.txt». Inicio → menú del tema: los ajustes van a %APPDATA%\TotalTeca
   (escribe %APPDATA%\TotalTeca en la barra del Explorador: está la carpeta con los ajustes). Guarda un catálogo con
   cambios: la copia de seguridad va a Documentos\TotalTeca\Copias de seguridad.

**B. Doble clic en un .tteca**
7. Con TotalTeca cerrado: doble clic en uno de tus .tteca → se abre TotalTeca con ese catálogo. Los .tteca se ven con
   el icono de TotalTeca y el tipo «Catálogo de TotalTeca». Los .cba siguen como estaban.
8. Con TotalTeca abierto (y otro catálogo ya abierto): doble clic en otro .tteca → NO se abre otra ventana: la que hay
   pasa al frente y pregunta como al usar «Abrir» (abrirlo junto a los abiertos…). Prueba también con la ventana
   minimizada: se restaura.
9. Con TotalTeca abierto, doble clic en el icono del escritorio: solo trae al frente la ventana que ya está.
10. La portable y la instalada pueden estar abiertas a la vez (son carpetas distintas).
10b. Colecciones: con TotalTeca cerrado, doble clic en un .ttcol (icono de TotalTeca, tipo «Colección de catálogos de
    TotalTeca») → se abren todos sus catálogos. Con TotalTeca abierto → se abren en la misma ventana, sin otra.

**C. Actualizar**
11. Con TotalTeca abierto, vuelve a abrir el mismo instalador: sale «TotalTeca está abierto. Ciérralo (guarda antes
    los catálogos que tengas sin guardar)…». Pulsa Cancelar: no cambia nada y tu TotalTeca sigue abierto.
12. Ciérralo y abre otra vez el instalador: ya NO pregunta para quién ni la carpeta (usa las de antes); al terminar,
    tus ajustes, recientes y catálogos abiertos siguen igual y no sale la visita.

**D. Desinstalar**
13. Configuración → Aplicaciones → Aplicaciones instaladas → «TotalTeca 2026» (con su icono, editor KnX) → ⋯ →
    Desinstalar. Si está abierto, pide cerrarlo.
14. Al terminar pregunta si borrar también los ajustes y las copias de seguridad, con la ruta de cada una; el botón
    marcado es «No». Pulsa «No»: %APPDATA%\TotalTeca y Documentos\TotalTeca\Copias de seguridad siguen ahí.
15. Desaparecen la carpeta del programa, el menú Inicio y el icono del escritorio; los .tteca ya no se abren con
    TotalTeca (ni los .ttcol), pero TODOS tus catálogos siguen donde estaban.
16. Instala otra vez y desinstala respondiendo «Sí»: se borran esas dos carpetas (y Documentos\TotalTeca si se queda
    vacía). Tus .tteca, intactos.

**E. Para todos los usuarios**
17. Instala eligiendo «Para todos los usuarios»: Windows pide permiso de administrador; carpeta propuesta
    C:\Program Files\TotalTeca 2026 (se puede cambiar). Comprueba 3, 5, 7 y 8 y desinstala.

Resultados del instalador n238/n239 (13/12/2026): todo BIEN salvo dos puntos.
- Punto 5: Windows 10/11 no muestra en el menú Inicio el acceso «Desinstalar TotalTeca 2026» (oculta los accesos a
  desinstaladores). Arreglo: se quita ese acceso; se desinstala con botón derecho → Desinstalar o desde Configuración.
- Punto 8: con «Documentos» movido a otra unidad (D:), las copias de seguridad iban a C:\Users\…\Documents. Arreglo:
  el programa pregunta a Windows dónde está Documentos (util/documentos.dart) y el desinstalador usa {userdocs}.
- Punto 4: tras la visita sale también el aviso «Conserva tus catálogos originales»: es lo previsto (como en la n237).

### Qué volver a probar con el instalador siguiente (n240 o posterior)
1. Desinstala lo que tengas instalado (Configuración → Aplicaciones), respondiendo «Sí» a borrar ajustes y copias.
2. Instala «Solo para mí». En la casilla del menú Inicio pone «(con el manual y el Léeme)». En el menú Inicio, carpeta
   «TotalTeca 2026» con tres accesos: TotalTeca 2026, Manual de TotalTeca 2026 y Léeme.
3. Botón derecho sobre «TotalTeca 2026» en el menú Inicio → «Desinstalar»: lleva a Aplicaciones instaladas (no hace
   falta desinstalar ahora).
4. Abre un catálogo, cambia algo y guarda: la copia de seguridad va a D:\…\Documentos\TotalTeca\Copias de seguridad
   (tu carpeta Documentos de verdad), no a C:\Users\Usuario\Documents.
5. Desinstala con «Sí»: la pregunta muestra la ruta real de las copias (la de D:) y se borra esa carpeta.

Resultado (13/12/2026, n240): los 5 puntos BIEN (menú Inicio con tres accesos, botón derecho → Desinstalar, copias en
D:\Documents\TotalTeca\Copias de seguridad y el desinstalador muestra y borra esa ruta). Pruebas del instalador CERRADAS:
se publica la 1.0.

Portable 1.0 publicada (13/12/2026): primer arranque con la visita guiada y doble clic otra vez en su TotalTeca.exe →
solo pasa al frente la ventana abierta. BIEN según el usuario. La 1.0 queda comprobada.

## Versión 1.1, parte 1: Consulta rápida y discos de MusicBrainz (13/12/2026): qué probar

Ten a mano: un catálogo tuyo .tteca, un .cba de CD Bank, un pendrive y, si puedes, un CD de audio. Nada de lo que
hagas en la sesión rápida cambia tus catálogos.

**A. Inicio y botones**
1. Abre TotalTeca. En Inicio hay **cinco tarjetas** en una fila: las cuatro de siempre y, a la derecha, **Consulta
   rápida** (rayo ámbar), algo más estrecha. Lo de debajo («Catálogos recientes», «Unidades conectadas») debe estar
   **en el mismo sitio que en la 1.0**. Haz la ventana pequeña: las tarjetas pasan a dos filas y la rápida ocupa el
   alto de las dos; ningún texto queda cortado.
2. En la barra de herramientas, junto a «Importar CD Bank», hay un botón con el **rayo** (pasa el ratón: «Consulta
   rápida sin guardar nada…»). Maximizada, la barra sigue en **una sola línea**.

**B. Consultar catálogos**
3. Pulsa **Consulta rápida** → **Consultar catálogos…**, elige con Ctrl+clic tu .tteca y tu .cba → **Consultar**.
   Sale la barra de progreso.
4. En el árbol sale primero **Sesión rápida** (rayo, cursiva) con un grupo por catálogo, cada uno con sus grupos y
   unidades. Arriba, la **franja ámbar** con «Consultar más…», «Pasar a un catálogo…» y «Cerrar la sesión rápida».
   La barra de estado dice «Sesión rápida (no se guarda)».
5. **Guardar**, **Guardar como** y **Copia con fecha** están en gris. Pulsa **Ctrl+S**: aviso de que no se guarda,
   con el botón «Pasar a un catálogo…».
6. Con la sesión rápida activa, prueba **Buscar** (busca algo), **Duplicados**, **Estadísticas** e **Informes**
   (un informe en Excel o Word): todo funciona como en un catálogo normal.
7. Vuelve a consultar el mismo .tteca: sale otra vez como «Nombre (2)». Comprueba en el Explorador que tus archivos
   .tteca y .cba **no han cambiado de fecha**.

**C. Leer unidades, carpetas y discos al momento**
8. Conecta el pendrive. **Consulta rápida** → **Leer unidades o carpetas…**: lista con las unidades conectadas;
   marca el pendrive y, con **Añadir carpetas…**, una carpeta del ordenador. Pulsa **Leer 2**. Quedan en la sesión
   rápida, cada una en su grupo («Pendrives y tarjetas», etc.). Saca un informe de ellas.
9. Si tienes un CD de audio: mételo, **Consulta rápida** → **Leer discos del lector…** (sale ya marcado) → **Leer**.
   Si está en MusicBrainz, salen artista, álbum y pistas con nombre y **nota musical**.

**D. Buscar un disco en MusicBrainz (sin el lector)**
10. **Consulta rápida** → **Buscar un disco en MusicBrainz…**. En «Artista y álbum» escribe un disco que conozcas →
    **Buscar**. Sale la lista de ediciones (año, país, formato, pistas). Elige una → **Siguiente**: datos del disco y
    pistas con duración. Pulsa **Añadir**: entra en la sesión rápida, en el grupo «Música».
11. Repite con **Código de barras** (el número de detrás de un CD tuyo).
12. Prueba una edición de **dos discos** (por ejemplo, un recopilatorio doble): en el segundo paso salen los dos
    marcados; se añaden como «Nombre (CD 1)» y «Nombre (CD 2)».
13. En un **catálogo tuyo** (no en la sesión rápida): botón derecho sobre el nombre del catálogo → **Añadir disco
    desde MusicBrainz…**, y sobre un grupo → **Añadir disco desde MusicBrainz a este grupo…**. Añade uno y pulsa
    **Ctrl+Z**: desaparece de una vez. (No guardes si no quieres conservarlo.)

**E. Pasar a un catálogo y cerrar**
14. En la sesión rápida, pulsa **Seleccionar**, marca una unidad y pulsa **Pasar a un catálogo…**. En «Catálogo» no
    sale «Este catálogo»; elige **Catálogo nuevo…** (por ejemplo «Prueba rápida» en el Escritorio) y un grupo →
    **Pasar**. Ábrelo: tiene solo esa unidad. Sin marcar nada, se pasa todo.
15. Botón derecho sobre **Sesión rápida** en el árbol: menú propio (Consultar más…, Buscar un disco en MusicBrainz…,
    Nuevo grupo, Pasar a un catálogo…, Cerrar la sesión rápida). No deja cambiarle el nombre.
16. Pulsa **Cerrar la sesión rápida**: pregunta con **Cancelar / Pasar a un catálogo… / Cerrar sin guardar**.
    Cancelar la deja como estaba; **Cerrar sin guardar** la quita del árbol.
17. Abre otra sesión rápida con algo dentro y **cierra el programa**: pregunta lo mismo por ella. Al volver a abrir
    TotalTeca **no aparece**: ni en el árbol, ni en «Abiertos», ni en «Catálogos recientes», ni en el historial de
    Buscar lo que buscaste en ella. En `%TEMP%\TotalTeca` no queda ningún «rapida-…».

**F. Ayuda**
18. Pulsa **F1** con la sesión rápida activa: abre el tema nuevo **Consulta rápida**, con una captura y los pasos.
    Busca «MusicBrainz» en la ayuda: sale «Añadir un CD desde MusicBrainz», paso a paso. El manual PDF tiene el tema
    nuevo y su marcador.

**Pendiente de portables anteriores**
19. Abre el catálogo donde renombraste pistas de CD de audio con MusicBrainz («01 - Título»): las pistas llevan la
    **nota musical**, no el icono de documento.

### Resultados de la n245 (13/12/2026, puntos 1-8) y arreglos

- 1, 3, 5, 6 y 8: BIEN. 2: aclarado (es el rayo de la barra de herramientas, no la tarjeta de Inicio).
- 4: los catálogos consultados salían como grupos dentro de «Sesión rápida». Ahora cada .tteca o .cba consultado se
  abre aparte, como un catálogo más (rayo, cursiva, «consulta»); «Sesión rápida» queda para lo leído al momento.
  Una consulta se cierra sin preguntar (el archivo no cambia). Decidido por el usuario.
- 4 (captura): el aviso de abajo tapaba botones y no se iba (los avisos con botón se quedan fijos en esta versión de
  Flutter). Los de la sesión rápida y las consultas van a la derecha de la franja ámbar y se van solos; el de
  préstamos vencidos se va a los 10 s.
- 7: nombres largos en el árbol: hecho con columnas en el árbol (Nombre, Tamaño, Unidades y, a elegir, Fecha y Tipo
  de soporte), que se estrechan y ensanchan arrastrando, se ajustan con doble clic y, si no caben, dejan una barra
  para desplazarse a los lados (decidido por el usuario).
- 9-19: pendientes de probar.

## Portable con las columnas del árbol (13/12/2026): qué probar

Primero lo que se ha cambiado tras la n245; luego lo que quedaba de la lista anterior (puntos 9-19).

**G. Lo cambiado tras tus pruebas**
1. **Rayo de la barra de herramientas** (antes punto 2): en la barra de iconos de arriba (Nuevo, Abrir…), junto a
   «Importar CD Bank», hay un botón con un **rayo**. Pasa el ratón: dice «Consulta rápida sin guardar nada…». Con la
   ventana maximizada, toda la barra sigue en **una sola línea**.
2. **Catálogos consultados** (antes punto 4): **Consulta rápida** → **Consultar catálogos…**, elige un .tteca tuyo y
   un .cba → **Consultar**. Cada uno sale en el árbol **como un catálogo aparte** (rayo, nombre en cursiva y, al lado
   en pequeño, «consulta»), con sus grupos, unidades e iconos de siempre. La franja ámbar dice «Consulta: no se guarda
   y el archivo original no cambia». El aviso sale **a la derecha de la franja ámbar** (no abajo tapando botones) y
   se va solo a los pocos segundos.
3. Consulta otra vez el mismo .tteca: sale un segundo catálogo con «(2)» detrás del nombre, para no confundirlos.
4. Botón derecho sobre un catálogo consultado → **Cerrar la consulta**: se quita **sin preguntar** (el archivo no
   ha cambiado). Comprueba en el Explorador que tus .tteca y .cba **conservan su fecha**.
5. **Columnas del árbol** (antes punto 7): encima del árbol salen los títulos **Nombre**, **Tamaño** y **Unidades**.
   - Pasa el ratón por la raya de la derecha de un título (cursor ↔), pulsa y arrastra: la columna se ensancha o se
     estrecha.
   - Doble clic en esa raya: la columna toma el ancho justo de lo más largo que tiene (en «Nombre», el nombre más
     largo, con su sangría).
   - Si las columnas ya no caben, sale **abajo del árbol una barra** para desplazarte a los lados; la barra vertical
     sigue a la vista a la derecha.
   - Clic en el título **Nombre**: ordena por nombre; en **Tamaño**: por tamaño (sale la flecha ▾ en el elegido).
   - Botón derecho en los títulos: casillas para elegir columnas (**Tamaño**, **Unidades**, **Fecha**, **Tipo de
     soporte**; el menú no se cierra al marcar), **Ajustar las columnas a lo escrito**, **Anchos iniciales** y
     **Restablecer columnas**.
   - Cierra y vuelve a abrir TotalTeca: las columnas y anchos elegidos se mantienen.
   - Con el candado abierto, arrastrar grupos y unidades sigue funcionando igual.
   - «sin guardar» sale en pequeño junto al nombre del catálogo cuando tiene cambios.

**H. Lo que faltaba de la lista anterior** (mismos pasos que los puntos 9-19 de arriba)
6. (antes 9) CD de audio en el lector: **Consulta rápida** → **Leer discos del lector…** → **Leer**. Si está en
   MusicBrainz, salen artista, álbum y pistas con nombre y nota musical.
7. (antes 10) **Consulta rápida** → **Buscar un disco en MusicBrainz…** → «Artista y álbum» → **Buscar** → elige
   edición → **Siguiente** → **Añadir**: entra en la sesión rápida, grupo «Música».
8. (antes 11) Lo mismo con **Código de barras** (el número de detrás de un CD tuyo).
9. (antes 12) Una edición de **dos discos**: se añaden como «Nombre (CD 1)» y «Nombre (CD 2)».
10. (antes 13) En un catálogo tuyo: botón derecho sobre el catálogo → **Añadir disco desde MusicBrainz…**, y sobre un
    grupo → **…a este grupo…**. Añade uno y pulsa **Ctrl+Z**: desaparece de una vez.
11. (antes 14) En la sesión rápida o en una consulta: **Seleccionar**, marca una unidad → **Pasar a un catálogo…** →
    **Catálogo nuevo…** («Prueba rápida» en el Escritorio) y un grupo → **Pasar**. Ábrelo: solo tiene esa unidad.
12. (antes 15) Botón derecho sobre **Sesión rápida**: menú propio; no deja cambiarle el nombre.
13. (antes 16) **Cerrar la sesión rápida**: pregunta **Cancelar / Pasar a un catálogo… / Cerrar sin guardar**.
14. (antes 17) Con una sesión rápida con algo dentro, **cierra el programa**: pregunta por ella; al volver a abrir no
    aparece en ningún sitio y en `%TEMP%\TotalTeca` no queda ningún «rapida-…».
15. (antes 18) **F1** con la sesión rápida activa: tema **Consulta rápida**. Busca «MusicBrainz» y «columnas» en la
    ayuda. El manual PDF tiene los temas nuevos.
16. (antes 19) El catálogo con pistas de CD de audio renombradas con MusicBrainz: las pistas llevan la **nota
    musical**.


### Resultados de la n248 (14/12/2026, punto G) y arreglos

- 1-4 (rayo, consultas como catálogos, «(2)», cerrar la consulta, fechas de los archivos): BIEN.
- 5, arrastrar la raya de una columna «no es rápido»: la columna no seguía al ratón (se perdían unos 40 de cada 100
  píxeles). Ahora sigue al ratón exactamente, en todas las listas con columnas (árbol, lista, Buscar, Informes).
- 5, doble clic en la raya de «Nombre» no ajustaba: un temblor de 1-2 píxeles del ratón contaba como arrastre y se
  perdía el doble clic. Arreglado en todas las listas con columnas (`BordeColumna`, pantallas/borde_columna.dart).
- 5, clic en el título no ordenaba: en las pruebas sí ordena (comprobado con el ratón); ahora el título de la columna
  por la que está ordenado sale en color, además de la flecha. Volver a probar.
- 5, anchos no se mantenían: se guardan y se recuperan (prueba nueva). Las columnas que no se han tocado se ajustan
  solas a lo que hay en cada catálogo; las que se ensanchan o estrechan a mano se recuerdan.
- 5, arrastrar en el árbol: decidido por el usuario (14/12/2026): arrastrar sin más solo cambia el orden (borde de
  otra fila del mismo nivel; el orden pasa solo a «Manual»); con Mayús pulsada al soltar, mueve o copia a otro grupo o
  catálogo, preguntando como antes. Hecho.


### Resultados de la n250 (14/12/2026, punto H) y arreglos

- 6, aviso al meter un CD: ahora también tiene **Consulta rápida…** (lee ese disco en la sesión rápida sin añadirlo a
  ningún catálogo), con o sin catálogo abierto.
- 6, al leer un CD en la sesión rápida: tras elegir la edición salen primero los **datos de MusicBrainz** (carátula,
  datos y pistas) sin añadir nada, con **Añadir a la sesión rápida**, **No añadirlo** y **Otra edición**. Al añadir a
  un catálogo de verdad, botón **Ver los datos del disco…**.
- 7, grupo al añadir desde MusicBrainz: **Sin grupo**, **Música**, tus grupos y **Grupo nuevo…** con su nombre.
- 9, orden por nombre: en todas partes (árbol, listas, Buscar, Duplicados, Préstamos, informes…) los números van por su
  valor: 2 antes que 10, y 1 = 01 = 001.
- 13, cerrar una **consulta** (catálogo consultado, también con el rayo) no pregunta: no tiene nada tuyo que perder.
  La que pregunta es la **Sesión rápida** (la fila «Sesión rápida», donde se leen unidades o discos o se añaden de
  MusicBrainz) cuando tiene algo dentro. Comprobado con una prueba nueva (test/salir_con_rapida_test.dart).
- 14, carpeta temporal: al cerrar con la X, Windows no deja tiempo a borrar las copias de trabajo; ahora, al arrancar,
  se borran las que quedaron atrás (las que estén en uso por otro TotalTeca abierto no se tocan).
- 16, nombre de los discos de MusicBrainz: siempre «Artista - Álbum - Año» con la primera letra de cada palabra en
  mayúscula (« (CD 2)» detrás si hay varios discos).
- MusicBrainz responde a menudo «503» (ocupado): ahora se reintenta solo tres veces (2, 4 y 8 segundos) antes de avisar.

## Portable con los arreglos de la n250 (14/12/2026): qué probar

Descomprímela al lado de la anterior, como siempre (hereda tus ajustes).

**I. Repaso del punto G (columnas del árbol)**

1. Arrastra la raya entre dos títulos de columna del árbol: la columna sigue al ratón al momento.
2. Doble clic en la raya de la derecha de **Nombre**: se ajusta al nombre más largo. Igual en la lista de la derecha,
   en Buscar y en Informes.
3. Un clic en el título **Tamaño**: el árbol se ordena por tamaño y ese título sale en color con la flecha ▾. Clic en
   **Nombre**: vuelve al orden por nombre.
4. Ensancha **Tamaño**, cierra TotalTeca y vuelve a abrirlo: mantiene ese ancho.
5. Abre el candado y arrastra una unidad al borde de otra del mismo grupo: solo cambia de sitio (sin preguntar) y el
   orden pasa a «Manual». Arrastra otra vez con **Mayús** pulsada al soltar sobre otro grupo: pregunta si moverla.

**J. Arreglos del punto H**

6. Sin catálogo abierto, mete un CD de audio: en el aviso de arriba está **Consulta rápida…**. Púlsalo: se abre
   «Leer discos del lector» con ese disco marcado. Pulsa **Leer**.
7. Elige tu edición: sale la ventana con la carátula, los datos y las pistas, y dice «todavía no se ha añadido nada».
   Prueba **Otra edición** (vuelve a la lista), luego **No añadirlo** (no se añade nada) y repite con **Añadir a la
   sesión rápida** (se añade).
8. El disco añadido se llama «Artista - Álbum - Año», con la primera letra de cada palabra en mayúscula.
9. En Inicio, pulsa la tarjeta **Consulta rápida** y elige **Buscar un disco en MusicBrainz…** (con la sesión rápida ya
   abierta, también con el botón derecho en la fila **Sesión rápida** del árbol). Busca por artista y álbum. En el segundo paso, el nombre propuesto es «Artista - Álbum - Año» y en
   **Grupo** están **Sin grupo**, **Música**, tus grupos y, al final, **Grupo nuevo…**. Elige **Grupo nuevo…**,
   escribe «Bandas sonoras» y pulsa **Añadir**: se crea ese grupo con el disco dentro.
10. Con un catálogo tuyo abierto, mete el CD y pulsa **Añadir al catálogo…**: debajo de la casilla de MusicBrainz está
    **Ver los datos del disco…**; púlsalo y ciérralo. El nombre propuesto es «Artista - Álbum - Año».
11. Orden natural: crea en un catálogo de prueba grupos «Prueba 1», «Prueba 2», «Prueba 10» y «Prueba 01»: en el árbol
    salen 01, 1, 2, 10 (no 1, 10, 2). Mira también la lista de la derecha, Buscar y un informe «Lista de unidades».
12. Sesión rápida con algo dentro (lee un pendrive con **Leer unidades o carpetas…**, que sale en la fila **Sesión
    rápida**) y cierra el programa con la X: pregunta. Con solo una **consulta** de un .tteca no pregunta (a propósito).
13. Cierra TotalTeca, mira `%TEMP%\TotalTeca`, abre TotalTeca otra vez y vuelve a mirar: las copias que quedaban de
    otras veces ya no están (solo las del catálogo que tengas abierto).
14. Si MusicBrainz está muy ocupado, ahora tarda unos segundos más antes de avisar (reintenta solo).

**K. Exportar los datos de un disco (pedido el 14/12/2026)**

15. En la ventana de datos del disco (punto 7) pulsa **Exportar → Exportar todo (Word, Excel, texto…)…**, elige
    **Word** con **Con la carátula** marcada y crea el informe: lleva la carátula, los datos y las pistas.
16. Repite con **Excel** y con **Texto**: los mismos datos (sin carátula, que solo va en Word, Writer, RTF y web).
17. **Exportar → Copiar todo** y pégalo en el Bloc de notas y en Excel: cada dato en su línea y su valor separado
    (en Excel, en otra celda).
18. Selecciona con el ratón unas cuantas pistas, pulsa **Ctrl+C** y pégalas: cada pista en su línea, con número,
    título y duración separados. Luego **Exportar → Guardar lo seleccionado como texto (.txt)…** y ábrelo.
19. Lo mismo en el segundo paso de **Buscar un disco en MusicBrainz** (con una edición de dos discos, salen las
    pistas de los discos marcados, cada uno con su título).

**L. Menús de las unidades y datos de discos (pedido el 14/12/2026)**

20. Mete un CD de audio. En el panel **Unidades conectadas** (en Inicio y bajo el árbol) haz clic con el botón derecho en el lector: salen
    **Datos del disco en MusicBrainz…** y **Consulta rápida: leerla sin añadirla…**. Prueba la primera: elige
    edición y sale la ventana con carátula, datos, pistas y **Exportar**; con **Leerlo en la sesión rápida** se lee.
21. Con un disco que MusicBrainz no tenga (o sin conexión), la misma opción ofrece **Buscar a mano…**.
22. En el aviso de arriba del CD: botón **Datos en MusicBrainz…**, y con el **botón derecho** sobre el aviso, el mismo
    menú del panel.
23. Con un catálogo abierto donde ya esté esa unidad, el menú del panel lleva además **Crear informe de esta
    unidad…** (va a Informes con ella elegida) y **Propiedades en el catálogo**.
24. En el árbol, botón derecho sobre un CD de audio ya catalogado: **Datos del disco en MusicBrainz…**. Con el CD
    fuera del lector usa los datos guardados al añadirlo; si se añadió sin MusicBrainz, explica qué hacer.
25. **Propiedades** de un CD de audio del catálogo: botón **Exportar** (Word con carátula, copiar todo, copiar o guardar
    lo seleccionado).

**M. Arreglo tras el punto 9 (15/12/2026)**

27. En el segundo paso de **Buscar un disco en MusicBrainz…**, pasa el ratón por la lista: la barra de desplazamiento
    sale a la derecha, en su propio hueco, y ya no tapa la flecha de **Grupo** ni las duraciones de las pistas.
    Lo mismo en la lista de ediciones del primer paso.

**Pendiente de antes (si no lo probaste)**

26. **F1** con la sesión rápida activa: tema **Consulta rápida**. Busca «MusicBrainz» en la ayuda: sale «Añadir un CD
    desde MusicBrainz». (En el punto 15 de la n250 no hacía falta nada más que comprobar eso.)

## Resultados de la n253/n256 (15/12/2026) y arreglos para la próxima portable

Bien: 1, 3 (salvo el sentido), 4, 6-10, 13-17, 20, 22, 25 y 26. El usuario pide no compilar portables hasta tener sus
resultados completos de cada tanda (los cambios se suben con [skip ci]).

- 2: el doble clic en el borde de **Nombre** dejaba cortado el nombre del catálogo: «sin guardar» se quedaba con la
  mitad del sitio. Arreglado (prueba test/ajuste_nombre_raiz_test.dart).
- 3: otro clic en el mismo título del árbol ordena al revés (flecha ▴); ajuste `orden_arbol_inverso`.
- 5: al soltar (y con Ctrl+Z) tardaba unos 3 s en colocarse con el catálogo grande: cada cambio volvía a contar los
  millones de archivos. El núcleo guarda esos recuentos y solo los rehace si cambian archivos o carpetas (medido con
  2,6 millones: 3,6 s → 0,001 s).
- 13: la carpeta «Visita guiada» de %TEMP%\TotalTeca también se borra al arrancar. El archivo grande es la copia de
  trabajo del catálogo abierto (normal).
- Doble clic en la raya de una columna (16/12/2026, el usuario lo comprobó en la n256): se ajustaba solo a lo escrito en
  las filas y el título quedaba cortado, y en el árbol con barra a los lados la barra vertical tapaba la raya de la
  última columna. Ahora se ajusta a lo más largo entre el título y lo escrito, en todas las listas (prueba
  test/ajuste_columnas_raton_test.dart, con un ratón de verdad).
- 18: «Copiar lo seleccionado» y «Guardar lo seleccionado como texto» quitados de **Exportar** (al pulsar el botón se
  perdía la selección; para una parte basta Ctrl+C), como propuso el usuario.

**Qué probar en la próxima portable (además de lo pendiente: 5, 11, 12, 19, 21, 23 y 24)**

1. Doble clic en el borde derecho de **Nombre** del árbol con un catálogo «sin guardar»: el nombre del catálogo se
   ve entero.
2. Clic en **Tamaño**: mayor primero (▾). Otro clic: menor primero (▴). Igual con **Nombre** (Z-A) y **Fecha**.
   Cierra y abre: lo recuerda.
3. **Exportar** en los datos de un disco: solo **Exportar todo…** y **Copiar todo**. Para una parte: selecciónala y
   Ctrl+C.
4. Abre la visita guiada, ciérrala, cierra TotalTeca y vuelve a abrirlo: en %TEMP%\TotalTeca ya no está la carpeta
   «Visita guiada».
5. Con tu catálogo grande, abre el candado y arrastra una unidad al borde de otra: se coloca al momento al soltar.
   Pulsa Ctrl+Z: vuelve a su sitio al momento.
6. **Unidades conectadas** (en Inicio y bajo el árbol): un clic en una unidad solo la elige (se ve resaltada). Con el
   **botón derecho** se abre su menú; al cerrarlo sigue elegida. El doble clic sigue igual (verla o añadirla).
7. Doble clic en la raya de la derecha de un título de columna (árbol, lista de la derecha, Buscar, Duplicados,
   Préstamos, «Lo que elijas» de Informes): la columna toma el ancho de lo más largo entre su **título** y lo escrito
   en ella. Prueba con una columna corta como **Tamaño** o **Unidades**: el título se ve entero, sin «…».
8. Árbol con muchas columnas, de modo que salga la barra de abajo: desplázate del todo a la derecha y haz doble clic
   en la raya de la última columna: se ajusta (antes la tapaba la barra de desplazamiento vertical).

**Buscar en MusicBrainz el disco de una carpeta (nuevo, pedido en la n256)**

9. Abre un catálogo con una carpeta de MP3 llamada como «Artista - Álbum - Año». Botón derecho sobre ella en la lista
   de la derecha: sale **Buscar el disco en MusicBrainz…**. En una carpeta de documentos o fotos no sale.
10. Púlsalo: la ventana trae **Artista** y **Álbum** escritos con lo del nombre de la carpeta y ya ha buscado. Las
    ediciones del año de la carpeta salen primero.
11. Elige la tuya → **Siguiente**: carátula, datos y pistas, sin «Nombre de la unidad» ni «Grupo» (no añade nada).
12. Pulsa **Comparar con los archivos de la carpeta**: cada pista al lado de su archivo con ✔ ⚠ ✖ ＋ y el resumen
    arriba («15 de 17 pistas coinciden…»). Si la unidad se añadió sin «Archivos de audio y vídeo», avisa de que
    compara sin duraciones.
13. **Exportar → Exportar todo…** en Word: sale la tabla de la comparación con la carátula. **Cerrar** dos veces: el
    catálogo no ha cambiado (no pide guardar por esto).
14. Lo mismo desde el árbol (botón derecho sobre la carpeta) y desde los resultados de **Buscar**. Con un álbum doble en
    subcarpetas «CD1» y «CD2», marca los dos discos antes de comparar.

**Datos de películas en TMDb (nuevo)**

15. Botón derecho sobre un **archivo de vídeo** (MKV, MP4, AVI…) → **Buscar la película en TMDb…**: el título y el año
    salen del nombre, sin «1080p», «BluRay», «x264»… Elige la película → **Siguiente**: póster, datos, reparto,
    sinopsis en castellano y, abajo, el logotipo y la frase de TMDb.
16. **Exportar → Exportar todo…** en Word con el póster; **Guardar el póster…** guarda un JPG.
17. Un **DVD o Blu-ray de película** del catálogo: botón derecho → **Datos de la película en TMDb…** (en un CD de
    audio sale MusicBrainz y no TMDb). Pulsa **Guardar en el catálogo** → **Guardar**: la unidad pasa a llamarse
    «Título (Año)» y Propiedades → Notas lleva los datos. **Ctrl+Z** lo deshace.
18. Mete un DVD de película: en **Unidades conectadas**, botón derecho → **Datos de la película en TMDb…**; en el aviso
    de arriba, botón **Datos en TMDb…**.
19. **Consulta rápida → Buscar una película en TMDb…**: busca una película escribiendo el título.
20. Menú de opciones (el del tema) → **Clave de TMDb (películas)…**: dice que se usa la del programa. Escribe algo
    inventado y **Guardar**; busca una película: TMDb no la acepta y TotalTeca pide otra. Bórrala, deja el cuadro vacío
    y **Guardar**: vuelve a funcionar con la del programa.
21. Ayuda (F1) → «Añadir y actualizar unidades»: apartados nuevos «Buscar en MusicBrainz el disco de una carpeta de MP3»
    y «Datos de películas en TMDb». Abajo de la ventana de ayuda, la mención de MusicBrainz y TMDb.

## Arreglos de la n257 (en la siguiente portable)

1. Datos de un disco de MusicBrainz: selecciona unas pistas y pulsa **Ctrl+C**; pega en el Bloc de notas y en Word:
   cada pista en su línea y lo de cada fila separado por tabuladores. Igual en la ficha de una película de TMDb y en
   la comparación con una carpeta.
2. Temporales: abre tu catálogo de pruebas, cierra TotalTeca y vuelve a abrirlo varias veces seguidas. En
   %TEMP%\TotalTeca solo queda la copia del catálogo que está abierto (antes se juntaban las de la última hora).
3. Con el candado abierto, arrastra un grupo o una unidad por encima de otras filas: la raya azul sigue al ratón sin
   tirones, y al soltar se coloca enseguida.
4. **Unidades conectadas**: el doble clic en una unidad no hace nada (no empieza a leerla).
5. Doble clic en las rayas ↔ y ↕ que separan los paneles (árbol y lista, lista y ficha, Inicio): no cambia nada.
6. Comparar con la carpeta: los títulos «Duración» y «Diferencia» se ven enteros, en una línea.
7. Álbum doble en una carpeta con una carpeta por disco («CD1», «CD 2», «Álbum (CD2)», «Disco 1»…):
   - botón derecho en la carpeta del álbum → comparar: cada disco con los archivos de su carpeta;
   - botón derecho en la carpeta de un solo disco: artista y álbum salen de la carpeta de fuera y se marca solo ese disco.
8. TMDb con etiquetas raras: prueba con palabras pegadas («BLADERUNNER»), con «Disco 1» o «Edición especial» de más,
   con palabras de más o en otro orden. Salen primero las películas más parecidas. Los artículos, preposiciones y
   palabras parecidas («el», «de», «los», «the»…) no cuentan: «Los anillos» encuentra «El señor de los anillos».
9. TMDb en un DVD del catálogo: en los datos de la película ya no está **Guardar en el catálogo** (solo consulta: la
   unidad no cambia).
10. Archivo de vídeo con el año delante, «(2012) - Título.mkv» (o «[2012] Título», «2012 - Título»): botón derecho →
    **Buscar la película en TMDb…**: **Título** sale sin el año y **Año** con él, y la encuentra sin tocar nada.
    Igual con una carpeta de música «(1975) - Artista - Álbum» en MusicBrainz.

## Exportar a CD Bank y préstamos «Me lo prestan» (también en la n258)

Ten a mano la muestra que creaste en CD Bank («Muestra CD Bank.cba») y, antes de empezar, guarda tu base de CD Bank:
**File → Archives → Guardar a archivo** (por ejemplo «Copia CD Bank antes de exportar.cba»).

1. **Importar la muestra**: Inicio → **Importar de CD Bank** → «Muestra CD Bank.cba». En la ventana del resultado salen
   también nombres alternativos, personas y préstamos.
2. En el catálogo importado comprueba:
   - UNIDAD1 tiene ubicación «Estantería 1», código de barras, precio y código, y en sus notas las líneas
     «Ejemplares en CD Bank: Copia en caja azul» y «También en los grupos de CD Bank: Grupo A / Subgrupo A1»;
   - los dos archivos de música tienen su nombre alternativo;
   - en **Préstamos**: UNIDAD2 prestada a «Persona Prueba» (Tipo «Lo presté») y UNIDAD1 devuelta, con Tipo «Me lo
     prestaron».
3. Guarda ese catálogo (por ejemplo «Muestra»).
4. **Exportar**: Inicio → abajo, **Exportar a CD Bank…**. Marca «Muestra», deja **Cada uno junto a su catálogo** y
   pulsa **Exportar**. Sale «Muestra (CDBANK).cba» junto al catálogo y la lista de lo que no pasa a CD Bank.
5. **Lo más importante**: en CD Bank, **File → Archives → Open from archive** → «Muestra (CDBANK).cba». Dime si lo
   abre sin avisos y si se ven: los grupos y el subgrupo, las dos unidades con su contenido, el comentario, la
   ubicación, el ejemplar, el grupo extra, los dos nombres alternativos, la persona y los dos préstamos («a» y «de»).
   Si da algún error, mándame una captura.
6. Al terminar, vuelve a tu base de CD Bank con **Open from archive** y la copia del principio.
7. Exporta otra vez «Muestra»: pregunta antes de reemplazar «Muestra (CDBANK).cba» (el anterior va a la papelera).
8. **Varios a la vez**: marca dos catálogos y elige **En otra carpeta…**: sale un .cba por catálogo, cada uno con su
   nombre y «(CDBANK)». Prueba también **Elegir otro catálogo…** con uno que no esté abierto.
9. Vuelve a importar en TotalTeca «Muestra (CDBANK).cba» (como catálogo nuevo): debe quedar igual que en el punto 2.
10. **Me lo prestan**: botón derecho en una unidad → **Prestar…** → marca **Me lo prestan**: el campo pasa a «Quién me
    lo presta». En el árbol, el menú dice «Devolver (me la prestó …)». En Préstamos → **Cambiar plazo…** se puede
    marcar y desmarcar «Me lo prestaron (no lo presté yo)», y la columna **Tipo** cambia.
11. Abre un catálogo antiguo (de antes de esta versión) y guárdalo: se abre bien y sus préstamos salen como «Lo presté».

## Arreglos durante las pruebas de la n263 (en la siguiente portable)

1. **Precio**: Propiedades de UNIDAD1 (de la muestra) enseña **Precio: 12,50**, debajo de «Código de barras». En la
   lista de un grupo, botón derecho en los títulos → «Del catálogo»: columnas nuevas **Código** y **Precio**.
2. **Propiedades de un archivo o carpeta**: salen sus **Nombres alternativos** (uno por línea) y su **Comentario**, si
   los tiene. Muestra: «Bohemian Rhapsody - Queen.mp3» (UNIDAD2) → «Mi canción favorita».
3. **Exportar a CD Bank un CD de audio** (p. ej. el de Hevia): en CD Bank las pistas salen con la fecha en que se añadió
   el disco al catálogo, no con 01/01/1970.
4. **Ver cuáles…**: exporta a CD Bank el catálogo grande. En el resultado, bajo «No pasa a CD Bank», pulsa
   **Ver cuáles… (N nombres o textos cambian)**: sale la lista con Dónde, Qué es, En TotalTeca y En CD Bank. Prueba
   el filtro, ordenar por columnas y **Exportar** (Word y Excel).
5. **Temporales al salir**: abre tu catálogo grande, cierra TotalTeca con la X y vuelve a abrirlo varias veces
   seguidas (aunque sea en menos de 2 minutos). En %TEMP%\TotalTeca solo queda la copia del catálogo abierto ahora
   (un .db con sus .db-wal, .db-shm y .db.deshacer), no una por cada vez que lo abriste.
6. **Rapidez con el catálogo grande**: con el candado abierto, arrastra un grupo a otra posición: se coloca al
   instante (antes tardaba 1-2 s). Igual de rápido al cambiar un nombre (F2), poner una valoración o una etiqueta,
   mover una unidad de grupo o prestar.
7. **Buscar disco en MusicBrainz a mano con el año**: en Artista «(1975) - Queen» y en Álbum «A Night at the Opera»
   → Buscar: lo encuentra (el año pegado al artista o al álbum, delante o detrás, ya no estorba).
8. **Buscar el disco de una carpeta con el año** («(1975) - Queen - A Night at the Opera»): el texto de arriba dice
   «las ediciones de 1975, el año de la carpeta, van primero» y, con un solo archivo, «compara sus pistas con el
   archivo de audio» (antes «con los 1 archivo»).

## Filtro de archivos como en Windows (*.mp3) en Buscar, Duplicados, Estadísticas e Informes (puntos F1-F12 de la siguiente portable)

Pedido por el usuario el 18/12/2026. «*» = cualquier texto, «?» = una letra, «-» delante = excepto; sin distinguir
mayúsculas ni tildes; solo se aplica a los archivos (las carpetas no se filtran).

1. **Buscar, en la barra**: escribe `*.flac` → salen solo los archivos .flac (ninguna carpeta).
2. `queen *.flac` → los .flac con «queen» en el nombre. `*.mp3 *.flac` → los de las dos extensiones.
3. `*.mp?` → .mp3 y .mp4 juntos. `*.` → los archivos sin extensión.
4. Con texto y excepción: `queen -*.flac` → lo de «queen» sin los .flac (las carpetas siguen saliendo).
5. **Buscar, en el filtro «Extensiones o nombres»** (izquierda): `mp3`, `.mp3` y `*.mp3` dan lo mismo; prueba también
   `-*.tmp` y `"*canción*"`. Antes `*.mp3` escrito ahí no encontraba nada.
6. Marca la categoría **Música** y escribe `*.iso` en el filtro: salen la música **y** los .iso.
7. **Guardar búsqueda…** con un filtro así y recupérala: vuelve con el filtro.
8. **Duplicados**: en **Qué archivos** escribe `*.jpg *.png` → solo fotos repetidas. Luego `-*.tmp` → todo menos los
   .tmp. La X del campo lo vacía. **Crear informe…** sale con el mismo filtro.
9. **Estadísticas**: en **Qué archivos** escribe `*.mp3 *.flac` y pulsa **Calcular** (o Intro): arriba sale
   «Solo: *.mp3 *.flac» y las cifras son solo de esos archivos. Cambia lo escrito: sale el aviso de volver a calcular.
   **Crear informe…**: debajo del título dice «Solo: …».
10. **Informes → Lista de archivos**: en **Qué archivos** escribe `*.mkv *.mp4`: salen solo esos y las carpetas que
    tienen alguno (las demás no). Lo mismo con **Lo que elijas**. Vacío = todo, como antes.
11. **Rapidez con el catálogo grande**: `*.mp3` en Buscar, Duplicados con `*.jpg` y Estadísticas con `*.mp3` (aquí
    medido: 0,4 s, 0,6 s y 1,5 s con 2,6 millones de archivos).
12. Ayuda (F1) de Buscar, Duplicados, Estadísticas e Informes: explican el filtro con un ejemplo paso a paso.

## Pedidos durante las pruebas de la n264 (hechos el 18/12/2026; pruebas en el apartado siguiente)

1. **Propiedades sin desplazamiento** (unidad, carpeta, archivo): que todo se vea de un vistazo, sin barra; ajustar
   tamaños de los elementos y de las letras (filas más juntas, letra algo menor, notas más bajas…) para que quepa.
2. **Menús de botón derecho de un vistazo** (aceptado por el usuario el 18/12/2026, puntos 1-4): filas compactas como
   en Windows (unos 30-32 px, letra un punto menor, separadores más finos) en todos los menús; algo más anchos (que
   «Eliminar unidad del catálogo…» quepa en una línea); quitar lo repetido («Crear informe de esta unidad…» y «Crear
   informe de esto…»: dejar uno); si aun así no cabe, el menú se sigue desplazando.
3. **Doble clic en la raya de «Nombre» del árbol**: a veces no ajusta (grabación del usuario: varios intentos hasta que
   funciona). Ampliar la zona de la raya (todo el alto del título y más ancha) y tolerar más movimiento entre los dos
   clics; revisarlo en todas las listas.
4. **Ordenar al revés se invierte todo, como el Explorador de Windows** (decidido por el usuario el 18/12/2026,
   opción B): en orden normal, subgrupos y carpetas primero; al invertir el orden (segundo clic en el título), primero
   las unidades o archivos (Z → A) y al final los subgrupos o carpetas (Z → A). En las listas de grupos y de carpetas.
5. **Mover las ventanas arrastrándolas** (pedido por el usuario el 18/12/2026): Propiedades y las demás ventanas
   parecidas (diálogos) se pueden mover con el ratón, pulsando el botón izquierdo en su parte de arriba (título) y
   arrastrando, como en Windows y otros programas. Ampliado por el usuario el mismo día: desde **cualquier parte** de la
   ventana (no solo el título), salvo sobre texto que se puede seleccionar, que sigue seleccionándose para copiar.
6. **«Ver cuáles…» (lo que cambia al pasar a CD Bank)**: la lista no ocupa todo el alto de la ventana (queda un hueco
   grande debajo de los botones); que la tabla llene la ventana y se vean más filas.
7. **«Reparar nombres mal leídos»** (aceptado por el usuario el 18/12/2026, para la siguiente portable): nombres
   importados de CD Bank con tildes estropeadas (UTF-8 leído como Windows-1252: «SÃ©nÃ©gal», «â€“», tildes sueltas
   «eÌ�» de nombres con tilde descompuesta). Herramienta que los detecta y los arregla sin tener el disco conectado
   (vista previa antes de cambiar nada, con confirmación; deshacer). Ojo: la importación de .cba convierte los bytes
   0x81, 0x8D, 0x8F, 0x90 y 0x9D en «�» y se pierde el dato: guardarlos como U+0081… (como Windows) para poder
   repararlos, y en los ya importados reconstruir lo más probable (Ì + � = tilde aguda combinada, etc.).
8. **Pistas de CD de audio al exportar a CD Bank con «.cda»** (cambiado por el usuario el 18/12/2026; antes se decidió
   sin extensión): «01 - Tanzila.cda», para que en CD Bank el Tipo diga que son pistas de CD y no archivos de música.
   En TotalTeca no cambia nada (las pistas siguen sin extensión en el nombre).
9. **Buscar disco en MusicBrainz: decir qué está haciendo mientras espera** (aceptado por el usuario el 18/12/2026):
   la búsqueda a mano tardó unos 30 s solo con la barra moviéndose. Bajo la barra, un texto con lo que pasa
   («MusicBrainz está ocupado; reintento en 4 s…», «Probando sin el año…»), para que no parezca colgado.
10. **Buscar disco en MusicBrainz a mano: el año escrito ordena** (aceptado por el usuario el 18/12/2026): si el
    artista o el álbum llevan un año («(1975) - Queen»), las ediciones de ese año salen primero, como al buscar
    desde una carpeta.
11. **MusicBrainz: reintentar más tiempo antes de rendirse** (aceptado por el usuario el 18/12/2026): si contesta
    «ocupado» (503/429), seguir reintentando hasta unos 30 s en total (ahora 14 s), con cuenta atrás en la ventana y
    pudiendo cerrar. Si contesta antes, los datos salen en cuanto llegan (los 30 s son el tope, no una espera fija).

## Portable con los arreglos de la n264 y el filtro de archivos (18/12/2026): qué probar

Primero los 12 puntos del filtro (apartado «Filtro de archivos como en Windows», más arriba: F1-F12). Luego estos:

1. **Propiedades sin barra**: botón derecho en una unidad → **Propiedades** (o Alt+Intro). Todo se ve de un vistazo,
   sin barra de desplazamiento, con filas más juntas y letra algo menor (con muchos datos, en dos columnas). Repite con
   una carpeta, un archivo de música y un CD de audio con carátula.
2. **Menús compactos**: botón derecho en una unidad del árbol. Las filas son más bajas, el menú entero cabe en la
   pantalla (1536×800) sin desplazarse y «Eliminar unidad del catálogo…» va en una sola línea. Ya no sale «Crear
   informe de esta unidad…»: queda solo **Crear informe de esto…**. Mira también el menú de una carpeta y el de
   Unidades conectadas.
3. **Doble clic en las rayas de las columnas**: en el árbol, doble clic en la raya a la derecha de «Nombre», un poco a
   la izquierda o un poco a la derecha de la raya: ajusta a la primera, sin cambiar el orden. Pruébalo también en la
   lista de la derecha, en Buscar y en Informes.
4. **Ordenar al revés como el Explorador**: en la lista de un grupo, clic en el título «Nombre» dos veces. Al revés,
   primero salen las unidades (Z → A) y al final los subgrupos (Z → A). Dentro de una unidad, igual: primero los
   archivos y al final las carpetas. Otro clic lo deja como antes.
5. **Mover las ventanas**: abre Propiedades. Pulsa el botón izquierdo en el título y arrastra: la ventana se mueve.
   Prueba ahora desde un hueco (margen, zona de los botones) de otra ventana, por ejemplo **Mover a otro grupo…** o
   **Etiquetas**: también se mueve. Sobre los datos de Propiedades, arrastrar **selecciona el texto** (no mueve). Lleva
   la ventana contra un borde: se queda pegada, sin salir de la del programa. Un clic normal en los botones sigue
   funcionando.
6. **«Ver cuáles…» de Exportar a CD Bank**: Inicio → **Exportar a CD Bank…** → marca un catálogo → **Ver cuáles…**:
   la tabla llena la ventana hasta los botones, sin hueco debajo.
7. **Reparar nombres mal leídos**: importa de CD Bank un .cba con nombres con tildes estropeadas («SÃ©nÃ©gal»,
   «â€“»…; si tienes alguno así). Botón derecho en el nombre del catálogo (primera fila del árbol) → **Reparar nombres
   mal leídos…**. Sale la lista con **Dónde**, **Qué es**, **Ahora**, **Quedará** y **Seguro** («Probable» en rojo).
   Quita la marca de uno, pulsa **Reparar N nombres…** → **Reparar**. Comprueba en el árbol que quedan bien y que el
   desmarcado sigue igual. Pulsa **Deshacer** (o Ctrl+Z): vuelven todos como estaban. En un catálogo sin fallos dice
   «No hay nombres mal leídos».
8. **Pistas .cda al exportar a CD Bank**: exporta un catálogo con un CD de audio y ábrelo en CD Bank: las pistas se
   llaman «01 - … .cda» y el Tipo dice que son pistas de CD. En TotalTeca siguen sin extensión.
9. **MusicBrainz dice qué hace**: Inicio → **Consulta rápida** → **Buscar disco en MusicBrainz**. Si MusicBrainz está
   ocupado, bajo la barra sale «MusicBrainz está muy ocupado; reintento 1 de 4 en 2 s…» con la cuenta atrás (también
   abajo, en la barra de estado). Puedes cerrar la ventana si no quieres esperar.
10. **El año escrito ordena**: busca a mano con artista «(1975) - Queen» y álbum «A Night At The Opera»: las ediciones
    de 1975 salen las primeras.
11. **Reintentar más**: si MusicBrainz está ocupado, sigue probando hasta unos 30 s (2 + 4 + 8 + 16 s); si contesta
    antes, los datos salen en cuanto llegan.
12. **Ayuda (F1)**: «La ventana principal» → «Mover una ventana» y «Organizar el catálogo» → «Reparar nombres mal
    leídos» lo explican paso a paso. El manual PDF de la portable también.

## Pedidos durante las pruebas de la n265 (hechos el 18/12/2026, en la siguiente portable)

1. **Barra de desplazamiento siempre a la vista en la lista de Buscar** (y en las demás tablas: Reparar nombres,
   Préstamos, Comparar, Exportar a CD Bank): antes solo salía al pasar el ratón. Ahora está siempre a la derecha,
   también cuando las columnas no caben y hay barra a los lados abajo. Prueba: busca `*.flac`, arrastra la barra de
   la derecha con el ratón y muévete también con la barra de abajo.
2. **Ver todos los resultados, como CD Bank**: busca `*.mp3`. Si hay más de 1.000, abajo sale «Se muestran los 1.000
   primeros resultados.» y el botón **Ver todos**: púlsalo y salen todos (hasta 500.000). La próxima búsqueda ya sale
   entera (se recuerda; se cambia en **Mostrar como máximo**, a la izquierda, que ahora tiene 100.000 y «Todos»).
   Rapidez: las rutas se calculan una vez por carpeta (300.000 resultados: 9 s → 2 s en el núcleo) y la ventana no se
   queda parada mientras lee los resultados. Mide cuánto tarda con tu catálogo grande.

3. **Columnas como en las demás listas, en todas las tablas** (Duplicados, Buscar, Reparar nombres, Préstamos,
   Comparar, Exportar a CD Bank): arrastrar la raya entre títulos cambia el ancho; doble clic en ella lo ajusta a lo
   escrito; **botón derecho en los títulos** abre el menú «Columnas» (casillas para quitar o poner columnas; la
   primera siempre está), con «Ajustar las columnas a lo escrito», «Anchos iniciales» y «Mostrar todas las
   columnas». Se recuerda todo. En Duplicados, clic en Nombre, Copias, Tamaño o Se liberaría ordena por esa columna
   (como «Ordenar por»). Barras de desplazamiento siempre a la vista.
4. **Duplicados: «Todos» en Mostrar como máximo** (también 100.000).
5. **Duplicados: opciones de la izquierda sin barra y con botón «Buscar duplicados»**: las explicaciones de cada
   casilla, del tamaño mínimo y del filtro salen al pasar el ratón; «Dónde buscar» en una fila; el aviso «no borra
   nada» pasa al texto de abajo. A 1536×800 cabe todo sin desplazarse.
6. **Exportar a CD Bank: «Otro nombre…»** cuando el archivo ya existe: además de Reemplazar y Cancelar, abre
   «Guardar como» con un nombre libre propuesto («… (CDBANK) (2).cba»).
7. **Buscar con muchos resultados gasta mucha menos memoria**: los textos repetidos (unidad, carpeta, extensión) se
   guardan una vez. Medido con 500.000 resultados: de 1.150 MB a 317 MB y de 6,8 s a 4,7 s.
8. **Barra de módulos por grupos** (orden decidido por el usuario el 18/12/2026): Inicio y Catálogo · Buscar y
   Duplicados · Informes y, a la derecha junto a las opciones, Estadísticas y Préstamos. Aspecto elegido: «B mejorada»
   (fondo suave por grupo, resalte al pasar el ratón y rayita ámbar bajo el módulo activo). Comprueba también el
   tema oscuro y la ventana estrecha (los botones se estrechan y, si no caben, se desplazan).

9. **Doble clic en la raya de «Nombre» del árbol** (vídeo del usuario, puntos 3 y 4 de la n264): el nombre del
   catálogo, en negrita, ya cabe entero (faltaban unos píxeles del margen derecho y salía «…»). Prueba con un catálogo
   guardado y otro «sin guardar».
10. **Arrastrar la raya de una columna dentro de una ventana ya no mueve la ventana** (punto 7, Reparar nombres): vale
    para todas las tablas de las ventanas (Reparar nombres, Exportar a CD Bank, Comparar…) y también para los
    separadores ↔ ↕. El resto de la ventana se sigue moviendo desde cualquier hueco.
11. **Pistas «.cda» también en CD de audio añadidos antes del 12/12/2026** (n265: salían «01 - Tanzila» con Tipo
    «Archivo ""»): al poner MusicBrainz «01 - Título», esos CD perdían el tipo de pista. Ahora la exportación reconoce
    como pista todo archivo sin extensión, con duración, en la raíz de un CD de audio o mixto. Exporta otra vez el
    catálogo (Reemplazar) y ábrelo en CD Bank: «01 - Tanzila.cda», con el Tipo de pista de CD.

### Portable n266 (19/12/2026): qué probar
Todo lo de «Pedidos durante las pruebas de la n265» (puntos 1-11) y, además, lo que no se pudo probar en la n265:
- **Ver cuáles…**: cambia el nombre de una unidad de prueba a «Prueba ★», Inicio → Exportar a CD Bank…, marca ese
  catálogo → Exportar; en el resultado, pulsa «Ver cuáles…»: la tabla llena la ventana hasta los botones.
- **No hay nombres mal leídos**: en un catálogo ya reparado (o uno hecho con Nuevo), botón derecho en su nombre →
  Reparar nombres mal leídos…: sale el aviso.
- **Duplicados → Crear informe…** con *.jpg *.png en «Qué archivos»: el informe sale con el mismo filtro.
- **Rapidez frente a CD Bank**: *.mp3 en Buscar con «Ver todos» (o «Todos» en Mostrar como máximo).


## Pedidos durante las pruebas de la n266
1. **El aviso «N nombres reparados. Ctrl+Z lo deshace.» se va solo** a los 6 segundos, como los demás (con el botón
   «Deshacer» se quedaba fijo hasta pulsarlo).
2. **Buscar: «Ver todos» vale solo para esa búsqueda** y, mientras se ven todos, sale **Ver solo los 1.000 primeros**
   (o el número de «Mostrar como máximo») para volver. La búsqueda siguiente usa otra vez «Mostrar como máximo»; para
   ver siempre todos, elige «Todos» en esa lista de la izquierda.
3. **Duplicados: todas las columnas ordenan** con un clic en su título (también Tipo, Se liberaría, Unidad, Ubicación y
   Fecha); otro clic en la misma, al revés. Con Unidad, Ubicación o Fecha se ordenan las copias de cada grupo y los
   grupos por su primera copia. «Ordenar por» tiene también esas opciones.
4. **Reparar nombres de una sola vez**: había nombres leídos mal dos veces y cada «Reparar» solo quitaba una capa (por
   eso salían en tandas). Ahora se reparan del todo en una pasada; los textos buenos que se parecen («Ä»») no se tocan.
   Reparar muchos marcados es también más rápido.

### Portable n267 (19/12/2026): qué probar
Los puntos 1-4 de «Pedidos durante las pruebas de la n266»: aviso de reparar que se va solo, «Ver solo los N primeros»
en Buscar, Duplicados ordena por todas las columnas y «Reparar nombres» de una sola vez (p. ej. «DragÃƒÂ³n» → «Dragón»).

## Pedidos durante las pruebas de la n267
1. **Reparar nombres: sin segunda tanda.** Quedaban 132 nombres leídos mal dos veces que no dejaban «Ã»/«Â» tras la
   primera pasada: el «◁» (quedaba «â—□») y la «é» con la tilde aparte de los nombres de Mac (quedaba «Ì□»). Ahora se
   repite la reparación también cuando queda un control invisible o una secuencia de 3-4 letras raras.

### Portable n268 (19/12/2026): qué probar
Reparar nombres desde el catálogo sin reparar: la primera tanda los repara todos (también «◁» y la «é» de los nombres
de Mac) y, al abrirlo otra vez, sale «No hay nombres mal leídos» o casi nada.
Resultado (19/12/2026): bien. Salen 1.854, se reparan 1.854 y no queda segunda tanda (los 132 eran de esos 1.854, que
antes solo se reparaban a medias). Pruebas de la portable cerradas con la n268.

## Portable 1.1 con inglés (19/12/2026): qué probar
Primera portable de la versión 1.1.0, con todo el programa, la ayuda, el manual, el Léeme y el instalador en inglés
(inglés de Estados Unidos). Los catálogos son los mismos en los dos idiomas: se pueden abrir y guardar en cualquiera.

**A. Primer arranque y elegir el idioma**
1. Descomprime la portable en una carpeta **nueva, lejos de las portables anteriores** (por ejemplo, el escritorio): si
   está junto a otra carpeta TotalTeca*, hereda sus ajustes y no sale el primer arranque.
2. Abre TotalTeca.exe: sale la ventana **«Idioma · Language»** con «Castellano» marcado (el idioma de tu Windows).
3. Marca **English**: los textos de esa ventana pasan a inglés al momento. Pulsa **OK**: todo el programa sale en inglés
   y, después, la visita guiada en inglés con el «Sample catalog» (míralo entero o pulsa Skip).
4. Cierra y vuelve a abrir TotalTeca: sigue en inglés y ya no pregunta el idioma.
5. En Inicio (Home), pulsa **Language: English** → marca Castellano → Aceptar: todo vuelve a castellano sin cerrar el
   programa, también el árbol, los avisos de unidades y la barra de abajo. Vuelve a ponerlo en inglés.
6. El mismo cambio desde el **menú del tema** (paleta de colores, arriba a la derecha) → «Language: English…».
7. Con el programa en inglés, «Cancel» en esa ventana no cambia nada.

**B. Fechas, números y nombres de archivo**
8. En inglés, las fechas salen como **12/19/2026 3:20 PM** y los números con coma de miles y punto decimal
   (**1,234.5 MB**, **12.5%**); en castellano, como siempre (19/12/2026 15:20, 1.234,5 MB, 12,5 %).
9. Las carpetas que crea el programa siguen en castellano en los dos idiomas: «Copias de seguridad» y «ajustes».
10. Crea un informe en inglés (Reports → File list → Excel): el nombre propuesto y el contenido (títulos, columnas,
    «Total») salen en inglés. Repite con Word y HTML.

**C. Recorrido por el programa en inglés** (busca palabras en castellano que se hayan escapado; los nombres de tus
unidades, carpetas y archivos no se traducen, claro)
11. Home: tarjetas, Quick view, recientes, unidades conectadas y sus avisos (conecta un pendrive y mete un CD).
12. Catalog: barra de botones (pasa el ratón para ver la ayuda), árbol con columnas, «Sort», lista, ficha de abajo,
    botón derecho en un catálogo, un grupo, una unidad, una carpeta y un archivo, Properties (Alt+Enter).
13. Añadir una unidad (Add drive): todas las opciones de la ventana, la lectura y el resultado.
14. Search (con filtros, *.mp3, búsquedas guardadas e historial), Duplicates, Statistics (gráficos y apartados) y
    Loans (las tres pestañas, prestar y devolver).
15. Quick view: leer un disco, consultar un .cba, «Save to a catalog…» y cerrar la sesión rápida.
16. CD de audio con MusicBrainz y una carpeta de películas con TMDb (la ficha de TMDb sale en inglés).
17. Exportar a CD Bank… (Inicio): la ventana, el resultado y «What changes when exporting to CD Bank».
18. Mensajes de confirmación al eliminar algo, y Deshacer/Rehacer (los avisos de abajo, en inglés).
19. Ventana pequeña: reduce la ventana a unos 800×600 y repasa Home, Catalog y Statistics: nada fuera de pantalla.

**D. Ayuda, manual y Léeme**
20. F1 en varias pantallas: abre el tema en inglés de esa pantalla; el índice, el buscador («drive», «loan») y las
    capturas, en inglés.
21. En la carpeta de la portable están los dos manuales, **«Manual de TotalTeca 2026.pdf»** y **«TotalTeca 2026
    Manual.pdf»**, y los dos textos, **Léeme.txt** y **Readme.txt**: abre los de inglés y mira que se lean bien
    (marcadores del PDF, capturas en inglés).

**E. En castellano sigue todo igual**
22. Vuelve a castellano y repasa por encima Inicio, Catálogo, Buscar e Informes: nada ha cambiado respecto a la n268.
23. Un catálogo guardado en inglés se abre bien en castellano y al revés; los préstamos exportados a Excel en inglés se
    importan también con el programa en castellano.

**F. Instalador** (artefacto «…-Windows-x64-instalador»)
24. Instálalo como siempre: con tu Windows en castellano sale en castellano, con «Manual de TotalTeca 2026» y «Léeme» en
    el menú Inicio. Si tenías la 1.0 instalada, la actualiza en la misma carpeta y conserva los ajustes (también el idioma).
25. Instalador en inglés: desinstala y abre otra vez el instalador. Lo primero sale la ventanita del idioma (Español
    marcado): elige **English** → OK. Todo el instalador sale en inglés y el menú Inicio lleva «TotalTeca 2026 Manual» y
    «Readme». (En la n269 no preguntaba: había que abrirlo con /LANG=en desde una ventana de comandos.)
26. Desinstalar (botón derecho en TotalTeca 2026 del menú Inicio → Desinstalar): el mensaje del final sale en el idioma
    del instalador.

## Pedidos durante las pruebas de la n269
1. **Search y Duplicates: «resultados» y «grupos» en castellano** junto a «Show at most», y en Duplicates las cifras con
   punto («5.000»). Ahora: «Show at most 1,000 results» y «Show at most 5,000 groups» (en castellano, como antes).
   Buscando más textos sueltos de ese tipo salieron y se arreglaron también: «(ahora)» en la ventana de mover a un grupo
   («(now)»), la antigüedad de las unidades («hoy», «hace 1 año», «3 meses» → «today», «1 year ago», «3 months»), los
   canales de audio de más de 8 («10 channels»), «N copias» en Buscar («2 copies»), «unos 700 MB» del disco en blanco
   («about 700 MB»), «y N unidades más» del aviso de unidad conectada, «… y N más» de la lista de eliminar y el nombre
   del archivo al exportar la lista de cambios a CD Bank («Changes when exporting to CD Bank - …»).
2. **El instalador pregunta el idioma al empezar** (decidido por el usuario en la n269, en vez de abrirlo con /LANG=en):
   ventanita con Español / English y el idioma de Windows ya marcado. La ayuda (Portable e instalador), el Léeme, el
   Readme y las notas de la versión lo explican.
Resultado de la n269 (19/12/2026, «Pruebas_Totalteca_Ingles_01»): bien, salvo los textos sueltos de Search y
Duplicates (punto 1) y el idioma del instalador (punto 2), ya arreglados. El usuario no repasó todos los puntos de C, D y
E uno a uno, pero lo que vio estaba bien.

### Portable n270: qué probar
1. Search → «Show at most 1,000 results»; Duplicates → «Show at most 5,000 groups» y la lista con 1,000 / 5,000 /
   20,000 / 100,000. En castellano, «resultados», «grupos» y 5.000 como antes.
2. Instalador: al abrirlo sale primero la ventanita del idioma con Español marcado. Elige English → OK: todo en inglés
   y, en el menú Inicio, «TotalTeca 2026 Manual» y «Readme». Desinstala (mensajes en inglés) y vuelve a instalarlo
   eligiendo Español: todo en castellano, con «Manual de TotalTeca 2026» y «Léeme».
Resultado de la n270 (20/12/2026): bien (Search, Duplicates e instalador en inglés y en castellano, como administrador).

## Pedidos durante las pruebas de la n270
1. **Primer arranque de la versión instalada con el idioma del instalador ya marcado** (antes, el de Windows): el
   instalador deja «idioma.ini» junto al programa (se borra al desinstalar). La portable sigue con el de Windows.

### Portable n271: qué probar
1. Instala eligiendo **English**, sin ajustes anteriores de la versión instalada (al desinstalar antes, contesta Sí a
   borrar los ajustes): al abrirlo, la ventana del idioma sale con **English** marcado.

## Portable n273 (prueba de la 2.0 en Windows, 25/12/2026; la n272 no compiló)
Primera portable desde la 1.1: lleva todo lo hecho para Android que también sirve en Windows. Lo más delicado es el
lector de texto de las fotos (runner/texto_imagen.cpp, Windows.Media.Ocr), que nunca se había compilado. Las claves de
TMDb, RAWG, IGDB, ScreenScraper y TheGamesDB van dentro (secretos de GitHub): no debería pedir ninguna.

**A. Lector de texto de las fotos (lo primero)**
1. Pasa al portátil la foto de la trasera de un CD con texto (por ejemplo, la de Pavarotti o la de «Los chicos del
   coro»). Inicio → «Consulta rápida» → «Buscar con fotos…» → «Elegir imágenes» → esa foto. Debe leer el código de
   barras y, debajo, salir **líneas de texto leídas** (artista, álbum, canciones, D.L.…). Si sale el código pero
   ninguna línea, o un aviso de que no se puede leer el texto, el lector de Windows falla: dime el mensaje exacto.
2. Con la foto de la página de créditos de un libro (ISBN o D.L. escritos): las líneas salen y el ISBN o el D.L. pasan
   a su campo.

**B. Libros, discos y películas (bases nuevas)**
3. Consulta rápida → «Buscar un libro o una revista…»: un ISBN (por ejemplo 978-84-305-2403-7) → ficha con portada,
   Exportar y «Guardar la portada». A mano: título y autor → lista para elegir.
4. Depósito legal en libros: «Z 3080-98» → «La gaita de boto aragonesa» (Biblioteca Nacional).
5. MusicBrainz → modo «Depósito legal»: «B-22649-1993» → Milladoiro, «Vía Láctea» (si MusicBrainz está saturado, la ficha
   de la Biblioteca Nacional con «No se ha podido mirar en MusicBrainz»).
6. Películas (TMDb): campo «Código de barras» con 5099750442227 → aviso «Según UPCitemdb, esto es un disco: «Thriller»»
   con el botón para buscarlo en MusicBrainz.
7. En MusicBrainz, un ISBN → aviso «es un libro» con «Buscarlo en libros».

**C. Juegos (nuevo)**
8. Consulta rápida → «Buscar un juego…»: escribe el título de un juego que conozcas (y la consola, si quieres) →
   lista con carátulas → ficha (consola, fecha, editora, géneros, jugadores, descripción). No debe pedir ninguna clave.
9. En la ficha: «Exportar» (Word o HTML con la carátula) y «Guardar la carátula…».
10. «Buscar en más bases»: añade lo de las bases que faltaban (en la lista y en la ficha).
11. Repite la misma búsqueda del punto 8: sale al momento (caché del aparato; ScreenScraper lo exige).
12. «Archivo de la ROM…» con una ROM de un juego tuyo: calcula sus huellas y la reconoce (ScreenScraper o, si pusiste la
    carpeta de DAT, por el DAT de No-Intro/Redump sin Internet).
13. Si tienes DAT: menú de opciones → «Claves de las bases de juegos y DAT…» → carpeta de los DAT → elige la carpeta →
    Guardar. Repite el 12: dice el juego y de qué DAT sale.
14. Foto de la caja o del cartucho («Desde una foto…» o «Buscar con fotos…»): pasa sola a «Juego», con la consola y sin
    las líneas del PEGI en el título.
15. En un catálogo con ROM: botón derecho en un archivo de ROM (o una carpeta con ROM) → «Buscar el juego…».

**D. Velocidad y retoques**
16. Abre tu catálogo grande: debe abrir antes que con la 1.1. Si buscas enseguida, puede salir «Preparando la búsqueda…»
    unos segundos. Guárdalo una vez con esta versión: la siguiente apertura es aún más rápida (guarda los recuentos).
17. Estadísticas y Duplicados del catálogo grande: mucho más rápidos que en la 1.1. En Estadísticas, «Marcar todos /
    Desmarcar todos» en Apartados; en Buscar, «Desmarcar todas» en Categorías y Etiquetas.
18. Propiedades de una unidad prestada: sale «Prestada: A … desde el …» (en la 1.1 no salía).
19. Menú de la paleta: al marcar una opción el menú sigue abierto.
20. Añadir una unidad con «Grupo nuevo…» y cancelar la lectura: no queda el grupo vacío.
21. Cambia a inglés: los pasos de deshacer (mantén el ratón sobre ↶) salen en inglés aunque se hicieran en castellano.

**E. Ayuda y manual**
22. Ayuda → «Añadir unidades»: apartados «Buscarlo con fotos del disco», libros y «Datos de juegos»; «Consulta rápida»:
    «Buscar con fotos» y «Si buscas algo de otro tipo». Los dos manuales PDF de la carpeta los llevan.

## Portable n276 (prueba de la 2.0 en Windows, 27/12/2026; la n274 y la n275 no compilaron)
La n273 no llegó a probarse: la n276 la sustituye y sirven sus puntos A-E (arriba), más lo hecho después en código
común. Orden: A (lector de texto de las fotos) primero, luego el resto.

**F. Lo nuevo desde la n273**
23. Inicio → «Consulta rápida»: todas las opciones a la vista sin desplazar (también con la ventana pequeña).
24. «Buscar un juego…» → «world rally», sin consola y con Arcade: sale «World Rally» (Arcade (Gaelco), 1993). Mientras
    busca, el botón dice «Buscando…» con una ruedecita.
25. «Archivo de la ROM…» con un .zip de recreativa (p. ej. thoop.zip o wrally.zip) y con un .7z: dice el juego por la lista
    de MAME y FinalBurn Neo y abre su ficha.
26. Añadir al catálogo en físico: en un catálogo, botón derecho en un grupo → «Añadir disco, película, libro o juego…» →
    Juego → busca uno → «Añadir al catálogo…» (catálogo y grupo ya elegidos) → «Añadir otro juego». Lo mismo con un libro
    y con una película (campo Formato: DVD, Blu-ray…). Propiedades enseña la carátula o el póster.
27. En la ventana de añadir, campo Catálogo → «Catálogo nuevo…»: se crea el archivo y queda elegido (sin preguntar «Ya hay
    catálogos abiertos»).
28. Añadir una unidad → al terminar, «Añadir otra»: con el lector, mete el siguiente disco y lo lee solo; con pendrives,
    sale la lista de unidades conectadas.
29. CD de audio en el lector → «Datos del disco en MusicBrainz…» → edición → «Añadir a un catálogo…» (sin pasar por la
    sesión rápida). DVD de película → «Datos de la película en TMDb…» → «Añadir el disco al catálogo…». CD/DVD de un juego
    de PC → grupo propuesto «Juegos › PC» y «Datos del juego (PC)…».
30. Ayuda (F1): sigue hablando de clic, botón derecho y atajos (es la de Windows); están «Atajos de teclado» y «Versión
    portable», y no está «TotalTeca en Android». Las capturas son las nuevas. Los dos manuales PDF de la carpeta, igual.

## Portable n278 (27/12/2026): arreglos de las pruebas de la n276 (la n277 no compiló)

1. Foto de la trasera del DVD «Los chicos del coro» (Buscar con fotos o Desde una foto… en TMDb): el Depósito legal sale
   como «B 20278-2005» y el título pasa a «Los chicos del coro».
2. Ayuda (F1): la flecha ← de arriba cierra la ayuda si no hay tema anterior; «Ver el tutorial» se puede pulsar (no sale la
   cruz de mover la ventana sobre los botones). Arrastrar la ventana desde un hueco sigue moviéndola.
3. «Añadir otro juego» tres veces seguidas: «Añadir al catálogo…» sale siempre en la ficha (también mientras se completa).
   Lo mismo con libros.
4. MusicBrainz ocupado: los reintentos no se repiten en cada paso de una misma búsqueda; si falla, no dice «no tiene ningún
   disco». Un ISBN escrito en el código de MusicBrainz avisa al momento de que es un libro.
5. TMDb con título y un código de barras que nadie tiene: sin aviso rojo.
6. Fotos de libros: «Colección …», «Fotografías:», «Ilustraciones:» no salen como título ni autor. Juego de PC: «PC CD-ROM» no
   lo toma por un disco de música; LUCASARTS y otras editoras no salen entre las líneas para tocar.
7. CD-ROM del juego de PC (Monkey4_cd1) con «Añadir unidad»:
   7.1 Normal (Archivos de audio y vídeo: «Duración, calidad y etiquetas»): si el lector se desconecta, sale «La unidad se ha
       desconectado durante la lectura…» y no se añade nada a medias; si no se desconecta, se añade entero (357 archivos en
       16 carpetas, como en Android).
   7.2 Otra vez con «Archivos de audio y vídeo: Nada»: ¿lo lee entero sin desconectarse?
   7.3 Con «Añadido al catálogo» abierta, si el lector se desconecta y vuelve con el mismo disco, no lo vuelve a leer solo.
8. «Añadir otra» con el lector: DVD y luego CD de audio: elegir «＋ Grupo nuevo…» trae escrito «Música» (si ese grupo no
   existe ya en el catálogo).

## Portable n279 (27/12/2026): arreglos de las pruebas de la n278

1. Inicio: plegar y desplegar «Unidades conectadas» no cambia el tamaño de nada (también con muchas unidades: barra de
   desplazamiento dentro del cuadro). Lo mismo con Abiertos y Recientes, con pocos o muchos.
2. TMDb: campo «Depósito legal (opcional)»: con «B 20278-2005» y sin título, el título pasa a «Los chicos del coro» y busca.
3. Foto de los créditos de un libro (con ISBN o D.L.): título y autor ya no se rellenan con texto de la foto.
4. MusicBrainz con el ISBN 9788430524037 en el código: sin «0 ediciones encontradas»; «Buscarlo en libros» busca solo por el
   ISBN (sin artista ni álbum en título y autor).
5. Lector con «Añadir otra»: debajo de «Saca el disco y mete el siguiente…» salen las demás unidades conectadas (pendrives…)
   para elegir sin la ventana de carpetas de Windows. DVD y luego CD de audio: el CD propone «Música» y no «Películas».

## Portable n280 y APK 36 (27/12/2026): carpeta y descarga de los DAT, y créditos de libros

Windows (portable n280):
1. Al arrancar, junto a TotalTeca.exe aparece la carpeta «DAT» con un «Léeme.txt» (si tu portable anterior tenía DAT en su
   carpeta DAT, se copian).
2. Menú de opciones → «Claves de las bases de juegos y DAT…»: la carpeta de los DAT dice «(la de siempre)». «Bajar o actualizar
   los DAT…» enseña la lista de No-Intro y Redump con el tamaño de cada consola.
3. Marca dos (p. ej. «Nintendo - Game Boy» y «Sony - PlayStation») → «Bajar (2)» → progreso y resumen. Vuelve a abrir la
   ventana: esas dos dicen «Al día». Los archivos están en DAT\No-Intro y DAT\Redump.
4. «Buscar un juego…» → «Archivo de la ROM…» con una ROM de Game Boy: dice que está en el DAT con su nombre.
5. «Elegir otra carpeta…» y luego «Usar la de siempre»: el texto cambia a «(elegida)» y vuelve a «(la de siempre)».
6. Foto de la página de créditos de un libro (con ISBN o D.L. escritos, sin código de barras): Título y Autor quedan vacíos y
   la foto no sale marcada como «Portada»; al marcarla a mano, sí se rellenan.

Android (APK 36, en el A55):
7. Lo mismo que el punto 3 en el A55: la carpeta de siempre es «Memoria › Documents › TotalTeca › DAT» (con el permiso de
   todos los archivos); se ve con Mis archivos.
8. El punto 6 en el A55.

## Portable n281 y APK 37 (27/12/2026): arreglos de la APK 36 y comprobación de palabras partidas

Android (APK 37, en el A55, instalación limpia):
1. Primer arranque: idioma, visita guiada y aviso «Conserva tus catálogos originales». En Inicio, en vertical, la pestaña de
   Recientes vacía dice «Aún no hay catálogos recientes: aquí saldrán los últimos que uses.» entera y no se desplaza.
2. Gira a horizontal: la tarjeta «Consulta rápida» no parte ninguna palabra.
3. Conecta un pendrive con el móvil en horizontal: el aviso de unidad conectada se lee en líneas normales (no letra a letra).
4. Consulta rápida → «Buscar un juego…» sin las claves de las bases, con un título cualquiera, en vertical y en horizontal:
   «¿No es un juego?» en su línea con los botones debajo; el aviso de las claves no tapa el pie; todo se desplaza si no cabe.
   Lo mismo con «Buscar un libro o una revista…» con un título que no exista.
5. «Claves de las bases de juegos y DAT…»: la carpeta de siempre se ve «Memoria de dispositivo › Documents › TotalTeca › DAT»
   (no «/sdcard/…»). «Bajar o actualizar los DAT…» → marca dos consolas → «Bajar (2)»: si GitHub tarda, sigue sola; si falla,
   el mensaje está en castellano (sin «TimeoutException»).

Windows (portable n281, mañana):
6. Al arrancar, junto a TotalTeca.exe aparece la carpeta «DAT» con su «Léeme.txt».
7. «Bajar o actualizar los DAT…» → «Nintendo - Game Boy» → «Bajar (1)» → al volver a abrir dice «Al día».
8. «Buscar un juego…» → «Archivo de la ROM…» con una ROM de Game Boy: dice que está en el DAT, con su nombre.
9. Inicio con la ventana pequeña (p. ej. 800×600) y la letra de Windows al 125 %: «Consulta rápida» sin partir palabras.
10. Buscar con resultados y columnas estrechas: los títulos («Valoración», «Extensión»…) salen en una línea con «…», sin partir.

## Portable n282 y APK 38 (28/12/2026): Buscar en unidades, grupos y todos los catálogos; columnas en otro orden; botones de ancho fijo

Windows (portable n282):
1. Abre dos catálogos. Buscar → escribe el nombre de una unidad o de un grupo (p. ej. una película o un libro añadidos): sale
   el primero de la lista y en negrita, con su grupo en «Ubicación». Doble clic → te lleva a esa unidad en el árbol.
2. En las opciones de Buscar, «Dónde buscar» → «Todos los catálogos abiertos (2)»: sale la columna «Catálogo» y los resultados de
   los dos. Doble clic en uno del otro catálogo: pasa a ese catálogo. Vuelve a Buscar: siguen los mismos resultados.
3. La lista «Una unidad» con un nombre largo va en una línea con «…»; «Mostrar como máximo» con la lista debajo, entera.
4. En Buscar, pulsa el título «Tamaño», mantén el botón y arrástralo delante de otra columna: una raya de color marca dónde
   quedará; al soltar, la columna se cambia de sitio (y las celdas con ella). Cierra y abre TotalTeca: sigue en ese orden.
5. Lo mismo en la lista del catálogo (archivos y lista de un grupo), en las columnas del árbol, en Duplicados y en Informes
   («Lo que elijas»). «Nombre» de la lista del catálogo se queda siempre la primera.
6. Botón derecho en los títulos → «Cambiar el orden de las columnas…»: sube o baja con las flechas, «Orden inicial» y «Aceptar».
7. Categorías y etiquetas de Buscar, apartados de Estadísticas: marca y desmarca varios seguidos: ningún botón se ensancha ni salta
   de fila. Mira también Duplicados, Préstamos (Sin devolver / Vencidos / Todos) e Informes (formatos y catálogos).

Android (APK 38, en el A55):
8. Los puntos 1 y 2 en el móvil (tocar un resultado de unidad lleva al árbol).
9. Mantén pulsado un título de columna en Buscar → «Cambiar el orden de las columnas…» → cambia el orden y «Aceptar». Arrastrar
   un título con el dedo solo desplaza la lista. Lo mismo en el árbol del catálogo y en Duplicados.
10. Categorías de Buscar y apartados de Estadísticas: al marcar, la ✓ sale en su hueco y nada se mueve.

## APK 39 (28/12/2026): arreglos de Buscar en el móvil y progreso al bajar de una nube

Android (APK 39, en el A55):
1. Buscar en vertical: abre «Opciones de búsqueda» y escribe «amelie» → Buscar: las opciones se pliegan solas y se ve el
   resultado en la lista.
2. Toca una vez el resultado: pasa a «Catálogo», pestaña «Árbol», con «Películas › DVD» desplegados y «Amelie (2001)» elegida.
3. Duplicados: toca una vez una copia (no un grupo): te lleva a ella en el catálogo.
4. Inicio → «Abrir catálogo» → uno de Google Drive: mientras se baja sale «Bajando «…» de Google Drive…» con la barra y lo que va.

## Portable n283 (28/12/2026): la n282 no compiló (una prueba de los DAT esperaba poco en Windows); son los puntos 1-7 de la n282

Windows: los puntos 1-7 de «Portable n282 y APK 38» (Buscar en unidades, grupos y todos los catálogos; mover columnas con el ratón
y con el menú; botones que no cambian de ancho). Además lleva lo de la APK 39 (Buscar del móvil) y mover columnas con el dedo.

## Portable n284 y APK 40 (28/12/2026)

Portable (Windows):
1. Buscar con el campo «Extensiones o nombres»: escribe «Amelie» solo en ese campo y busca: sale la unidad «Amelie (2001)»; con «*.mp3» no salen unidades.
2. Última búsqueda: busca algo, cierra TotalTeca y vuelve a abrirlo; al entrar en Buscar sale esa búsqueda con sus resultados. «Limpiar» y reabrir: Buscar sale vacío.

APK 40 (A55):
3. Columnas con el dedo: en Buscar, mantén pulsado un título de columna y, sin soltar, llévalo a otro sitio: cambia de orden. Mantenlo pulsado y suéltalo sin moverlo: sale el menú de columnas.
4. Lo mismo en la lista del catálogo, el árbol, Duplicados e Informes («Lo que elijas»).
5. «Orden de las columnas»: los nombres largos en dos líneas. Puntos 1 y 2 también en el móvil.

## Portable n285 y APK 41 (28/12/2026)

1. Windows: en Buscar, arrastra el título «Nombre» a otro sitio: no se mueve. Arrastra «Catálogo» delante de «Nombre»: queda justo detrás. En «Cambiar el orden de las columnas…» no sale «Nombre». Igual en Préstamos.
2. A55: lo mismo con el dedo (mantener pulsado «Nombre» no lo coge; soltar sin mover abre el menú).

## Última tanda antes de la 2.0: portable/instalador n286 y APK 42 (28/12/2026)

Versión 2.0.0 en todo (programa, instalador, Léeme/Readme, notas de la versión).

**Windows**
1. Instalador n286: instalar encima de la 1.1 instalada (o en una carpeta nueva), idioma del instalador, acceso del menú
   Inicio y escritorio, abrir un .tteca con doble clic, Acerca de / Léeme con «2.0.0», manual en PDF desde el menú Inicio.
2. Repaso rápido en inglés (Inicio → English): Buscar un juego, Buscar un libro, Buscar con fotos, Claves de las bases de
   juegos y DAT, Bajar o actualizar los DAT; textos enteros y sin castellano.
3. Exportar a CD Bank: abrir en CD Bank el «… (CDBANK).cba» y confirmar que lo abre sin avisos.

**Android**
4. A55: abrir y guardar un catálogo en OneDrive (aviso de subida y fecha de modificación en OneDrive).
5. P605 (Android 5): instalar la APK 42 encima, ayuda táctil y «Guardar el manual en PDF…», Buscar en todos los
   catálogos, mover columnas con el dedo, «Nombre» fija, la última búsqueda tras cerrar, bajar un DAT, buscar un juego y
   un libro.
