# Formato .cba de CD Bank Cataloguer 2.8 (para «Exportar a CD Bank»)

Sacado de la muestra creada en CD Bank el 17/12/2026 con dos pendrives de prueba
(`core/tests/cdbank/muestra.cba`; en esa copia, `v.dat` va sin los datos de registro).

## Contenedor
zlib de: byte 34 + «CBA This file is a cdbank archive.» + byte 0 + uint32 nº de partes;
por parte, nombre Pascal en 24 bytes + uint32 tamaño; luego las partes seguidas.
Orden de la muestra: v.dat, cd.dat, group.dat, borrower.dat, loans.dat, location.dat,
specimen.dat, ag.dat y, por disco N, folders_N.dat, files_N.dat, tags_N.dat.

## Tablas («Ver» + double 1.7 + nº de campos + campos + filas)
Tipos: 1 cadena (uint32 long. + bytes cp1252 con 0 final), 2 int16, 3 int32, 5 bool,
6 double, 9 fecha (ordinal de días, 01/01/0001 = 1), 11 fecha y hora (ms desde 01/01/0001,
día 1), 14 memo (uint32 long. + bytes, sin 0 final), 21 int64. Los no-cadena llevan 1 byte
de presencia y ocupan su tamaño aunque estén vacíos.

- **v.dat**: Vmj «2», C (int32), Rn y Rc (datos de registro cifrados: no copiarlos nunca).
- **cd.dat** (discos): Id, Volume_Label, Name, Heading_ID (grupo principal), CD_SN (int32 con
  signo), File_System, Descript (memo; único comentario de CD Bank), Loading_Date (fecha),
  Used_Size, Free_Space, FoldersCount, CDType (3 = extraíble), HaveTags (1 si hay alias),
  DriveL (letra en ASCII, 69 = E), HaveBodies, Last_Modify, Cover_Image_FN, Location_ID
  (−1 = ninguna), Adding_Mode, Barcode, Price (double), CDDB_ID, Track_Count, PreSize
  (capacidad), Code, CodeFlag (1 si hay Code), GID.
- **group.dat**: Id, Name, Create_Date, Disk_Count y Disks_Size (solo de su grupo principal),
  Parent (0 = raíz), Descript (CD Bank no deja escribirlo), Last_Modify, GID.
- **ag.dat** (grupos extra): Id, Group_Id, Disk_Id, Last_Modify, GID.
- **borrower.dat**: ID, Name (solo el nombre), Last_Modify, GID.
- **loans.dat**: ID, CD_ID, Loan_Type (0 = prestado «a», 1 = prestado «de»), Borrower_ID,
  Date_Start, Date_Max_Return, Date_Complete (vacío = sin devolver), Comment, Specimen_ID,
  Last_Modify, GID.
- **location.dat**: ID, Name, Last_Modify, GID.
- **specimen.dat** (ejemplares): ID, ID_Disk, Specimen_Code.
- **folders_N.dat**: ID, Parent_ID (0 = raíz), Folder_Name, Attr, Folder_Date, Size,
  Sub_Folders, Sub_Files (directos).
- **files_N.dat**: ID, Folder_ID, Name, Size, File_Date, Attr, UF (1 si tiene alias),
  Id_in_FS, CRC32, Virt.
- **tags_N.dat** (alias de archivos): Id, Id_Parent (ID del archivo), Folder, TagType,
  Value_Str. Las carpetas no admiten alias en la ventana de CD Bank.

## Lo que CD Bank no tiene
Comentarios de grupos (no se pueden escribir), de carpetas y de archivos; etiquetas,
valoraciones, datos multimedia, personas con teléfono o correo.
