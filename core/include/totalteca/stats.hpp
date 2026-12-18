// TotalTeca 2026 – estadísticas detalladas del catálogo (pantalla «Estadísticas» e informe).
//
// Todo sale de unas pocas consultas agregadas (GROUP BY) sobre la tabla de archivos,
// así que vale también para catálogos con millones de archivos.
#pragma once

#include <cstdint>
#include <map>
#include <string>
#include <vector>

#include "totalteca/catalog.hpp"
#include "totalteca/patterns.hpp"
#include "totalteca/report.hpp"

namespace totalteca {

// Categorías de la pantalla de estadísticas (agrupan las de category_of):
// vídeo, audio, imagen, documento (también textos y código), comprimido, programa y otros.
enum class StatsCategory { Video, Audio, Image, Document, Archive, Program, Other };
constexpr int kStatsCategories = 7;
const char* stats_category_key(StatsCategory c);    // "video", "audio"...
const char* stats_category_label(StatsCategory c);  // «Vídeo», «Audio»...
StatsCategory stats_category_of(const std::string& ext);

struct StatsBucket {
    std::string key;    // extensión, año ("0" = sin fecha), nombre del grupo...
    int64_t id = 0;     // id del grupo o de la unidad; tipo de soporte
    bool bluray = false;  // soporte óptico de más de 9 GB (el núcleo lo anota como DVD)
    int64_t units = 0;
    int64_t files = 0;
    int64_t bytes = 0;
    int64_t capacity = 0;  // solo unidades
};

struct DetailedStats {
    int64_t groups = 0, units = 0, folders = 0, files = 0, bytes = 0;
    std::vector<StatsBucket> categories;  // siempre las 7, en el orden de StatsCategory
    // Las 15 extensiones con más bytes y las 15 con más archivos (sin repetir; hasta 30).
    std::vector<StatsBucket> extensions;
    std::vector<StatsBucket> media;   // por soporte (id = media_type), de más a menos bytes
    std::vector<StatsBucket> groups_top;  // grupos de primer nivel (y «Sin grupo», id 0)
    std::vector<StatsBucket> years;   // por año de modificación, de más antiguo a más nuevo
    std::vector<StatsBucket> largest_units;  // las 10 unidades con más bytes
    std::string filter;  // filtro de archivos aplicado («*.mp3; excepto *.tmp»), "" = todos
};

// Con filtro (*.mp3, -*.tmp…), solo los archivos que lo cumplen (ver patterns.hpp).
DetailedStats detailed_stats(Catalog& cat, const NameFilter& filtro = {});
std::string detailed_stats_json(const DetailedStats& s);

// Apartados del informe de estadísticas (bits de StatsReportOptions::sections).
enum StatsSection : unsigned {
    kSecTotals = 1u << 0,
    kSecCategories = 1u << 1,
    kSecExtensions = 1u << 2,
    kSecMedia = 1u << 3,
    kSecGroups = 1u << 4,
    kSecYears = 1u << 5,
    kSecLargest = 1u << 6,
    kSecAll = 0x7f,
};

struct StatsReportOptions {
    unsigned sections = kSecAll;
    bool by_files = false;  // barras y orden por número de archivos (si no, por tamaño), como en pantalla
    // Gráfico de cada apartado (clave: su bit), dibujado por la ventana igual que en pantalla.
    std::map<unsigned, ReportTable::Image> images;
};

// Informe con los apartados elegidos (cada apartado en negrita y sus filas debajo) y una columna
// «Gráfico» con barras (en Word, LibreOffice Writer, RTF, HTML y texto).
ReportTable report_stats(const DetailedStats& s, const TextOptions& txt, const StatsReportOptions& opt = {});

}  // namespace totalteca
