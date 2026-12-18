// TotalTeca 2026 – análisis del catálogo (sin interfaz).
//
// - Duplicados: archivos repetidos en varias unidades o carpetas (mismo nombre y
//   tamaño, o solo mismo tamaño en archivos grandes) y carpetas duplicadas.
// - Comparar dos unidades o carpetas: «qué falta en mi copia de seguridad».
// - Álbumes incompletos: huecos en la numeración de las pistas (sin internet).
// - Planificador de copias: repartir carpetas en el menor número de discos.
// - Resumen de espacio libre de todas las unidades.
//
// Pensado para catálogos grandes (millones de archivos): el trabajo pesado se
// hace en SQLite con GROUP BY y solo se cargan en memoria las carpetas y los
// grupos que de verdad están duplicados.
#pragma once

#include <cstdint>
#include <optional>
#include <string>
#include <vector>

#include "totalteca/catalog.hpp"

namespace totalteca {

// Texto para comparar nombres: minúsculas y, si strip_accents, sin tildes ni
// diéresis («Canción.MP3» -> «cancion.mp3»). Cubre el alfabeto latino
// (Latin-1 y Latin Extended-A) y quita las marcas combinadas (nombres NFD).
std::string fold_name(const std::string& utf8, bool strip_accents = true);

// ---------------------------------------------------------------------------
// Duplicados
// ---------------------------------------------------------------------------

struct DuplicateOptions {
    bool by_name_and_size = true;   // mismo nombre (sin mayúsculas ni tildes) y mismo tamaño
    bool by_size_only = false;      // solo mismo tamaño...
    int64_t size_only_min_bytes = 100'000'000;  // ...para archivos de al menos este tamaño
    bool folders = false;           // carpetas duplicadas (mismo nº de archivos y tamaño total)
    bool folders_same_name = true;  // además, mismo nombre de carpeta
    int64_t folder_min_files = 2;   // ignorar carpetas con menos archivos (en total, con subcarpetas)
    int64_t folder_min_bytes = 1;
    // Si una carpeta está duplicada, no repetir uno a uno los archivos que
    // contiene (solo cuando folders = true).
    bool hide_files_in_duplicate_folders = true;
    int64_t min_file_size = 1;      // los archivos de 0 bytes se ignoran siempre
    std::vector<std::string> excluded_extensions;  // "tmp", ".DS_Store"... (sin distinguir mayúsculas)
    NameFilter name_filter;         // solo estos archivos / excepto (*.jpg, -*.tmp…; ver patterns.hpp)
    std::vector<int64_t> unit_ids;  // vacío = todas las entradas del catálogo
    size_t max_groups = 0;          // 0 = sin límite (se quedan los que más espacio liberan)
};

enum class DuplicateKind { NameAndSize, SizeOnly, Folder };

struct DuplicateItem {
    int64_t entry_id = 0;
    int64_t unit_id = 0;
    std::string path;     // "Unidad:\carpeta\archivo"
    int64_t size = 0;     // en carpetas, tamaño total
    int64_t mtime = 0;
    int64_t files = 0;    // en carpetas, nº total de archivos
};

struct DuplicateGroup {
    DuplicateKind kind = DuplicateKind::NameAndSize;
    std::string name;     // nombre del primero
    int64_t size = 0;     // tamaño de cada copia
    int64_t files = 0;    // en carpetas, nº de archivos de cada copia
    int64_t wasted = 0;   // espacio que se liberaría dejando una sola copia
    std::vector<DuplicateItem> items;
};

struct DuplicateReport {
    std::vector<DuplicateGroup> groups;  // ordenados de más a menos espacio liberable
    int64_t total_wasted = 0;
    int64_t duplicate_items = 0;         // copias sobrantes (sin contar la primera de cada grupo)
    size_t groups_found = 0;             // antes de aplicar max_groups
};

DuplicateReport find_duplicates(Catalog& cat, const DuplicateOptions& opt = {});

// ---------------------------------------------------------------------------
// Comparar unidades o carpetas
// ---------------------------------------------------------------------------

struct CompareSide {
    int64_t unit_id = 0;
    std::optional<int64_t> folder_id;  // vacío = unidad completa
};

struct CompareOptions {
    bool compare_mtime = true;
    int64_t mtime_tolerance = 2;     // segundos (FAT guarda la hora de 2 en 2 s)
    bool ignore_hour_shift = true;   // diferencias de exactamente 1 h (horario de verano, FAT frente a NTFS)
    bool include_equal = false;      // listar también lo igual (siempre se cuenta en el resumen)
    // Si una carpeta solo está en un lado, se lista la carpeta y no todo su contenido.
    bool collapse_folders = true;
};

enum class CompareStatus { OnlyFirst, OnlySecond, Different, Equal };

struct CompareItem {
    std::string relative_path;      // "Música\Disco\01.flac" (mayúsculas del primer lado si está)
    bool is_dir = false;
    CompareStatus status = CompareStatus::Equal;
    std::optional<Entry> first, second;
    bool size_differs = false, mtime_differs = false, type_differs = false;
    int64_t bytes = 0;              // tamaño (en carpetas colapsadas, de todo su contenido)
    int64_t files = 0;              // en carpetas colapsadas, nº de archivos que contiene
};

struct CompareSummary {
    int64_t only_first_files = 0, only_first_bytes = 0;
    int64_t only_second_files = 0, only_second_bytes = 0;
    int64_t different_files = 0, equal_files = 0, equal_bytes = 0;
    int64_t only_first_folders = 0, only_second_folders = 0;
};

struct CompareResult {
    std::vector<CompareItem> items;  // en orden de ruta (carpeta y luego su contenido)
    CompareSummary summary;
};

// Compara por ruta relativa sin distinguir mayúsculas.
CompareResult compare_entries(Catalog& cat, const CompareSide& first, const CompareSide& second,
                              const CompareOptions& opt = {});

// ---------------------------------------------------------------------------
// Álbumes incompletos
// ---------------------------------------------------------------------------

struct TrackNumber {
    int disc = 0;   // 0 = sin número de disco
    int track = 0;
};

// Número de pista al principio del nombre: "01 - Tema.mp3", "1. Tema.flac",
// "01_Tema.ogg", "07.flac", "1-03 Tema.mp3" (disco 1, pista 3), "103 Tema.mp3"
// (disco 1, pista 3). Los años ("1984 - ...") y la pista 0 no cuentan.
std::optional<TrackNumber> parse_track_number(const std::string& file_name);

struct IncompleteAlbumOptions {
    std::vector<std::string> audio_extensions;  // vacío = mp3, flac, ogg, m4a, wav, wma, ape, opus...
    int min_tracks = 3;          // pistas numeradas necesarias para considerar la carpeta un álbum
    int max_missing = 20;        // más huecos que esto: no parece un álbum
    bool missing_at_start = false;  // contar también lo que falta antes de la primera (1..n)
    std::vector<int64_t> unit_ids;  // vacío = todas
};

struct IncompleteAlbum {
    int64_t folder_id = 0;
    int64_t unit_id = 0;
    std::string path;
    int disc = 0;
    int audio_files = 0;
    std::vector<int> present;   // números de pista encontrados (ordenados, sin repetir)
    std::vector<int> missing;   // los que faltan
};

std::vector<IncompleteAlbum> find_incomplete_albums(Catalog& cat, const IncompleteAlbumOptions& opt = {});

// ---------------------------------------------------------------------------
// Planificador de copias en discos
// ---------------------------------------------------------------------------

enum class MediaKind { CD700, DVD5, DVD9, BD25, BD50, Custom };

// Capacidad real en bytes (sectores de 2048 bytes): CD 737.280.000,
// DVD-5 4.700.372.992, DVD-9 8.543.666.176, BD-25 25.025.314.816,
// BD-50 50.050.629.632. Custom = 0.
int64_t media_capacity(MediaKind kind);
std::string media_name(MediaKind kind);  // "CD 700 MB", "DVD-5 (4,7 GB)"...

struct BackupPlanOptions {
    MediaKind media = MediaKind::DVD5;
    int64_t custom_capacity = 0;   // bytes, con media = Custom
    double safety_margin = 0.01;   // 1 % del disco se deja libre
    int64_t sector_size = 2048;    // cada archivo ocupa sectores completos; 0 = tamaño exacto
};

struct PlanItem {
    int64_t entry_id = 0;
    std::string path;
    bool is_dir = false;
    int64_t size = 0;      // espacio que ocupará en el disco
    bool partial = false;  // parte de una carpeta que no cabía entera
};

struct PlannedDisc {
    int number = 0;        // 1, 2, 3...
    std::vector<PlanItem> items;
    int64_t used = 0;
    int64_t free = 0;      // libre dentro de la capacidad útil (sin el margen)
};

struct BackupPlan {
    int64_t capacity = 0;  // capacidad del soporte
    int64_t usable = 0;    // capacidad menos el margen de seguridad
    int64_t total_bytes = 0;
    std::vector<PlannedDisc> discs;
    std::vector<PlanItem> too_large;  // archivos sueltos más grandes que un disco
};

// Reparte carpetas o archivos del catálogo. Una carpeta que no cabe en ningún
// disco se sustituye por sus subcarpetas y archivos (y así sucesivamente).
BackupPlan plan_backup(Catalog& cat, const std::vector<int64_t>& entry_ids, const BackupPlanOptions& opt = {});

// Reparto (First Fit Decreasing) de elementos ya medidos, sin partirlos: los
// que no caben en un disco van a too_large.
BackupPlan pack_items(std::vector<PlanItem> items, const BackupPlanOptions& opt = {});

// ---------------------------------------------------------------------------
// Espacio libre
// ---------------------------------------------------------------------------

struct FreeSpaceSummary {
    int64_t total_free = 0;
    int64_t total_capacity = 0;
    int64_t units_with_free_space = 0;
    std::vector<Unit> units;  // las que tienen espacio libre, de más a menos libre
};

FreeSpaceSummary free_space_summary(Catalog& cat);

// Entradas con al menos `bytes` libres, de más a menos espacio libre.
std::vector<Unit> units_with_space_for(Catalog& cat, int64_t bytes);

}  // namespace totalteca
