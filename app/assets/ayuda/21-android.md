<!-- solo tactil -->
# TotalTeca en Android

TotalTeca para Android hace casi todo lo que hace la versión de Windows, adaptado al dedo. Aquí está lo que es propio de Android.

## Instalarlo

1. Descarga el archivo **.apk** de la página de TotalTeca en GitHub (apartado **Releases**).
2. Ábrelo en el aparato. Android pide permiso para instalar aplicaciones de esa app (el navegador, **Mis archivos**…): dáselo.
3. Si **Play Protect** avisa de que no conoce la aplicación, toca **Más detalles** → **Instalar sin analizar**. TotalTeca no está en Google Play.
4. Para actualizarlo, instala la APK nueva encima: los catálogos y los ajustes se quedan.

Funciona desde **Android 5.0** en adelante, en móviles y tabletas.

## Permisos

- **Acceso a todos los archivos** (en Android 5 a 10, **Almacenamiento**): para leer los pendrives, las tarjetas y los discos que conectas y para guardar las copias de seguridad. Se pide la primera vez que hace falta.
- **Cámara**: solo para **Hacer una foto** de un disco, una película, un libro o un juego. Se pide al tocar ese botón; con **Cámara con todos sus modos** no hace falta.
- **Aparato USB**: Android pregunta cada vez que conectas un lector de CD/DVD o un disco que lee el propio TotalTeca (NTFS o exFAT que Android no monta).

Si negaste un permiso y Android ya no vuelve a preguntarlo, TotalTeca ofrece **Abrir los ajustes** para darlo allí.

## Catálogos en la nube

Los catálogos (.tteca) y los de CD Bank (.cba) se abren con el selector de archivos de Android. En él salen la memoria, la tarjeta y las nubes que tengas instaladas con la sesión iniciada: **Google Drive**, **OneDrive**, **Dropbox**, **MEGA**, **Box**…

1. Toca **Abrir catálogo** y, en el selector, toca el menú ☰ para elegir la nube.
2. Elige el archivo. TotalTeca hace una copia en el aparato y trabaja con ella.
3. Al tocar **Guardar**, la copia vuelve a su sitio de la nube. Sale el aviso de que la nube lo está subiendo: con poca conexión puede tardar unos minutos.

Para crear un catálogo nuevo o usar **Guardar como**, el selector solo enseña las nubes cuya app deja guardar archivos nuevos (Google Drive y Dropbox sí; OneDrive, de momento, no). Un catálogo que ya está en OneDrive se abre y se guarda sin problema.

**Guardar como**, los informes y las exportaciones (CD Bank, préstamos…) también preguntan dónde guardarlos, con el mismo selector. En las listas (Recientes, Abiertos…) se ve de dónde viene cada catálogo: «Google Drive», «En este aparato»…

## Pendrives, discos y lectores

- Se conectan con un **adaptador OTG** (USB-C o micro-USB).
- Los discos duros que giran, los SSD grandes y los lectores de CD/DVD pueden necesitar más corriente de la que da el aparato: usa un **hub USB con alimentación propia** o un cable en Y. Si un lector o un disco se desconecta y vuelve solo al arrancar, TotalTeca lo avisa.
- Android lee FAT32 y exFAT en casi todos los aparatos, pero **NTFS** no en muchos (por ejemplo, en Android 5). Lo que Android no monta lo lee el propio TotalTeca: discos y pendrives en **NTFS** o **exFAT** y **lectores de CD, DVD y Blu-ray** (CD de audio, DVD de película, discos de datos y de juegos).
- Las unidades se reconocen por su **número de serie**, el mismo que en Windows: lo catalogado en el ordenador se reconoce en el móvil y al revés.
- Para quitar una unidad con seguridad, Android no deja hacerlo a las apps: TotalTeca te lleva a **Almacenamiento** o a la persiana de notificaciones, donde está **Expulsar**. Lo que lee el propio TotalTeca se suelta al momento.

Más detalles en [Unidades conectadas](#conectadas) y [Añadir y actualizar unidades](#anadir).

## La pantalla

- **Móvil**: un panel cada vez. Los módulos van en la barra de abajo (**Inicio**, **Catálogo**, **Buscar**, **Informes** y **Más**, con Duplicados, Estadísticas, Préstamos, **Tema y avisos** y la Ayuda). En horizontal, a la izquierda. El catálogo tiene tres pestañas: **Árbol**, **Contenido** y **Unidades**.
![El catálogo en el móvil, con sus pestañas y la barra de módulos abajo](capturas/android/movil-catalogo.png)

- **Tableta**: la columna de los módulos a la izquierda y el árbol y la lista uno al lado del otro, como en Windows.
- **Mantener pulsado** abre el menú de cada elemento (sale desde abajo).
- **↶** y **↷**, en la barra de arriba, deshacen y rehacen.
- **Barras del sistema**: en **Tema y avisos** eliges pantalla completa (por defecto) o dejar a la vista la barra de estado, la de navegación o las dos. Ver [Opciones](#opciones).

## El botón Atrás

**Atrás** quita las marcas, apaga **Seleccionar**, sube un nivel en el catálogo y cierra ventanas y menús. Cuando ya no hay nada que hacer, vuelve a **Inicio**. En Inicio, el primer **Atrás** avisa «Pulsa Atrás otra vez para salir» y el segundo (antes de 2 segundos) sale; si hay cambios sin guardar, pregunta antes.

## Copias de seguridad

Al guardar, la versión anterior se guarda en la memoria del aparato, en **Documents/TotalTeca/Copias de seguridad** (se ve con **Mis archivos** o cualquier explorador). Si TotalTeca no tiene permiso para esa carpeta, van a **Android/data/es.k4rnyx.totalteca/files**. Ver [Catálogos](#catalogos).

## El manual en PDF

Este mismo texto, con capturas, está en el **Manual de TotalTeca 2026 para Android** en PDF. Para tenerlo: en la ventana de la Ayuda, toca el botón del PDF (arriba, junto a la X), elige dónde guardarlo (Descargas, Google Drive…) y ábrelo con cualquier lector de PDF. También está en la página de TotalTeca en GitHub, junto a la APK.
