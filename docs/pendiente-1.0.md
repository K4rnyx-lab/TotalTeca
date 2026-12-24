# TotalTeca 2026 – lo pendiente para la versión 1.0 de Windows (11/12/2026)

Orden acordado: arreglos y pedidos de las pruebas → ayuda y manual → portable de pruebas → inglés, casillas al pasar el
ratón y tutorial → instalador.

## A. Arreglos que salieron en las pruebas de la portable n142

1. ✅ Pegar dos veces la misma unidad en un grupo donde ya está: ofrecer «Juntar con la existente» en vez de crear
   «DISCO320 (2)» directamente (puntos 15 y 18).
2. ✅ «Pegar» en el menú del botón derecho después de copiar o cortar.
3. ✅ Arrastrar y soltar en el árbol: preguntar «Mover / Copiar / Cancelar» al soltar (punto 19).
4. ✅ Textos: «Guardar los catálogos abiertos como colección…» y «Abrirlo junto a los abiertos» (antes «Añadirlo a los abiertos»).
5. ✅ Clic en el hueco del árbol: que deje de verse resaltado el último catálogo elegido (punto 9).
6. ✅ Ventana «Añadir unidad o carpeta» entera, sin barra de desplazamiento (en dos columnas, más compacta).
7. ✅ Regla para todo el programa: Esc cierra siempre lo que está en primer plano, y lo que se abre con un clic normal
   (menú, lista desplegable, mensaje) se cierra con otro clic, en el mismo botón o fuera.

## B. Mejoras pedidas y ya decididas

8. ✅ Audio y vídeo: leer solo lo necesario (sin carátulas: de 2 min a unos segundos en TRABAJOS) y, al añadir,
   una lista de 3 niveles: «Nada» / «Solo duración y calidad» / «Duración, calidad y etiquetas».
9. ✅ Comparar con lo catalogado: pestañas claras (Todas, Nuevos, Ya no están, Cambiados, Iguales con su lista); las
   de 0 en gris.
10. ✅ Ficha rápida por apartados: «Disco», «Lo catalogado» (carpetas leídas, contenido, añadida el / actualizada el)
    y «Espacio del disco» con barra ocupado/libre; explicación de cada dato al pasar el ratón.
11. ✅ Propiedades de CD de audio y de archivos de audio/vídeo: carátula fija a la izquierda, datos a la derecha,
    sin barra de desplazamiento.
12. Estadísticas (y pantallas parecidas, como Duplicados): no calcular nada al entrar; elegir apartados y de qué
    catálogo o unidades, botón «Calcular» y botón «Limpiar»; lo calculado se queda aunque se cambie de módulo;
    informe como en pantalla (con gráficos donde el formato lo admita) y con los apartados elegidos.
    ✅ Hecho (11/12/2026): no calcula al entrar, «Calcular» / «Volver a calcular» y «Limpiar», lo calculado se
    queda, y aviso si el catálogo cambió (Duplicados ya lo cumplía). ✅ También (11/12/2026): casillas «Apartados» (se
    recuerdan) y el informe sale con esos apartados, ordenado por archivos o tamaño como en pantalla y con columna
    «Gráfico» de barras (Word, Writer, RTF, HTML, texto; Excel, Calc y CSV solo cifras). Sin hacer: elegir unidades
    concretas (las estadísticas son siempre del catálogo activo entero).
13. ✅ Grupos e iconos por tipo de multimedia (CD de audio, películas en DVD/Blu-ray/Video CD, datos…) e icono de
    nota musical en las pistas. Antes, consultar las opciones (grupos separados o Música/Películas/Datos; iconos
    automáticos y cambiables). Elegido por el usuario (11/12/2026): opción b. Hecho: al añadir un CD/DVD/Blu-ray se
    propone «Música», «Películas» o «Datos» según lo que tiene (discos duros y pendrives, por tipo, como antes);
    icono de película en los discos de vídeo (VIDEO_TS, BDMV, MPEGAV/MPEG2/SVCD/VCD; núcleo `video_disc` en tt_units)
    y nota musical en las pistas. Iconos cambiables a mano: descartado por el usuario (11/12/2026).
14. ✅ Hecho (11/12/2026): núcleo (ScanOptions.include_system, tt_set_include_system), casilla en «Añadir»
    (ajuste `incluir_sistema`, también para Actualizar y Comparar) y ayuda. No catalogar «System Volume Information» ni otras carpetas internas de Windows
    (casilla para incluirlas).

## A2. Arreglos de las pruebas de la portable n201 (12/12/2026), para la siguiente sesión

21. ✅ Pegar una unidad en su mismo grupo: no ofrecer «Juntar con la existente» (es ella misma; daba error).
22. ✅ Propiedades del CD de audio maximizada sin barra de desplazamiento.
23. ✅ Propiedades y ventanas de información: todo el texto seleccionable (también los nombres de los datos) y
    desplazar arrastrando con el ratón.
24. ✅ Botón «Guardar carátula…» en Propiedades: Mediana (500 px), Grande (1200 px) u Original; JPG o PNG.
25. ✅ Menú de columnas también en la cabecera de la lista de un grupo.
26. ✅ Menús con casillas (columnas…) que no se cierran al marcar una.
27. ✅ Recordar «Abrir el informe al terminar» (también al cambiar de formato).
28. ✅ Manual PDF con marcadores (índice lateral del lector).
29. ✅ Conservar los originales: aviso la primera vez (con «No volver a mostrar») y botón «Guardar como copia con
    fecha…» al guardar al cerrar.
30. ✅ Lista de ediciones de MusicBrainz al añadir: la segunda línea sale cortada.
31. ✅ Hecho: al arrancar, los catálogos de la última vez se abren sin preguntar.
Hecho todo el 12/12/2026 (noche). Decisiones: 23 → arrastrar sobre un texto lo selecciona y desde un hueco desplaza
(rueda y barra igual); 29 → «Copia con fecha» también en la barra de herramientas y en el botón derecho del catálogo,
y tras guardarla se trabaja en la copia (el original no cambia). Lista de pruebas: final de docs/pruebas-portable.md.
Por comprobar el usuario: Juntar al pegar con una unidad distinta del mismo nombre. Blu-ray: el usuario no tiene lector; queda cubierto solo por las pruebas automáticas (carpeta BDMV).

## C. Antes de la próxima portable (✅ hecho el 12/12/2026)

15. ✅ Ayuda reescrita entera, muy bien explicada y paso a paso (como las guías de las pruebas), con todo lo nuevo;
    rehacer las capturas y el manual PDF.
16. ✅ Nueva portable y su lista de pruebas paso a paso (n213 → n223, 12/12/2026: todo BIEN; últimos retoques de las
    casillas al pasar el ratón en la n224).

## D. Después, y antes de la 1.0

Orden decidido por el usuario (12/12/2026): casillas al pasar el ratón (✅ hecho), tutorial,
instalador. El inglés sale de la 1.0 (decidido el 12/12/2026): irá más tarde, en versiones duales de Windows y Android.

17. (Fuera de la 1.0: versiones duales posteriores de Windows y Android.) Inglés: programa, ayuda y manual; el idioma se elige en el primer arranque y se cambia en Inicio. Con 3 ayudantes
    en paralelo (aceptado el 12/12/2026): recordar antes al usuario el gasto y esperar a que diga el uso que lleva.
18. ✅ Casillas al pasar el ratón por las filas (como «Casillas de elementos» del Explorador), hecho el 12/12/2026:
    menú del tema «Casillas al pasar el ratón por la lista» (ajuste `casillas_raton`); en la lista de archivos y en la
    de un grupo (el árbol, como en el Explorador, sin casillas salvo con «Seleccionar»). También: el texto de la
    ventana de ayuda se selecciona y se copia.
19. ✅ Tutorial inicial (hecho el 12/12/2026, ver abajo; falta que lo pruebe el usuario en la portable).
20. ✅ (hecho el 12/12/2026; falta que lo pruebe el usuario) Instalador: instalar en cualquier carpeta o unidad, sin depender de carpetas del sistema, y con todo lo que
    necesita dentro (bibliotecas de Visual C++, etc.). Opcional: firma digital (evita el aviso de Windows
    SmartScreen; cuesta dinero al año).

Decidido por el usuario (12/12/2026, tras cerrar las pruebas con la n230):
- Tutorial (19): visita guiada sobre la ventana real (se oscurece todo menos la zona explicada y un globo dice qué
  es y qué hacer; Siguiente / Anterior / Saltar; Esc lo cierra). Solo lo básico, unos 8-10 pasos: crear o importar
  un catálogo (también de CD Bank), añadir una unidad, árbol y lista, buscar, guardar (guardado manual) y la ayuda
  (F1). Sale solo en el primer arranque (no en una portable que hereda ajustes de otra) y se vuelve a ver desde la
  Ayuda e Inicio («Ver el tutorial»). Debe caber en 800×600 (prueba de pantallas pequeñas) y entrar en la ayuda y
  el manual.
- Instalador (20): Inno Setup, compilado por GitHub junto a la portable; bibliotecas de Visual C++ y manual PDF
  dentro; sin firma digital. Al instalar pregunta «Solo para mí» (sin administrador) o «Para todos» (con él), y en
  los dos casos deja elegir cualquier carpeta o unidad. Ajustes como ahora (%APPDATA%\TotalTeca; copias de
  seguridad en Documentos\TotalTeca). Casillas: acceso en el menú Inicio (con manual y desinstalador), icono en el
  escritorio (marcado), asociar .tteca (doble clic lo abre). NO asociar .cba. Al desinstalar pregunta si borrar
  también ajustes y copias (No por defecto; los catálogos nunca se tocan). Actualizar: detecta la instalación
  anterior y usa su carpeta sin preguntar, conservando ajustes; si TotalTeca está abierto, pide cerrarlo. Solo x64
  (en PC con ARM funciona emulado); ARM propio, más adelante.
- Publicación de la 1.0 (decidido el 12/12/2026): en la página de versiones (Releases) de GitHub, sin cuenta ni
  caducidad, con estos nombres: «TotalTeca 2026 1.0 - Portable (Windows 64 bits).zip» y «TotalTeca 2026 1.0 -
  Instalador (Windows 64 bits).exe». Las compilaciones de prueba siguen con su nombre largo (…-nNNN-…).
- Apuntes para empezar el instalador (revisado el 12/12/2026):
  - El programa ya abre el archivo que recibe al arrancar (main.dart: `args.first` → `abrirAlEmpezar`; el runner
    pasa la línea de órdenes), así que la asociación de .tteca solo necesita el registro.
  - Es instalado si junto al .exe NO hay portable.txt (estado.dart): el instalador no debe llevarlo.
  - Ajustes en %APPDATA%\TotalTeca (estado.dart, hacia la línea 443); copias en Documentos\TotalTeca\Copias de
    seguridad (`carpetaCopias`): al desinstalar, borrar solo esas dos carpetas si dice que sí, nunca otros .tteca.
  - Mismos archivos que la portable: build/windows/x64/runner/Release, DLL de Visual C++ (paso «Preparar versión
    portable» de .github/workflows/compilar.yml), manual PDF y Léeme.txt.
  - «Si está abierto, pedir cerrarlo»: mejor un mutex con nombre en el runner (main.cpp) y `AppMutex` en Inno Setup,
    sin `CloseApplications` (cerrarlo a la fuerza perdería catálogos sin guardar).
  - Decidido por el usuario (12/12/2026, noche): doble clic en un .tteca con TotalTeca abierto → en la ventana que
    ya está (una sola copia por carpeta del programa); instalador solo en castellano; carpeta propuesta la habitual
    de Windows ({autopf}); la 1.0 se publica DESPUÉS de que el usuario pruebe el instalador de prueba.
- Colecciones (.ttcol) también asociadas, con su propia casilla (decidido por el usuario el 13/12/2026).
- Instalador hecho (12/12/2026, n238): distribucion/TotalTeca.iss, runner/una_copia.cpp (señal «TotalTeca2026» para
  AppMutex y paso del archivo por WM_COPYDATA), paso «Preparar instalador» y botón «Publicar» (workflow_dispatch) en
  compilar.yml; notas de la página de versiones en distribucion/notas-version.md. Pruebas: docs/pruebas-portable.md,
  «Instalador de Windows». GitHub cambia los espacios de los nombres de archivo por puntos: el nombre acordado se ve
  como etiqueta del archivo en la página de versiones.

## E. Ideas apuntadas, por consultar (no son de la 1.0 salvo que decidas lo contrario)

Plan después de la 1.0 (13/12/2026; el usuario unió en un bloque Android, reconocer por foto y guardar en Drive, y en
otro las acciones rápidas y el inglés): 1.1 = acciones rápidas + inglés, versión dual (3-5 sesiones; primero las
acciones rápidas, luego se traduce todo junto). Acciones rápidas, aclarado por el usuario (13/12/2026): consultar uno
o varios .tteca o .cba sin guardar nada; informes rápidos de una o VARIAS unidades o carpetas; datos e informes de uno
o VARIOS CD o discos multimedia; y en esa sesión rápida se puede hacer TODO lo que se quiera en TotalTeca (buscar,
informes, estadísticas, duplicados, fichas…), sin que nada quede guardado al cerrarla. El usuario NO revisará la traducción en persona: la comprobación es
nuestra (glosario fijo; prueba que falle si falta un texto en inglés o queda castellano en la interfaz inglesa;
pantallas pequeñas y capturas también en inglés; repaso completo de textos, ayuda y manual por una segunda pasada).
El usuario solo prueba que el idioma se elige y se cambia y que todo funciona igual → 2.0 bloque Android
(8-12 sesiones): núcleo compilado para Android; app para Android 7+ y visor ligero para Android 5 (Flutter antiguo,
camino «a», por confirmar al empezar); pantallas de móvil y tableta; Drive y microSD con el selector del sistema y
guardar en la ubicación de Drive de donde se abrió; código de barras con la cámara o una imagen → MusicBrainz (también
en Windows con imagen); después, texto de la parte trasera; carátula por imagen, al final o descartada.

Inglés dual (19/12/2026): hechos el selector (primer arranque y en Inicio/menú del tema), todas las pantallas, el
núcleo, la ayuda y el manual en inglés, las capturas y el catálogo de la visita en inglés, el Readme.txt y el instalador
bilingüe. Falta: segunda pasada de la traducción, ventana pequeña en inglés, versión 1.1.0 y lista de pruebas.

Acciones rápidas, decidido por el usuario (13/12/2026, segunda sesión): UNA sola «Sesión rápida» (catálogo temporal sin
archivo) que reúne todo: catálogos .tteca/.cba consultados (sus grupos con el nombre del catálogo delante: «Mis discos ›
Películas»), unidades o carpetas leídas al momento (varias a la vez) y discos (del lector con MusicBrainz, o buscados a
mano en MusicBrainz por artista/álbum o código de barras). Botones: 5.ª tarjeta «Consulta rápida» en Inicio y botón
«Rápido ▾» en la barra. Se distingue con una franja ámbar («Sesión rápida: al cerrarla no se guarda nada» + [Pasar a un
catálogo…] [Cerrar la sesión rápida]), icono de rayo y nombre en cursiva en el árbol; Guardar desactivado. «Pasar a un
catálogo…»: lo marcado o, si no hay nada marcado, todo, a un catálogo nuevo, abierto o guardado (y grupo), como en
«Añadir»; la sesión sigue abierta. Al cerrarla (botón o salir del programa): si tiene algo, preguntar con [Pasar a un
catálogo…] [Cerrar sin guardar] [Cancelar]. NUNCA deja rastro (sin opción): ni recientes, ni abiertos, ni copias de
seguridad, ni temporales, ni historial de Buscar. «Buscar disco en MusicBrainz» también en los catálogos de verdad
(«Añadir disco desde MusicBrainz…» junto a Añadir unidad).

- Acciones rápidas sin añadir nada al catálogo: abrir o importar solo para consultar, informes rápidos de una
  unidad o carpeta, ver los datos de un CD o disco multimedia (o buscarlos en MusicBrainz) e informes con ellos.
- Android (aparte de Windows): desde Android 5.0 (tus tabletas), pantallas adaptadas al móvil y la tableta, Drive
  con el selector del sistema y carpetas en la memoria interna o la microSD. Al guardar, ofrecer también la
  ubicación de Drive de donde se abrió el catálogo (12/12/2026).
- Reconocer discos con una foto o escaneo (cámara o imagen) de la carátula, la parte trasera y el código de barras
  (12/12/2026); propuesto para después de la 1.0, junto con Android.
- Mejoras posibles del instalador: firma digital (opcional, de pago).
- Exportar a CD Bank (.cba), aceptado por el usuario el 13/12/2026 y metido en la 1.1 (orden: pruebas de la Consulta
  rápida → exportar a CD Bank → inglés, para traducir sus textos con todo lo demás): «Exportar a
  CD Bank…» (el formato de trabajo sigue siendo .tteca). Se pierde lo que CD Bank no tiene (etiquetas, valoraciones,
  datos multimedia y de MusicBrainz, orden manual; quizá los grupos dentro de grupos): el usuario lo da por sabido.
  Hace falta un .cba pequeño creado desde cero en CD Bank (datos inventados) para copiar su estructura. Comprobación:
  lo exportado se vuelve a importar igual en TotalTeca; el usuario confirma que CD Bank lo abre.
- Datos de películas (DVD/Blu-ray) con TMDb, decidido por el usuario el 15/12/2026: entra en la 1.1, después de
  exportar a CD Bank y antes del inglés. «Datos de la película…» en el aviso y el menú de la unidad (búsqueda propuesta
  con la etiqueta del disco limpia, lista con cartel y año, ficha con título y título original, año, duración, géneros,
  director, reparto y sinopsis, botón Exportar), «Buscar una película…» a mano (también series), al añadir nombre
  «Título (Año)» y grupo «Películas», ficha en Propiedades. Hace falta que el usuario se registre una vez en
  themoviedb.org y pida la clave gratuita (guía paso a paso); la clave va como secreto de GitHub, nunca en el repositorio
  (público). Mención obligatoria de TMDb con su logotipo en «Acerca de» y la ayuda. Solo se puede probar en su PC.

- Datos de juegos (pedido por el usuario el 24/12/2026, tras las pruebas de la APK 16): también con foto del cartucho,
  del disco o de la caja; buscar en todas las bases importantes (ScreenScraper, IGDB, TheGamesDB, GameTDB, Redump/No-Intro)
  aunque necesiten registro o clave, que guarda el programa como la de TMDb; parar en cuanto una lo encuentra con
  seguridad y seguir con las demás solo si se pide.
- Búsqueda con fotos en todos los medios (pedido por el usuario el 24/12/2026): también películas (TMDb) y juegos, y
  también en la Consulta rápida; aunque falte o no se reconozca título, autor o año, ofrecer resultados para elegir.
- Libros y publicaciones (pedido por el usuario el 24/12/2026, para la siguiente APK de pruebas): misma búsqueda y en los
  mismos sitios, por foto, a mano o ambas; por ISBN-10/13 (EAN 978/979) y revistas por ISSN (EAN 977) en las principales
  bases; parar en cuanto una lo da completo y ofrecer buscar en más.

## Ya arreglado durante las pruebas de la n142 (entra en la próxima portable)

- Actualizar daba «Modificados» falsos (la fecha de los archivos variaba un segundo).
- Ficha: «Unidad completa» y «Solo las carpetas» a la vez.
- Dos menús del botón derecho abiertos a la vez.
- Menú de columnas también en el hueco vacío de la cabecera.
- Flecha ▾ de Buscar que no desplegaba el historial.
- Informe por unidades: ordenado por grupo, «Sin grupo» escrito, sin «0 B» en el CD de audio.
- Informes: grupos con tamaño, unidades y fechas; columnas a elegir; menú de marcar solo fuera de la cabecera;
  «Quitar la elección» en «Lista de archivos».
- Juntar con árbol de todos los catálogos; tamaño de los grupos en el árbol; paneles arrastrables en todas las
  pantallas; barra de herramientas en una línea; resaltado como en Windows.

15. ✅ Pedido por el usuario (11/12/2026): informes de estadísticas con los gráficos como en pantalla (anillo, barras,
    columnas), no solo barras de texto. Plan: Flutter dibuja cada apartado a PNG (tema claro) y el núcleo los mete
    tras el título de cada apartado en Word, Writer, RTF y HTML. Hecho (dibujarGraficosEstadisticas, tt_report_stats_img).
