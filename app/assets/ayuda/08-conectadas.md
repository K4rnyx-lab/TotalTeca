# Unidades conectadas

Debajo del árbol (y en la pantalla de Inicio) está el panel **Unidades conectadas**, con los discos, pendrives, tarjetas y lectores de CD/DVD conectados ahora mismo. De cada uno se ve {{la letra|el nombre}}, la etiqueta, el soporte, el espacio y si ya está en algún catálogo abierto.

## Qué puedes hacer

- {{**Un clic** en una unidad la elige (se ve resaltada), como en el Explorador de Windows. Con el **botón derecho** se elige y se abre su menú con todo lo que se puede hacer con ella. El **doble clic** no hace nada: así no se empieza a leer una unidad sin querer.|**Tocar** una unidad la elige (se ve resaltada). **Mantenerla pulsada** la elige y abre su menú (sale desde abajo) con todo lo que se puede hacer con ella.}}
- **Propiedades del disco** (en el menú): etiqueta, soporte, sistema de archivos, número de serie y espacio libre.
- Sin ningún catálogo abierto (por ejemplo, en Inicio): **Añadir a un catálogo nuevo…** o **Añadir a un catálogo que ya tengo…** (elige entre los recientes u otro archivo); se abre el catálogo y se añade la unidad.
- **Añadir al catálogo…** si todavía no está.
- **Ver en el catálogo** o **Actualizar** si ya está.
- **Expulsar** un CD/DVD o **Quitar con seguridad** un pendrive o disco USB {{(como el icono de Windows)|(Android no deja a las apps expulsar: TotalTeca te lleva a donde se hace; ver abajo)}}.
- En el menú: {{abrir en el Explorador, |}}añadirla otra vez como unidad nueva o [comparar con lo catalogado](#prestamos).
- Con un **CD de audio** en el lector, **Datos del disco en MusicBrainz…**: busca el disco y te enseña la carátula, los datos y las pistas, para verlos o [exportarlos](#anadir) sin añadir nada. Si no lo encuentra, puedes buscarlo a mano. Desde esa ventana también puedes leerlo en la [sesión rápida](#rapida).
- Con un **DVD o Blu-ray de película** en el lector, **Datos de la película en TMDb…**: busca la película por su título (sale de la etiqueta del disco) y te enseña su póster y sus datos. Ver [Datos de películas en TMDb](#anadir).
- **Consulta rápida: leerla sin añadirla…**: la lee en la [sesión rápida](#rapida).
- Si ya está en un catálogo abierto, también **Crear informe de esta unidad…** (va a Informes con ella elegida) y **Propiedades en el catálogo** (las mismas que en el árbol).
- **Volver a mirar** (la flecha circular) actualiza la lista al momento.

El panel se puede plegar con la flecha de su título.

## Ejemplos paso a paso

**Añadir un disco que todavía no está en el catálogo** (por ejemplo «Disco USB 2 TB»):

1. Abre el catálogo donde quieres guardarlo.
2. En el panel, {{haz clic con el **botón derecho** sobre|mantén el dedo sobre}} «Disco USB 2 TB» y elige **Añadir al catálogo…**.
3. Revisa el nombre y el grupo en la ventana de lectura (ver [Añadir y actualizar unidades](#anadir)) y pulsa **Añadir**.
4. En el panel, la unidad pasa a decir que ya está en el catálogo.

**Actualizar un pendrive al que has copiado cosas nuevas:**

1. Conéctalo. En el panel (y en el aviso de arriba) se ve que ya está catalogado.
2. {{Haz clic con el **botón derecho** sobre|Mantén el dedo sobre}} él y elige **Actualizar**.
3. TotalTeca lo vuelve a leer y te dice qué hay nuevo, cambiado y quitado.

**Quitar un pendrive con seguridad:**

1. {{Haz clic con el **botón derecho** sobre|Mantén el dedo sobre}} él y elige **Quitar con seguridad** (en un CD o DVD: **Expulsar**).
2. {{Cuando Windows lo permita, desaparece del panel y ya puedes desconectarlo.|En Android, TotalTeca abre los ajustes de **Almacenamiento** o la persiana de notificaciones: toca la flecha ˅ de la notificación de la unidad y luego **Expulsar**. Las unidades que lee el propio TotalTeca (NTFS o exFAT que Android no monta y lectores de CD/DVD) se sueltan al momento: sale «Ya puedes quitar … con seguridad».}}

## Orden

Con el botón de ordenar del panel eliges:

- **{{Letra o ruta|Nombre}}**.
- **Espacio libre** (de más a menos).
- **Manual**: abre el **candado** y arrastra cada unidad por su asa ⠿ {{|con el dedo }}para subirla o bajarla. TotalTeca recuerda el orden (por número de serie).

## Avisos al conectar

Cuando conectas un disco o metes un CD aparece un aviso arriba de la ventana:

- Si no está en el catálogo, con **Añadir al catálogo…**.
- Si ya está, con **Ver en el catálogo**, **Añadir otras carpetas…** y **Actualizar**. Si hace tiempo que no se actualiza, lo dice («Sin actualizar desde hace 7 meses»).
- Si no hay catálogo abierto, con **Abrir catálogo y añadir…** y **Catálogo nuevo y añadir…**.
- Si no está en el catálogo (o no hay catálogo abierto), también con **Consulta rápida…**: la lee en la [sesión rápida](#rapida), para consultarla o sacar un informe sin añadirla a ningún catálogo. Se abre la ventana **Leer…** con ese disco ya marcado; pulsa **Leer**.
- Con un CD de audio, también con **Datos en MusicBrainz…**, y con un DVD o Blu-ray de película, con **Datos en TMDb…** (como en el menú del panel).
- {{Con el **botón derecho** sobre el aviso|Manteniendo el dedo sobre el aviso}} sale el mismo menú que en el panel.

Los avisos se quedan hasta que los cierras con la X o quitas el disco. {{Las unidades en la nube (como Google Drive para escritorio) y los lectores vacíos no avisan.|Los lectores vacíos no avisan.}} Puedes desactivar los avisos y elegir el tiempo de «sin actualizar» en [Opciones](#opciones).

Si un disco está **casi lleno**, el panel lo marca.

::: tactil
## En Android

- Los pendrives, discos y lectores se conectan con un **adaptador OTG** (USB-C o micro-USB). Los discos que giran y los lectores de CD/DVD necesitan más corriente de la que da el aparato: conéctalos a un **hub USB con alimentación propia** o con un cable en Y. Si un lector o un disco se desconecta y vuelve solo al girar, TotalTeca avisa de que seguramente le falta corriente.
- La primera vez, TotalTeca pide el permiso **Acceso a todos los archivos** (en Android 5 a 10, el de almacenamiento) para poder leer las unidades. Sin él, el panel lo dice y tiene un botón para darlo.
- Android no da la letra ni, en algunos aparatos, la etiqueta: las unidades salen como **Tarjeta SD**, **Almacenamiento USB** o con su etiqueta. TotalTeca las reconoce igual por su **número de serie**, el mismo que en Windows, así que una unidad catalogada en el ordenador se reconoce en el móvil y al revés.
- Las unidades en **NTFS** o **exFAT** que Android no lee y los **lectores de CD, DVD y Blu-ray** los lee el propio TotalTeca: Android pregunta antes si dejas que TotalTeca acceda al aparato USB. Ver [Añadir y actualizar unidades](#anadir).
- Al conectar una unidad, algunas tabletas abren su explorador de archivos encima de TotalTeca. Con la opción **Volver a TotalTeca al conectar una unidad** del menú **Tema y avisos** (hasta Android 9), TotalTeca vuelve a ponerse delante si estaba a la vista. Ver [Opciones](#opciones).
:::
