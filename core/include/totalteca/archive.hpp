// TotalTeca 2026 – guardar el catálogo comprimido (.tteca: zstd, sin índice de búsqueda) o sin comprimir
// (solo la copia de trabajo).
//
// .ttc  : base de datos SQLite tal cual. Abre y guarda al instante. Más espacio.
// .ttcz : el mismo catálogo compactado y comprimido. Ocupa unas 3–4 veces menos;
//         al abrirlo se descomprime a una copia de trabajo y al guardar se vuelve
//         a comprimir (tarda unos segundos en catálogos grandes).
#pragma once

#include <string>

#include "totalteca/catalog.hpp"

namespace totalteca {

enum class SaveFormat { Uncompressed, Compressed };

// Guarda una copia del catálogo abierto en el formato elegido.
// La copia se escribe primero en un archivo temporal y se sustituye al final,
// para no dejar nunca un catálogo a medias si se corta la luz.
// extra_sql (solo comprimido): órdenes que se ejecutan en la copia antes de comprimirla (los recuentos
// guardados, ver tt_save_as).
void save_catalog_as(Catalog& cat, const std::string& dest_path, SaveFormat fmt, const std::string& extra_sql = "");

// ¿Es un catálogo comprimido? (comprueba el contenido, no la extensión)
bool is_compressed_catalog(const std::string& path);

// Descomprime un .ttcz a una copia de trabajo .ttc.
/// Por dónde va la descompresión en curso (0–1000), o -1 si no hay ninguna.
int decompress_progress();

// Progreso del guardado en curso (0–1000; hasta 500, la copia compacta) o -1 si no hay ninguno.
int save_progress();

// Con rebuild_index = false no se rehace el índice de búsqueda (tablas vacías): se rehace después con
// rebuild_search_index_at, en otro hilo, mientras ya se trabaja con el catálogo.
void decompress_catalog(const std::string& ttcz_path, const std::string& work_ttc_path, bool rebuild_index = true);
// Rehace el índice de búsqueda de la copia de trabajo [work_ttc_path] con una conexión propia.
void rebuild_search_index_at(const std::string& work_ttc_path);

}  // namespace totalteca
