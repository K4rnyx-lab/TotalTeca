# Catálogos

Un catálogo es un archivo **.tteca** con la lista de tus unidades. Puedes tener varios (por ejemplo, uno para casa y otro para el trabajo) y abrir varios a la vez.

## Crear un catálogo nuevo

1. {{Pulsa **Nuevo catálogo** (en Inicio o en la barra de herramientas) o **Ctrl+N**|Toca **Nuevo catálogo** (en Inicio o en la barra de arriba)}}.
2. Elige {{la carpeta donde se guardará|dónde se guardará (la memoria del aparato, la tarjeta o una nube como Google Drive, OneDrive o Dropbox)}} y escribe el nombre, por ejemplo «Discos de casa». La extensión .tteca se añade sola.
3. {{Pulsa|Toca}} **Guardar**. El catálogo aparece en el árbol, vacío y con su nombre en negrita.
4. Ahora ya puedes [añadir unidades](#anadir) o [crear grupos](#organizar).

## Abrir un catálogo

1. {{Pulsa **Abrir catálogo** o **Ctrl+O** y elige el archivo .tteca.|Toca **Abrir catálogo** y elige el archivo .tteca en el selector de Android: en la memoria, en la tarjeta o en una nube (Google Drive, OneDrive, Dropbox, MEGA… si tienes su app instalada y con la sesión iniciada).}}
2. Si ya tienes otro abierto, TotalTeca pregunta:
   - **Abrirlo junto a los abiertos**: los dos salen en el árbol.
   - **Cerrar los abiertos y abrir solo ese**.
   - **Cancelar**: no se abre nada.
   Si marcas **No volver a preguntar**, la próxima vez hará lo mismo sin preguntar (se cambia en [Opciones](#opciones)).
3. Mientras se abre, una barra muestra el avance.{{| Un catálogo de una nube se copia primero en el aparato; al guardar, la copia vuelve a su sitio.}}

**Recientes** (botón del reloj, o la pestaña «Catálogos recientes» de Inicio): los últimos catálogos usados. Desde ese menú puedes quitar los que ya no existen o vaciar la lista (pide confirmación).

## Guardar

- **Guardar**{{ (Ctrl+S)|}}: escribe los cambios en el archivo del catálogo activo.{{| Si se abrió desde una nube, lo devuelve allí y avisa de que la nube lo está subiendo (con poca conexión puede tardar unos minutos).}}
- **Guardar como**{{ (Ctrl+Mayús+S)|}}: guarda una copia con otro nombre o en otra carpeta; a partir de ahí trabajas con esa copia, como en Word.
- **Copia con fecha** (en la barra de herramientas y en el {{botón derecho|menú}} del catálogo, **Guardar como copia con fecha…**): igual que Guardar como, pero propone el mismo nombre con la fecha de hoy, en la misma carpeta.

Mientras trabajas, TotalTeca usa una copia en la carpeta temporal {{de Windows|del aparato}}: **el archivo del catálogo solo cambia al pulsar Guardar**. En el árbol, un catálogo con cambios pendientes lo indica con «sin guardar».

Al cerrar el programa o un catálogo con cambios, pregunta «¿Guardar los cambios en …?»:

- **Guardar**: guarda y cierra.
- **No guardar**: cierra y pierde los cambios hechos desde la última vez que guardaste.
- **Guardar como copia con fecha…**: guarda los cambios en una copia nueva (ver abajo) y cierra; el catálogo original queda como estaba.
- **Cancelar**: no cierra nada y sigues trabajando.

## Conservar el catálogo original

Si quieres guardar un catálogo tal como está (por ejemplo, antes de hacer muchos cambios), guarda los cambios en otro archivo con **Copia con fecha**:

1. Haz los cambios que quieras en el catálogo, por ejemplo «Discos».
2. {{Pulsa|Toca}} **Copia con fecha** en la barra de herramientas (o {{botón derecho sobre el catálogo|mantén pulsado el catálogo}} → **Guardar como copia con fecha…**).
3. Se abre la ventana de guardar con el nombre **«Discos (12-12-2026).tteca»**, en la misma carpeta que el original. Puedes cambiar el nombre o la carpeta.
4. {{Pulsa|Toca}} **Guardar copia**. Abajo sale el aviso «Copia guardada en…».
5. «Discos.tteca» queda **como estaba**; desde ahora trabajas en la copia (su nombre sale en el árbol).

Si ese día ya hiciste una copia, propone «Discos (12-12-2026) (2).tteca». Si haces una copia de una copia, cambia la fecha en vez de añadir otra.

Lo mismo se puede hacer al cerrar: en la pregunta «¿Guardar los cambios en …?», {{pulsa|toca}} **Guardar como copia con fecha…**.

Al arrancar, TotalTeca lo recuerda en la ventana **Conserva tus catálogos originales**. Para que no vuelva a salir, marca **No volver a mostrar** y {{pulsa|toca}} **Entendido**. Para que vuelva a salir: botón **Tema y avisos** ({{arriba a la derecha|abajo en la columna de los módulos, o en **Más** en el móvil}}) → marca **Recordar al arrancar cómo conservar los originales**. Los archivos de CD Bank (.cba) nunca se cambian.

## El formato .tteca

Los catálogos se guardan siempre comprimidos, en un solo formato (.tteca), para que ocupen poco y se abran y guarden deprisa (la compresión usa todos los núcleos del procesador). El índice de búsqueda no se guarda: se rehace al abrir, en décimas de segundo. Al guardar un catálogo grande sale una barra de progreso.

## Copias de seguridad

Cada vez que guardas, la versión anterior se conserva como copia de seguridad. Por defecto se guardan **las 2 últimas**; puedes elegir entre ninguna y 3 en el menú de [Opciones](#opciones).

::: pc
- En la versión portable, las copias se guardan en la carpeta «Copias de seguridad» junto al programa.
- En la versión instalada, en «Documentos\TotalTeca\Copias de seguridad».
:::
::: tactil
- En Android, las copias se guardan en la memoria del aparato, en «Documents/TotalTeca/Copias de seguridad» (se ven con **Mis archivos** o cualquier explorador). Si TotalTeca no tiene permiso para esa carpeta, van a «Android/data/es.k4rnyx.totalteca/files».
:::

Para recuperar una copia:

1. {{Pulsa|Toca}} **Abrir catálogo** y ve a la carpeta «Copias de seguridad».
2. Elige la copia (su nombre lleva la fecha y la hora) y ábrela como cualquier catálogo.
3. Si es la que quieres, {{pulsa|toca}} **Guardar como** y guárdala con el nombre que quieras (o encima del catálogo estropeado).

## Varios catálogos abiertos

Todos los catálogos abiertos salen en el árbol, cada uno con su nombre en negrita. El que estás usando es el **activo**: {{haz clic en|toca}} cualquier fila de otro catálogo para pasar a él. Buscar, Duplicados, Estadísticas y Préstamos trabajan con el catálogo activo; los informes «Lo que elijas» pueden juntar varios.

Con el **candado** abierto puedes cambiar el orden de los catálogos arrastrándolos{{| (mantén pulsada la fila y muévela con el dedo)}}. Al arrancar, TotalTeca vuelve a abrir los que estaban abiertos (puedes desactivarlo en [Opciones](#opciones)).

## Colecciones (.ttcol)

Una **colección** guarda la lista de los catálogos que tienes abiertos para abrirlos todos de una vez otro día (por ejemplo, «Casa» con tres catálogos y «Trabajo» con otros dos).

Para crear una colección:

1. Abre los catálogos que quieras tener juntos, por ejemplo «Discos de casa», «Fotos» y «Música».
2. {{Botón derecho sobre uno de ellos (o en el hueco vacío del árbol)|Mantén pulsado uno de ellos}} → **Guardar los catálogos abiertos como colección…**.
3. Escribe el nombre, por ejemplo «Casa», elige dónde se guarda el archivo **.ttcol** y {{pulsa|toca}} **Guardar**.

Para abrirla otro día: **Abrir colección…** en Inicio{{ (o en el hueco del árbol)|}} y elige «Casa.ttcol»; se abren los tres catálogos. En Inicio, la pestaña **Colecciones recientes** las tiene a mano.

- La colección **no copia** los catálogos: solo apunta a sus archivos .tteca, y cada catálogo se sigue guardando en el suyo. Si están en el mismo pendrive que la colección, la encuentra aunque cambie de letra.
- Si falta algún catálogo (movido, borrado o en un disco desconectado), te lo dice y eliges **Quitarlo de la colección** (o **Quitarlos**, si falta más de uno) o **Dejarla como está**.

## Unir catálogos

**Unir catálogos…** ({{botón derecho sobre un catálogo o en el hueco del árbol|mantén pulsado un catálogo}}) junta varios catálogos abiertos en uno:

1. Marca **qué catálogos** se unen.
2. Elige **dónde**: en un catálogo nuevo o en uno de ellos (los demás no cambian).
3. Elige **cómo**: **Cada catálogo como un grupo** (con su nombre y todo lo suyo dentro) o **Juntar sus grupos** (los grupos con el mismo nombre se juntan; una unidad repetida pasa a «Nombre (2)»).
4. Si quieres, marca **Cerrar los de origen al terminar** (sus archivos no se tocan).

El resultado queda sin guardar hasta que pulses Guardar.

## {{Botón derecho sobre|El menú de}} un catálogo

- **Pegar** lo copiado o cortado (ver [Organizar el catálogo](#organizar)).
- **Cambiar nombre del catálogo…**: cambia el nombre del archivo.
- **Guardar como copia con fecha…** (ver [Conservar el catálogo original](#catalogos)).
- **Unir catálogos…** y **Guardar los catálogos abiertos como colección…**.
- **Cerrar catálogo**.
- **Eliminar…**: {{manda el archivo del catálogo a la papelera|cierra el catálogo y lo quita de TotalTeca, con su copia del aparato (el original de Drive, Mis archivos… no se borra: si quieres, bórralo desde su app)}}, después de **dos** confirmaciones.
- **Propiedades**{{ (Alt+Intro)|}}: {{ruta|dónde está}}, tamaño, fechas y totales.
