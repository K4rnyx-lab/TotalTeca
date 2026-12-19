// TotalTeca 2026 – informes.
//
// Plantillas equivalentes a las de CD Bank («Informe por discos», «Exportar lista
// de archivos», «Espacio de disco usado») sin sus fallos: cada dato en su
// columna con encabezado, unidades visibles, totales en una fila final,
// caracteres siempre correctos y textos en castellano.
#pragma once

#include <cstdint>
#include <optional>
#include <set>
#include <string>
#include <vector>

#include "totalteca/analysis.hpp"
#include "totalteca/catalog.hpp"
#include "totalteca/text.hpp"

namespace totalteca {

enum class CaseMode { Original, Sentence, Title, Upper };
enum class AccentMode { Original, NoAccents /* mantiene la ñ */, NoMarks };
enum class EnyeAs { N, NY };

struct TextOptions {
    CaseMode case_mode = CaseMode::Original;
    AccentMode accents = AccentMode::Original;
    EnyeAs enye = EnyeAs::N;
    SizeBase size_base = SizeBase::Decimal;
    NumberFormat numbers{};
    std::string date_format = in_english() ? "mm/dd/aaaa" : "dd/mm/aaaa";  // también aaaammdd, ddmmaa, aaaa-mm-dd, mm/dd/aaaa...
};

// Transformaciones de texto (UTF-8), también usadas al renombrar archivos.
std::string apply_case(const std::string& utf8, CaseMode mode);
std::string strip_marks(const std::string& utf8, AccentMode mode, EnyeAs enye = EnyeAs::N);
std::string format_date(int64_t unix_secs, const std::string& pattern);

enum class FileCategory { Folder, Music, Image, Video, Archive, Document, Text, Source, Executable, Other };
FileCategory category_of(const std::string& ext, bool is_dir = false);
std::string type_label(const std::string& ext, bool is_dir = false);  // "Audio FLAC", "Imagen JPG", "Carpeta"...

struct ReportTable {
    std::string title;
    std::string subtitle;  // «Generado el 07/12/2026 por TotalTeca 2026»
    std::vector<std::string> headers;
    std::vector<bool> right_align;
    std::vector<std::vector<std::string>> rows;
    std::vector<std::string> totals;  // vacío = sin fila de totales
    std::vector<std::string> notes;   // p. ej. qué unidades de tamaño se usan
    // Opcionales (vacíos = no se usan): nivel de sangría de la primera columna y
    // filas en negrita (carpetas del informe en árbol).
    std::vector<int> row_levels;
    std::vector<bool> row_bold;
    bool bold_row(size_t i) const { return i < row_bold.size() && row_bold[i]; }
    // Opcional: barra de cada fila (0..1; negativo = sin barra). Si hay alguna, los informes de
    // Word, LibreOffice Writer, RTF, HTML y texto añaden al final la columna [bar_header] con
    // la barra dibujada; Excel, Calc y CSV solo llevan las cifras.
    std::vector<double> row_bar;
    std::string bar_header = "Gráfico";
    int bar_column = -1;  // interno: columna donde se dibuja (la pone el exportador)
    // Opcional: imágenes PNG (p. ej. los gráficos de Estadísticas tal como se ven en pantalla), cada una
    // en una fila propia justo debajo de la fila [row]. Word, LibreOffice Writer, RTF y HTML las llevan
    // (y entonces no la columna de barras); texto, CSV, Excel y Calc, no.
    struct Image {
        size_t row = 0;
        std::string png;           // bytes del archivo PNG
        int width = 0, height = 0;  // en píxeles (dibujadas al doble de resolución: se muestran a la mitad)
    };
    std::vector<Image> images;
};

struct UnitsReportOptions {
    std::optional<int64_t> group_id;  // solo este grupo (y sus subgrupos)
    bool group_name_every_row = false;
    std::set<int64_t> only_units;  // vacío = todas; si no, solo estas (elegidas en el árbol de Informes)
};
ReportTable report_units(Catalog& cat, const UnitsReportOptions& opt, const TextOptions& txt);

struct ListingOptions {
    int64_t unit_id = 0;
    std::optional<int64_t> folder_id;  // vacío = raíz de la unidad
    bool recursive = false;            // CD Bank solo lista el nivel actual
    bool col_size = true, col_type = true, col_date = true, col_path = false;
    bool folders_uppercase = false;    // «Folder uppercase» de CD Bank
    // En árbol: cada carpeta (en negrita, con el tamaño de todo su contenido) y debajo,
    // con sangría, sus archivos y subcarpetas, por niveles. Implica recursive.
    bool tree = false;
    std::vector<int64_t> only_ids;     // «Sólo lo seleccionado» (vacío = todo)
    NameFilter filter;                 // solo estos archivos (*.mp3…) y las carpetas que tienen alguno
};
ReportTable report_listing(Catalog& cat, const ListingOptions& opt, const TextOptions& txt);

ReportTable report_space(Catalog& cat, const TextOptions& txt, const std::set<int64_t>& only_units = {});

// Informe de lo seleccionado: catálogos, grupos, unidades, carpetas y archivos, de uno o varios
// catálogos. Cada contenedor sale en negrita, con su tipo delante («Grupo: Discos duros») y,
// en árbol, con sangría; debajo, todo su contenido.
struct SelectionItem {
    size_t catalog = 0;  // índice en la lista de catálogos
    std::string kind;    // "catalog", "group", "ungrouped", "unit", "folder" o "file"
    int64_t id = 0;
};
struct SelectionCatalog {
    Catalog* cat = nullptr;
    std::string name;
};
struct SelectionReportOptions {
    bool tree = true;  // con sangría por niveles; si no, en lista con columna «Ruta»
    NameFilter filter; // solo estos archivos (*.mp3…); lo que no tiene ninguno no sale
};
ReportTable report_selection(const std::vector<SelectionCatalog>& cats, const std::vector<SelectionItem>& items,
                             const SelectionReportOptions& opt, const TextOptions& txt);

// Informe de duplicados (ver find_duplicates en analysis.hpp).
// En árbol: cada grupo en negrita con su nombre, tipo, nº de copias, tamaño y espacio que se
// liberaría dejando una sola copia; debajo, con sangría, cada copia con su unidad, ruta y fecha.
// En lista (y siempre en CSV): una fila por copia, con los datos del grupo repetidos (para
// filtrar y ordenar en una hoja de cálculo).
struct DuplicatesReportOptions {
    bool tree = true;
    std::string scope;  // p. ej. «Unidades: Disco 1, Disco 2» (vacío = todo el catálogo)
};
ReportTable report_duplicates(Catalog& cat, const DuplicateReport& rep, const DuplicatesReportOptions& opt,
                              const TextOptions& txt);

// Xlsx (Excel), Docx (Word), Ods y Odt (LibreOffice) son archivos ZIP: render_report
// devuelve sus bytes en el std::string y save_report los escribe en binario.
enum class ReportFormat { Html, Csv, Text, Rtf, Xlsx, Docx, Ods, Odt };
std::string render_report(const ReportTable& t, ReportFormat f);
void save_report(const ReportTable& t, ReportFormat f, const std::string& path);

}  // namespace totalteca
