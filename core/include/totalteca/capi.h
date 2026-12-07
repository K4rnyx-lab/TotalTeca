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
TT_API const char* tt_last_error(void);
TT_API void tt_free(char* p);

/* Abrir y cerrar. Abre .ttc directamente; un .ttcz se descomprime a work_path. */
TT_API TTCatalog* tt_open(const char* path);
TT_API TTCatalog* tt_open_compressed(const char* ttcz_path, const char* work_path);
TT_API void tt_close(TTCatalog* c);
/* Guardar copia: compressed = 0 (.ttc) o 1 (.ttcz). Devuelve 0 si va bien. */
TT_API int tt_save_as(TTCatalog* c, const char* dest_path, int compressed);

/* Consultas (JSON). */
TT_API char* tt_stats(TTCatalog* c);   /* {"groups","units","folders","files","bytes"} */
TT_API char* tt_groups(TTCatalog* c);  /* [{"id","parent_id","name","description","units":[ids]}] */
TT_API char* tt_units(TTCatalog* c);   /* [{"id","name","label","serial","filesystem","source_path",...}] */
/* Contenido de una carpeta (parent_id < 0 = raíz de la unidad), carpetas primero. */
TT_API char* tt_children(TTCatalog* c, int64_t unit_id, int64_t parent_id);
TT_API char* tt_path_of(TTCatalog* c, int64_t entry_id); /* "\"Unidad:\\\\carpeta\\\\archivo\"" */

/* Búsqueda. unit_id/within_folder < 0 = sin filtro; extensions = "flac,mp3" o NULL;
 * what: 0 = todo, 1 = solo archivos, 2 = solo carpetas. */
TT_API char* tt_search(TTCatalog* c, const char* query, int64_t unit_id, int64_t within_folder,
                       const char* extensions, int what, int limit);

/* Importar un catálogo de CD Bank. Devuelve {"groups","units","folders","files","bytes","mismatches"}. */
TT_API char* tt_import_cdbank(TTCatalog* c, const char* cba_path);

/* Leer unidades y carpetas.
 * tt_scan_plan lee la ruta y devuelve qué pasaría, sin cambiar nada:
 *   {"label","serial","filesystem","source_path","items","errors",
 *    "match_unit_id" (0 si es nueva), "same_volume":[{"id","name","source_path"}],
 *    "plan":{"added","removed","modified","unchanged","scope_mismatch","warning"} (si hay match)}
 * tt_scan_add la añade como entrada nueva y devuelve su id (o -1).
 * tt_scan_update vuelve a leer la ruta y sustituye la entrada unit_id. Devuelve 0 si va bien. */
TT_API char* tt_scan_plan(TTCatalog* c, const char* path);
TT_API int64_t tt_scan_add(TTCatalog* c, const char* path, const char* name, int64_t group_id);
TT_API int tt_scan_update(TTCatalog* c, const char* path, int64_t unit_id);

/* Informes. kind: "unidades", "lista", "espacio". format: "html", "csv", "txt", "rtf",
 * "xlsx", "docx", "ods", "odt". Para "lista": unit_id, folder_id (< 0 = raíz) y recursive.
 * Devuelve 0 si va bien. */
TT_API int tt_report(TTCatalog* c, const char* kind, const char* format, const char* out_path,
                     int64_t unit_id, int64_t folder_id, int recursive);

#ifdef __cplusplus
}
#endif

#endif /* TOTALTECA_CAPI_H */
