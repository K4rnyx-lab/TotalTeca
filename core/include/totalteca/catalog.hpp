// TotalTeca 2026 – Catalogador Y Gestor Multimedia
// Núcleo del catálogo. Creado por K4rNyX junto con Claude (Anthropic).
#pragma once

#include <cstdint>
#include <functional>
#include <map>
#include <optional>
#include <string>
#include <vector>

struct sqlite3;
struct sqlite3_stmt;

namespace totalteca {

struct Group {
    int64_t id = 0;
    std::optional<int64_t> parent_id;
    std::string name;
    std::string description;
    std::string created;   // ISO 8601
    std::string modified;  // ISO 8601
};

// Una unidad catalogada. Se identifica por número de serie + ruta de origen,
// nunca solo por el número de serie (corrige el fallo de CD Bank al
// catalogar solo una carpeta de una unidad).
struct Unit {
    int64_t id = 0;
    std::string name;
    std::string label;
    std::string serial;
    std::string filesystem;
    std::string source_path;   // "" = unidad completa; si no, carpeta concreta
    int media_type = 0;        // 0 desconocido, 1 CD, 2 DVD, 3 extraíble, 4 disco duro...
    int64_t capacity = 0;
    int64_t used = 0;
    int64_t free_space = 0;
    std::string cataloged_at;  // ISO 8601
    std::string modified_at;
    std::string description;
    std::string location;              // texto mostrado (nombre de la ubicación)
    std::optional<int64_t> location_id;  // ubicación asignada (ver collection.hpp)
    std::string alias;                 // nombre alternativo de la entrada
    std::string barcode;
    std::string code;
    std::optional<double> price;
    // Si no está vacío, la unidad solo incluye estas carpetas (rutas relativas a
    // source_path, con '/', una por línea); al actualizar se vuelven a leer solo ellas.
    std::string only_paths;
};

struct Entry {
    int64_t id = 0;
    int64_t unit_id = 0;
    std::optional<int64_t> parent_id;  // vacío = raíz de la unidad
    bool is_dir = false;
    std::string name;
    std::string ext;     // minúsculas, sin punto
    int64_t size = 0;
    int64_t mtime = 0;   // segundos Unix (hora local tal como la guardó el origen)
    int32_t attr = 0;
    int64_t duration_ms = 0;  // pistas de Audio CD (y más adelante audio y vídeo)
    std::string comment;      // comentario del usuario
    std::string media;        // propiedades de audio y vídeo (ver media.hpp: media_to_string)
    std::string aliases;      // nombres alternativos, separados por "; " (solo al mostrar)
};

struct SearchOptions {
    std::string query;                  // sintaxis de usuario (ver query.hpp)
    std::vector<int64_t> unit_ids;      // vacío = todas
    std::optional<int64_t> within_folder;  // buscar solo dentro de esta carpeta (recursivo)
    std::vector<std::string> extensions;   // vacío = todas
    bool files = true;
    bool folders = true;
    std::optional<int64_t> min_size, max_size;
    int limit = 500;
};

struct SearchHit {
    Entry entry;
    std::string unit_name;
    std::string path;  // "Unidad:\carpeta\subcarpeta\archivo"
};

struct CatalogStats {
    int64_t groups = 0, units = 0, folders = 0, files = 0, bytes = 0;
};

class Catalog {
public:
    // Abre o crea un catálogo (.ttc). Nunca necesita permisos de administrador:
    // la ruta la decide la aplicación (carpeta del usuario o modo portátil).
    explicit Catalog(const std::string& path);
    ~Catalog();
    Catalog(const Catalog&) = delete;
    Catalog& operator=(const Catalog&) = delete;

    // Transacciones (modo de guardado manual: begin al primer cambio, commit al Guardar).
    void begin();
    void commit();
    void rollback();

    int64_t add_group(const Group& g);
    void add_unit_to_group(int64_t unit_id, int64_t group_id);
    void set_group_parent(int64_t group_id, int64_t parent_id);
    int64_t add_unit(const Unit& u);
    void add_entry(const Entry& e);  // e.id debe venir asignado (ver next_entry_id)
    int64_t next_entry_id();

    // Todas las carpetas y archivos de una entrada del catálogo.
    std::vector<Entry> unit_entries(int64_t unit_id);
    // IDs de una carpeta y todo su contenido (subcarpetas y archivos).
    std::vector<int64_t> subtree_ids(int64_t folder_entry_id);
    // Borra carpetas/archivos (y su índice de búsqueda).
    void delete_entries(const std::vector<int64_t>& ids);
    // Añade al índice de búsqueda las entradas con id >= first_id.
    void index_entries_from(int64_t first_id);
    // Actualiza espacio y fecha de una entrada tras volver a leerla.
    void update_unit_space(int64_t unit_id, int64_t used, int64_t free_space, int64_t capacity,
                           const std::string& modified_at);
    // Al volver a leer una unidad sin tipo de soporte conocido (p. ej. de una versión anterior).
    void set_media_type_if_unknown(int64_t unit_id, int media_type);
    std::optional<Unit> unit(int64_t unit_id);
    // Nº de carpetas y archivos de cada entrada: {unit_id: {carpetas, archivos}}.
    std::map<int64_t, std::pair<int64_t, int64_t>> unit_counts();

    // Reconstruye el índice de búsqueda tras una importación masiva.
    void rebuild_search_index();
    void optimize();

    std::vector<Group> groups();
    std::vector<Unit> units();
    std::vector<int64_t> units_in_group(int64_t group_id);
    CatalogStats stats();

    // Busca por nombre y también por nombres alternativos (alias), sin duplicados.
    std::vector<SearchHit> search(const SearchOptions& opt);
    std::string path_of(int64_t entry_id);

    sqlite3* handle() { return db_; }

private:
    void exec(const char* sql);
    void create_schema();
    void migrate(int from_version);
    sqlite3* db_ = nullptr;
    sqlite3_stmt* ins_entry_ = nullptr;
};

}  // namespace totalteca
