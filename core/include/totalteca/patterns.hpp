// TotalTeca 2026 – filtro de archivos por nombre o extensión, como en Windows.
//
// Pedido por el usuario el 18/12/2026 para Buscar, Duplicados, Informes y Estadísticas:
//   *.mp3            archivos con esa extensión          *.mp?      .mp3, .mp4...
//   mp3  .mp3        igual que *.mp3 (en los campos)     queen*.flac  nombre completo
//   -*.tmp           excepto esos                        *.         archivos sin extensión
// «*» vale por cualquier texto y «?» por una letra. Sin distinguir mayúsculas ni tildes.
// Solo se aplica a los archivos: las carpetas no se filtran.
#pragma once

#include <string>
#include <vector>

namespace totalteca {

struct NameFilter {
    std::vector<std::string> include;  // patrones plegados (minúsculas, sin tildes) sobre el nombre completo
    std::vector<std::string> exclude;

    bool empty() const { return include.empty() && exclude.empty(); }
    // ¿Pasa el filtro un archivo con este nombre?
    bool matches(const std::string& name) const;
    // Condición SQL que empieza por " AND " ("" si no hay filtro). Las carpetas pasan siempre si
    // keep_folders; si no, con patrones de «solo estos» quedan fuera. also_exts: extensiones (sin punto,
    // en minúsculas) que también valen como «solo estas» (las categorías de Buscar). Necesita tt_fold
    // (register_fold_function) si algún patrón no es una extensión sola.
    std::string sql(const std::string& name_col = "name", const std::string& ext_col = "ext",
                    const std::string& dir_col = "is_dir", bool keep_folders = true,
                    const std::vector<std::string>& also_exts = {}) const;
    // «*.mp3, *.flac; excepto *.tmp», para los subtítulos de los informes.
    std::string describe() const;
};

// Campo de extensiones o de patrones: separados por comas, punto y coma o espacios ("entre comillas"
// si llevan espacios). mp3 y .mp3 = *.mp3; - delante = excepto.
NameFilter parse_name_filter(const std::string& text);
// Barra de Buscar: saca de la consulta las palabras que son patrones de Windows (con * o ? y un punto:
// *.mp3, queen*.flac, -*.tmp), las añade a f y devuelve el resto del texto.
std::string take_name_patterns(const std::string& query, NameFilter& f);
// * y ? sobre UTF-8 (? = un carácter), sin clases [ ].
bool glob_match(const std::string& pattern, const std::string& text);
// Registra la función SQL tt_fold(texto): minúsculas y sin tildes (como fold_name).
void register_fold_function(void* db);

}  // namespace totalteca
