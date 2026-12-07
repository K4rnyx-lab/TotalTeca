// TotalTeca 2026 – informes.
//
// Plantillas equivalentes a las de CD Bank («Informe por discos», «Exportar lista
// de archivos», «Espacio de disco usado») sin sus fallos: cada dato en su
// columna con encabezado, unidades visibles, totales en una fila final,
// caracteres siempre correctos y textos en castellano.
#pragma once

#include <cstdint>
#include <optional>
#include <string>
#include <vector>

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
    std::string date_format = "dd/mm/aaaa";  // también aaaammdd, ddmmaa, aaaa-mm-dd, mm/dd/aaaa...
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
};

struct UnitsReportOptions {
    std::optional<int64_t> group_id;  // solo este grupo (y sus subgrupos)
    bool group_name_every_row = false;
};
ReportTable report_units(Catalog& cat, const UnitsReportOptions& opt, const TextOptions& txt);

struct ListingOptions {
    int64_t unit_id = 0;
    std::optional<int64_t> folder_id;  // vacío = raíz de la unidad
    bool recursive = false;            // CD Bank solo lista el nivel actual
    bool col_size = true, col_type = true, col_date = true, col_path = false;
    bool folders_uppercase = false;    // «Folder uppercase» de CD Bank
    std::vector<int64_t> only_ids;     // «Sólo lo seleccionado» (vacío = todo)
};
ReportTable report_listing(Catalog& cat, const ListingOptions& opt, const TextOptions& txt);

ReportTable report_space(Catalog& cat, const TextOptions& txt);

// Xlsx (Excel), Docx (Word), Ods y Odt (LibreOffice) son archivos ZIP: render_report
// devuelve sus bytes en el std::string y save_report los escribe en binario.
enum class ReportFormat { Html, Csv, Text, Rtf, Xlsx, Docx, Ods, Odt };
std::string render_report(const ReportTable& t, ReportFormat f);
void save_report(const ReportTable& t, ReportFormat f, const std::string& path);

}  // namespace totalteca
