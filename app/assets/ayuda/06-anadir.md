# Añadir y actualizar unidades

Una **unidad** es un disco, pendrive, tarjeta, CD, DVD o Blu-ray (o una carpeta) leído y guardado en el catálogo.

## Añadir

1. Conecta el disco o mete el CD.
2. Pulsa **Añadir unidad** (Ctrl+D), o **Añadir** en el aviso que aparece al conectarlo, o en el panel [Unidades conectadas](#conectadas).
3. Elige la unidad o carpeta.
4. En la ventana de lectura revisa:
   - **Nombre en el catálogo**: el que verás en el árbol. Si el disco no tiene etiqueta, escribe un nombre.
   - **Catálogo** y **grupo** donde se añade (puedes crear un grupo nuevo o elegir otro catálogo abierto). Si no tenías un grupo elegido en el árbol, TotalTeca **propone uno según el tipo de disco** («Discos duros», «Pendrives y tarjetas», «CD y DVD», «CD de audio», «Blu-ray» u «Otras unidades»): si ya existe, sale elegido; si no, se crea al añadir. Puedes cambiarlo o elegir «Sin grupo».
   - **Qué leer**: toda la unidad o solo algunas carpetas o archivos (con casillas). Las carpetas elegidas pueden ir juntas, como una sola unidad que recuerda la selección, o cada una como unidad aparte.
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

En un CD de audio se guardan sus pistas con la duración. Si está marcada la casilla **Buscar los datos del disco en MusicBrainz** (hace falta conexión a Internet), TotalTeca busca el disco en musicbrainz.org y pone el título, artista, álbum, año y género de cada pista y el código de barras. Si hay varias ediciones, te deja elegir. Las pistas se llaman entonces **«01 - Título»** (sin datos de Internet, «Pista 01»).

En la lista, un CD de audio muestra las columnas **Título**, **Artista** y **Duración**. En [Propiedades](#organizar) del CD está la **lista de pistas** y, si hay conexión, la carátula.

## Discos en blanco

Si metes un disco grabable vacío, TotalTeca lo avisa: no hay nada que leer.
