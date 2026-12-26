/* TotalTeca 2026 – interfaz en C del núcleo, para las pantallas (Flutter, dart:ffi).
 *
 * Reglas:
 * - Todas las cadenas son UTF-8.
 * - Las funciones que devuelven char* devuelven JSON (o NULL si hay error) y
 *   el llamador debe liberarlo con tt_free().
 * - Si algo falla, tt_last_error() devuelve el mensaje en castellano
 *   (válido hasta la siguiente llamada en el mismo hilo).
 * - Un mismo catálogo (TTCatalog*) no debe usarse desde dos hilos a la vez.
 */
#ifndef TOTALTECA_CAPI_H
#define TOTALTECA_CAPI_H

#include <stdint.h>

#if defined(_WIN32)
#define TT_API __declspec(dllexport)
#else
#define TT_API __attribute__((visibility("default")))
#endif

#ifdef __cplusplus
extern "C" {
#endif

typedef struct TTCatalog TTCatalog;

TT_API const char* tt_version(void);
// Idioma de informes, avisos y errores del núcleo: 0 = castellano, 1 = inglés (Estados Unidos).
TT_API void tt_set_language(int language);
TT_API const char* tt_last_error(void);
TT_API void tt_free(char* p);

/* Abrir y cerrar. Abre .ttc directamente; un .ttcz se descomprime a work_path. */
TT_API TTCatalog* tt_open(const char* path);
TT_API TTCatalog* tt_open_compressed(const char* ttcz_path, const char* work_path);
/* Como tt_open_compressed, pero con defer_index != 0 deja el índice de búsqueda vacío: hay que llamar
   después a tt_rebuild_index_at(work_path) (en otro hilo; abre su propia conexión) antes de buscar. */
TT_API TTCatalog* tt_open_compressed_ex(const char* ttcz_path, const char* work_path, int defer_index);
/* Rehace el índice de búsqueda de la copia de trabajo work_path. 0 = bien; -1 = error (tt_last_error). */
TT_API int tt_rebuild_index_at(const char* work_path);
/* Progreso de la descompresión en curso (0–1000) o -1 si no hay ninguna; se puede llamar desde otro hilo. */
TT_API int tt_open_progress(void);
/* Progreso del guardado en curso (0–1000; de 0 a 500 es la copia compacta, que se puede medir por el
 * tamaño de «destino.tmp-db») o -1 si no hay ninguno; se puede llamar desde otro hilo. */
TT_API int tt_save_progress(void);

/* Lectura de unidades en curso: elementos leídos hasta ahora (-1 si no se está leyendo) y
   cancelarla (la función que lee termina con el error «Lectura cancelada.» sin cambiar nada). */
TT_API long long tt_scan_progress(void);
/* Al leer unidades, leer también la cabecera de los archivos de audio y vídeo: 0 = no;
 * 1 = duración y calidad (resolución, códecs, canales, frecuencia, bitrate); 2 (por defecto) =
 * también las etiquetas (título, artista, álbum, año, género). Las carátulas nunca se leen. */
TT_API void tt_set_read_media(int level);
/* Al leer unidades: 0 (por defecto) = no leer las carpetas internas del sistema del primer nivel
 * (System Volume Information, $RECYCLE.BIN, RECYCLER, .Trashes, .Spotlight-V100…); 1 = leerlas. */
TT_API void tt_set_include_system(int include);
TT_API void tt_cancel_scan(void);

/* Lectores de CD/DVD/Blu-ray: [{"root","media","blank","profile","profile_name","blank_capacity",
   "audio_tracks","data_tracks","audio_ms","label","readable","name"}]. Fuera de Windows, los lectores USB
   apuntados con tt_usb_drive_attach (mira si hay disco nuevo y lo lee: puede tardar). */
TT_API char* tt_optical_drives(void);
/* Android: lector de CD/DVD/Blu-ray por USB que el sistema no monta. fd = UsbDeviceConnection.getFileDescriptor()
   con la interfaz de almacenamiento ya reclamada; extremos bulk de entrada y salida y número de interfaz. Pregunta qué
   es (INQUIRY) y, si es un lector, lo apunta con la raíz root («/lector-usb/<id>»): tt_optical_drives, tt_volume,
   los escaneos y tt_disc_id lo ven como un lector con su disco. Si es un disco o pendrive con volúmenes NTFS o exFAT
   (que Android no ha montado), los apunta como unidades con las raíces de "volumes" (root, root-2…).
   {"optical","disk","volumes":[…],"vendor","product","root"} */
TT_API char* tt_usb_drive_attach(const char* root, int fd, int ep_in, int ep_out, int interface_number);
/* Igual, con un lector de mentira que lleva dentro la imagen iso_path (pruebas). */
TT_API char* tt_usb_test_attach(const char* root, const char* iso_path);
/* Igual, con un pendrive de mentira que lleva dentro la imagen de disco image_path (pruebas). */
TT_API char* tt_usb_test_attach_disk(const char* root, const char* image_path);
/* Raíces de los volúmenes de los discos USB apuntados: ["/lector-usb/7", …]. */
TT_API char* tt_usb_disk_volumes(void);
/* Lo que hay directamente dentro de path en un disco virtual (lectores y discos USB de Android):
   [{"name","dir","size"}], o null si path no es de un disco virtual. */
TT_API char* tt_list_virtual_dir(const char* path);
/* ¿Disco o carpeta de vídeo? "dvd", "bluray", "hddvd", "vcd", "files" (archivos de vídeo sueltos) o "" (ver
   video_disc_kind en scanner.hpp; también los lectores USB). */
TT_API char* tt_video_disc_kind(const char* path);
/* ¿Disco de juego? "Plataforma|serie" o "" (ver game_disc_kind en scanner.hpp). */
TT_API char* tt_game_disc_kind(const char* path);
/* Se ha desconectado: lo quita (y su disco). */
TT_API void tt_usb_drive_detach(const char* root);
/* Expulsa un CD/DVD o quita con seguridad un pendrive o disco USB ("E:\"). 0 = bien; -1 = ver tt_last_error. */
TT_API int tt_eject(const char* root);
/* Comentario de un archivo o carpeta. */
TT_API int tt_set_comment(TTCatalog* c, int64_t entry_id, const char* comment);
/* Propiedades de audio/vídeo de un archivo ("clave=valor" por líneas, como en el JSON "media"). */
TT_API int tt_set_media(TTCatalog* c, int64_t entry_id, const char* media);
/* Código de barras de una unidad. */
TT_API int tt_unit_set_barcode(TTCatalog* c, int64_t unit_id, const char* barcode);
/* Identificador de MusicBrainz del CD de audio de la unidad ("E:\"); "" si no hay CD de audio
   (o fuera de Windows). Liberar con tt_free. */
TT_API char* tt_disc_id(const char* root);
/* Nombres alternativos de un archivo o carpeta, uno por línea (sustituyen a los que tuviera). */
TT_API int tt_set_aliases(TTCatalog* c, int64_t entry_id, const char* aliases);
TT_API void tt_close(TTCatalog* c);
/* Guardar copia: compressed = 0 (.ttc) o 1 (.ttcz). Devuelve 0 si va bien. */
TT_API int tt_save_as(TTCatalog* c, const char* dest_path, int compressed);

/* Grupos. tt_group_add crea un grupo (parent_id <= 0 = en la raíz) y devuelve su id (o -1).
 * tt_group_add_unit pone una unidad también en ese grupo. Devuelve 0 si va bien. */
TT_API int64_t tt_group_add(TTCatalog* c, const char* name, int64_t parent_id);
TT_API int tt_group_add_unit(TTCatalog* c, int64_t unit_id, int64_t group_id);

/* Cambios en el catálogo (cada uno todo o nada; 0 si va bien). Solo cambian el
 * catálogo: nunca tocan los archivos de los discos.
 * kind: "grupo", "unidad" o "entrada" (carpeta o archivo). */
TT_API int tt_rename(TTCatalog* c, const char* kind, int64_t id, const char* name);
TT_API int tt_delete_unit(TTCatalog* c, int64_t unit_id);
/* with_units = 0: las unidades del grupo (y subgrupos) pasan a «Sin grupo»; 1: se borran. */
TT_API int tt_delete_group(TTCatalog* c, int64_t group_id, int with_units);
/* Borra una carpeta con todo su contenido, o un archivo. */
TT_API int tt_delete_entry(TTCatalog* c, int64_t entry_id);
/* Copia una unidad (folder_id < 0) o solo una carpeta suya, con todo su contenido, de
 * src a dst (puede ser el mismo catálogo), en el grupo group_id (< 0 = sin grupo) y con
 * el nombre name (NULL o "" = el de la unidad o carpeta). Una carpeta pasa a ser una
 * unidad nueva cuya «carpeta leída» es esa carpeta. Devuelve el id de la unidad nueva. */
TT_API int64_t tt_copy_unit(TTCatalog* src, TTCatalog* dst, int64_t unit_id, int64_t folder_id, int64_t group_id,
                            const char* name);
/* Junta en la unidad into_unit de dst el contenido de la unidad unit_id de src (o solo el de su carpeta
 * folder_id, si es >= 0). Las carpetas con el mismo nombre se juntan; de un archivo que está en las dos se
 * queda el más reciente; lo demás se añade. src no cambia. Devuelve {"added","replaced","kept"}
 * (archivos añadidos, sustituidos por uno más reciente y que se quedan como estaban). */
TT_API char* tt_merge_unit(TTCatalog* src, TTCatalog* dst, int64_t unit_id, int64_t folder_id, int64_t into_unit);
/* Como tt_merge_unit, pero dentro de la carpeta into_folder de la unidad into_unit (si es >= 0; si no, en su
 * raíz). Con src == dst y la misma unidad, solo vale para una carpeta y no dentro de sí misma. */
TT_API char* tt_merge_into(TTCatalog* src, TTCatalog* dst, int64_t unit_id, int64_t folder_id, int64_t into_unit,
                           int64_t into_folder);
/* Deja la unidad solo en ese grupo (group_id < 0 = «Sin grupo»). */
TT_API int tt_unit_set_group(TTCatalog* c, int64_t unit_id, int64_t group_id);
/* Mueve un grupo dentro de otro (parent_id < 0 = al primer nivel). */
TT_API int tt_group_set_parent(TTCatalog* c, int64_t group_id, int64_t parent_id);

/* Consultas (JSON). */
TT_API char* tt_stats(TTCatalog* c);   /* {"groups","units","folders","files","bytes","created"} */
/* [{"id","parent_id","name","description","units":[ids],"direct_units":[ids]}]
 * units = las del grupo y sus subgrupos; direct_units = solo las puestas en ese grupo. */
TT_API char* tt_groups(TTCatalog* c);
/* Orden manual del árbol: kind "group" o "unit"; ids, uno por línea, en el orden deseado
   (reciben 1, 2, 3…). Grupos y unidades traen ese número en "order" (0 = sin orden propio). */
TT_API int tt_set_order(TTCatalog* c, const char* kind, const char* ids);
TT_API char* tt_units(TTCatalog* c);   /* [{"id","name","label","serial","filesystem","source_path",...}] */
/* Cada unidad trae también "video_disc": "dvd" (DVD-Vídeo, carpeta VIDEO_TS), "bluray" (BDMV), "vcd"
 * (Video CD o Super Video CD: MPEGAV, MPEG2, SVCD, VCD) o "" (no es un disco de vídeo). */
/* Contenido de una carpeta (parent_id < 0 = raíz de la unidad), carpetas primero. */
TT_API char* tt_children(TTCatalog* c, int64_t unit_id, int64_t parent_id);
/* Un archivo o carpeta por su id: {"id","unit_id","parent_id","is_dir","name",...} (para subir a sus padres). */
TT_API char* tt_entry(TTCatalog* c, int64_t entry_id);
/* Contenido de una carpeta con todas sus subcarpetas: {"folders","files","bytes"}. */
TT_API char* tt_folder_totals(TTCatalog* c, int64_t entry_id); /* {"folders","files","bytes","newest"} */
/* Fecha (Unix) del archivo más reciente de una unidad: {"newest"}. */
TT_API char* tt_unit_newest(TTCatalog* c, int64_t unit_id);
TT_API char* tt_path_of(TTCatalog* c, int64_t entry_id); /* "\"Unidad:\\\\carpeta\\\\archivo\"" */

/* Búsqueda. unit_id/within_folder < 0 = sin filtro; extensions = "flac,mp3" o NULL;
 * what: 0 = todo, 1 = solo archivos, 2 = solo carpetas. */
TT_API char* tt_search(TTCatalog* c, const char* query, int64_t unit_id, int64_t within_folder,
                       const char* extensions, int what, int limit);
/* Igual, con tamaño mínimo y máximo en bytes (< 0 = sin límite). */
TT_API char* tt_search_ex(TTCatalog* c, const char* query, int64_t unit_id, int64_t within_folder,
                          const char* extensions, int what, int limit, int64_t min_size, int64_t max_size);

/* Igual, y además solo lo que lleve todas las etiquetas de tag_ids ("2,5"; NULL o "" = sin filtro)
 * y una valoración de al menos min_rating estrellas (0 = sin filtro). Con alguno de esos dos
 * filtros, query puede ir vacía: salen todas las carpetas y archivos que los cumplan. */
TT_API char* tt_search_marks(TTCatalog* c, const char* query, int64_t unit_id, int64_t within_folder,
                             const char* extensions, int what, int limit, int64_t min_size, int64_t max_size,
                             const char* tag_ids, int min_rating);

/* Etiquetas propias («Favoritos», «Revisar»…) de unidades, carpetas y archivos, y valoración.
 * En tt_units, tt_children, tt_entry y las búsquedas cada elemento lleva "rating" (0 = sin
 * valorar, 1–5 estrellas) y "tags" ([ids]). Las notas de una unidad son su "description".
 * tt_tags: [{"id","name","color" (ARGB; 0 = por defecto),"uses"}], por nombre.
 * tt_tag_add devuelve el id (o -1; falla si ya hay una con ese nombre, sin mirar mayúsculas).
 * tt_tag_delete la quita también de todo lo que la llevaba.
 * items: un elemento por línea, «unit id» o «entry id» (carpeta o archivo); varios a la vez.
 * tt_set_tag: on = 1 la pone, 0 la quita. tt_set_rating: 0–5. Devuelven 0 si va bien. */
TT_API char* tt_tags(TTCatalog* c);
TT_API int64_t tt_tag_add(TTCatalog* c, const char* name, int64_t color);
TT_API int tt_tag_update(TTCatalog* c, int64_t tag_id, const char* name, int64_t color);
TT_API int tt_tag_delete(TTCatalog* c, int64_t tag_id);
TT_API int tt_set_tag(TTCatalog* c, const char* items, int64_t tag_id, int on);
TT_API int tt_set_rating(TTCatalog* c, const char* items, int rating);
TT_API int tt_unit_set_notes(TTCatalog* c, int64_t unit_id, const char* notes);

/* Importar un catálogo de CD Bank. Devuelve {"groups","units","folders","files","bytes","mismatches",
 * "aliases","borrowers","loans"}. */
TT_API char* tt_import_cdbank(TTCatalog* c, const char* cba_path);
/* Exporta el catálogo a un .cba de CD Bank (se cuenta por unidades, como tt_import_cdbank, y se
 * cancela con tt_cancel_scan). Devuelve lo exportado y lo que CD Bank no tiene:
 * {"groups","units","folders","files","aliases","borrowers","loans","locations","specimens",
 *  "lost_entry_comments","lost_tags","lost_ratings","lost_media","lost_folder_aliases",
 *  "lost_extra_aliases","lost_unit_aliases","lost_borrower_contacts","lost_location_descriptions",
 *  "unmapped_chars","truncated"}. */
TT_API char* tt_export_cdbank(TTCatalog* c, const char* cba_path);
/* «Reparar nombres mal leídos»: nombres en UTF-8 que se leyeron como Windows-1252 («SÃ©nÃ©gal»).
 * tt_name_repairs: lo que se puede reparar, [{"kind","id","where","what","from","to","guessed"}]
 * (kind: "grupo", "unidad", "etiqueta", "entrada" o "alias"; guessed = letra perdida reconstruida).
 * tt_repair_names: repara las líneas «kind:id» de [only] (NULL o "" = todo); devuelve cuántos, o -1. */
TT_API char* tt_name_repairs(TTCatalog* c);
TT_API int64_t tt_repair_names(TTCatalog* c, const char* only);

/* Leer unidades y carpetas.
 * tt_scan_plan lee la ruta y devuelve qué pasaría, sin cambiar nada:
 *   {"label","serial","filesystem","source_path","items","errors",
 *    "match_unit_id" (0 si es nueva), "same_volume":[{"id","name","source_path"}],
 *    "plan":{"added","removed","modified","unchanged","scope_mismatch","warning"} (si hay match)}
 * tt_scan_add la añade como entrada nueva y devuelve su id (o -1).
 * tt_scan_update vuelve a leer la ruta y sustituye la entrada unit_id. Devuelve 0 si va bien. */
TT_API char* tt_scan_plan(TTCatalog* c, const char* path);
/* Datos del volumen que contiene la ruta, sin leer su contenido (rápido):
 * {"root","label","serial","filesystem","capacity","free"}. Sirve para encontrar
 * dónde está conectada ahora una unidad catalogada (por su número de serie). */
TT_API char* tt_volume_of(const char* path);
/* Unidades que conoce el sistema y no se pueden leer desde aquí (Android): una por línea,
   "raíz\tetiqueta\tnúmero de serie\ttipo de soporte\texterna(0/1)". Sustituye a las anteriores; "" las quita. */
TT_API int tt_set_volume_hints(const char* lines);
TT_API int64_t tt_scan_add(TTCatalog* c, const char* path, const char* name, int64_t group_id);
TT_API int tt_scan_update(TTCatalog* c, const char* path, int64_t unit_id);
/* Igual, leyendo las carpetas de «only» (una por línea; "" = toda la unidad) y guardándolas como la
 * nueva selección de la unidad. NULL = las que ya tenía. */
TT_API int tt_scan_update_ex(TTCatalog* c, const char* path, int64_t unit_id, const char* only);
/* Igual, pero solo con las carpetas de «only» (rutas relativas a path, una por línea,
 * con todo su contenido). La unidad recuerda la selección («only_paths» en tt_units) y
 * tt_scan_update vuelve a leer solo esas carpetas. NULL o "" = todo. */
TT_API char* tt_scan_plan_ex(TTCatalog* c, const char* path, const char* only);
TT_API int64_t tt_scan_add_ex(TTCatalog* c, const char* path, const char* name, int64_t group_id,
                              const char* only);
/* Añade una unidad de CD de audio (soporte 5) sin leer ningún disco, con los datos de un disco buscado (por
 * ejemplo, en MusicBrainz): pistas «Pista 01», «Pista 02»… (extensión cda), como al leer un CD de audio, con la
 * duración de track_ms (milisegundos, una pista por línea, en orden) y el tamaño de su audio (75 sectores de
 * 2352 bytes por segundo = 176 400 bytes/s). Sin número de serie ni ruta de origen: para actualizarla hay que
 * meter el disco y elegir el lector. group_id <= 0 = sin grupo. Devuelve el id de la unidad (o -1). */
TT_API int64_t tt_add_audio_cd(TTCatalog* c, const char* name, int64_t group_id, const char* track_ms);
/* Añade una unidad sin leer nada, para algo físico que no se lee en una unidad: media_type 8 = juego (cartucho,
 * disco o caja), 9 = libro o revista en papel, 10 = película (DVD, Blu-ray, VHS…). Sin archivos, número de serie ni ruta de origen; notes = sus notas
 * (datos de la ficha). group_id <= 0 = sin grupo. Devuelve el id de la unidad (o -1). */
TT_API int64_t tt_add_item(TTCatalog* c, const char* name, int64_t group_id, int media_type, const char* notes);

/* Informes. kind: "unidades", "lista", "espacio". format: "html", "csv", "txt", "rtf",
 * "xlsx", "docx", "ods", "odt". Para "lista": unit_id, folder_id (< 0 = raíz) y recursive.
 * Devuelve 0 si va bien. */
TT_API int tt_report(TTCatalog* c, const char* kind, const char* format, const char* out_path,
                     int64_t unit_id, int64_t folder_id, int recursive);
/* Igual que tt_report, con la forma de la «lista» con subcarpetas. layout 0: lista con
 * una columna «Carpeta» en cada fila; 1: en árbol (cada carpeta en negrita con el tamaño
 * de su contenido y, debajo y con sangría, sus archivos y subcarpetas). En CSV siempre 0. */
/* Informe de lo seleccionado en uno o varios catálogos. [names]: nombre de cada catálogo, uno por línea.
   [items]: una línea por elemento: «índice_catálogo tipo id», con tipo catalog, group, ungrouped, unit,
   folder o file. layout 1 = en árbol (con sangría), 0 = en lista con columna «Ruta». */
TT_API int tt_report_selection(TTCatalog** cats, const char* names, int ncats, const char* items, const char* format,
                               const char* out_path, int layout);
TT_API int tt_report_ex(TTCatalog* c, const char* kind, const char* format, const char* out_path,
                        int64_t unit_id, int64_t folder_id, int recursive, int layout);
/* «unidades» o «espacio» solo con las unidades [unit_ids] ("3,7,9"; NULL o "" = todas). */
TT_API int tt_report_units(TTCatalog* c, const char* kind, const char* format, const char* out_path,
                           const char* unit_ids);

/* Duplicados (solo los busca: no borra nada).
 * what: suma de 1 = mismo nombre y tamaño, 2 = solo mismo tamaño, 4 = carpetas duplicadas.
 * min_size: tamaño mínimo en bytes de archivos y carpetas (<= 0 = cualquiera, sin contar los de 0 bytes).
 * size_only_min: con «solo mismo tamaño», tamaño mínimo de esos archivos (< 0 = 100 MB).
 * unit_ids: "3,7,9" (NULL o "" = todas las unidades). max_groups: 0 = sin límite (se quedan los
 * grupos que más espacio liberan).
 * Devuelve {"groups_found","total_wasted","duplicate_items","groups":[{"kind" ("name_size", "size" o
 * "folder"),"name","size","files","wasted","items":[{"entry_id","unit_id","unit_name","parent_id",
 * "path","relative","size","mtime","files"}]}]}. */
TT_API char* tt_duplicates(TTCatalog* c, int what, int64_t min_size, int64_t size_only_min, const char* unit_ids,
                           int max_groups);
/* Informe de duplicados con las mismas opciones (sin límite de grupos). layout 1 = en árbol (cada
 * grupo en negrita y sus copias debajo), 0 = una fila por copia; en CSV siempre 0. */
TT_API int tt_report_duplicates(TTCatalog* c, int what, int64_t min_size, int64_t size_only_min,
                                const char* unit_ids, const char* format, const char* out_path, int layout);

/* Filtro de archivos como en Windows para Buscar (tt_search_marks), duplicados, estadísticas e informes
 * «lista» y de lo seleccionado del catálogo: "*.mp3 *.flac", "mp3, .flac", "queen*.flac", "-*.tmp" (excepto),
 * "*." (sin extensión); * = cualquier texto, ? = una letra, sin distinguir mayúsculas ni tildes. Solo afecta a
 * los archivos. Se queda puesto hasta que se cambie: NULL o "" lo quita. En la consulta de tt_search_marks
 * las palabras así (*.mp3, -*.tmp) también filtran. */
TT_API void tt_set_name_filter(TTCatalog* c, const char* text);

/* Estadísticas detalladas para la pantalla «Estadísticas» (consultas agregadas):
 * {"groups","units","folders","files","bytes",
 *  "categories":[{"key":"video|audio|image|document|archive|program|other","files","bytes",...}],
 *  "extensions":[...hasta 30: las 15 con más bytes y las 15 con más archivos; "key" = extensión],
 *  "media":[{"id"=tipo de soporte,"bluray","key","units","files","bytes"}],
 *  "by_group":[{"id","key"=nombre,"units","files","bytes"}] (grupos de primer nivel; id 0 = «Sin grupo»),
 *  "years":[{"id"=año (0 = sin fecha),"files","bytes"}],
 *  "largest_units":[{"id","name","media_type","bluray","files","bytes","capacity"}] (las 10 mayores)} */
TT_API char* tt_stats_detail(TTCatalog* c);
/* Informe de estadísticas (todos los apartados, barras por tamaño) en el formato pedido. */
TT_API int tt_report_stats(TTCatalog* c, const char* format, const char* out_path);
/* Igual, con los apartados elegidos (bits: 1 totales, 2 tipos de archivo, 4 extensiones, 8 soportes,
 * 16 grupos, 32 años, 64 unidades más grandes) y las barras y el orden por número de archivos
 * (by_files != 0) o por tamaño. Word, LibreOffice Writer, RTF, HTML y texto llevan la columna «Gráfico». */
TT_API int tt_report_stats_ex(TTCatalog* c, const char* format, const char* out_path, unsigned sections, int by_files);
/* Igual, con el gráfico de cada apartado tal como se ve en pantalla (PNG dibujados por la ventana). images: una
 * línea por gráfico, "bit<TAB>ancho<TAB>alto<TAB>ruta del PNG" (ancho y alto en píxeles, dibujado al doble).
 * Word, LibreOffice Writer, RTF y HTML los llevan debajo del título de cada apartado (y entonces no la
 * columna de barras); texto lleva las barras; Excel, Calc y CSV, solo cifras. */
TT_API int tt_report_stats_img(TTCatalog* c, const char* format, const char* out_path, unsigned sections, int by_files,
                               const char* images);
/* Informe de una tabla cualquiera hecha por la ventana (p. ej. los datos de un disco de MusicBrainz), en el
 * formato pedido, sin catálogo. spec: una línea por elemento, campos separados por tabulador:
 *   T título · S subtítulo · H encabezados… · A alineación (1 = a la derecha, por columna)…
 *   R celdas… (fila) · B celdas… (fila en negrita) · X celdas… (totales) · N nota
 *   I ancho alto ruta-del-PNG (imagen en una fila propia debajo de la última fila; Word, Writer, RTF y HTML)
 * Las celdas no pueden llevar tabuladores ni saltos de línea. */
TT_API int tt_report_table(const char* spec, const char* format, const char* out_path);
/* Ubicaciones (dónde está guardado cada disco). Solo cambian el catálogo. tt_units da
 * "location" (nombre) y "location_id" (0 = sin ubicación) de cada unidad.
 * tt_locations: [{"id","name","description","units"}] (units = cuántas unidades hay en ella), por nombre. */
TT_API char* tt_locations(TTCatalog* c);
TT_API int64_t tt_location_add(TTCatalog* c, const char* name, const char* description); /* id o -1 */
TT_API int tt_location_update(TTCatalog* c, int64_t id, const char* name, const char* description);
/* Borra la ubicación; sus unidades se quedan sin ubicación. */
TT_API int tt_location_delete(TTCatalog* c, int64_t id);
/* Pone la unidad en esa ubicación (location_id <= 0 = sin ubicación). */
TT_API int tt_unit_set_location(TTCatalog* c, int64_t unit_id, int64_t location_id);

/* Personas a las que se prestan discos.
 * tt_borrowers: [{"id","name","contact","notes","active","loans"}] (préstamos activos y en total). */
TT_API char* tt_borrowers(TTCatalog* c);
TT_API int64_t tt_borrower_add(TTCatalog* c, const char* name, const char* contact, const char* notes);
TT_API int tt_borrower_update(TTCatalog* c, int64_t id, const char* name, const char* contact, const char* notes);
/* Falla si la persona tiene préstamos (activos o en el historial). */
TT_API int tt_borrower_delete(TTCatalog* c, int64_t id);

/* Préstamos. Fechas "aaaa-mm-dd"; lent_at NULL o "" = hoy. Devuelve el id del préstamo o -1
 * (p. ej. si la unidad ya está prestada). */
TT_API int64_t tt_lend(TTCatalog* c, int64_t unit_id, int64_t borrower_id, const char* lent_at, int days,
                       const char* notes);
/* Marca el préstamo como devuelto (returned_at NULL o "" = hoy). */
TT_API int tt_loan_return(TTCatalog* c, int64_t loan_id, const char* returned_at);
/* Cambia la fecha de devolución prevista y las notas. */
TT_API int tt_loan_update(TTCatalog* c, int64_t loan_id, const char* due_at, const char* notes);
/* Tipo de préstamo: 0 = lo presté yo (a la persona), 1 = me lo prestó la persona (CD Bank: «de»). */
TT_API int tt_loan_set_direction(TTCatalog* c, int64_t loan_id, int direction);
/* Borra un préstamo (también del historial). */
TT_API int tt_loan_delete(TTCatalog* c, int64_t loan_id);
/* which: 0 = activos (por fecha de devolución), 1 = vencidos (activos con plazo anterior a as_of;
 * as_of NULL o "" = hoy), 2 = historial de unit_id, 3 = todos (del más reciente al más antiguo).
 * [{"id","unit_id","unit_name","borrower_id","borrower_name","lent_at","due_at","returned_at" (null si
 * sigue prestado),"notes","direction" (0 = lo presté, 1 = me lo prestaron),"overdue"}] (overdue = activo y con el plazo vencido hoy). */
TT_API char* tt_loans(TTCatalog* c, int which, int64_t unit_id, const char* as_of);

/* Exporta ubicaciones, personas, la ubicación de cada unidad y los préstamos a Excel o CSV
 * (format "xlsx" o "csv"): una hoja con columna «Tipo» que se puede editar y volver a importar. */
TT_API int tt_loans_export(TTCatalog* c, const char* format, const char* out_path);
/* Importa un .xlsx o .csv así (se reconoce por el contenido). apply = 0: solo dice qué haría, sin
 * cambiar nada; 1: lo hace (todo o nada). Las unidades se asocian por nombre y número de serie.
 * {"add","update","same","skip","actions":[{"kind" ("location","borrower","unit","loan"),
 *  "action" ("add","update","same","skip"),"name","detail","row"}]} */
TT_API char* tt_loans_import(TTCatalog* c, const char* path, int apply);

/* Compara una unidad catalogada con lo que hay ahora en path (solo sus carpetas elegidas, si las
 * tiene), sin cambiar el catálogo. Se puede cancelar con tt_cancel_scan.
 * {"unit_id","unit_name","path","items","errors","scope_mismatch","warning","unchanged","unchanged_bytes",
 *  "added":[{"path","is_dir","size","mtime"}] (lo del disco),"removed":[igual, con lo del catálogo],
 *  "changed":[{"path","size_before","size_now","mtime_before","mtime_now"}],"same":[como "added"] (iguales),
 *  "added_count","removed_count","changed_count","truncated"}
 * Cada lista llega como mucho a 100.000 elementos (truncated = true si hay más). */
TT_API char* tt_compare_unit(TTCatalog* c, const char* path, int64_t unit_id);

/* Deshacer y rehacer (Ctrl+Z / Ctrl+Y). tt_undo_enable empieza a anotar los cambios en
 * log_path (archivo aparte, junto a la copia de trabajo; se borra al cerrar) y guarda como
 * mucho max_steps pasos. tt_undo_begin empieza un paso: lo que cambie hasta el siguiente
 * begin se deshace junto. tt_undo/tt_redo devuelven el nombre del paso ("" si no había
 * ninguno; NULL si falla). tt_undo_state: {"undo","redo","undo_count","redo_count"}. */
TT_API int tt_undo_enable(TTCatalog* c, const char* log_path, int max_steps);
TT_API int tt_undo_begin(TTCatalog* c, const char* label);
TT_API int tt_undo_pause(TTCatalog* c);
TT_API char* tt_undo(TTCatalog* c);
TT_API char* tt_redo(TTCatalog* c);
TT_API char* tt_undo_state(TTCatalog* c);

/* Huellas de un archivo de ROM: {"size","crc32","md5","sha1","inner","zip","partial"}. Un .zip con una sola ROM da
 * el CRC32 y el tamaño de su cabecera (zip = true); un archivo de más de max_bytes (> 0) no se lee: solo su tamaño
 * (partial = true). Liberar con tt_free. */
TT_API char* tt_rom_hashes(const char* path, int64_t max_bytes);
/* Busca una ROM por sus huellas en los DAT (No-Intro, Redump; .dat o .xml) de una carpeta: [{"dat","game",
 * "description","rom","status","by"}]. Los DAT leídos se guardan en memoria mientras no cambien. size < 0 = sin
 * tamaño. Liberar con tt_free. */
TT_API char* tt_dat_find(const char* folder, const char* crc32, const char* md5, const char* sha1, int64_t size);

#ifdef __cplusplus
}
#endif

#endif /* TOTALTECA_CAPI_H */
