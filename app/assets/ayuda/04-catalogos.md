# Catálogos

Un catálogo es un archivo **.tteca** con la lista de tus unidades. Puedes tener varios (por ejemplo, uno para casa y otro para el trabajo) y abrir varios a la vez.

## Crear, abrir y guardar

- **Nuevo** (Ctrl+N): elige dónde guardarlo y con qué nombre.
- **Abrir** (Ctrl+O): abre un catálogo. TotalTeca pregunta si lo **añades a los abiertos** o si **cierras los abiertos y abres solo ese** (puedes marcar «No volver a preguntar» y cambiarlo después en [Opciones](#opciones)).
- **Recientes** (botón del reloj): los últimos catálogos usados. Desde ese menú puedes quitar los que ya no existen o vaciar la lista (pide confirmación).
- **Guardar** (Ctrl+S): escribe los cambios en el archivo.
- **Guardar como** (Ctrl+Mayús+S): guarda una copia con otro nombre o en otra carpeta; a partir de ahí trabajas con esa copia, como en Word.

Mientras trabajas, TotalTeca usa una copia en la carpeta temporal de Windows: **el archivo del catálogo solo cambia al pulsar Guardar**. Al cerrar el programa o un catálogo con cambios sin guardar, te pregunta qué hacer. En el árbol, un catálogo con cambios pendientes lo indica con «sin guardar».

## El formato .tteca

Los catálogos se guardan siempre comprimidos, en un solo formato (.tteca), para que ocupen poco y se abran y guarden deprisa (la compresión usa todos los núcleos del procesador). El índice de búsqueda no se guarda: se rehace al abrir, en décimas de segundo. Al guardar un catálogo grande sale una barra de progreso.

## Copias de seguridad

Cada vez que guardas, la versión anterior se conserva como copia de seguridad. Por defecto se guardan **las 2 últimas**; puedes elegir entre ninguna y 3 en el menú de [Opciones](#opciones).

- En la versión portable, las copias se guardan en la carpeta «Copias de seguridad» junto al programa.
- En la versión instalada, en «Documentos\TotalTeca\Copias de seguridad».

Para recuperar una, ábrela con **Abrir** como cualquier catálogo y, si es la que quieres, usa **Guardar como**.

## Varios catálogos abiertos

Todos los catálogos abiertos salen en el árbol, cada uno con su nombre en negrita. El que estás usando es el **activo**: haz clic en cualquier fila de otro catálogo para pasar a él. Buscar, Duplicados, Estadísticas y Préstamos trabajan con el catálogo activo; los informes «Lo que elijas» pueden juntar varios.

Con el **candado** abierto puedes cambiar el orden de los catálogos arrastrándolos. Al arrancar, TotalTeca vuelve a abrir los que estaban abiertos (puedes desactivarlo en [Opciones](#opciones)).

## Colecciones (.ttcol)

Una **colección** guarda la lista de los catálogos que tienes abiertos para abrirlos todos de una vez otro día (por ejemplo, «Casa» con tres catálogos y «Trabajo» con otros dos).

- **Guardar los catálogos abiertos como colección…** (botón derecho sobre un catálogo o en el hueco del árbol): eliges el nombre y dónde se guarda el archivo **.ttcol**.
- **Abrir colección…** (en Inicio o en el hueco del árbol) abre todos sus catálogos. En Inicio, la pestaña **Colecciones recientes** las tiene a mano.
- La colección **no copia** los catálogos: solo apunta a sus archivos .tteca, y cada catálogo se sigue guardando en el suyo. Si están en el mismo pendrive que la colección, la encuentra aunque cambie de letra.
- Si falta algún catálogo (movido, borrado o en un disco desconectado), te lo dice y eliges **Quitarlo de la colección** (o **Quitarlos**, si falta más de uno) o **Dejarla como está**.

## Unir catálogos

**Unir catálogos…** (botón derecho sobre un catálogo o en el hueco del árbol) junta varios catálogos abiertos en uno:

1. Marca **qué catálogos** se unen.
2. Elige **dónde**: en un catálogo nuevo o en uno de ellos (los demás no cambian).
3. Elige **cómo**: **Cada catálogo como un grupo** (con su nombre y todo lo suyo dentro) o **Juntar sus grupos** (los grupos con el mismo nombre se juntan; una unidad repetida pasa a «Nombre (2)»).
4. Si quieres, marca **Cerrar los de origen al terminar** (sus archivos no se tocan).

El resultado queda sin guardar hasta que pulses Guardar.

## Botón derecho sobre un catálogo

- **Pegar** lo copiado o cortado (ver [Organizar el catálogo](#organizar)).
- **Cambiar nombre del catálogo…**: cambia el nombre del archivo.
- **Unir catálogos…** y **Guardar los catálogos abiertos como colección…**.
- **Cerrar catálogo**.
- **Eliminar…**: manda el archivo del catálogo a la papelera, después de **dos** confirmaciones.
- **Propiedades** (Alt+Intro): ruta, tamaño, fechas y totales.
