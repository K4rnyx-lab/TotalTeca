# Importar de CD Bank y exportar a CD Bank

TotalTeca lee los catálogos de **CD Bank Cataloguer** (.cba) con sus grupos, unidades, carpetas, archivos, fechas y comentarios, y también puede crear archivos .cba para abrirlos en CD Bank.

1. Pulsa **Importar CD Bank**{{ (Ctrl+I)|}} y elige el archivo .cba.
2. Si ya tienes un catálogo abierto, TotalTeca pregunta si quieres los datos **en un catálogo nuevo** o **añadidos al catálogo abierto**.
3. Para un catálogo nuevo, elige dónde guardarlo y con qué nombre.
4. Espera a que termine. Puedes **cancelar**: si cancelas, no queda nada a medias.

Al terminar se muestra un resumen (grupos, unidades, carpetas y archivos) y el catálogo queda abierto y ya guardado.

## Si ya existe un catálogo con ese nombre

Puede ser que ya importaras antes ese mismo .cba. TotalTeca pregunta qué hacer:

- **Cancelar**: no se importa nada.
- **Añadir los datos igualmente**: se añaden a ese catálogo (si ya estaban, quedarán repetidos).
- **Reemplazarlo**: el catálogo antiguo va a la papelera y se crea uno nuevo con los datos del .cba.

## Qué se trae y qué no

- Se traen los grupos y subgrupos, las unidades con su contenido, tamaños, fechas y comentarios.
- También la ubicación, el código de barras, el precio y el código de cada unidad, los nombres alternativos de los archivos, las personas y los préstamos (los de tipo «de» de CD Bank salen como **Me lo prestan**).
- Lo que TotalTeca no tiene aparte va a las notas de la unidad, en una línea propia: los **ejemplares** («Ejemplares en CD Bank: …») y los **grupos extra** («También en los grupos de CD Bank: …»). No borres esas líneas si luego quieres exportar otra vez a CD Bank: así vuelven a su sitio.
- Algunas fechas no existen en CD Bank: en [Propiedades](#organizar) aparecen como «Sin fecha (importado de CD Bank)».
- Tu archivo .cba no se modifica.
- Si algún nombre sale con las tildes estropeadas («SÃ©nÃ©gal», «â€“»…), arréglalo con [Reparar nombres mal leídos](#organizar).

## Exportar a CD Bank

Sirve para pasar uno o varios catálogos de TotalTeca a CD Bank. CD Bank trabaja con un solo catálogo a la vez, así que **cada catálogo se guarda en su propio archivo**, con el mismo nombre y «(CDBANK)» al final.

**Ejemplo: pasar «Mis discos» a CD Bank.**

1. Ve a **Inicio** y, abajo del todo, pulsa **Exportar a CD Bank…**.
2. En la ventana «Exportar a CD Bank» marca **Mis discos**. Salen los catálogos abiertos y los recientes; si el que quieres no está, pulsa **Elegir otro catálogo…**. Puedes marcar varios.
3. En **Dónde guardarlos**, deja **Cada uno junto a su catálogo** o elige **En otra carpeta…**.
4. Pulsa **Exportar**. Si el archivo ya existía, TotalTeca pregunta: **Reemplazar** (el anterior va a la papelera), **Otro nombre…** (se abre «Guardar como» con un nombre libre propuesto, por ejemplo «Mis discos (CDBANK) (2).cba») o **Cancelar**.
5. Al terminar, la ventana dice dónde está «Mis discos (CDBANK).cba», cuántos grupos, unidades, carpetas y archivos tiene y qué no ha pasado a CD Bank. **Mostrar en la carpeta** abre el Explorador en ese archivo.

Tus catálogos de TotalTeca no cambian. Si un catálogo abierto tiene cambios sin guardar, se exporta tal como lo ves.

### Abrirlo en CD Bank

1. En CD Bank, guarda antes lo que tengas: **File → Archives → Guardar a archivo**.
2. Abre el exportado: **File → Archives → Open from archive** y elige «Mis discos (CDBANK).cba». CD Bank sustituye lo que tenía cargado por ese catálogo.
3. Para volver a lo tuyo, abre con **Open from archive** el archivo que guardaste en el paso 1.

### Qué pasa a CD Bank y qué no

- Pasan los grupos y subgrupos, las unidades (nombre, etiqueta, número de serie, sistema de archivos, notas, ubicación, código de barras, precio y código), las carpetas y archivos con sus tamaños y fechas, el primer nombre alternativo de cada archivo, las personas y los préstamos (**Me lo prestan** pasa como préstamo «de»).
- Los ejemplares y grupos extra apuntados en las notas («Ejemplares en CD Bank: …», «También en los grupos de CD Bank: …») vuelven a ser ejemplares y grupos extra.
- CD Bank no tiene, y por tanto no pasan: etiquetas, valoraciones, datos de audio y vídeo, comentarios de carpetas y archivos, nombres alternativos de carpetas y unidades, el contacto y las notas de las personas ni las descripciones de las ubicaciones. Las letras que CD Bank no puede escribir (otros alfabetos, emojis, algunos símbolos) salen como «?». Al terminar, TotalTeca dice cuántos de cada.
- Si algún nombre o texto cambia, pulsa **Ver cuáles…** en la ventana del resultado: sale la lista con **Dónde** está, **Qué es** (archivo, carpeta, unidad, notas…), cómo está **En TotalTeca** y cómo queda **En CD Bank**. Puedes filtrarla, exportarla con **Exportar** y, si quieres, cambiar esos nombres en TotalTeca y volver a exportar.
- Las unidades que no están en ningún grupo van al grupo «Sin grupo», porque en CD Bank todo disco está en un grupo.
