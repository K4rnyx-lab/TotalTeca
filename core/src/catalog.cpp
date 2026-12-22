// TotalTeca 2026 – núcleo del catálogo sobre SQLite.
#include "totalteca/catalog.hpp"
#include "totalteca/idioma.hpp"
#include "totalteca/patterns.hpp"

#include <sqlite3.h>

#include <functional>
#include <stdexcept>
#include <unordered_map>

#include "totalteca/query.hpp"
#include "totalteca/text.hpp"

namespace totalteca {

namespace {

constexpr int kSchemaVersion = 8;
constexpr int kApplicationId = 0x54546361;  // "TTca"

struct Stmt {
    sqlite3_stmt* s = nullptr;
    Stmt(sqlite3* db, const std::string& sql) {
        if (sqlite3_prepare_v2(db, sql.c_str(), -1, &s, nullptr) != SQLITE_OK)
            throw std::runtime_error(std::string("SQL: ") + sqlite3_errmsg(db) + " — " + sql);
    }
    ~Stmt() { sqlite3_finalize(s); }
    Stmt(const Stmt&) = delete;
    Stmt& operator=(const Stmt&) = delete;
    void text(int i, const std::string& v) { sqlite3_bind_text(s, i, v.c_str(), static_cast<int>(v.size()), SQLITE_TRANSIENT); }
    void i64(int i, int64_t v) { sqlite3_bind_int64(s, i, v); }
    void null(int i) { sqlite3_bind_null(s, i); }
    bool step() {
        int rc = sqlite3_step(s);
        if (rc == SQLITE_ROW) return true;
        if (rc == SQLITE_DONE) return false;
        throw std::runtime_error(std::string("SQL: ") + sqlite3_errmsg(sqlite3_db_handle(s)));
    }
    std::string col_text(int i) {
        auto p = sqlite3_column_text(s, i);
        return p ? reinterpret_cast<const char*>(p) : "";
    }
    int64_t col_i64(int i) { return sqlite3_column_int64(s, i); }
    bool col_null(int i) { return sqlite3_column_type(s, i) == SQLITE_NULL; }
};

const char* kSchema = R"SQL(
CREATE TABLE IF NOT EXISTS meta(key TEXT PRIMARY KEY, value TEXT) WITHOUT ROWID;

CREATE TABLE IF NOT EXISTS groups(
  id INTEGER PRIMARY KEY,
  parent_id INTEGER REFERENCES groups(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  created TEXT NOT NULL DEFAULT '',
  modified TEXT NOT NULL DEFAULT '',
  sort_order INTEGER NOT NULL DEFAULT 0);

CREATE TABLE IF NOT EXISTS units(
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  label TEXT NOT NULL DEFAULT '',
  serial TEXT NOT NULL DEFAULT '',
  filesystem TEXT NOT NULL DEFAULT '',
  source_path TEXT NOT NULL DEFAULT '',
  media_type INTEGER NOT NULL DEFAULT 0,
  capacity INTEGER NOT NULL DEFAULT 0,
  used INTEGER NOT NULL DEFAULT 0,
  free_space INTEGER NOT NULL DEFAULT 0,
  cataloged_at TEXT NOT NULL DEFAULT '',
  modified_at TEXT NOT NULL DEFAULT '',
  description TEXT NOT NULL DEFAULT '',
  location TEXT NOT NULL DEFAULT '',
  barcode TEXT NOT NULL DEFAULT '',
  code TEXT NOT NULL DEFAULT '',
  price REAL,
  location_id INTEGER REFERENCES locations(id) ON DELETE SET NULL,
  alias TEXT NOT NULL DEFAULT '',
  only_paths TEXT NOT NULL DEFAULT '',
  rating INTEGER NOT NULL DEFAULT 0,
  sort_order INTEGER NOT NULL DEFAULT 0);
CREATE INDEX IF NOT EXISTS units_identity ON units(serial, source_path);

CREATE TABLE IF NOT EXISTS unit_groups(
  unit_id INTEGER NOT NULL REFERENCES units(id) ON DELETE CASCADE,
  group_id INTEGER NOT NULL REFERENCES groups(id) ON DELETE CASCADE,
  PRIMARY KEY(unit_id, group_id)) WITHOUT ROWID;

-- Espejo de cada unidad: carpetas y archivos en una sola tabla.
CREATE TABLE IF NOT EXISTS entries(
  id INTEGER PRIMARY KEY,
  unit_id INTEGER NOT NULL REFERENCES units(id) ON DELETE CASCADE,
  parent_id INTEGER,
  is_dir INTEGER NOT NULL,
  name TEXT NOT NULL,
  ext TEXT NOT NULL DEFAULT '',
  size INTEGER NOT NULL DEFAULT 0,
  mtime INTEGER NOT NULL DEFAULT 0,
  attr INTEGER NOT NULL DEFAULT 0,
  duration INTEGER NOT NULL DEFAULT 0,
  comment TEXT NOT NULL DEFAULT '',
  media TEXT NOT NULL DEFAULT '',
  rating INTEGER NOT NULL DEFAULT 0);
-- Navegación del árbol: hijos de una carpeta, y raíz de cada unidad.
CREATE INDEX IF NOT EXISTS entries_children ON entries(parent_id) WHERE parent_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS entries_roots ON entries(unit_id) WHERE parent_id IS NULL;

-- Índice de texto completo: sin distinguir mayúsculas ni tildes, con prefijos.
CREATE VIRTUAL TABLE IF NOT EXISTS entries_fts USING fts5(
  name, content='entries', content_rowid='id',
  tokenize='unicode61 remove_diacritics 2', columnsize=0);

-- Versión 2: ubicaciones, préstamos y nombres alternativos (como CD Bank).
CREATE TABLE IF NOT EXISTS locations(
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '');

CREATE TABLE IF NOT EXISTS borrowers(
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  contact TEXT NOT NULL DEFAULT '',
  notes TEXT NOT NULL DEFAULT '');

-- Fechas en ISO 8601 (texto). returned_at NULL = préstamo activo.
CREATE TABLE IF NOT EXISTS loans(
  id INTEGER PRIMARY KEY,
  unit_id INTEGER NOT NULL REFERENCES units(id) ON DELETE CASCADE,
  borrower_id INTEGER NOT NULL REFERENCES borrowers(id),
  lent_at TEXT NOT NULL,
  due_at TEXT NOT NULL,
  returned_at TEXT,
  notes TEXT NOT NULL DEFAULT '',
  direction INTEGER NOT NULL DEFAULT 0);
CREATE INDEX IF NOT EXISTS loans_unit ON loans(unit_id);
CREATE INDEX IF NOT EXISTS loans_active ON loans(due_at) WHERE returned_at IS NULL;

-- Nombres alternativos de carpetas y archivos.
CREATE TABLE IF NOT EXISTS aliases(
  id INTEGER PRIMARY KEY,
  entry_id INTEGER NOT NULL REFERENCES entries(id) ON DELETE CASCADE,
  alias TEXT NOT NULL,
  UNIQUE(entry_id, alias));

CREATE VIRTUAL TABLE IF NOT EXISTS aliases_fts USING fts5(
  alias, content='aliases', content_rowid='id',
  tokenize='unicode61 remove_diacritics 2', columnsize=0);

-- Hay pocos alias: se mantienen sincronizados con disparadores (también al
-- borrar en cascada las carpetas y archivos).
CREATE TRIGGER IF NOT EXISTS aliases_ai AFTER INSERT ON aliases BEGIN
  INSERT INTO aliases_fts(rowid, alias) VALUES(new.id, new.alias);
END;
CREATE TRIGGER IF NOT EXISTS aliases_ad AFTER DELETE ON aliases BEGIN
  INSERT INTO aliases_fts(aliases_fts, rowid, alias) VALUES('delete', old.id, old.alias);
END;
CREATE TRIGGER IF NOT EXISTS aliases_au AFTER UPDATE ON aliases BEGIN
  INSERT INTO aliases_fts(aliases_fts, rowid, alias) VALUES('delete', old.id, old.alias);
  INSERT INTO aliases_fts(rowid, alias) VALUES(new.id, new.alias);
END;

-- Versión 6: etiquetas propias del usuario («Favoritos», «Revisar»…), varias por elemento.
-- Las tablas de enlace no tienen rowid y su clave empieza por el elemento (las etiquetas de
-- cada fila de la lista); el índice inverso sirve para buscar y contar por etiqueta.
CREATE TABLE IF NOT EXISTS tags(
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL UNIQUE COLLATE NOCASE,
  color INTEGER NOT NULL DEFAULT 0);
CREATE TABLE IF NOT EXISTS entry_tags(
  entry_id INTEGER NOT NULL REFERENCES entries(id) ON DELETE CASCADE,
  tag_id INTEGER NOT NULL REFERENCES tags(id) ON DELETE CASCADE,
  PRIMARY KEY(entry_id, tag_id)) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS entry_tags_tag ON entry_tags(tag_id, entry_id);
CREATE TABLE IF NOT EXISTS unit_tags(
  unit_id INTEGER NOT NULL REFERENCES units(id) ON DELETE CASCADE,
  tag_id INTEGER NOT NULL REFERENCES tags(id) ON DELETE CASCADE,
  PRIMARY KEY(unit_id, tag_id)) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS unit_tags_tag ON unit_tags(tag_id, unit_id);
)SQL";

// Índices sobre columnas que en la versión 1 no existían: se crean después de migrar.
const char* kSchemaAfterMigration = R"SQL(
CREATE INDEX IF NOT EXISTS units_location ON units(location_id) WHERE location_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS entries_rated ON entries(rating) WHERE rating>0;
)SQL";

}  // namespace

Catalog::Catalog(const std::string& path) {
    if (sqlite3_open(path.c_str(), &db_) != SQLITE_OK) {
        std::string err = db_ ? sqlite3_errmsg(db_) : tr("sin memoria");
        sqlite3_close(db_);
        db_ = nullptr;
        throw std::runtime_error(tr("No se pudo abrir el catálogo: ") + err);
    }
    // Orden natural por nombre (ORDER BY ... COLLATE TTNATURAL): «2» antes que «10».
    // Si otra conexión escribe a la vez (el índice de búsqueda que se rehace en otro hilo al abrir), se
    // espera a que termine en vez de fallar.
    sqlite3_busy_timeout(db_, 10 * 60 * 1000);
    register_natural_collation(db_);
    // tt_fold(nombre): para los filtros de archivos como en Windows (*.mp3), sin mayúsculas ni tildes.
    register_fold_function(db_);
    // WAL: guardado rápido, lecturas mientras se escribe y sin corrupción ante cortes.
    exec("PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL; PRAGMA foreign_keys=ON;"
         "PRAGMA temp_store=MEMORY; PRAGMA cache_size=-65536;");
    create_schema();
}

Catalog::~Catalog() {
    sqlite3_finalize(ins_entry_);
    sqlite3_close(db_);
}

void Catalog::exec(const char* sql) {
    char* err = nullptr;
    if (sqlite3_exec(db_, sql, nullptr, nullptr, &err) != SQLITE_OK) {
        std::string msg = err ? err : "error";
        sqlite3_free(err);
        throw std::runtime_error("SQL: " + msg);
    }
}

void Catalog::create_schema() {
    Stmt v(db_, "PRAGMA user_version");
    v.step();
    int version = static_cast<int>(v.col_i64(0));
    if (version > kSchemaVersion)
        throw std::runtime_error(tr("Este catálogo es de una versión más reciente de TotalTeca."));
    if (version == kSchemaVersion) {
        exec(kSchema);  // no cambia nada; solo por si faltara algo
        exec(kSchemaAfterMigration);
        return;
    }
    // Crear o migrar en una sola transacción: si algo falla, el catálogo queda como estaba.
    exec("BEGIN IMMEDIATE");
    try {
        exec(kSchema);
        if (version > 0) migrate(version);
        exec(kSchemaAfterMigration);
        if (version == 0) {
            exec(("PRAGMA application_id=" + std::to_string(kApplicationId)).c_str());
            exec("INSERT OR REPLACE INTO meta VALUES('app','TotalTeca 2026'),('created_by','KnX & Claude (Anthropic)'),"
                 "('created',strftime('%Y-%m-%dT%H:%M:%SZ','now'));");
        }
        exec(("PRAGMA user_version=" + std::to_string(kSchemaVersion)).c_str());
        exec("COMMIT");
    } catch (const std::exception& e) {
        exec("ROLLBACK");
        throw std::runtime_error(std::string(tr("No se pudo actualizar el catálogo a la versión actual: ")) + e.what());
    }
}

void Catalog::migrate(int from_version) {
    // Las tablas nuevas ya las crea kSchema (CREATE TABLE IF NOT EXISTS);
    // aquí solo se añaden columnas a las tablas existentes.
    if (from_version < 2) {
        exec("ALTER TABLE units ADD COLUMN location_id INTEGER REFERENCES locations(id) ON DELETE SET NULL;"
             "ALTER TABLE units ADD COLUMN alias TEXT NOT NULL DEFAULT '';");
    }
    if (from_version < 3) {
        // Versión 3: unidades que solo incluyen algunas carpetas del disco.
        exec("ALTER TABLE units ADD COLUMN only_paths TEXT NOT NULL DEFAULT '';");
    }
    if (from_version < 4) {
        // Versión 4: duración (pistas de Audio CD; luego audio y vídeo) y comentario de cada archivo.
        exec("ALTER TABLE entries ADD COLUMN duration INTEGER NOT NULL DEFAULT 0;"
             "ALTER TABLE entries ADD COLUMN comment TEXT NOT NULL DEFAULT '';");
    }
    if (from_version < 5) {
        // Versión 5: propiedades y etiquetas de audio y vídeo (resolución, códecs, artista…).
        exec("ALTER TABLE entries ADD COLUMN media TEXT NOT NULL DEFAULT '';");
    }
    if (from_version < 6) {
        // Versión 6: valoración (estrellas) de unidades, carpetas y archivos; las etiquetas
        // propias son tablas nuevas (kSchema). Las notas de la unidad usan units.description.
        exec("ALTER TABLE units ADD COLUMN rating INTEGER NOT NULL DEFAULT 0;"
             "ALTER TABLE entries ADD COLUMN rating INTEGER NOT NULL DEFAULT 0;");
    }
    if (from_version < 7) {
        // Versión 7: orden manual de grupos y unidades en el árbol (0 = sin orden propio).
        exec("ALTER TABLE groups ADD COLUMN sort_order INTEGER NOT NULL DEFAULT 0;"
             "ALTER TABLE units ADD COLUMN sort_order INTEGER NOT NULL DEFAULT 0;");
    }
    if (from_version < 8) {
        // Versión 8: tipo de préstamo (0 = lo presté yo, 1 = me lo prestaron), como en CD Bank.
        // Los catálogos anteriores a la versión 2 no tenían préstamos: kSchema ya crea la tabla con la columna.
        Stmt c(db_, "SELECT 1 FROM pragma_table_info('loans') WHERE name='direction'");
        if (!c.step()) exec("ALTER TABLE loans ADD COLUMN direction INTEGER NOT NULL DEFAULT 0;");
    }
}

void Catalog::begin() { exec("BEGIN IMMEDIATE"); }
void Catalog::commit() { exec("COMMIT"); }
void Catalog::rollback() { exec("ROLLBACK"); }

int64_t Catalog::add_group(const Group& g) {
    Stmt s(db_, "INSERT INTO groups(parent_id,name,description,created,modified) VALUES(?,?,?,?,?)");
    if (g.parent_id) s.i64(1, *g.parent_id); else s.null(1);
    s.text(2, g.name);
    s.text(3, g.description);
    s.text(4, g.created);
    s.text(5, g.modified);
    s.step();
    return sqlite3_last_insert_rowid(db_);
}

void Catalog::add_unit_to_group(int64_t unit_id, int64_t group_id) {
    Stmt s(db_, "INSERT OR IGNORE INTO unit_groups VALUES(?,?)");
    s.i64(1, unit_id);
    s.i64(2, group_id);
    s.step();
}

void Catalog::set_group_parent(int64_t group_id, int64_t parent_id) {
    Stmt s(db_, "UPDATE groups SET parent_id=? WHERE id=?");
    s.i64(1, parent_id);
    s.i64(2, group_id);
    s.step();
}

int64_t Catalog::add_unit(const Unit& u) {
    Stmt s(db_,
           "INSERT INTO units(name,label,serial,filesystem,source_path,media_type,capacity,used,"
           "free_space,cataloged_at,modified_at,description,location,barcode,code,price,location_id,alias,only_paths,rating) "
           "VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)");
    s.text(1, u.name);
    s.text(2, u.label);
    s.text(3, u.serial);
    s.text(4, u.filesystem);
    s.text(5, u.source_path);
    s.i64(6, u.media_type);
    s.i64(7, u.capacity);
    s.i64(8, u.used);
    s.i64(9, u.free_space);
    s.text(10, u.cataloged_at);
    s.text(11, u.modified_at);
    s.text(12, u.description);
    s.text(13, u.location);
    s.text(14, u.barcode);
    s.text(15, u.code);
    if (u.price) sqlite3_bind_double(s.s, 16, *u.price); else s.null(16);
    if (u.location_id) s.i64(17, *u.location_id); else s.null(17);
    s.text(18, u.alias);
    s.text(19, u.only_paths);
    s.i64(20, u.rating);
    s.step();
    return sqlite3_last_insert_rowid(db_);
}

int64_t Catalog::next_entry_id() {
    Stmt s(db_, "SELECT COALESCE(MAX(id),0)+1 FROM entries");
    s.step();
    return s.col_i64(0);
}

void Catalog::add_entry(const Entry& e) {
    if (!ins_entry_) {
        const char* sql = "INSERT INTO entries(id,unit_id,parent_id,is_dir,name,ext,size,mtime,attr,duration,comment,media,rating) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)";
        if (sqlite3_prepare_v2(db_, sql, -1, &ins_entry_, nullptr) != SQLITE_OK)
            throw std::runtime_error(sqlite3_errmsg(db_));
    }
    auto* s = ins_entry_;
    sqlite3_bind_int64(s, 1, e.id);
    sqlite3_bind_int64(s, 2, e.unit_id);
    if (e.parent_id) sqlite3_bind_int64(s, 3, *e.parent_id); else sqlite3_bind_null(s, 3);
    sqlite3_bind_int(s, 4, e.is_dir ? 1 : 0);
    sqlite3_bind_text(s, 5, e.name.c_str(), static_cast<int>(e.name.size()), SQLITE_TRANSIENT);
    sqlite3_bind_text(s, 6, e.ext.c_str(), static_cast<int>(e.ext.size()), SQLITE_TRANSIENT);
    sqlite3_bind_int64(s, 7, e.size);
    sqlite3_bind_int64(s, 8, e.mtime);
    sqlite3_bind_int(s, 9, e.attr);
    sqlite3_bind_int64(s, 10, e.duration_ms);
    sqlite3_bind_text(s, 11, e.comment.c_str(), static_cast<int>(e.comment.size()), SQLITE_TRANSIENT);
    sqlite3_bind_text(s, 12, e.media.c_str(), static_cast<int>(e.media.size()), SQLITE_TRANSIENT);
    sqlite3_bind_int(s, 13, e.rating);
    int rc = sqlite3_step(s);
    sqlite3_reset(s);
    if (rc != SQLITE_DONE) throw std::runtime_error(std::string("SQL: ") + sqlite3_errmsg(db_));
}

std::vector<Entry> Catalog::unit_entries(int64_t unit_id) {
    std::vector<Entry> out;
    Stmt s(db_, "SELECT id,parent_id,is_dir,name,ext,size,mtime,attr,duration,comment,media,rating FROM entries WHERE unit_id=?");
    s.i64(1, unit_id);
    while (s.step()) {
        Entry e;
        e.id = s.col_i64(0);
        e.unit_id = unit_id;
        if (!s.col_null(1)) e.parent_id = s.col_i64(1);
        e.is_dir = s.col_i64(2) != 0;
        e.name = s.col_text(3);
        e.ext = s.col_text(4);
        e.size = s.col_i64(5);
        e.mtime = s.col_i64(6);
        e.attr = static_cast<int32_t>(s.col_i64(7));
        e.duration_ms = s.col_i64(8);
        e.comment = s.col_text(9);
        e.media = s.col_text(10);
        e.rating = static_cast<int>(s.col_i64(11));
        out.push_back(std::move(e));
    }
    return out;
}

std::vector<int64_t> Catalog::subtree_ids(int64_t folder_entry_id) {
    std::vector<int64_t> out;
    Stmt s(db_,
           "WITH RECURSIVE sub(id) AS (SELECT ? UNION ALL SELECT e.id FROM entries e JOIN sub ON e.parent_id=sub.id) "
           "SELECT id FROM sub");
    s.i64(1, folder_entry_id);
    while (s.step()) out.push_back(s.col_i64(0));
    return out;
}

void Catalog::delete_entries(const std::vector<int64_t>& ids) {
    Stmt fts(db_, "INSERT INTO entries_fts(entries_fts,rowid,name) SELECT 'delete',id,name FROM entries WHERE id=?");
    Stmt del(db_, "DELETE FROM entries WHERE id=?");
    for (int64_t id : ids) {
        fts.i64(1, id);
        fts.step();
        sqlite3_reset(fts.s);
        del.i64(1, id);
        del.step();
        sqlite3_reset(del.s);
    }
}

void Catalog::index_entries_from(int64_t first_id) {
    Stmt s(db_, "INSERT INTO entries_fts(rowid,name) SELECT id,name FROM entries WHERE id>=?");
    s.i64(1, first_id);
    s.step();
}

void Catalog::update_unit_space(int64_t unit_id, int64_t used, int64_t free_space, int64_t capacity,
                                const std::string& modified_at) {
    Stmt s(db_, "UPDATE units SET used=?,free_space=?,capacity=?,modified_at=? WHERE id=?");
    s.i64(1, used);
    s.i64(2, free_space);
    s.i64(3, capacity);
    s.text(4, modified_at);
    s.i64(5, unit_id);
    s.step();
}

void Catalog::set_media_type_if_unknown(int64_t unit_id, int media_type) {
    if (media_type <= 0) return;
    Stmt s(db_, "UPDATE units SET media_type=? WHERE id=? AND media_type=0");
    s.i64(1, media_type);
    s.i64(2, unit_id);
    s.step();
}

std::optional<Unit> Catalog::unit(int64_t unit_id) {
    for (auto& u : units())
        if (u.id == unit_id) return u;
    return std::nullopt;
}

std::map<int64_t, std::pair<int64_t, int64_t>> Catalog::unit_counts(CatalogStats* totals) {
    // Un solo recorrido de la tabla, sumando aquí: «GROUP BY unit_id» ordenaba todas las filas en un árbol
    // temporal, y los totales eran otro recorrido. Con 2,6 M de archivos, en una tableta de 2013, eran unos
    // 15 s al abrir (APK 6, 22/12/2026).
    std::map<int64_t, std::pair<int64_t, int64_t>> out;
    int64_t unidad = -1, carpetas = 0, archivos = 0, bytes = 0;
    std::pair<int64_t, int64_t>* actual = nullptr;
    Stmt s(db_, "SELECT unit_id, is_dir, size FROM entries");
    while (s.step()) {
        const int64_t u = s.col_i64(0);
        if (!actual || u != unidad) {
            unidad = u;
            actual = &out[u];  // las filas de una unidad suelen ir seguidas: casi nunca se busca en el mapa
        }
        if (s.col_i64(1)) {
            ++actual->first;
            ++carpetas;
        } else {
            ++actual->second;
            ++archivos;
            bytes += s.col_i64(2);
        }
    }
    if (totals) {
        Stmt a(db_, "SELECT (SELECT COUNT(*) FROM groups),(SELECT COUNT(*) FROM units)");
        a.step();
        totals->groups = a.col_i64(0);
        totals->units = a.col_i64(1);
        totals->folders = carpetas;
        totals->files = archivos;
        totals->bytes = bytes;
    }
    return out;
}

std::map<int64_t, std::string> Catalog::video_discs() {
    std::map<int64_t, std::string> out;
    Stmt s(db_,
           "SELECT unit_id, upper(name) FROM entries WHERE parent_id IS NULL AND is_dir=1 AND "
           "upper(name) IN ('VIDEO_TS','BDMV','MPEGAV','MPEG2','SVCD','VCD')");
    while (s.step()) {
        const std::string n = s.col_text(1);
        const std::string kind = n == "VIDEO_TS" ? "dvd" : n == "BDMV" ? "bluray" : "vcd";
        auto& k = out[s.col_i64(0)];
        // Si hubiera varias (raro), manda la de más calidad.
        if (k.empty() || kind == "bluray" || (kind == "dvd" && k == "vcd")) k = kind;
    }
    return out;
}

void Catalog::rebuild_search_index() {
    exec("INSERT INTO entries_fts(entries_fts) VALUES('rebuild');"
         "INSERT INTO aliases_fts(aliases_fts) VALUES('rebuild');");
}

void Catalog::optimize() {
    exec("INSERT INTO entries_fts(entries_fts) VALUES('optimize');"
         "INSERT INTO aliases_fts(aliases_fts) VALUES('optimize'); PRAGMA optimize;");
}

std::vector<Group> Catalog::groups() {
    std::vector<Group> out;
    Stmt s(db_, "SELECT id,parent_id,name,description,created,modified FROM groups ORDER BY name COLLATE TTNATURAL");
    while (s.step()) {
        Group g;
        g.id = s.col_i64(0);
        if (!s.col_null(1)) g.parent_id = s.col_i64(1);
        g.name = s.col_text(2);
        g.description = s.col_text(3);
        g.created = s.col_text(4);
        g.modified = s.col_text(5);
        out.push_back(std::move(g));
    }
    return out;
}

std::vector<Unit> Catalog::units() {
    std::vector<Unit> out;
    Stmt s(db_,
           "SELECT id,name,label,serial,filesystem,source_path,media_type,capacity,used,free_space,"
           "cataloged_at,modified_at,description,location,barcode,code,location_id,alias,price,only_paths,rating "
           "FROM units ORDER BY name COLLATE TTNATURAL");
    while (s.step()) {
        Unit u;
        u.id = s.col_i64(0);
        u.name = s.col_text(1);
        u.label = s.col_text(2);
        u.serial = s.col_text(3);
        u.filesystem = s.col_text(4);
        u.source_path = s.col_text(5);
        u.media_type = static_cast<int>(s.col_i64(6));
        u.capacity = s.col_i64(7);
        u.used = s.col_i64(8);
        u.free_space = s.col_i64(9);
        u.cataloged_at = s.col_text(10);
        u.modified_at = s.col_text(11);
        u.description = s.col_text(12);
        u.location = s.col_text(13);
        u.barcode = s.col_text(14);
        u.code = s.col_text(15);
        if (!s.col_null(16)) u.location_id = s.col_i64(16);
        u.alias = s.col_text(17);
        if (!s.col_null(18)) u.price = sqlite3_column_double(s.s, 18);
        u.only_paths = s.col_text(19);
        u.rating = static_cast<int>(s.col_i64(20));
        out.push_back(std::move(u));
    }
    auto tg = unit_tags();
    for (auto& u : out)
        if (auto it = tg.find(u.id); it != tg.end()) u.tags = it->second;
    return out;
}

std::vector<int64_t> Catalog::units_in_group(int64_t group_id) {
    std::vector<int64_t> out;
    Stmt s(db_,
           "WITH RECURSIVE g(id) AS (SELECT ? UNION ALL SELECT groups.id FROM groups JOIN g ON groups.parent_id=g.id) "
           "SELECT DISTINCT unit_id FROM unit_groups WHERE group_id IN (SELECT id FROM g)");
    s.i64(1, group_id);
    while (s.step()) out.push_back(s.col_i64(0));
    return out;
}

CatalogStats Catalog::stats() {
    CatalogStats st;
    Stmt a(db_, "SELECT (SELECT COUNT(*) FROM groups),(SELECT COUNT(*) FROM units)");
    a.step();
    st.groups = a.col_i64(0);
    st.units = a.col_i64(1);
    Stmt b(db_, "SELECT SUM(is_dir), SUM(1-is_dir), SUM(CASE WHEN is_dir THEN 0 ELSE size END) FROM entries");
    b.step();
    st.folders = b.col_i64(0);
    st.files = b.col_i64(1);
    st.bytes = b.col_i64(2);
    return st;
}

std::string Catalog::path_of(int64_t entry_id) {
    Stmt s(db_,
           "WITH RECURSIVE p(id,parent_id,name,depth) AS ("
           " SELECT id,parent_id,name,0 FROM entries WHERE id=?"
           " UNION ALL SELECT e.id,e.parent_id,e.name,p.depth+1 FROM entries e JOIN p ON e.id=p.parent_id)"
           " SELECT name FROM p ORDER BY depth DESC");
    s.i64(1, entry_id);
    std::string path;
    while (s.step()) {
        if (!path.empty()) path += '\\';
        path += s.col_text(0);
    }
    Stmt u(db_, "SELECT units.name FROM entries JOIN units ON units.id=entries.unit_id WHERE entries.id=?");
    u.i64(1, entry_id);
    std::string unit = u.step() ? u.col_text(0) : "";
    return unit + ":\\" + path;
}

// --- Etiquetas propias, valoración y notas ------------------------------------

namespace {
std::string clean_tag_name(const std::string& name) {
    std::string n = name;
    while (!n.empty() && (n.back() == ' ' || n.back() == '\t' || n.back() == '\n' || n.back() == '\r')) n.pop_back();
    size_t i = 0;
    while (i < n.size() && (n[i] == ' ' || n[i] == '\t')) ++i;
    n.erase(0, i);
    if (n.empty()) throw std::runtime_error(tr("La etiqueta necesita un nombre."));
    return n;
}
}  // namespace

std::vector<Tag> Catalog::tags() {
    std::vector<Tag> out;
    Stmt s(db_,
           "SELECT id,name,color,(SELECT COUNT(*) FROM entry_tags WHERE tag_id=tags.id)+"
           "(SELECT COUNT(*) FROM unit_tags WHERE tag_id=tags.id) FROM tags ORDER BY name COLLATE TTNATURAL");
    while (s.step()) out.push_back({s.col_i64(0), s.col_text(1), s.col_i64(2), s.col_i64(3)});
    return out;
}

int64_t Catalog::add_tag(const std::string& name, int64_t color) {
    const std::string n = clean_tag_name(name);
    Stmt q(db_, "SELECT 1 FROM tags WHERE name=?");
    q.text(1, n);
    if (q.step()) throw std::runtime_error(trf("Ya hay una etiqueta llamada «{0}».", {n}));
    Stmt s(db_, "INSERT INTO tags(name,color) VALUES(?,?)");
    s.text(1, n);
    s.i64(2, color);
    s.step();
    return sqlite3_last_insert_rowid(db_);
}

int64_t Catalog::ensure_tag(const std::string& name, int64_t color) {
    const std::string n = clean_tag_name(name);
    {
        Stmt q(db_, "SELECT id FROM tags WHERE name=?");
        q.text(1, n);
        if (q.step()) return q.col_i64(0);
    }
    return add_tag(n, color);
}

void Catalog::update_tag(int64_t id, const std::string& name, int64_t color) {
    const std::string n = clean_tag_name(name);
    {
        Stmt q(db_, "SELECT 1 FROM tags WHERE name=? AND id<>?");
        q.text(1, n);
        q.i64(2, id);
        if (q.step()) throw std::runtime_error(trf("Ya hay una etiqueta llamada «{0}».", {n}));
    }
    Stmt s(db_, "UPDATE tags SET name=?,color=? WHERE id=?");
    s.text(1, n);
    s.i64(2, color);
    s.i64(3, id);
    s.step();
    if (sqlite3_changes(db_) == 0) throw std::runtime_error(tr("La etiqueta ya no existe."));
}

void Catalog::delete_tag(int64_t id) {
    // Las claves ajenas quitan la etiqueta de unidades, carpetas y archivos (ON DELETE CASCADE).
    Stmt s(db_, "DELETE FROM tags WHERE id=?");
    s.i64(1, id);
    s.step();
    if (sqlite3_changes(db_) == 0) throw std::runtime_error(tr("La etiqueta ya no existe."));
}

void Catalog::set_tag(const std::vector<int64_t>& unit_ids, const std::vector<int64_t>& entry_ids, int64_t tag_id,
                      bool on) {
    {
        Stmt q(db_, "SELECT 1 FROM tags WHERE id=?");
        q.i64(1, tag_id);
        if (!q.step()) throw std::runtime_error(tr("La etiqueta ya no existe."));
    }
    Stmt su(db_, on ? "INSERT OR IGNORE INTO unit_tags(unit_id,tag_id) SELECT id,?2 FROM units WHERE id=?1"
                    : "DELETE FROM unit_tags WHERE unit_id=?1 AND tag_id=?2");
    for (int64_t id : unit_ids) {
        su.i64(1, id);
        su.i64(2, tag_id);
        su.step();
        sqlite3_reset(su.s);
    }
    Stmt se(db_, on ? "INSERT OR IGNORE INTO entry_tags(entry_id,tag_id) SELECT id,?2 FROM entries WHERE id=?1"
                    : "DELETE FROM entry_tags WHERE entry_id=?1 AND tag_id=?2");
    for (int64_t id : entry_ids) {
        se.i64(1, id);
        se.i64(2, tag_id);
        se.step();
        sqlite3_reset(se.s);
    }
}

void Catalog::set_rating(const std::vector<int64_t>& unit_ids, const std::vector<int64_t>& entry_ids, int rating) {
    if (rating < 0 || rating > 5) throw std::runtime_error(tr("La valoración va de 0 a 5 estrellas."));
    Stmt su(db_, "UPDATE units SET rating=? WHERE id=?");
    for (int64_t id : unit_ids) {
        su.i64(1, rating);
        su.i64(2, id);
        su.step();
        sqlite3_reset(su.s);
    }
    Stmt se(db_, "UPDATE entries SET rating=? WHERE id=?");
    for (int64_t id : entry_ids) {
        se.i64(1, rating);
        se.i64(2, id);
        se.step();
        sqlite3_reset(se.s);
    }
}

void Catalog::set_unit_notes(int64_t unit_id, const std::string& notes) {
    Stmt s(db_, "UPDATE units SET description=? WHERE id=?");
    s.text(1, notes);
    s.i64(2, unit_id);
    s.step();
    if (sqlite3_changes(db_) == 0) throw std::runtime_error(tr("La unidad ya no está en el catálogo."));
}

std::unordered_map<int64_t, std::vector<int64_t>> Catalog::entry_tags_of_unit(int64_t unit_id) {
    std::unordered_map<int64_t, std::vector<int64_t>> out;
    Stmt s(db_,
           "SELECT t.entry_id,t.tag_id FROM entry_tags t JOIN entries e ON e.id=t.entry_id WHERE e.unit_id=? "
           "ORDER BY t.entry_id,t.tag_id");
    s.i64(1, unit_id);
    while (s.step()) out[s.col_i64(0)].push_back(s.col_i64(1));
    return out;
}

std::unordered_map<int64_t, std::vector<int64_t>> Catalog::unit_tags() {
    std::unordered_map<int64_t, std::vector<int64_t>> out;
    Stmt s(db_, "SELECT unit_id,tag_id FROM unit_tags ORDER BY unit_id,tag_id");
    while (s.step()) out[s.col_i64(0)].push_back(s.col_i64(1));
    return out;
}

std::vector<SearchHit> Catalog::search(const SearchOptions& opt) {
    // Sin texto se puede buscar solo con filtros (extensiones, tamaño, etiquetas o valoración);
    // sin texto ni ningún filtro, to_fts5 da el error «Escribe algo que buscar.».
    // Los patrones de Windows de la barra (*.mp3, queen*.flac, -*.tmp) van al filtro de nombres.
    NameFilter filtro = opt.name_filter;
    const std::string texto = take_name_patterns(opt.query, filtro);
    const bool con_texto = texto.find_first_not_of(" \t\r\n") != std::string::npos;
    const bool con_filtro = !opt.extensions.empty() || !filtro.empty() || opt.min_size || opt.max_size ||
                            !opt.tag_ids.empty() || opt.min_rating > 0;
    std::string match = con_texto || !con_filtro ? to_fts5(texto) : std::string();
    std::string sql =
        "SELECT e.id,e.unit_id,e.parent_id,e.is_dir,e.name,e.ext,e.size,e.mtime,e.attr,u.name,e.duration,e.comment,e.media,"
        "e.rating,(SELECT group_concat(tag_id) FROM entry_tags t WHERE t.entry_id=e.id) "
        "FROM entries e JOIN units u ON u.id=e.unit_id ";
    // Por nombre o por alias: UNION quita los duplicados (una carpeta cuyo
    // nombre y alias coinciden sale una sola vez).
    sql += match.empty() ? "WHERE 1"
                         : "WHERE e.id IN (SELECT rowid FROM entries_fts WHERE entries_fts MATCH ?1"
                           " UNION SELECT a.entry_id FROM aliases_fts JOIN aliases a ON a.id=aliases_fts.rowid"
                           " WHERE aliases_fts MATCH ?1)";
    for (int64_t t : opt.tag_ids)
        sql += " AND e.id IN (SELECT entry_id FROM entry_tags WHERE tag_id=" + std::to_string(t) + ")";
    if (opt.min_rating > 0) sql += " AND e.rating>=" + std::to_string(opt.min_rating);
    if (!opt.files) sql += " AND e.is_dir=1";
    if (!opt.folders) sql += " AND e.is_dir=0";
    if (opt.min_size) sql += " AND e.size>=" + std::to_string(*opt.min_size);
    if (opt.max_size) sql += " AND e.size<=" + std::to_string(*opt.max_size);
    if (!opt.unit_ids.empty()) {
        sql += " AND e.unit_id IN (";
        for (size_t i = 0; i < opt.unit_ids.size(); ++i) sql += (i ? "," : "") + std::to_string(opt.unit_ids[i]);
        sql += ")";
    }
    // Extensiones de las categorías y patrones: un archivo vale si cumple alguno («solo estos»); los
    // «excepto» quitan. Con «solo estos», las carpetas no salen (como antes con las extensiones).
    std::vector<std::string> exts;
    for (auto& x : opt.extensions) {
        std::string e = x;
        for (auto& ch : e) ch = static_cast<char>(std::tolower(static_cast<unsigned char>(ch)));
        exts.push_back(e);
    }
    sql += filtro.sql("e.name", "e.ext", "e.is_dir", exts.empty() && filtro.include.empty(), exts);
    if (opt.within_folder) {
        // Buscar dentro de una carpeta concreta y todas sus subcarpetas (CD Bank no lo permite).
        sql += " AND e.parent_id IN (WITH RECURSIVE sub(id) AS (SELECT ?2 UNION ALL "
               "SELECT x.id FROM entries x JOIN sub ON x.parent_id=sub.id WHERE x.is_dir=1) SELECT id FROM sub)";
    }
    sql += " ORDER BY e.is_dir DESC, e.name COLLATE TTNATURAL LIMIT " + std::to_string(opt.limit);

    Stmt s(db_, sql);
    if (!match.empty()) s.text(1, match);
    if (opt.within_folder) s.i64(2, *opt.within_folder);

    std::vector<SearchHit> out;
    while (s.step()) {
        SearchHit h;
        h.entry.id = s.col_i64(0);
        h.entry.unit_id = s.col_i64(1);
        if (!s.col_null(2)) h.entry.parent_id = s.col_i64(2);
        h.entry.is_dir = s.col_i64(3) != 0;
        h.entry.name = s.col_text(4);
        h.entry.ext = s.col_text(5);
        h.entry.size = s.col_i64(6);
        h.entry.mtime = s.col_i64(7);
        h.entry.attr = static_cast<int32_t>(s.col_i64(8));
        h.unit_name = s.col_text(9);
        h.entry.duration_ms = s.col_i64(10);
        h.entry.comment = s.col_text(11);
        h.entry.media = s.col_text(12);
        h.entry.rating = static_cast<int>(s.col_i64(13));
        const std::string tg = s.col_text(14);
        for (size_t i = 0; i < tg.size();) {
            size_t c = tg.find(',', i);
            if (c == std::string::npos) c = tg.size();
            h.entry.tags.push_back(std::stoll(tg.substr(i, c - i)));
            i = c + 1;
        }
        out.push_back(std::move(h));
    }
    // Rutas: la de cada carpeta se calcula una vez y la reutilizan todos sus archivos (antes, una consulta
    // recursiva por resultado: 300.000 resultados tardaban 9 s; para sacarlos todos, como CD Bank, n265).
    std::unordered_map<int64_t, std::string> carpeta;  // id → «Unidad:\\ruta» de esa carpeta
    Stmt padre(db_, "SELECT e.parent_id,e.name,u.name FROM entries e JOIN units u ON u.id=e.unit_id WHERE e.id=?");
    std::function<const std::string&(int64_t)> ruta_carpeta = [&](int64_t id) -> const std::string& {
        auto it = carpeta.find(id);
        if (it != carpeta.end()) return it->second;
        sqlite3_reset(padre.s);
        padre.i64(1, id);
        std::string r;
        if (padre.step()) {
            const bool raiz = padre.col_null(0);
            const int64_t p = raiz ? 0 : padre.col_i64(0);
            const std::string nombre = padre.col_text(1), unidad = padre.col_text(2);
            r = raiz ? unidad + ":\\" + nombre : ruta_carpeta(p) + "\\" + nombre;
        }
        return carpeta.emplace(id, std::move(r)).first->second;
    };
    for (auto& h : out)
        h.path = h.entry.parent_id ? ruta_carpeta(*h.entry.parent_id) + "\\" + h.entry.name
                                   : h.unit_name + ":\\" + h.entry.name;
    return out;
}

}  // namespace totalteca
