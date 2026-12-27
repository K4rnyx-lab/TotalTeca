<!-- solo pc -->
# Instalar, versión portable y dónde se guarda todo

TotalTeca 2026 se puede usar de dos maneras, con los mismos programas y funciones: **instalado** en el PC o como **versión portable**, sin instalar nada. Las dos llevan dentro todo lo que necesitan (también las bibliotecas de Visual C++) y funcionan en Windows 10 y 11 de 64 bits.

## Instalar TotalTeca

1. Abre **TotalTeca 2026 1.1 - Instalador (Windows 64 bits).exe**.
2. Si Windows dice **«Windows protegió su PC»**, pulsa **Más información** y luego **Ejecutar de todas formas**. Sale porque el programa no lleva firma digital (es de pago), no porque tenga nada malo.
3. Lo primero, el instalador pregunta su idioma (**Español** o **English**), con el de Windows ya marcado. Elige uno y pulsa **Aceptar**: todo el instalador sale en ese idioma y el menú Inicio lleva el manual y el Léeme de ese idioma. El idioma del programa se elige aparte, la primera vez que lo abras; esa ventana ya trae marcado el que elegiste en el instalador.
4. Elige para quién se instala:
   - **Solo para mí (sin administrador)**: no pide permisos. Propone la carpeta **%LOCALAPPDATA%\Programs\TotalTeca 2026**.
   - **Para todos los usuarios**: Windows pide permiso de administrador. Propone **Archivos de programa\TotalTeca 2026**.
5. En **Seleccione la carpeta de destino** puedes dejar la propuesta o pulsar **Examinar…** y elegir cualquier carpeta o unidad (por ejemplo **D:\Programas\TotalTeca 2026**).
6. Marca o desmarca las casillas (las cuatro vienen marcadas):
   - **Crear un acceso en el menú Inicio (con el manual y el Léeme)**: TotalTeca, el manual en PDF y el Léeme, en la carpeta **TotalTeca 2026** del menú Inicio.
   - **Crear un icono en el escritorio**.
   - **Abrir los catálogos de TotalTeca (.tteca) con doble clic**. Los archivos .cba de CD Bank no se tocan: siguen abriéndose con lo que tuvieras.
   - **Abrir las colecciones de catálogos (.ttcol) con doble clic**: se abren todos los catálogos de la colección.
7. Pulsa **Instalar** y, al final, **Finalizar**. Si dejas marcada **Abrir TotalTeca 2026**, el programa se abre.

**Doble clic en un catálogo o una colección con TotalTeca ya abierto:** se abre en la misma ventana, junto a los que ya tienes abiertos (como en Word), y la ventana pasa al frente.

## Actualizar a una versión nueva

Abre el instalador nuevo. Encuentra solo la instalación anterior: usa la misma carpeta y el mismo modo (solo para ti o para todos) sin preguntar, y conserva tus ajustes, recientes y catálogos.

Si TotalTeca está abierto, el instalador te pide que lo cierres. Guarda antes los catálogos con cambios, ciérralo y pulsa **Aceptar**. El instalador no lo cierra a la fuerza, para que no pierdas nada.

## Desinstalar

1. Abre **Configuración de Windows > Aplicaciones > Aplicaciones instaladas**, busca **TotalTeca 2026**, pulsa **⋯** y **Desinstalar**. También puedes hacer clic con el botón derecho sobre **TotalTeca 2026** en el menú Inicio y elegir **Desinstalar** (Windows no muestra en el menú Inicio accesos a desinstaladores).
2. Al terminar te pregunta **si quieres borrar también tus ajustes y las copias de seguridad automáticas**. Por defecto está en **No**: pulsa **No** si vas a volver a instalarlo.
3. **Tus catálogos (.tteca) no se borran nunca**, estén donde estén.

## Versión portable

La versión portable no se instala: descomprime el ZIP en una carpeta (o en un pendrive) y abre **TotalTeca.exe**. Funciona en Windows 10 y 11 de 64 bits.

Mientras el archivo **portable.txt** esté junto al programa:

- Los ajustes se guardan en la carpeta **ajustes**, junto al programa, y no en el PC.
- Los catálogos recientes que estén en el mismo pendrive se recuerdan con rutas relativas, así siguen funcionando aunque el pendrive cambie de letra.
- Las copias de seguridad se guardan en la carpeta **Copias de seguridad**, junto al programa.

Estas dos carpetas conservan su nombre en castellano en los dos idiomas, para que el programa las encuentre elijas el idioma que elijas.

Si descomprimes una versión portable nueva al lado de otra carpeta TotalTeca, la nueva hereda sus ajustes.

## Versión instalada

- Ajustes: **%APPDATA%\TotalTeca** (la carpeta de datos de tu usuario de Windows).
- Copias de seguridad: **Documentos\TotalTeca\Copias de seguridad**, en tu carpeta Documentos de verdad (también si la has llevado a otra unidad, por ejemplo **D:\Documentos**).
- Si en la carpeta del programa pones un archivo **portable.txt**, se comporta como portable. El instalador no lo lleva (y lo quita si lo encuentra).

## Mientras trabajas

Los catálogos abiertos se usan desde una copia en la carpeta temporal de Windows (**%TEMP%\TotalTeca**). Se borra sola al cerrar.

## Google Drive

Si usas **Google Drive para escritorio**, tu Drive aparece como una unidad más en Windows: puedes abrir y guardar catálogos y archivos .cba directamente allí.
