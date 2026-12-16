// TotalTeca 2026 – deshacer y rehacer (ver undo.hpp). Creado por KnX & Claude (Anthropic).
#include "totalteca/undo.hpp"

#include <sqlite3.h>

#include <cstdio>
#include <stdexcept>
#include <vector>

namespace totalteca {

namespace {

// Tablas cuyos cambios se pueden deshacer (las del catálogo; no las cachés ni meta).
const char* const kTablas[] = {"groups", "units",   "unit_groups", "entries",    "locations", "borrowers",
                               "loans",  "aliases", "tags",        "entry_tags", "unit_tags"};

void exec(sqlite3* db, const std::string& sql) {
    char* err = nullptr;
    if (sqlite3_exec(db, sql.c_str(), nullptr, nullptr, &err) != SQLITE_OK) {
        std::string m = err ? err : "error";
        sqlite3_free(err);
        throw std::runtime_error("Deshacer: " + m);
    }
}

// Literal de texto SQL ('...' con las comillas dobladas).
std::string lit(const std::string& s) {
    std::string o = "'";
    for (char c : s) {
        if (c == '\'') o += '\'';
        o += c;
    }
    return o + "'";
}

struct Columnas {
    std::vector<std::string> todas, clave;
};

Columnas columnas(sqlite3* db, const std::string& tabla) {
    Columnas c;
    sqlite3_stmt* s = nullptr;
    const std::string sql = "SELECT name, pk FROM pragma_table_info(?) ORDER BY pk";
    if (sqlite3_prepare_v2(db, sql.c_str(), -1, &s, nullptr) != SQLITE_OK) return c;
    sqlite3_bind_text(s, 1, tabla.c_str(), -1, SQLITE_TRANSIENT);
    std::vector<std::pair<int, std::string>> pk;
    while (sqlite3_step(s) == SQLITE_ROW) {
        std::string n = reinterpret_cast<const char*>(sqlite3_column_text(s, 0));
        const int k = sqlite3_column_int(s, 1);
        c.todas.push_back(n);
        if (k > 0) c.clave.push_back(n);
    }
    sqlite3_finalize(s);
    return c;
}

// Expresión SQL que da "a=… AND b=…" con los valores de [fila] (new u old).
std::string condicion(const Columnas& c, const char* fila) {
    std::string e;
    for (size_t i = 0; i < c.clave.size(); i++) {
        e += (i ? "||" + lit(" AND " + c.clave[i] + "=") : lit(c.clave[i] + "=")) + "||quote(" + fila + "." +
             c.clave[i] + ")";
    }
    return e;
}

// Expresión SQL con la orden que vuelve a poner la fila [old] tal como estaba.
std::string reinsertar(const std::string& t, const Columnas& c) {
    std::string cols, vals;
    for (size_t i = 0; i < c.todas.size(); i++) {
        cols += (i ? "," : "") + c.todas[i];
        vals += (i ? "||','||" : "") + std::string("quote(old.") + c.todas[i] + ")";
    }
    return lit("INSERT INTO main." + t + "(" + cols + ") VALUES(") + "||" + vals + "||')'";
}

}  // namespace

UndoLog::UndoLog(sqlite3* db, const std::string& log_path, int max_steps)
    : db_(db), path_(log_path), max_steps_(max_steps < 1 ? 1 : max_steps) {
    std::remove(path_.c_str());
    sqlite3_stmt* s = nullptr;
    sqlite3_prepare_v2(db_, "ATTACH DATABASE ? AS ttu", -1, &s, nullptr);
    sqlite3_bind_text(s, 1, path_.c_str(), -1, SQLITE_TRANSIENT);
    const int rc = sqlite3_step(s);
    sqlite3_finalize(s);
    if (rc != SQLITE_DONE) throw std::runtime_error(std::string("Deshacer: ") + sqlite3_errmsg(db_));
    // Diario en memoria: si una acción falla y se deshace, sus anotaciones también.
    exec(db_,
         "PRAGMA ttu.journal_mode=MEMORY; PRAGMA ttu.synchronous=OFF;"
         "CREATE TABLE ttu.ttu_st(cur INTEGER NOT NULL); INSERT INTO ttu.ttu_st VALUES(0);"
         "CREATE TABLE ttu.ttu_steps(id INTEGER PRIMARY KEY, kind INTEGER NOT NULL, label TEXT NOT NULL);"
         "CREATE TABLE ttu.ttu_log(seq INTEGER PRIMARY KEY, step INTEGER NOT NULL, sql TEXT NOT NULL);"
         "CREATE INDEX ttu.ttu_log_step ON ttu_log(step);"
         // Unidades añadidas en cada paso: sus carpetas y archivos no se anotan uno a uno
         // (deshacer quita la unidad entera de una vez).
         "CREATE TABLE ttu.ttu_new_units(step INTEGER NOT NULL, unit_id INTEGER NOT NULL,"
         " PRIMARY KEY(unit_id, step)) WITHOUT ROWID;"
         // Unidades eliminadas en cada paso, con copia de sus carpetas y archivos (deshacer los
         // vuelve a poner de una vez).
         "CREATE TABLE ttu.ttu_del_units(step INTEGER NOT NULL, unit_id INTEGER NOT NULL,"
         " PRIMARY KEY(unit_id, step)) WITHOUT ROWID;"
         "CREATE TABLE ttu.ttu_del_entries AS SELECT 0 AS step, * FROM main.entries WHERE 0;"
         "CREATE INDEX ttu.ttu_del_entries_unit ON ttu_del_entries(step, unit_id);");
    const std::string paso = "(SELECT cur FROM ttu.ttu_st)";
    for (const char* t : kTablas) {
        const Columnas c = columnas(db_, t);
        if (c.todas.empty() || c.clave.empty()) continue;
        const std::string T = t;
        std::string al_insertar = lit("DELETE FROM main." + T + " WHERE ") + "||" + condicion(c, "new");
        std::string al_borrar = reinsertar(T, c);
        std::string set;
        for (size_t i = 0; i < c.todas.size(); i++) {
            set += (i ? "||" + lit("," + c.todas[i] + "=") : lit(c.todas[i] + "=")) + "||quote(old." + c.todas[i] +
                   ")";
        }
        std::string al_cambiar = lit("UPDATE main." + T + " SET ") + "||" + set + "||" + lit(" WHERE ") + "||" +
                                 condicion(c, "new");
        if (T == "entries") {
            // El índice de texto de los nombres se mantiene a mano (no tiene disparadores).
            al_insertar = lit("INSERT INTO main.entries_fts(entries_fts,rowid,name) VALUES('delete',") +
                          "||new.id||','||quote(new.name)||');'||" + al_insertar;
            al_borrar += "||';'||" + lit("INSERT INTO main.entries_fts(rowid,name) VALUES(") +
                         "||old.id||','||quote(old.name)||')'";
            al_cambiar = "CASE WHEN old.name IS new.name THEN " + al_cambiar + " ELSE " +
                         lit("INSERT INTO main.entries_fts(entries_fts,rowid,name) VALUES('delete',") +
                         "||new.id||','||quote(new.name)||');'||" + al_cambiar + "||';'||" +
                         lit("INSERT INTO main.entries_fts(rowid,name) VALUES(") +
                         "||old.id||','||quote(old.name)||')' END";
        }
        if (T == "units") {
            al_insertar = lit("INSERT INTO main.entries_fts(entries_fts,rowid,name) SELECT 'delete',id,name FROM "
                              "main.entries WHERE unit_id=") +
                          "||new.id||';'||" + al_insertar;
        }
        const std::string cuando = " WHEN " + paso + ">0 BEGIN INSERT INTO ttu_log(step,sql) VALUES(" + paso + ",";
        if (T == "units") {
            exec(db_, "CREATE TEMP TRIGGER ttu_units_i AFTER INSERT ON main.units" + cuando + al_insertar +
                          "); INSERT OR IGNORE INTO ttu_new_units VALUES(" + paso + ",new.id); END;");
        } else if (T == "entries") {
            exec(db_, "CREATE TEMP TRIGGER ttu_entries_i AFTER INSERT ON main.entries WHEN " + paso +
                          ">0 AND NOT EXISTS(SELECT 1 FROM ttu.ttu_new_units WHERE unit_id=new.unit_id AND step=" +
                          paso + ") BEGIN INSERT INTO ttu_log(step,sql) VALUES(" + paso + "," + al_insertar +
                          "); END;");
        } else {
            exec(db_, "CREATE TEMP TRIGGER ttu_" + T + "_i AFTER INSERT ON main." + T + cuando + al_insertar + "); END;");
        }
        if (T == "units") {
            std::string cols;
            for (const auto& n : columnas(db_, "entries").todas) cols += (cols.empty() ? "" : ",") + n;
            const std::string donde = lit(" FROM ttu.ttu_del_entries WHERE step=") + "||" + paso + "||" +
                                      lit(" AND unit_id=") + "||old.id";
            exec(db_, "CREATE TEMP TRIGGER ttu_units_b BEFORE DELETE ON main.units WHEN " + paso +
                          ">0 BEGIN INSERT INTO ttu_del_entries SELECT " + paso +
                          ", * FROM main.entries WHERE unit_id=old.id; INSERT OR IGNORE INTO ttu_del_units VALUES(" +
                          paso + ",old.id); INSERT INTO ttu_log(step,sql) VALUES(" + paso + "," +
                          lit("INSERT INTO main.entries(" + cols + ") SELECT " + cols) + "||" + donde + "||';'||" +
                          lit("INSERT INTO main.entries_fts(rowid,name) SELECT id,name") + "||" + donde + "); END;");
        }
        if (T == "entries") {
            exec(db_, "CREATE TEMP TRIGGER ttu_entries_d AFTER DELETE ON main.entries WHEN " + paso +
                          ">0 AND NOT EXISTS(SELECT 1 FROM ttu.ttu_del_units WHERE unit_id=old.unit_id AND step=" +
                          paso + ") BEGIN INSERT INTO ttu_log(step,sql) VALUES(" + paso + "," + al_borrar +
                          "); END;");
            exec(db_, "CREATE TEMP TRIGGER ttu_entries_u AFTER UPDATE ON main.entries" + cuando + al_cambiar +
                          "); END;");
            continue;
        }
        exec(db_, "CREATE TEMP TRIGGER ttu_" + T + "_d AFTER DELETE ON main." + T + cuando + al_borrar + "); END;");
        exec(db_, "CREATE TEMP TRIGGER ttu_" + T + "_u AFTER UPDATE ON main." + T + cuando + al_cambiar + "); END;");
    }
}

UndoLog::~UndoLog() {
    for (const char* t : kTablas) {
        for (const char* k : {"_i", "_d", "_u", "_b"}) {
            sqlite3_exec(db_, ("DROP TRIGGER IF EXISTS temp.ttu_" + std::string(t) + k).c_str(), nullptr, nullptr,
                         nullptr);
        }
    }
    sqlite3_exec(db_, "DETACH DATABASE ttu", nullptr, nullptr, nullptr);
    std::remove(path_.c_str());
}

void UndoLog::drop_empty() {
    exec(db_,
         "DELETE FROM ttu.ttu_steps WHERE id<>(SELECT cur FROM ttu.ttu_st) AND NOT EXISTS("
         "SELECT 1 FROM ttu.ttu_log WHERE step=ttu_steps.id)");
}

void UndoLog::begin(const std::string& label) {
    exec(db_, "BEGIN");
    try {
        exec(db_,
             "DELETE FROM ttu.ttu_log WHERE step IN (SELECT id FROM ttu.ttu_steps WHERE kind=1);"
             "DELETE FROM ttu.ttu_steps WHERE kind=1; UPDATE ttu.ttu_st SET cur=0;");
        drop_empty();
        exec(db_, "INSERT INTO ttu.ttu_steps(kind,label) VALUES(0," + lit(label) + ");"
                  "UPDATE ttu.ttu_st SET cur=last_insert_rowid();");
        const std::string viejos = "SELECT id FROM ttu.ttu_steps WHERE kind=0 ORDER BY id DESC LIMIT -1 OFFSET " +
                                   std::to_string(max_steps_);
        exec(db_, "DELETE FROM ttu.ttu_log WHERE step IN (" + viejos + "); DELETE FROM ttu.ttu_steps WHERE id IN (" + viejos +
                      "); DELETE FROM ttu.ttu_new_units WHERE step NOT IN (SELECT id FROM ttu.ttu_steps);"
                  "DELETE FROM ttu.ttu_del_units WHERE step NOT IN (SELECT id FROM ttu.ttu_steps);"
                  "DELETE FROM ttu.ttu_del_entries WHERE step NOT IN (SELECT id FROM ttu.ttu_steps);");
        exec(db_, "COMMIT");
    } catch (...) {
        sqlite3_exec(db_, "ROLLBACK", nullptr, nullptr, nullptr);
        throw;
    }
}

void UndoLog::pause() { exec(db_, "UPDATE ttu.ttu_st SET cur=0"); }

std::optional<std::string> UndoLog::replay(int from_kind, int to_kind) {
    exec(db_, "UPDATE ttu.ttu_st SET cur=0");
    drop_empty();
    sqlite3_stmt* s = nullptr;
    sqlite3_prepare_v2(db_, "SELECT id, label FROM ttu.ttu_steps WHERE kind=? ORDER BY id DESC LIMIT 1", -1, &s, nullptr);
    sqlite3_bind_int(s, 1, from_kind);
    int64_t paso = 0;
    std::string nombre;
    if (sqlite3_step(s) == SQLITE_ROW) {
        paso = sqlite3_column_int64(s, 0);
        nombre = reinterpret_cast<const char*>(sqlite3_column_text(s, 1));
    }
    sqlite3_finalize(s);
    if (paso == 0) return std::nullopt;
    std::vector<std::string> ordenes;
    sqlite3_prepare_v2(db_, "SELECT sql FROM ttu.ttu_log WHERE step=? ORDER BY seq DESC", -1, &s, nullptr);
    sqlite3_bind_int64(s, 1, paso);
    while (sqlite3_step(s) == SQLITE_ROW) ordenes.emplace_back(reinterpret_cast<const char*>(sqlite3_column_text(s, 0)));
    sqlite3_finalize(s);
    toco_entradas_ = false;
    for (const auto& o : ordenes)
        if (o.find("entries") != std::string::npos) toco_entradas_ = true;
    exec(db_, "BEGIN");
    try {
        // Al volver atrás, una carpeta puede reaparecer antes que su unidad: se comprueba al final.
        exec(db_, "PRAGMA defer_foreign_keys=ON");
        exec(db_, "INSERT INTO ttu.ttu_steps(kind,label) VALUES(" + std::to_string(to_kind) + "," + lit(nombre) +
                      "); UPDATE ttu.ttu_st SET cur=last_insert_rowid();");
        for (const auto& o : ordenes) exec(db_, o);
        const std::string p = std::to_string(paso);
        exec(db_, "DELETE FROM ttu.ttu_log WHERE step=" + p + "; DELETE FROM ttu.ttu_steps WHERE id=" + p +
                      "; DELETE FROM ttu.ttu_new_units WHERE step=" + p + "; DELETE FROM ttu.ttu_del_units WHERE step=" +
                      p + "; DELETE FROM ttu.ttu_del_entries WHERE step=" + p + "; UPDATE ttu.ttu_st SET cur=0;");
        exec(db_, "COMMIT");
    } catch (...) {
        sqlite3_exec(db_, "ROLLBACK", nullptr, nullptr, nullptr);
        sqlite3_exec(db_, "UPDATE ttu.ttu_st SET cur=0", nullptr, nullptr, nullptr);
        throw;
    }
    return nombre;
}

std::optional<std::string> UndoLog::undo() { return replay(0, 1); }
std::optional<std::string> UndoLog::redo() { return replay(1, 0); }

namespace {
std::string texto(sqlite3* db, const char* sql) {
    sqlite3_stmt* s = nullptr;
    std::string r;
    if (sqlite3_prepare_v2(db, sql, -1, &s, nullptr) == SQLITE_OK && sqlite3_step(s) == SQLITE_ROW &&
        sqlite3_column_text(s, 0))
        r = reinterpret_cast<const char*>(sqlite3_column_text(s, 0));
    sqlite3_finalize(s);
    return r;
}
}  // namespace

std::string UndoLog::next_undo() {
    return texto(db_,
                 "SELECT label FROM ttu.ttu_steps WHERE kind=0 AND EXISTS(SELECT 1 FROM ttu.ttu_log WHERE step=ttu_steps.id) "
                 "ORDER BY id DESC LIMIT 1");
}
std::string UndoLog::next_redo() {
    return texto(db_,
                 "SELECT label FROM ttu.ttu_steps WHERE kind=1 AND EXISTS(SELECT 1 FROM ttu.ttu_log WHERE step=ttu_steps.id) "
                 "ORDER BY id DESC LIMIT 1");
}
int UndoLog::undo_count() {
    return std::stoi("0" + texto(db_,
                                 "SELECT count(*) FROM ttu.ttu_steps WHERE kind=0 AND "
                                 "EXISTS(SELECT 1 FROM ttu.ttu_log WHERE step=ttu_steps.id)"));
}
int UndoLog::redo_count() {
    return std::stoi("0" + texto(db_,
                                 "SELECT count(*) FROM ttu.ttu_steps WHERE kind=1 AND "
                                 "EXISTS(SELECT 1 FROM ttu.ttu_log WHERE step=ttu_steps.id)"));
}

}  // namespace totalteca
