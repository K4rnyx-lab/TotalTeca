# Añadir y actualizar unidades

Una **unidad** es un disco, pendrive, tarjeta, CD, DVD o Blu-ray (o una carpeta) leído y guardado en el catálogo.

## Añadir

1. Conecta el disco o mete el CD.
2. Pulsa **Añadir unidad** (Ctrl+D), o **Añadir** en el aviso que aparece al conectarlo, o en el panel [Unidades conectadas](#conectadas).
3. Elige la unidad o carpeta.
4. En la ventana de lectura revisa:
   - **Nombre en el catálogo**: el que verás en el árbol. Si el disco no tiene etiqueta, escribe un nombre.
   - **Catálogo** y **grupo** donde se añade (puedes crear un grupo nuevo o elegir otro catálogo abierto). Si no tenías un grupo elegido en el árbol, TotalTeca **propone uno según el disco**: si ya existe, sale elegido; si no, se crea al añadir. Puedes cambiarlo o elegir «Sin grupo».
     - Un **CD, DVD o Blu-ray** va según lo que tiene: **Música** si es un CD de audio (o mixto), **Películas** si es un disco de vídeo (DVD-Vídeo, película en Blu-ray o Video CD) y **Datos** si no.
     - Un **disco duro**, un **pendrive o tarjeta** y las demás unidades van según el tipo: «Discos duros», «Pendrives y tarjetas» u «Otras unidades» (lo que llevan dentro no se sabe hasta leerlas).
     - En el árbol y en la lista, los discos de vídeo llevan el icono de una **película** (del color de su soporte) y en Propiedades y en la ficha dicen «DVD-Vídeo», «Blu-ray (película)» o «Video CD». Las pistas de un CD de audio llevan una **nota musical**.
   - **Qué leer**: toda la unidad o solo algunas carpetas o archivos (con casillas). Las carpetas elegidas pueden ir juntas, como una sola unidad que recuerda la selección, o cada una como unidad aparte.
   - **Incluir las carpetas del sistema**: Windows y macOS guardan en el primer nivel de cada unidad carpetas internas suyas (System Volume Information, la papelera $RECYCLE.BIN, .Trashes…). No sirven para buscar nada y por eso, si no marcas esta casilla, **no se leen**. Si eliges una de ellas a mano en «Qué leer», sí se lee. El programa recuerda la casilla, y **Actualizar** y **Comparar** hacen lo mismo.
   - **Archivos de audio y vídeo**: qué se lee de cada canción o vídeo. Solo se lee el principio de cada archivo y nunca las carátulas:
     - **No leer nada (lo más rápido)**.
     - **Solo duración y calidad**: duración, códecs, resolución, canales, frecuencia y bitrate.
     - **Duración, calidad y etiquetas**: lo anterior más título, artista, álbum, año y género (la opción por defecto).
5. Pulsa **Añadir**.

![Ventana de lectura](capturas/anadir.png)

TotalTeca anota el número de serie del disco: así lo reconoce la próxima vez que lo conectes, aunque cambie de letra.

## Actualizar

Si el contenido del disco ha cambiado, elige la unidad y pulsa **Actualizar unidad** (F5). TotalTeca localiza el disco por su número de serie, lo vuelve a leer y te dice qué hay **nuevo**, **modificado** y **quitado**. Los comentarios, etiquetas y valoraciones se conservan.

Si la unidad se añadió solo con algunas carpetas, **Actualizar** relee solo esas. Para **ampliarla** (o reducirla), pulsa **Elegir qué se lee…** en la ventana de Actualizar: salen marcadas las que ya tenía; marca más carpetas o archivos, o quita alguna, y la unidad lo recuerda para la próxima vez. **Toda la unidad** vuelve a leerla entera. Sirve para cualquier unidad o carpeta.

Para juntar dos unidades que ya están en el catálogo, usa **Juntar con otra unidad…** (ver [Organizar el catálogo](#organizar)).

Al examinar un disco solo se mira qué hay (es rápido); las propiedades de audio y vídeo se leen después, al añadir. Mientras lee sale un cuadro con cuántos elementos van, el tiempo y **Cancelar**.

## CD de audio

En un CD de audio se guardan sus pistas con la duración. Si está marcada la casilla **Buscar los datos del disco en MusicBrainz** (hace falta conexión a Internet), TotalTeca busca el disco en musicbrainz.org y pone el título, artista, álbum, año y género de cada pista y el código de barras. Si hay varias ediciones, te deja elegir en una lista: abierta, cada edición sale entera (en dos líneas si hace falta); cerrada, la elegida sale en una línea y, si no cabe, termina en «…». Las pistas se llaman entonces **«01 - Título»** (sin datos de Internet, «Pista 01»), y se propone como nombre de la unidad **«Artista - Álbum - Año»**, con la primera letra de cada palabra en mayúscula (« (CD 2)» detrás si la edición tiene varios discos). Para ver la carátula, los datos y las pistas antes de añadirlo, pulsa **Ver los datos del disco…**.

Si MusicBrainz está muy ocupado (pasa a menudo), TotalTeca vuelve a intentarlo solo unas cuantas veces antes de avisar; si aun así avisa, espera un minuto y vuelve a probar.

En la lista, un CD de audio muestra las columnas **Título**, **Artista** y **Duración**. En [Propiedades](#organizar) del CD está la **lista de pistas** y, si hay conexión, la carátula.

## Añadir un CD desde MusicBrainz (sin tenerlo en el lector)

Si el CD no está a mano (lo tienes prestado, guardado en otra casa…), puedes añadirlo buscándolo en MusicBrainz: entra con sus pistas, duraciones y datos, como si lo hubieras leído. Hace falta conexión a Internet.

**Ejemplo: añadir «Mecano – Descanso dominical» al grupo «Música».**

1. Pulsa con el **botón derecho** sobre el nombre del catálogo en el árbol y elige **Añadir disco desde MusicBrainz…**. Para ponerlo directamente en un grupo, pulsa con el botón derecho sobre el grupo y elige **Añadir disco desde MusicBrainz a este grupo…**.
2. Arriba eliges cómo buscar:
   - **Artista y álbum**: escribe «Mecano» en **Artista** y «Descanso dominical» en **Álbum** (basta con uno de los dos).
   - **Código de barras**: escribe el número que hay bajo las barras, en la parte de atrás de la caja (EAN o UPC).
3. Pulsa **Buscar** (o Intro). Sale la lista de **ediciones** que coinciden, con el año, el país, el formato y el número de pistas. Si hay muchas, salen las 50 que más se parecen: si no está la tuya, escribe algo más.
4. Haz clic en la tuya y pulsa **Siguiente** (o doble clic en ella).
5. En el segundo paso ves sus datos (artista, álbum, año, género, país, sello, código de barras) y la **lista de pistas** con su duración. Aquí puedes:
   - cambiar el **Nombre de la unidad** (se propone «Artista - Álbum - Año», con la primera letra de cada palabra en mayúscula: «Mecano - Descanso Dominical - 1988»);
   - elegir el **Grupo**: **Sin grupo**, **Música** (se crea si no existe), cualquiera de tus grupos o **Grupo nuevo…**. Con **Grupo nuevo…** sale debajo el cuadro **Nombre del grupo nuevo**: escribe el nombre, por ejemplo «Bandas sonoras» (si ya tienes un grupo con ese nombre, se usa ese);
   - si la edición tiene **varios discos**, marcar los que quieres: cada uno se añade como una unidad aparte, con « (CD 1)», « (CD 2)»… detrás del nombre.
6. Pulsa **Añadir**. Para volver a la lista, pulsa **Atrás**; para no añadir nada, **Cancelar** (o Esc).

El CD sale en el árbol con sus pistas («01 - Título»…), igual que uno leído del lector. Como no se ha leído, **no tiene número de serie**: si más adelante quieres actualizarlo o compararlo, mete el CD en el lector y elígelo cuando TotalTeca te pregunte cuál es. Para quitarlo, **Ctrl+Z** o botón derecho → **Eliminar…**.

## Exportar o copiar los datos de un disco de MusicBrainz

En las ventanas con los datos de un disco de MusicBrainz (el segundo paso de **Buscar un disco en MusicBrainz**, la ventana de datos que sale al leer un CD en la sesión rápida, **Ver los datos del disco…**, **Datos del disco en MusicBrainz…** del menú de una unidad y Propiedades de un CD de audio del catálogo) está el botón **Exportar**. MusicBrainz solo tiene música: los DVD y Blu-ray de películas no salen.

**Ejemplo: guardar en Word la carátula, los datos y las pistas de un CD.**

1. Pulsa **Exportar** y elige **Exportar todo (Word, Excel, texto…)…**.
2. Elige el formato, por ejemplo **Word**. Son los mismos que los de los [informes](#informes): Excel, Word, Texto, CSV, página web, RTF, LibreOffice Calc y LibreOffice Writer.
3. Deja marcada **Con la carátula** para que vaya dentro (solo en Word, LibreOffice Writer, RTF y página web; se descarga de Cover Art Archive y hace falta conexión a Internet).
4. Pulsa **Exportar…**, elige la carpeta y el nombre (se propone «Artista - Álbum - Año») y pulsa **Crear informe**.
5. Sale el aviso **Informe creado**, con **Abrir carpeta** y **Abrir informe**.

En el informe van, como en pantalla: los datos del disco (artista, álbum, año, género, país, formato, sello, código de barras y el enlace a la edición en MusicBrainz), la carátula y la lista de pistas con su número, título, artista (si es otro) y duración, y el total.

**Copiar o guardar como texto:**

- **Exportar → Copiar todo**: copia todos los datos y las pistas. Al pegar (Ctrl+V) en el Bloc de notas, Word o Excel, cada dato sale en su línea y separado de su valor por un tabulador (en Excel, cada cosa en su celda).
- Para copiar **solo una parte**, selecciónala arrastrando el ratón sobre el texto y pulsa **Ctrl+C** o **Exportar → Copiar lo seleccionado**. Se mantienen las separaciones de la pantalla, igual que en Propiedades.
- **Exportar → Guardar lo seleccionado como texto (.txt)…**: guarda lo seleccionado en un archivo de texto, con las mismas separaciones. Para guardar **todo** como texto, usa **Exportar todo** con el formato **Texto**.

## Discos en blanco

Si metes un disco grabable vacío, TotalTeca lo avisa: no hay nada que leer.
