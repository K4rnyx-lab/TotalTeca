# Añadir y actualizar unidades

Una **unidad** es un disco, pendrive, tarjeta, CD, DVD o Blu-ray (o una carpeta) leído y guardado en el catálogo.

## Añadir

1. Conecta el disco o mete el CD.
2. Pulsa **Añadir unidad**{{ (Ctrl+D)|}}, o **Añadir** en el aviso que aparece al conectarlo, o en el panel [Unidades conectadas](#conectadas).
3. Elige la unidad o carpeta.
4. En la ventana de lectura revisa:
   - **Nombre en el catálogo**: el que verás en el árbol. Si el disco no tiene etiqueta, escribe un nombre.
   - **Catálogo** y **grupo** donde se añade (puedes crear un grupo nuevo o elegir otro catálogo abierto). Si no tenías un grupo elegido en el árbol, TotalTeca **propone uno según el disco**: si ya existe, sale elegido; si no, se crea al añadir. Puedes cambiarlo o elegir «Sin grupo».
     - Un **CD, DVD o Blu-ray** va según lo que tiene: **Música** si es un CD de audio (o mixto), **Películas** si es un disco de vídeo (DVD-Vídeo, película en Blu-ray o Video CD) y **Datos** si no.
     - Un **disco duro**, un **pendrive o tarjeta** y las demás unidades van según el tipo: «Discos duros», «Pendrives y tarjetas» u «Otras unidades» (lo que llevan dentro no se sabe hasta leerlas).
     - En el árbol y en la lista, los discos de vídeo llevan el icono de una **película** (del color de su soporte) y en Propiedades y en la ficha dicen «DVD-Vídeo», «Blu-ray (película)» o «Video CD». Las pistas de un CD de audio llevan una **nota musical**.
   - **Qué leer**: toda la unidad o solo algunas carpetas o archivos (con casillas). Las carpetas elegidas pueden ir juntas, como una sola unidad que recuerda la selección, o cada una como unidad aparte.
   - **Incluir las carpetas del sistema**: Windows, macOS y Android guardan en el primer nivel de cada unidad carpetas internas suyas (System Volume Information, la papelera $RECYCLE.BIN, .Trashes, LOST.DIR de Android…). No sirven para buscar nada y por eso, si no marcas esta casilla, **no se leen**. Si eliges una de ellas a mano en «Qué leer», sí se lee. El programa recuerda la casilla, y **Actualizar** y **Comparar** hacen lo mismo.
   - **Archivos de audio y vídeo**: qué se lee de cada canción o vídeo. Solo se lee el principio de cada archivo y nunca las carátulas:
     - **No leer nada (lo más rápido)**.
     - **Solo duración y calidad**: duración, códecs, resolución, canales, frecuencia y bitrate.
     - **Duración, calidad y etiquetas**: lo anterior más título, artista, álbum, año y género (la opción por defecto).
5. Pulsa **Añadir**.

![Ventana de lectura](capturas/anadir.png)

### Añadir varias seguidas

Al terminar de leer una unidad, TotalTeca pregunta **¿Añadir otra?**, como CD Bank. La siguiente va **al mismo catálogo y grupo**, con las mismas opciones, así que no hay que elegir nada otra vez:

- **Discos del lector (CD, DVD, Blu-ray)**: la ventana dice «Saca el disco y mete el siguiente». En cuanto metes el siguiente, se lee solo (con un CD de audio, buscando sus datos en MusicBrainz si está marcado). Así se cataloga una caja de discos uno tras otro. Debajo salen también las demás unidades conectadas, por si la siguiente es un pendrive o un disco.
- **Pendrives, tarjetas y discos duros**: sale la lista de unidades conectadas. Conecta la siguiente (aparece en la lista sola) y tócala. Las que ya están en un catálogo abierto lo dicen: si eliges una, se ofrece actualizarla.
- **Otra carpeta…** elige una carpeta concreta.
- **Terminar** cierra la ventana. Lo último añadido queda marcado en el árbol.

Mientras está abierta, no salen los avisos de unidad conectada. Cada unidad añadida se **deshace por separado** (↶{{ o Ctrl+Z|}}): si una sale mal, las anteriores no se pierden.

TotalTeca anota el número de serie del disco: así lo reconoce la próxima vez que lo conectes, aunque cambie de {{letra|puerto o de aparato}}.

## Actualizar

Si el contenido del disco ha cambiado, elige la unidad y pulsa **Actualizar unidad**{{ (F5)|}}. TotalTeca localiza el disco por su número de serie, lo vuelve a leer y te dice qué hay **nuevo**, **modificado** y **quitado**. Los comentarios, etiquetas y valoraciones se conservan.

Si la unidad se añadió solo con algunas carpetas, **Actualizar** relee solo esas. Para **ampliarla** (o reducirla), pulsa **Elegir qué se lee…** en la ventana de Actualizar: salen marcadas las que ya tenía; marca más carpetas o archivos, o quita alguna, y la unidad lo recuerda para la próxima vez. **Toda la unidad** vuelve a leerla entera. Sirve para cualquier unidad o carpeta.

Para juntar dos unidades que ya están en el catálogo, usa **Juntar con otra unidad…** (ver [Organizar el catálogo](#organizar)).

Al examinar un disco solo se mira qué hay (es rápido); las propiedades de audio y vídeo se leen después, al añadir. Mientras lee sale un cuadro con cuántos elementos van, el tiempo y **Cancelar**.

## CD de audio

En un CD de audio se guardan sus pistas con la duración. Si está marcada la casilla **Buscar los datos del disco en MusicBrainz** (hace falta conexión a Internet), TotalTeca busca el disco en musicbrainz.org y pone el título, artista, álbum, año y género de cada pista y el código de barras. Si hay varias ediciones, te deja elegir en una lista: abierta, cada edición sale entera (en dos líneas si hace falta); cerrada, la elegida sale en una línea y, si no cabe, termina en «…». Las pistas se llaman entonces **«01 - Título»** (sin datos de Internet, «Pista 01»), y se propone como nombre de la unidad **«Artista - Álbum - Año»**, con la primera letra de cada palabra en mayúscula (« (CD 2)» detrás si la edición tiene varios discos). Para ver la carátula, los datos y las pistas antes de añadirlo, pulsa **Ver los datos del disco…**.

Si MusicBrainz está muy ocupado (pasa a menudo), TotalTeca vuelve a intentarlo solo unas cuantas veces antes de avisar; si aun así avisa, espera un minuto y vuelve a probar.

En la lista, un CD de audio muestra las columnas **Título**, **Artista** y **Duración**. En [Propiedades](#organizar) del CD está la **lista de pistas** y, si hay conexión, la carátula.

## Lectores de CD, DVD y Blu-ray por USB en Android

Android no lee los lectores de discos conectados por USB, pero TotalTeca sí: les habla directamente.

1. Conecta el lector al aparato con un cable **OTG** (si el lector es de los que se alimentan por el USB, quizá necesites un **hub con alimentación**).
2. Android pregunta si TotalTeca puede usar el lector: toca **Aceptar**.
3. Mete un disco. Al cabo de unos segundos aparece en **Unidades conectadas**, como en Windows: un CD de audio (con sus pistas y **Datos del disco en MusicBrainz…**), un CD o DVD de datos, o un DVD o Blu-ray de película (con **Datos de la película en TMDb…**).
4. Añádelo, actualízalo o léelo en la **Consulta rápida** como cualquier otra unidad. **Expulsar** abre la bandeja.

Un disco se reconoce como película por sus carpetas (**VIDEO_TS** en los DVD, **BDMV** en los Blu-ray) aunque el lector diga que es de datos, y también si lleva archivos de vídeo (.mkv, .avi, .mp4…). Los discos de juegos de consola se reconocen por lo que llevan (PlayStation 1, 2 y 3, PSP, Saturn, Mega-CD, Dreamcast, Neo Geo CD, 3DO…): ofrecen **Datos del juego…** y se proponen en el grupo **Juegos › consola**. Un CD o DVD de datos con programas (.exe) se propone en **Juegos › PC** (si es otro programa, cambia el grupo al añadirlo). Los grupos que falten se crean al añadirlo. Cualquier otro disco de datos se puede buscar con **Buscar el juego…**.

Desde las ventanas de datos (**MusicBrainz**, **TMDb** o el juego) puedes añadir el disco directamente con **Añadir a un catálogo…** o **Añadir el disco al catálogo…**, con el nombre que da la base de datos, sin pasar por la sesión rápida.

Mientras el disco arranca, el lector sale como **Leyendo el disco…**.

**Alimentación.** Muchos lectores (y discos de 2,5") se alimentan solo por el USB. Si al meter un disco el lector se desconecta y vuelve a conectarse solo (Android vuelve a pedir permiso, aparece y desaparece), le falta corriente: TotalTeca avisa con **seguramente le falta corriente**. Conéctalo a un **hub USB con alimentación propia** o usa un **cable en Y**. Algunos aparatos dan corriente de sobra y no lo necesitan.

No todos los aparatos dejan usar un lector por USB: si no aparece, puede que el aparato no lo permita.

## Pendrives y discos en NTFS o exFAT que Android no lee

Muchos aparatos Android (por ejemplo, los Samsung con Android 5) no leen los pendrives y discos formateados en **NTFS** en Windows, y algunos tampoco los de **exFAT**. Android avisa de que no puede usarlos (y a veces ofrece formatearlos: **no aceptes**, se borraría todo). TotalTeca sí puede leerlos por su cuenta:

1. Conecta el pendrive o disco por **OTG** (un disco grande puede necesitar un **hub con alimentación**).
2. Al cabo de unos segundos, Android pregunta si TotalTeca puede usar el dispositivo USB: toca **Aceptar**.
3. Aparece en **Unidades conectadas** con su etiqueta y su número de serie, los mismos que en Windows (así reconoce lo que ya catalogaste en el PC). Si tiene varias particiones NTFS o exFAT, sale cada una.
4. Añádelo, actualízalo o léelo en la **Consulta rápida** como cualquier otra unidad. **Quitar con seguridad** lo suelta y ya puedes desconectarlo.

TotalTeca solo lee: nunca escribe nada en el pendrive. Lee nombres, tamaños y fechas; la duración y las etiquetas de la música y los vídeos de estas unidades no se leen.

## Añadir un CD desde MusicBrainz (sin tenerlo en el lector)

Si el CD no está a mano (lo tienes prestado, guardado en otra casa…), puedes añadirlo buscándolo en MusicBrainz: entra con sus pistas, duraciones y datos, como si lo hubieras leído. Hace falta conexión a Internet.

**Ejemplo: añadir «Mecano – Descanso dominical» al grupo «Música».**

1. {{Pulsa con el **botón derecho** sobre|Mantén el dedo sobre}} el nombre del catálogo en el árbol y elige **Añadir disco, película, libro o juego…** y luego **Disco de música**. Para ponerlo directamente en un grupo, {{pulsa con el botón derecho sobre|mantén el dedo sobre}} el grupo y elige **Añadir disco, película, libro o juego a este grupo…**.
2. Arriba eliges cómo buscar:
   - **Artista y álbum**: escribe «Mecano» en **Artista** y «Descanso dominical» en **Álbum** (basta con uno de los dos).
   - **Código de barras**: escribe el número que hay bajo las barras, en la parte de atrás de la caja (EAN o UPC).
   - **Depósito legal**: para los discos editados en España, que muchas veces (sobre todo los antiguos) no tienen código de barras pero sí «D.L. M-24507-1993» o parecido. Escríbelo como venga («M-24.507-93» también vale). TotalTeca lo busca en el catálogo de la **Biblioteca Nacional de España**, que da la edición exacta (título, artista, sello, número de catálogo, año y formato), y con esos datos busca esa edición en MusicBrainz. Si MusicBrainz no la tiene, ves la ficha de la Biblioteca Nacional, que también se puede **Exportar**.
3. Pulsa **Buscar**{{ (o Intro)|}}. Sale la lista de **ediciones** que coinciden, con el año, el país, el formato y el número de pistas. Si hay muchas, salen las 50 que más se parecen: si no está la tuya, escribe algo más.
4. {{Haz clic en|Toca}} la tuya y pulsa **Siguiente**{{ (o doble clic en ella)|}}.
5. En el segundo paso ves sus datos (artista, álbum, año, género, país, sello, código de barras) y la **lista de pistas** con su duración. Aquí puedes:
   - cambiar el **Nombre de la unidad** (se propone «Artista - Álbum - Año», con la primera letra de cada palabra en mayúscula: «Mecano - Descanso Dominical - 1988»);
   - elegir el **Grupo**: **Sin grupo**, **Música** (se crea si no existe), cualquiera de tus grupos o **Grupo nuevo…**. Con **Grupo nuevo…** sale debajo el cuadro **Nombre del grupo nuevo**: escribe el nombre, por ejemplo «Bandas sonoras» (si ya tienes un grupo con ese nombre, se usa ese);
   - si la edición tiene **varios discos**, marcar los que quieres: cada uno se añade como una unidad aparte, con « (CD 1)», « (CD 2)»… detrás del nombre.
6. Pulsa **Añadir**. Para volver a la lista, pulsa **Atrás**; para no añadir nada, **Cancelar**{{ (o Esc)|}}.
7. TotalTeca pregunta **¿Quieres añadir otro?**: con **Añadir otro disco** vuelve a la búsqueda, para el mismo catálogo y el mismo grupo; **Terminar** cierra.

### Buscarlo con fotos del disco

En lugar de escribir, puedes pulsar **Desde una foto…** (debajo de «Artista y álbum / Código de barras»). Sale la ventana **Reconocer el disco con fotos**:

1. Pulsa **Hacer una foto** (en el móvil o la tableta, abre la cámara) o **Elegir imágenes…** (en el móvil, **Elegir de la galería…**). Haz o elige una foto de la **parte de atrás** (con el código de barras y las canciones) y, si quieres, otra de la **portada**. Puedes poner varias.
   - En Android, **Cámara con todos sus modos** abre la cámara normal del aparato, con el modo macro (para el código de barras y la letra pequeña), el zoom y lo demás. Haz la foto, vuelve a TotalTeca con **Atrás** y toca en la galería la foto que acabas de hacer.
2. TotalTeca lee cada foto: el **código de barras** de las barras y el **texto** (en Windows, con el lector de texto del propio Windows; en Android, con uno que va dentro del programa; no hace falta conexión). Debajo de cada foto dice lo que ha encontrado.
3. En **Datos para buscar** propone el **Código de barras**, el **Número de catálogo** del sello, el **Artista** y el **Álbum** (las letras más grandes de la portada). En los discos editados en España, también el **Depósito legal** («D.L. …»). Puedes cambiarlos, o pulsar una línea de **Texto leído** y elegir **Usar como artista**, **Usar como título del álbum**, **Usar como número de catálogo** o **Usar como depósito legal**.
4. Pulsa **Buscar**. Se busca primero por el código de barras; si no encuentra nada, por el número de catálogo, luego por el depósito legal (en la Biblioteca Nacional de España) y al final por artista y álbum (juntos y, si así no sale nada, cada uno por su lado), para que siempre haya una lista donde elegir.
5. Si has puesto una foto de la portada (la casilla **Portada** de esa foto, que se marca sola en la primera foto sin código de barras), TotalTeca compara tu foto con la carátula de cada edición encontrada y pone primero la que más se parece («La carátula que más se parece a tu foto»). Si leyó las canciones de la parte de atrás, también van antes las ediciones con ese número de pistas.

Consejos: haz la foto de frente, con buena luz y sin reflejos; el código de barras debe verse entero y nítido.

El CD sale en el árbol con sus pistas («01 - Título»…), igual que uno leído del lector. Como no se ha leído, **no tiene número de serie**: si más adelante quieres actualizarlo o compararlo, mete el CD en el lector y elígelo cuando TotalTeca te pregunte cuál es. Para quitarlo, {{**Ctrl+Z**|**↶**}} o {{botón derecho|mantenlo pulsado}} → **Eliminar…**.

## Exportar o copiar los datos de un disco de MusicBrainz

En las ventanas con los datos de un disco de MusicBrainz (el segundo paso de **Buscar un disco en MusicBrainz**, la ventana de datos que sale al leer un CD en la sesión rápida, **Ver los datos del disco…**, **Datos del disco en MusicBrainz…** del menú de una unidad y Propiedades de un CD de audio del catálogo) está el botón **Exportar**. MusicBrainz solo tiene música; para los DVD y Blu-ray de películas está [TMDb](#anadir) (más abajo).

**Ejemplo: guardar en Word la carátula, los datos y las pistas de un CD.**

1. Pulsa **Exportar** y elige **Exportar todo (Word, Excel, texto…)…**.
2. Elige el formato, por ejemplo **Word**. Son los mismos que los de los [informes](#informes): Excel, Word, Texto, CSV, página web, RTF, LibreOffice Calc y LibreOffice Writer.
3. Deja marcada **Con la carátula** para que vaya dentro (solo en Word, LibreOffice Writer, RTF y página web; se descarga de Cover Art Archive y hace falta conexión a Internet).
4. Pulsa **Exportar…**, elige la carpeta y el nombre (se propone «Artista - Álbum - Año») y pulsa **Crear informe**.
5. Sale el aviso **Informe creado**, con **Abrir carpeta** y **Abrir informe**.

En el informe van, como en pantalla: los datos del disco (artista, álbum, año, género, país, formato, sello, código de barras y el enlace a la edición en MusicBrainz), la carátula y la lista de pistas con su número, título, artista (si es otro) y duración, y el total.

**Copiar o guardar como texto:**

- **Exportar → Copiar todo**: copia todos los datos y las pistas. Al pegar{{ (Ctrl+V)|}} en el Bloc de notas, Word o Excel, cada dato sale en su línea y separado de su valor por un tabulador (en Excel, cada cosa en su celda).
- Para copiar **solo una parte**, {{selecciónala arrastrando el ratón sobre el texto y pulsa **Ctrl+C**|mantén pulsado el texto, ajusta lo marcado con las asas y toca **Copiar**}}. Se mantienen las separaciones de la pantalla, igual que en Propiedades. Para guardar **todo** como texto, usa **Exportar todo** con el formato **Texto**.

## Buscar en MusicBrainz el disco de una carpeta de MP3

Si tienes discos pasados a archivos (MP3, FLAC, M4A…) en carpetas con nombres como **«Artista - Álbum - Año»**, puedes buscar ese disco en MusicBrainz y comprobar si los archivos coinciden con sus pistas o saber cómo se llaman. Es solo una consulta: **no cambia nada**, ni los archivos ni el catálogo. Hace falta conexión a Internet.

**Ejemplo: comprobar la carpeta «Queen - A Night at the Opera - 1975».**

1. {{Pulsa con el **botón derecho** sobre|Mantén el dedo sobre}} la carpeta, en el árbol, en la lista de la derecha o en los resultados de [Buscar](#buscar), y elige **Buscar el disco en MusicBrainz…**. Solo sale en las carpetas que tienen archivos de audio (dentro o en sus subcarpetas, como «CD1» y «CD2»).
2. Se abre la búsqueda con **Artista** («Queen») y **Álbum** («A Night at the Opera») sacados del nombre de la carpeta, y busca sola. Entiende «Artista - Álbum - Año», «Artista - Álbum (Año)», «Artista - Álbum [Año]», «Año - Artista - Álbum» y «Artista - Álbum». Si no acierta, corrige los cuadros y pulsa **Buscar**.
3. En la lista salen primero las ediciones del **año** de la carpeta y con **tantas pistas como archivos** tiene. {{Haz clic en|Toca}} la tuya y pulsa **Siguiente**.
4. Ves la carátula, los datos y las pistas del disco, con **Exportar**. Si la edición tiene varios discos, marca los que hay en la carpeta.
5. Pulsa **Comparar con los archivos de la carpeta**. Sale una tabla con cada pista de MusicBrainz al lado de su archivo, emparejados por el número de pista del nombre («01 - …», «1-01 …») o, si no lo tienen, por orden:
   - **✔** coincide: nombre parecido y, si se sabe, duración con menos de 3 segundos de diferencia;
   - **⚠** algo es distinto: el nombre o la duración (dice cuánto);
   - **✖** falta el archivo de esa pista;
   - **＋** archivo que no está en el disco.
6. Arriba sale el resumen, por ejemplo «15 de 17 pistas coinciden · 1 sin archivo · 1 archivo de más». Con **Exportar** lo guardas en Word, Excel, etc., o lo copias todo. **Cerrar** vuelve a los datos del disco.

**Álbumes de varios discos.** Si el álbum está en una carpeta y dentro hay una carpeta por disco («CD1», «CD 2», «Disco 1», «Álbum (CD2)»…), puedes:

- {{Pulsar con el botón derecho|Mantener el dedo sobre}} la carpeta del **álbum**: se comparan todos los discos que marques, cada uno con los archivos de su carpeta;
- o pulsar la carpeta de **un solo disco**: el artista y el álbum salen de la carpeta de fuera y se marca solo ese disco.

Las **duraciones** de los archivos solo se conocen si la unidad se añadió (o se actualizó) con **Archivos de audio y vídeo** en **Duración y calidad** o **También etiquetas**. Si no, se compara solo por número y nombre, y la ventana lo avisa. Con **También etiquetas**, se compara el título de la etiqueta del archivo en vez de su nombre.

## Datos de películas en TMDb

Para los DVD, los Blu-ray y los archivos de vídeo, TotalTeca busca la película en **TMDb** (themoviedb.org): póster, título y título original, año, duración, géneros, dirección, guion, reparto, sinopsis en castellano y valoración. Hace falta conexión a Internet. Los DVD no se reconocen solos como los CD de audio: siempre se busca por el **título**, que sale del nombre.

**Dónde está:**

- {{Botón derecho sobre|Mantén el dedo sobre}} un **DVD o Blu-ray de película** del catálogo: **Datos de la película en TMDb…**.
- Con el disco metido: en el menú de **Unidades conectadas** y en el botón **Datos en TMDb…** del aviso.
- {{Botón derecho sobre|Mantén el dedo sobre}} una **carpeta con vídeos** o un **archivo de vídeo**: **Buscar la película en TMDb…**.
- Sin el disco: **Consulta rápida → Buscar una película en TMDb…**.

En cada sitio sale solo lo que toca: MusicBrainz en la música (CD de audio, carpetas con audio) y TMDb en el vídeo.

**Ejemplo: los datos de «El padrino» de un archivo «El.Padrino.1972.1080p.BluRay.x264.mkv».**

1. {{Botón derecho sobre|Mantén el dedo sobre}} el archivo → **Buscar la película en TMDb…**.
2. Se abre la búsqueda con **Título** «El Padrino» y **Año** «1972»: TotalTeca quita del nombre lo que no es del título (calidad, origen, códecs, idiomas…) y entiende el año detrás o delante («(1972) - El Padrino»). Corrígelos si hace falta y pulsa **Buscar**. El año ayuda, pero no hace falta.
3. Salen las películas que coinciden, con su póster y su título original, primero las más parecidas a lo escrito (aunque las palabras vayan en otro orden) y del mismo año. {{Haz clic en|Toca}} la tuya y pulsa **Siguiente**{{ (o doble clic)|}}.

   Si con el título tal cual no sale nada, TotalTeca prueba solo otras formas: separa las palabras pegadas («BLADERUNNER», «MatrixReloaded»), quita lo propio de las etiquetas («Disco 1», «Edición especial»…), busca solo con las palabras que dicen algo (sin artículos ni preposiciones como «el», «de», «los», «the»…) y prueba con menos palabras. Para decidir qué película se parece más, tampoco cuentan esas palabras. Si aun así no sale, escribe solo una o dos palabras del título, o el título original.
4. Ves todos sus datos. Puedes seleccionar texto y copiarlo{{ con Ctrl+C|}}, y tienes:
   - **Exportar**: todos los datos en Word, Excel, etc. (con el póster dentro en Word, LibreOffice Writer, RTF y página web) o **Copiar todo**;
   - **Guardar el póster…**: en su tamaño original, como JPG.

   Si la ventana se abrió desde un archivo, una carpeta o un disco, es solo una consulta: no cambia nada en el catálogo. Si buscaste la película a mano, con fotos o desde la Consulta rápida, también tienes **Añadir al catálogo…** (ver más abajo).
5. **Atrás** vuelve a los resultados; **Cerrar**{{ (o Esc)|}} cierra la ventana.

**La clave de TMDb.** TMDb solo responde a programas con clave. TotalTeca lleva una, así que normalmente no hay que hacer nada. Si no la lleva o TMDb la rechaza, TotalTeca te pide una con los pasos para conseguirla gratis y la guarda para las siguientes veces. Se cambia o se quita en el menú de opciones (el del tema, arriba a la derecha) → **Clave de TMDb (películas)…**; si la dejas vacía, se vuelve a usar la del programa.

Los datos e imágenes son de TMDb. Este programa usa la API de TMDB, pero TMDB no lo respalda ni lo certifica.

### Buscar la película con una foto de la carátula

En la ventana de búsqueda, pulsa **Desde una foto…**. En Android puedes **Hacer una foto** con la cámara; en los dos sistemas, **Elegir** una imagen.

1. Fotografía la **carátula** de frente, con buena luz.
2. TotalTeca lee el texto y pone en **Título** el de letras más grandes. Si no es el título, {{toca (o haz clic en)|toca}} la línea correcta de **Texto leído** y elige **Usar como título**, o escríbelo.
3. Pulsa **Buscar**. Salen las películas que coinciden y TotalTeca compara tu foto con sus pósteres: la que más se parece va **primero**, con el aviso «El póster que más se parece a tu foto».
4. Aunque el título se lea mal o le falten palabras, siempre sale una lista donde elegir (TotalTeca prueba también con menos palabras).
5. Las películas editadas en España (DVD, Blu-ray, VHS) suelen llevar en la parte de atrás el **Depósito legal** («D.L. M-5576-2003»). Si lo lee (o lo escribes en su campo), TotalTeca lo busca en la **Biblioteca Nacional de España**, que da el título y el año de esa edición: se usan si no se leyó el título o si con el leído no sale nada.

### Añadir una película al catálogo

Un DVD o Blu-ray metido en el lector se añade como cualquier unidad (**Añadir**), con sus archivos. Las películas que no quieres o no puedes leer en el lector (una cinta VHS, una caja, un disco de otra persona…) se añaden desde su ficha de TMDb, sin archivos. Desde un archivo de vídeo, una carpeta o un disco del catálogo no sale este botón, para no tener cada película dos veces.

1. Busca la película (por el título, el código de barras, el depósito legal de las ediciones de España o con fotos) desde **Consulta rápida → Buscar una película en TMDb…** y abre su ficha. También puedes empezar {{con el **botón derecho** sobre|manteniendo el dedo sobre}} el catálogo o un grupo → **Añadir disco, película, libro o juego…** → **Película**: entonces ese catálogo y ese grupo ya salen elegidos.
2. Pulsa **Añadir al catálogo…**.
3. Elige el **Formato**: DVD, Blu-ray, 4K Ultra HD, VHS u Otro. TotalTeca recuerda el último para la siguiente.
4. Revisa el **Nombre en el catálogo** (se propone «Título (Año)»), el **Catálogo** y el **Grupo**: se propone **Películas › formato** (por ejemplo «Películas › Blu-ray»; con «Otro», solo «Películas»); lo que falte sale «(nuevo)» y se crea al añadir. Puedes elegir otro grupo, **Sin grupo** o **Grupo nuevo…**.
5. Pulsa **Añadir**. Se añade como una unidad de tipo **Película** (con el icono de una claqueta): el formato y los datos (título original, año, duración, géneros, dirección, reparto, sinopsis, enlaces a TMDb e IMDb) van a las **Notas** y el código de barras a su campo. El póster no se guarda: Propiedades lo enseña si hay conexión.
6. TotalTeca pregunta **¿Quieres añadir otra?**: **Añadir otra película** deja la búsqueda vacía para la siguiente, con el mismo formato y en el mismo catálogo; **Terminar** cierra la ventana.

Se deshace de una vez (↶{{ o Ctrl+Z|}}). En su menú no salen **Actualizar** ni **Comparar**.

## Datos de libros y revistas

TotalTeca busca **libros y publicaciones** por su **ISBN** (el de los libros), su **ISSN** (el de las revistas) o por **título y autor**, y enseña la portada, el título, el autor, la editorial, la fecha, el ISBN-13 y el ISBN-10, las páginas, el idioma, los temas y la sinopsis. Hace falta conexión a Internet. Buscar no cambia nada en el catálogo; los libros y revistas **en papel** se pueden añadir a él desde su ficha (ver más abajo).

**Dónde está:**

- **Consulta rápida → Buscar un libro o una revista…** (y {{con el botón derecho sobre|manteniendo el dedo sobre}} **Sesión rápida**).
- {{Botón derecho sobre|Mantén el dedo sobre}} un **libro electrónico o cómic** (EPUB, MOBI, AZW3, FB2, DJVU, CBZ, CBR…) o sobre una **carpeta** que los tenga: **Buscar el libro…**. TotalTeca saca del nombre el ISBN, si lo lleva, o el autor y el título («Autor - Título», como los nombra Calibre).

**Dónde busca.** Primero en **Open Library** (openlibrary.org), luego en el catálogo de la **Biblioteca Nacional de España** (muy completo con los libros editados en España, pero sin portadas) y, si hace falta, en **Google Books**. En cuanto una base da el libro **completo** (título, autor, editorial, año y portada), deja de buscar. Si quieres ver lo que tienen las demás, pulsa **Buscar en más bases**: en la lista de resultados añade los de las bases que faltan, y en la ficha de un libro completa sus datos con ellas (por ejemplo, la sinopsis, que muchas veces solo está en Google Books).

**Ejemplo: un libro con su ISBN.**

1. Abre **Buscar un libro o una revista…**.
2. En **ISBN, ISSN o depósito legal** escribe el número que está en la contracubierta, junto al código de barras, o en la página de créditos. Valen el de 13 cifras («978-84-376-0494-7») y el antiguo de 10 («84-376-0494-X»), con guiones o sin ellos. Si el número está mal escrito, el campo lo avisa: «No es un ISBN, un ISSN ni un depósito legal válido». Los libros editados en España sin ISBN (muchos antiguos) llevan en la página de créditos el **Depósito legal** («D.L. M-1234-1975»): escríbelo así y TotalTeca lo busca en la Biblioteca Nacional de España. También se lee en las fotos.
3. Pulsa **Buscar**: con el ISBN sale directamente la ficha del libro.
4. Tienes **Exportar** (Word, Excel, etc., con la portada dentro en Word, LibreOffice Writer, RTF y página web, o **Copiar todo**) y **Guardar la portada…** (en el mayor tamaño que haya, como JPG). **Atrás** vuelve a los resultados.

**Por título y autor.** Escribe el **Título**, el **Autor** o los dos y pulsa **Buscar**. Sale una lista con la portada, el autor, la editorial, el año y el ISBN de cada uno: elige el tuyo y pulsa **Siguiente**{{ (o doble clic; en el móvil, tócalo)|}}. Si con los dos juntos no sale nada (por ejemplo, porque uno está mal escrito), TotalTeca prueba solo con todas las palabras sueltas.

**Revistas.** Escribe el **ISSN** (8 cifras, como «0378-5955») o lee con una foto su código de barras, que empieza por **977**. Las revistas se buscan en la Biblioteca Nacional de España y en Google Books.

### Buscar el libro con fotos

1. En la ventana de búsqueda, pulsa **Desde una foto…**.
2. **Hacer una foto** (en Android) o **Elegir** imágenes. Sirven:
   - la **contracubierta**, con el **código de barras** (978 o 979 en los libros, 977 en las revistas) o el ISBN escrito;
   - la **página de créditos**, donde va «ISBN: …»;
   - la **portada**: se marca sola como **Portada** y de ella salen el **Título** (las letras más grandes) y el **Autor**.
3. Revisa los datos: si alguno no es correcto, toca (o {{haz clic en|toca}}) una línea de **Texto leído** y elige **Usar como título**, **Usar como autor** o **Usar como ISBN o ISSN**, o escríbelo.
4. Pulsa **Buscar**. Primero se busca por el ISBN o ISSN; si no lo hay, por título y autor, y si así no sale nada, con cada dato por su lado, para que siempre haya una lista donde elegir. Si marcaste la portada, el libro cuya portada se parece más a tu foto va **primero**.

**La clave de Google Books.** Sin clave, Google Books admite pocas búsquedas al día entre todos los que la usan sin clave. Si un día no deja buscar, TotalTeca lo avisa y ofrece **Poner una clave de Google Books…**, con los pasos para conseguirla gratis. Se cambia o se quita en el menú de opciones (el del tema, arriba a la derecha) → **Clave de Google Books (libros)…**.

### Añadir un libro o una revista en papel al catálogo

Los libros y revistas de la estantería no se leen en ninguna unidad, así que se añaden desde su ficha. Los libros electrónicos y cómics que tienes en un disco ya están en el catálogo como archivos: desde ellos ({{con el botón derecho|manteniéndolos pulsados}} → **Buscar el libro…**) no sale este botón.

1. Busca el libro (a mano, por el ISBN o con fotos) desde **Consulta rápida → Buscar un libro o una revista…** y abre su ficha. También {{con el **botón derecho** sobre|manteniendo el dedo sobre}} el catálogo o un grupo → **Añadir disco, película, libro o juego…** → **Libro o revista en papel**.
2. Pulsa **Añadir al catálogo…**.
3. Revisa el **Nombre en el catálogo** (se propone «Título - Autor (Año)»), el **Catálogo** (cualquiera de los abiertos, también la sesión rápida) y el **Grupo**: se propone **Libros**, o **Revistas** si solo tiene ISSN; si no existe, sale «(nuevo)» y se crea al añadir. Puedes elegir otro grupo, **Sin grupo** o **Grupo nuevo…**.
4. Pulsa **Añadir**. Se añade como una unidad de tipo **Libro o revista** (con el icono de un libro): sus datos van a las **Notas** de la unidad (en Propiedades) y el ISBN al **Código de barras**. La portada no se guarda: Propiedades la enseña si hay conexión.
5. TotalTeca pregunta **¿Quieres añadir otro?**: **Añadir otro libro o revista** deja la búsqueda vacía para el siguiente, en el mismo catálogo; **Terminar** cierra la ventana.

Se deshace de una vez (↶{{ o Ctrl+Z|}}), también el grupo si se creó para él. Se puede prestar, poner en una ubicación, valorar y buscar por su nombre como cualquier unidad.

Datos de Open Library, la Biblioteca Nacional de España y Google Books.

## Datos de juegos

TotalTeca busca **juegos** de consolas y ordenadores por su **título** (y, si quieres, la **consola**), por el **código de barras** o el **depósito legal** de la caja, por el **archivo de la ROM** o con **fotos**, y enseña la carátula, la consola, la fecha de salida, la editora, la desarrolladora, los géneros, los jugadores, la clasificación por edades y la descripción. Hace falta conexión a Internet (salvo para reconocer una ROM con tus DAT). Buscar no cambia nada en el catálogo; los juegos **físicos** (cartucho, disco o caja) se pueden añadir a él desde su ficha (ver más abajo).

**Dónde está:**

- **Consulta rápida → Buscar un juego…** (y {{con el botón derecho sobre|manteniendo el dedo sobre}} **Sesión rápida**).
- {{Botón derecho sobre|Mantén el dedo sobre}} una **ROM** (NES, Super Nintendo, Game Boy, Mega Drive, PSP, Wii…) o sobre una **carpeta** que las tenga: **Buscar el juego…**. TotalTeca saca del nombre el título, sin las marcas de No-Intro y Redump («(Europe)», «(Rev 1)», «[!]»…), y la consola por la extensión (.sfc = Super Nintendo, .gba = Game Boy Advance…).

**Dónde busca.** En **ScreenScraper**, **IGDB**, **TheGamesDB**, **RAWG** y la **Biblioteca Nacional de España** (los juegos editados en España, con su depósito legal). En cuanto una base lo encuentra, deja de buscar; **Buscar en más bases** pregunta a las que faltan, en la lista y en la ficha. Lo que traen las bases (fichas y carátulas) se guarda en el aparato: si vuelves a buscar lo mismo, sale al momento sin volver a preguntar (así se ahorran las búsquedas que cada base permite al día o al mes).

**Las claves.** Las bases de juegos piden registrarse (gratis, para uso personal). Basta con una. Si el programa no lleva claves, TotalTeca solo busca en la Biblioteca Nacional y lo avisa con **Poner las claves…**. Se ponen en el menú de opciones (la paleta) → **Claves de las bases de juegos y DAT…** (o con la llave de la ventana de búsqueda), donde están los pasos para conseguir cada una:

- **ScreenScraper** (screenscraper.fr): la mejor para las ROM. Pide claves de desarrollador, que se piden en su foro; tu usuario y contraseña de la web son opcionales y dan más búsquedas al día.
- **IGDB** (igdb.com): con una cuenta de Twitch, en dev.twitch.tv se registra la aplicación y se copian el «Client ID» y el «Client Secret».
- **TheGamesDB** (thegamesdb.net): clave de API pedida en su web.
- **RAWG** (rawg.io): clave de API en rawg.io/apidocs.

**Ejemplo: por el título.**

1. Abre **Buscar un juego…**.
2. Escribe el **Título** y, si quieres, la **Consola u ordenador** (escríbela o elígela con la flecha del campo).
3. Pulsa **Buscar**. Sale una lista con la carátula, la consola, el año y la editora de cada uno, con los de la consola elegida primero. Elige el tuyo y pulsa **Siguiente**{{ (o doble clic; en el móvil, tócalo)|}}.
4. En la ficha tienes **Exportar** (con la carátula dentro en Word, LibreOffice Writer, RTF y página web, o **Copiar todo**) y **Guardar la carátula…**. **Atrás** vuelve a los resultados.

**Por el código de barras o el depósito legal.** Escríbelo en **Código de barras o depósito legal**. El código de barras da el título del juego en la Biblioteca Nacional o en UPCitemdb (las bases de juegos no buscan por código); el depósito legal («D.L. M-12345-2003», en las cajas y manuales editados en España), la ficha de la Biblioteca Nacional.

**Por el archivo de la ROM.** Pulsa **Archivo de la ROM…** y elige el archivo (también dentro de un .zip o un .7z con una sola ROM: se lee la huella que guarda dentro, sin descomprimirlo). TotalTeca saca sus **huellas** (CRC32, MD5 y SHA-1) y:

- si tienes los **DAT de No-Intro y Redump** de su consola en la carpeta de los DAT (ver abajo), mira en ellos su nombre oficial, sin Internet («Está en «Nintendo - Game Boy» como «…»»);
- con las claves de **ScreenScraper**, lo busca por sus huellas: es justo ese archivo, así que va directo a la ficha.

Los archivos muy grandes (imágenes de DVD o Blu-ray de más de 1 GB) no se leen enteros: se buscan por el nombre.

**Los DAT: bajarlos y actualizarlos.** Los DAT son listas de las ROM y discos buenos de cada consola con sus huellas (**No-Intro** para cartuchos y consolas sin disco, **Redump** para discos). TotalTeca tiene su carpeta **DAT**, que crea solo: {{en la portable, junto al programa; instalado, en Documentos\TotalTeca\DAT|en Documentos › TotalTeca › DAT de la memoria del aparato}}.

1. Abre el menú de opciones (la paleta) → **Claves de las bases de juegos y DAT…**. Abajo dice qué carpeta se usa.
2. Pulsa **Bajar o actualizar los DAT…**. TotalTeca mira la lista en libretro-database (GitHub), que los tiene siempre al día.
3. Marca las consolas que tengas (puedes escribir una en **Buscar una consola**, o usar **Marcar todos** en No-Intro o en Redump). Al lado de cada una salen su tamaño y si ya la tienes **Al día** o **Hay versión nueva** (estas salen ya marcadas).
4. Pulsa **Bajar**. Solo se baja lo que falta o ha cambiado; **Parar** se detiene tras la que está bajando.

Vuelve cuando quieras a pulsar **Bajar o actualizar los DAT…** para ponerlos al día. Si ya tienes DAT bajados a mano (.dat o .xml de datomatic.no-intro.org y redump.org), ponlos en la carpeta DAT (o en subcarpetas), o elige tu propia carpeta con **Elegir otra carpeta…**; **Usar la de siempre** vuelve a la carpeta DAT de TotalTeca.{{ Una portable nueva junto a la anterior copia sus DAT.|}}

**Juegos de arcade y Neo Geo.** Vienen en un .zip (o .7z) con el nombre corto de MAME (por ejemplo «mslug.zip» = Metal Slug). TotalTeca lleva dentro la lista de unos 19.000 juegos de MAME y FinalBurn Neo, así que reconoce ese nombre sin conexión y sin claves («thoop.zip» = Thunder Hoop) y busca con el título completo; con las claves de **ScreenScraper**, además, lo reconoce por ese nombre y busca con el título completo en las demás bases. La consola sale de la carpeta donde está el .zip («MAME», «FBNeo», «Arcade», «Recreativas», «Neo Geo»…): {{con el botón derecho en|manteniendo el dedo sobre}} el .zip o en la carpeta → **Buscar el juego…**. Los DAT de No-Intro y Redump no sirven para estos juegos.

### Buscar el juego con fotos

1. En la ventana de búsqueda, pulsa **Desde una foto…** (o usa **Buscar con fotos…**: TotalTeca reconoce que es un juego por palabras como PlayStation, Nintendo, Xbox, PEGI o «cartucho»).
2. **Hacer una foto** (en Android) o **Elegir** imágenes: la **carátula**, la **parte de atrás de la caja** (con el código de barras) o el **cartucho** o el **disco**.
3. TotalTeca propone el **Código de barras**, el **Depósito legal**, el **Título** (las letras más grandes, sin la consola ni el PEGI) y la **Consola u ordenador**. Si algo no es correcto, toca (o {{haz clic en|toca}}) una línea de **Texto leído** y elige **Usar como título** o **Usar como consola**, o escríbelo.
4. Pulsa **Buscar**. Si marcaste la carátula como **Portada**, el juego cuya carátula se parece más a tu foto va **primero**.

### Añadir un juego al catálogo

Los cartuchos, discos y cajas de la estantería no se leen en ninguna unidad, así que se añaden desde su ficha. Las ROM e ISO que tienes en un disco ya están en el catálogo como archivos: desde ellas ({{con el botón derecho|manteniéndolas pulsadas}} → **Buscar el juego…**, o con **Archivo de la ROM…**) no sale este botón, para no tener cada juego dos veces.

1. Busca el juego (por el título, el código de la caja o con fotos) desde **Consulta rápida → Buscar un juego…** y abre su ficha. También {{con el **botón derecho** sobre|manteniendo el dedo sobre}} el catálogo o un grupo → **Añadir disco, película, libro o juego…** → **Juego**.
2. Pulsa **Añadir al catálogo…**.
3. Revisa el **Nombre en el catálogo** (se propone «Título (Consola, Año)»), el **Catálogo** y el **Grupo**: se propone **Juegos › consola** (por ejemplo «Juegos › Super Nintendo»); lo que falte, sale «(nuevo)» y se crea al añadir. Puedes elegir otro grupo, **Sin grupo** o **Grupo nuevo…**.
4. Pulsa **Añadir**. Se añade como una unidad de tipo **Juego** (con el icono de un mando): sus datos (consola, año, editora, desarrolladora, géneros, jugadores, descripción, enlaces) van a las **Notas** de la unidad y el código de barras a su campo. La carátula no se guarda: Propiedades la enseña si hay conexión.
5. TotalTeca pregunta **¿Quieres añadir otro?**: **Añadir otro juego** deja la búsqueda vacía para el siguiente, con la **misma consola** y en el mismo catálogo; **Terminar** cierra la ventana.

Se deshace de una vez (↶{{ o Ctrl+Z|}}). Los juegos y libros añadidos así no tienen nada que **Actualizar** ni **Comparar**: esas opciones no salen en su menú.

Datos de ScreenScraper, IGDB, TheGamesDB, RAWG y la Biblioteca Nacional de España.

## Discos en blanco

Si metes un disco grabable vacío, TotalTeca lo avisa: no hay nada que leer.
