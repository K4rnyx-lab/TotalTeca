# Organizar el catálogo

## Grupos

Los grupos son como carpetas para ordenar tus unidades («Música», «Copias», «Juegos de PC»…). Un grupo puede tener grupos dentro.

- **Nuevo grupo** (Ctrl+G), o con el botón derecho **Nuevo grupo dentro…**.
- Las unidades que no están en ningún grupo salen en **Sin grupo**. Con su botón derecho puedes **Mover todas a un grupo…**, **Copiar o mover todas a otro catálogo…** o **Eliminar todas del catálogo…** (pregunta antes).

## Botón derecho

Sobre un grupo, una unidad, una carpeta o un archivo aparece un menú con lo que puedes hacer con él. Lo más habitual:

![Botón derecho sobre una unidad](capturas/menu.png)


- **Copiar**, **Cortar** y **Pegar** (Ctrl+C, Ctrl+X, Ctrl+V), justo encima de «Cambiar nombre», como en el Explorador. Ver «Copiar, cortar y pegar» más abajo.
- **Cambiar nombre…** (F2, o un clic sobre lo que ya está elegido, como en Windows).
- **Mover a otro grupo…**, **Copiar** o **Mover a otro catálogo o grupo…**. Al copiar una carpeta a un grupo, pasa a ser una unidad nueva. Los grupos se copian o mueven enteros, con sus subgrupos y unidades.
- **Juntar con otra unidad…** (en una unidad): su contenido pasa a la unidad o a la carpeta que elijas. El destino se elige en un árbol con todos los catálogos abiertos (cada uno con su nombre en negrita), sus grupos, unidades y carpetas: despliega con ▸ y pulsa donde quieras juntarla; arriba se lee **De:** y **A:** con la ruta completa. La unidad de origen sale en gris. Las carpetas con el mismo nombre se juntan en una; si un archivo está en las dos, se queda el más reciente; lo demás se añade. Puedes quitar después la unidad de origen para que quede una sola. Al copiar, mover, pegar o soltar una unidad donde ya hay otra con el mismo nombre, también se ofrece **Juntar con la existente**. Se deshace con Ctrl+Z.
- **Eliminar…** (Supr): siempre pregunta antes. Solo se quita del catálogo; tus discos no se tocan. Al eliminar un grupo eliges entre eliminar solo el grupo (sus unidades pasan arriba) o el grupo y sus unidades.
- **Etiquetas** y **Valoración** (ver [Etiquetas, estrellas y notas](#marcas)).
- **Comentario y nombres alternativos…**: la búsqueda también encuentra el archivo por esos nombres.
- **Prestar…** y **Ubicación ▸** (ver [Préstamos y ubicaciones](#prestamos)).
- **Crear informe de esto…**, **Buscar duplicados…**, **Estadísticas…**.
- **Copiar ruta**.
- **Propiedades** (Alt+Intro): todos los datos (tamaño, fechas, número de serie, espacio libre, soporte, pistas de un CD, datos de audio y vídeo, carátula de un CD de audio…). Si hay carátula (CD de audio o canción con datos de MusicBrainz), sale fija a la izquierda y los datos a su derecha, en una o dos columnas según el ancho de la ventana; la lista de pistas va en su propia columna. Si no hay conexión a Internet, en su lugar se ve un disco gris.

![Propiedades de una unidad](capturas/propiedades.png)

## Copiar, cortar y pegar

Con grupos, unidades y carpetas, como en el Explorador de Windows:

- **Ctrl+C** (Copiar) o **Ctrl+X** (Cortar) sobre lo que tengas elegido en el árbol o en la lista. Los archivos sueltos no se copian (TotalTeca lo avisa).
- Elige dónde ponerlo (el catálogo, un grupo, «Sin grupo», o una unidad o carpeta de ese grupo) y pulsa **Ctrl+V** (Pegar). Sirve también para otro catálogo abierto.
- Pegar **siempre pregunta** antes. Copiar y pegar en el mismo catálogo hace una copia («Nombre (2)» si hace falta); cortar y pegar la **mueve**.
- Si donde pegas ya hay una unidad con el mismo nombre, eliges **Juntar con la existente**, **Cambiar el nombre a «Nombre (2)»** o Cancelar.

Mientras escribes en una casilla de texto, Ctrl+C, Ctrl+X, Ctrl+V, Ctrl+Z y Ctrl+Y son del texto.

## Deshacer y rehacer

**Ctrl+Z** deshace el último cambio del catálogo y **Ctrl+Y** (o Ctrl+Mayús+Z) lo vuelve a hacer. También con las flechas de la barra de herramientas; al pasar el ratón dicen qué se deshace.

- No pregunta, como en Word: abajo sale un aviso («Deshecho: «Crear el grupo «Fotos»»») con el botón **Rehacer** (y, después de rehacer, **Deshacer**).
- Se pueden deshacer las **20 últimas acciones** de cada catálogo abierto, también después de guardar.
- Lo que se hace de una vez (añadir una unidad con su grupo nuevo y los datos de MusicBrainz, copiar un grupo entero, juntar, unir catálogos, eliminar varias cosas…) se deshace de una vez.

## Ordenar

Encima del árbol, el menú **Ordenar** decide cómo se ordenan grupos y unidades:

- **Nombre** (alfabético), **Tamaño**, **Fecha**, **Tipo** (soporte).
- **Manual**: el orden que tú pongas arrastrando.

## Arrastrar (el candado)

Para no mover nada sin querer, arrastrar está **fijado** por defecto. Pulsa el **candado** de encima del árbol para desbloquearlo. Con el candado abierto, cada fila tiene a la izquierda un **asa ⠿**: arrastra desde ella.

- Arrastra un grupo o una unidad **sobre** otro grupo, sobre «Sin grupo» o sobre el catálogo para moverlo allí. Al soltar, TotalTeca **pregunta** antes de hacer nada (Cancelar no cambia nada).
- Si pasas con algo arrastrado por encima de una rama cerrada, se despliega al poco (como en el Explorador).
- Arrastra una unidad, una carpeta o un grupo entero a **otro catálogo abierto**: pregunta si quieres **Copiar** o **Mover**. Si allí ya hay una unidad con ese nombre, ofrece **Juntar con la existente** o **Cambiar el nombre a «Nombre (2)»**; si hay un grupo con ese nombre, **Juntar con el existente** o cambiarle el nombre.
- Con el orden **Manual**, suelta en el **borde de arriba o de abajo** de otra fila del mismo nivel para colocarla antes o después (esto no pregunta: solo cambia el orden).
- Arrastra un catálogo arriba o abajo para cambiar el orden de los catálogos abiertos.

Mientras arrastras, una línea o un recuadro indica dónde caerá. Vuelve a pulsar el candado para fijarlo.
