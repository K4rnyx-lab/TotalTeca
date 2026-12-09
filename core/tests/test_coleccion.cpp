// TotalTeca 2026 – pruebas de ubicaciones, préstamos, plantillas, alias y
// migración del catálogo de la versión 1 a la 2.
#include <sqlite3.h>

#include <cstdio>
#include <initializer_list>
#include <iostream>
#include <stdexcept>
#include <string>

#include "totalteca/catalog.hpp"
#include "totalteca/collection.hpp"

using namespace totalteca;

static int failures = 0;

#define CHECK(cond)                                                              \
    do {                                                                         \
        if (!(cond)) {                                                           \
            ++failures;                                                          \
            std::cerr << "FALLO " << __FILE__ << ":" << __LINE__ << "  " #cond "\n"; \
        }                                                                        \
    } while (0)

#define CHECK_EQ(a, b)                                                                      \
    do {                                                                                    \
        auto va = (a);                                                                      \
        auto vb = (b);                                                                      \
        if (!(va == vb)) {                                                                  \
            ++failures;                                                                     \
            std::cerr << "FALLO " << __FILE__ << ":" << __LINE__ << "  " #a " = [" << va    \
                      << "] esperado [" << vb << "]\n";                                     \
        }                                                                                   \
    } while (0)

// Comprueba que la expresión lanza std::runtime_error.
#define CHECK_THROWS(expr)                     \
    do {                                       \
        bool threw_ = false;                   \
        try {                                  \
            expr;                              \
        } catch (const std::runtime_error&) {  \
            threw_ = true;                     \
        }                                      \
        CHECK(threw_ && #expr);                \
    } while (0)

static void remove_db(const std::string& path) {
    std::remove(path.c_str());
    std::remove((path + "-wal").c_str());
    std::remove((path + "-shm").c_str());
}

static int64_t scalar(Catalog& cat, const char* sql) {
    sqlite3_stmt* s = nullptr;
    if (sqlite3_prepare_v2(cat.handle(), sql, -1, &s, nullptr) != SQLITE_OK) return -1;
    int64_t v = sqlite3_step(s) == SQLITE_ROW ? sqlite3_column_int64(s, 0) : -1;
    sqlite3_finalize(s);
    return v;
}

static size_t search_count(Catalog& cat, const std::string& q) {
    SearchOptions o;
    o.query = q;
    return cat.search(o).size();
}

static void test_template() {
    std::map<std::string, std::string> v{{"numero", "42"}, {"etiqueta", "FOTOS_2024"}, {"grupo", "Archivo"}};
    CHECK_EQ(expand_template("#{numero:00000}", v), std::string("#00042"));
    CHECK_EQ(expand_template("{numero:0}", v), std::string("42"));  // nunca recorta
    CHECK_EQ(expand_template("{grupo} {etiqueta}", v), std::string("Archivo FOTOS_2024"));
    CHECK_EQ(expand_template("{desconocida} {{x}}", v), std::string("{desconocida} {x}"));
    CHECK_EQ(expand_template("abierta {numero", v), std::string("abierta {numero"));

    UnitTemplate t;
    t.underscores_to_spaces = true;
    v["fecha"] = "07/12/2026";
    auto r = render_unit_template(t, v);
    CHECK_EQ(r.name, std::string("Archivo FOTOS 2024"));
    CHECK_EQ(r.code, std::string("#00042"));
    CHECK_EQ(r.description,
             std::string("disco Archivo FOTOS 2024\r\n cargado en el catálogo el 07/12/2026\r\n-------"));
    v["grupo"] = "";  // sin grupo no queda un espacio delante
    CHECK_EQ(render_unit_template(UnitTemplate{}, v).name, std::string("FOTOS_2024"));
}

static void test_dates() {
    CHECK_EQ(add_days("2026-12-07", 30), std::string("2027-01-06"));
    CHECK_EQ(add_days("2028-02-28", 1), std::string("2028-02-29"));  // bisiesto
    CHECK_EQ(add_days("2026-03-01", -1), std::string("2026-02-28"));
    CHECK_EQ(add_days("2026-12-07T10:30:00", 0), std::string("2026-12-07"));
    CHECK_THROWS(add_days("2026-02-30", 1));
    CHECK_THROWS(add_days("07/12/2026", 1));
    CHECK_EQ(today_iso().size(), size_t(10));
}

static void test_collection() {
    const std::string path = "tt_test_coleccion.ttc";
    remove_db(path);
    {
        Catalog cat(path);
        CHECK_EQ(scalar(cat, "PRAGMA user_version"), 7);

        Group g;
        g.name = "Copias";
        int64_t gid = cat.add_group(g);
        Unit u;
        u.name = "provisional";
        u.label = "MIS_FOTOS";
        u.cataloged_at = "2026-12-07T09:00:00";
        int64_t uid = cat.add_unit(u);
        cat.add_unit_to_group(uid, gid);
        Unit u2;
        u2.name = "Otro";
        int64_t uid2 = cat.add_unit(u2);

        // --- Plantilla aplicada a una unidad real.
        UnitTemplate t;
        t.underscores_to_spaces = true;
        auto r = apply_unit_template(cat, uid, t);
        CHECK_EQ(r.name, std::string("Copias MIS FOTOS"));
        char code[16];
        std::snprintf(code, sizeof code, "#%05lld", static_cast<long long>(uid));
        CHECK_EQ(r.code, std::string(code));
        auto un = cat.unit(uid);
        CHECK(un.has_value());
        if (un) {
            CHECK_EQ(un->name, std::string("Copias MIS FOTOS"));
            CHECK_EQ(un->code, std::string(code));
            CHECK(un->description.find("07/12/2026") != std::string::npos);
        }

        // --- Ubicaciones.
        int64_t l1 = add_location(cat, {0, "Estantería 1", "Salón"});
        int64_t l2 = add_location(cat, {0, "Caja azul", ""});
        CHECK_EQ(locations(cat).size(), size_t(2));
        CHECK_EQ(locations(cat)[0].name, std::string("Caja azul"));
        CHECK_THROWS(add_location(cat, {0, "  ", ""}));
        set_unit_location(cat, uid, l1);
        un = cat.unit(uid);
        CHECK(un && un->location_id && *un->location_id == l1);
        CHECK(un && un->location == "Estantería 1");
        update_location(cat, {l1, "Estantería 2", "Salón"});
        CHECK_EQ(cat.unit(uid)->location, std::string("Estantería 2"));
        CHECK_EQ(units_at_location(cat, l1).size(), size_t(1));
        CHECK_THROWS(set_unit_location(cat, uid, 9999));
        CHECK_THROWS(set_unit_location(cat, 9999, l1));
        set_unit_location(cat, uid2, l2);
        delete_location(cat, l2);
        CHECK(!cat.unit(uid2)->location_id);
        CHECK_EQ(cat.unit(uid2)->location, std::string(""));
        CHECK(!location(cat, l2));
        set_unit_location(cat, uid, std::nullopt);
        CHECK_EQ(cat.unit(uid)->location, std::string(""));

        // --- Préstamos.
        int64_t ana = add_borrower(cat, {0, "Ana", "ana@example.com", ""});
        int64_t luis = add_borrower(cat, {0, "Luis", "", ""});
        int64_t p1 = lend_unit(cat, uid, ana, "2026-11-01");  // 30 días -> 2026-12-01
        CHECK_THROWS(lend_unit(cat, uid, luis, "2026-11-02"));  // ya prestada
        CHECK_THROWS(lend_unit(cat, uid2, 9999, "2026-11-02"));
        CHECK_THROWS(lend_unit(cat, uid2, luis, "2026-13-01"));
        int64_t p2 = lend_unit(cat, uid2, luis, "2026-12-01", 14, "con funda");
        auto act = active_loans(cat);
        CHECK_EQ(act.size(), size_t(2));
        if (act.size() == 2) {
            CHECK_EQ(act[0].id, p1);
            CHECK_EQ(act[0].due_at, std::string("2026-12-01"));
            CHECK_EQ(act[0].borrower_name, std::string("Ana"));
            CHECK_EQ(act[1].due_at, std::string("2026-12-15"));
            CHECK_EQ(act[1].notes, std::string("con funda"));
        }
        CHECK_EQ(overdue_loans(cat, "2026-12-01").size(), size_t(0));  // vence ese día: aún no
        CHECK_EQ(overdue_loans(cat, "2026-12-02").size(), size_t(1));
        CHECK_EQ(overdue_loans(cat, "2026-12-16T08:00:00").size(), size_t(2));
        CHECK_THROWS(return_loan(cat, p1, "2026-10-01"));  // antes de prestarlo
        return_loan(cat, p1, "2026-12-05");
        CHECK_THROWS(return_loan(cat, p1, "2026-12-06"));  // ya devuelto
        CHECK_THROWS(return_loan(cat, 9999));
        CHECK_EQ(active_loans(cat).size(), size_t(1));
        CHECK(!active_loan_of_unit(cat, uid));
        CHECK(active_loan_of_unit(cat, uid2).has_value());
        int64_t p3 = lend_unit(cat, uid, luis, "2026-12-06", 7);
        auto hist = unit_loan_history(cat, uid);
        CHECK_EQ(hist.size(), size_t(2));
        if (hist.size() == 2) {
            CHECK_EQ(hist[0].id, p3);
            CHECK_EQ(hist[1].id, p1);
            CHECK(hist[1].returned_at && *hist[1].returned_at == "2026-12-05");
            CHECK(!hist[0].returned_at);
        }
        CHECK_THROWS(delete_borrower(cat, ana));  // tiene historial
        int64_t nadie = add_borrower(cat, {0, "Sin préstamos", "", ""});
        delete_borrower(cat, nadie);
        CHECK_EQ(borrowers(cat).size(), size_t(2));
        (void)p2;

        // Dentro de una transacción manual (Catalog::begin) también funciona y se deshace.
        cat.begin();
        add_location(cat, {0, "Temporal", ""});
        cat.rollback();
        CHECK_EQ(locations(cat).size(), size_t(1));
        cat.begin();
        update_location(cat, {l1, "Estantería 3", ""});
        cat.commit();
        CHECK_EQ(location(cat, l1)->name, std::string("Estantería 3"));

        // --- Alias y búsqueda.
        int64_t id = cat.next_entry_id();
        Entry dir;
        dir.id = id;
        dir.unit_id = uid;
        dir.is_dir = true;
        dir.name = "DCIM";
        cat.add_entry(dir);
        Entry f;
        f.id = id + 1;
        f.unit_id = uid;
        f.parent_id = id;
        f.name = "IMG_0001.jpg";
        f.ext = "jpg";
        cat.add_entry(f);
        cat.index_entries_from(id);

        CHECK_EQ(search_count(cat, "vacaciones"), size_t(0));
        add_alias(cat, id, "Vacaciones en Teruel");
        add_alias(cat, id, "Vacaciones en Teruel");  // repetido: se ignora
        add_alias(cat, id, "DCIM cámara");           // coincide también con el nombre
        CHECK_THROWS(add_alias(cat, id, " "));
        CHECK_THROWS(add_alias(cat, 999999, "x"));
        CHECK_EQ(aliases_of(cat, id).size(), size_t(2));
        CHECK_EQ(search_count(cat, "vacaciones"), size_t(1));
        CHECK_EQ(search_count(cat, "camara"), size_t(1));  // sin tilde
        CHECK_EQ(search_count(cat, "dcim"), size_t(1));    // nombre y alias: sin duplicar
        {
            SearchOptions o;
            o.query = "vacaciones";
            o.folders = false;  // los filtros se aplican también a lo encontrado por alias
            CHECK_EQ(cat.search(o).size(), size_t(0));
            o.folders = true;
            auto hits = cat.search(o);
            CHECK(!hits.empty() && hits[0].path == "Copias MIS FOTOS:\\DCIM");
        }
        remove_alias(cat, id, "Vacaciones en Teruel");
        CHECK_EQ(search_count(cat, "vacaciones"), size_t(0));
        add_alias(cat, id + 1, "Primera foto");
        cat.rebuild_search_index();
        CHECK_EQ(search_count(cat, "primera"), size_t(1));
        // Al borrar la carpeta y su contenido, sus alias desaparecen del índice.
        cat.delete_entries(cat.subtree_ids(id));
        CHECK_EQ(scalar(cat, "SELECT COUNT(*) FROM aliases"), 0);
        CHECK_EQ(search_count(cat, "primera"), size_t(0));
        CHECK_EQ(search_count(cat, "camara"), size_t(0));
        cat.optimize();

        set_unit_alias(cat, uid, "Fotos de casa");
        CHECK_EQ(cat.unit(uid)->alias, std::string("Fotos de casa"));
        CHECK_THROWS(set_unit_alias(cat, 9999, "x"));
    }
    {
        Catalog again(path);  // reabrir un catálogo de la versión 2 no cambia nada
        CHECK_EQ(scalar(again, "PRAGMA user_version"), 7);
        CHECK_EQ(locations(again).size(), size_t(1));
        CHECK_EQ(active_loans(again).size(), size_t(2));
    }
    remove_db(path);
}

// Esquema exacto de la versión 1 (antes de ubicaciones, préstamos y alias).
static const char* kSchemaV1 = R"SQL(
CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT) WITHOUT ROWID;
CREATE TABLE groups(id INTEGER PRIMARY KEY, parent_id INTEGER REFERENCES groups(id) ON DELETE CASCADE,
  name TEXT NOT NULL, description TEXT NOT NULL DEFAULT '', created TEXT NOT NULL DEFAULT '',
  modified TEXT NOT NULL DEFAULT '');
CREATE TABLE units(id INTEGER PRIMARY KEY, name TEXT NOT NULL, label TEXT NOT NULL DEFAULT '',
  serial TEXT NOT NULL DEFAULT '', filesystem TEXT NOT NULL DEFAULT '', source_path TEXT NOT NULL DEFAULT '',
  media_type INTEGER NOT NULL DEFAULT 0, capacity INTEGER NOT NULL DEFAULT 0, used INTEGER NOT NULL DEFAULT 0,
  free_space INTEGER NOT NULL DEFAULT 0, cataloged_at TEXT NOT NULL DEFAULT '', modified_at TEXT NOT NULL DEFAULT '',
  description TEXT NOT NULL DEFAULT '', location TEXT NOT NULL DEFAULT '', barcode TEXT NOT NULL DEFAULT '',
  code TEXT NOT NULL DEFAULT '', price REAL);
CREATE INDEX units_identity ON units(serial, source_path);
CREATE TABLE unit_groups(unit_id INTEGER NOT NULL REFERENCES units(id) ON DELETE CASCADE,
  group_id INTEGER NOT NULL REFERENCES groups(id) ON DELETE CASCADE, PRIMARY KEY(unit_id, group_id)) WITHOUT ROWID;
CREATE TABLE entries(id INTEGER PRIMARY KEY, unit_id INTEGER NOT NULL REFERENCES units(id) ON DELETE CASCADE,
  parent_id INTEGER, is_dir INTEGER NOT NULL, name TEXT NOT NULL, ext TEXT NOT NULL DEFAULT '',
  size INTEGER NOT NULL DEFAULT 0, mtime INTEGER NOT NULL DEFAULT 0, attr INTEGER NOT NULL DEFAULT 0);
CREATE INDEX entries_children ON entries(parent_id) WHERE parent_id IS NOT NULL;
CREATE INDEX entries_roots ON entries(unit_id) WHERE parent_id IS NULL;
CREATE VIRTUAL TABLE entries_fts USING fts5(name, content='entries', content_rowid='id',
  tokenize='unicode61 remove_diacritics 2', columnsize=0);
INSERT INTO meta VALUES('app','TotalTeca 2026');
INSERT INTO groups(id,name) VALUES(1,'Música');
INSERT INTO units(id,name,serial,location,code,used) VALUES(1,'Queen Live','AB12','Estantería vieja','#00001',123);
INSERT INTO unit_groups VALUES(1,1);
INSERT INTO entries(id,unit_id,parent_id,is_dir,name,ext,size) VALUES(1,1,NULL,1,'Wembley',''  ,0),
  (2,1,1,0,'Bohemian Rhapsody.flac','flac',123);
INSERT INTO entries_fts(entries_fts) VALUES('rebuild');
PRAGMA user_version=1;
PRAGMA application_id=1414816609;
)SQL";

static void test_migration() {
    const std::string path = "tt_test_migracion_v1.ttc";
    remove_db(path);
    {
        sqlite3* db = nullptr;
        CHECK(sqlite3_open(path.c_str(), &db) == SQLITE_OK);
        char* err = nullptr;
        int rc = sqlite3_exec(db, kSchemaV1, nullptr, nullptr, &err);
        if (rc != SQLITE_OK) std::cerr << "SQL v1: " << (err ? err : "?") << "\n";
        sqlite3_free(err);
        CHECK(rc == SQLITE_OK);
        sqlite3_close(db);
    }
    {
        Catalog cat(path);
        CHECK_EQ(scalar(cat, "PRAGMA user_version"), 7);
        for (const char* t : {"locations", "borrowers", "loans", "aliases", "aliases_fts"}) {
            std::string sql = std::string("SELECT COUNT(*) FROM sqlite_master WHERE name='") + t + "'";
            CHECK_EQ(scalar(cat, sql.c_str()), 1);
        }
        CHECK_EQ(scalar(cat, "SELECT COUNT(*) FROM pragma_table_info('units') WHERE name IN ('location_id','alias','only_paths')"), 3);
        CHECK_EQ(scalar(cat, "SELECT COUNT(*) FROM pragma_table_info('entries') WHERE name IN ('duration','comment')"), 2);
        // Versión 6: valoración y etiquetas propias.
        CHECK_EQ(scalar(cat, "SELECT COUNT(*) FROM pragma_table_info('entries') WHERE name='rating'"), 1);
        CHECK_EQ(scalar(cat, "SELECT COUNT(*) FROM pragma_table_info('units') WHERE name='rating'"), 1);
        for (const char* t : {"tags", "entry_tags", "unit_tags"}) {
            std::string sql = std::string("SELECT COUNT(*) FROM sqlite_master WHERE name='") + t + "'";
            CHECK_EQ(scalar(cat, sql.c_str()), 1);
        }
        CHECK_EQ(scalar(cat, "PRAGMA foreign_key_check"), -1);  // sin filas = sin errores

        // Los datos anteriores siguen.
        auto us = cat.units();
        CHECK_EQ(us.size(), size_t(1));
        if (!us.empty()) {
            CHECK_EQ(us[0].name, std::string("Queen Live"));
            CHECK_EQ(us[0].location, std::string("Estantería vieja"));
            CHECK_EQ(us[0].code, std::string("#00001"));
            CHECK(!us[0].location_id);
            CHECK_EQ(us[0].alias, std::string(""));
        }
        CHECK_EQ(cat.stats().files, int64_t(1));
        CHECK_EQ(cat.units_in_group(1).size(), size_t(1));
        CHECK_EQ(search_count(cat, "bohemian"), size_t(1));

        // Y las funciones nuevas funcionan sobre el catálogo migrado.
        int64_t loc = add_location(cat, {0, "Estantería nueva", ""});
        set_unit_location(cat, 1, loc);
        CHECK_EQ(cat.unit(1)->location, std::string("Estantería nueva"));
        add_alias(cat, 1, "Live Aid");
        CHECK_EQ(search_count(cat, "aid"), size_t(1));
        int64_t b = add_borrower(cat, {0, "Pedro", "", ""});
        lend_unit(cat, 1, b, "2026-12-07");
        CHECK_EQ(active_loans(cat).size(), size_t(1));
    }
    {
        Catalog cat(path);  // segunda apertura: ya es versión 2
        CHECK_EQ(scalar(cat, "PRAGMA user_version"), 7);
        CHECK_EQ(cat.unit(1)->location_id.value_or(0), int64_t(1));
    }
    {
        // Un catálogo de una versión futura no se abre.
        sqlite3* db = nullptr;
        sqlite3_open(path.c_str(), &db);
        sqlite3_exec(db, "PRAGMA user_version=99", nullptr, nullptr, nullptr);
        sqlite3_close(db);
        CHECK_THROWS(Catalog future(path));
    }
    remove_db(path);
}

int main() {
    try {
        test_template();
        test_dates();
        test_collection();
        test_migration();
    } catch (const std::exception& e) {
        std::cerr << "Excepción: " << e.what() << "\n";
        ++failures;
    }
    if (failures) {
        std::cerr << failures << " fallo(s)\n";
        return 1;
    }
    std::cout << "Pruebas de colección: todo correcto\n";
    return 0;
}
