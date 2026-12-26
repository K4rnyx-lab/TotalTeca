// TotalTeca 2026 – interfaz en C del núcleo (ver capi.h).
#include "totalteca/ruta.hpp"
#include "totalteca/capi.h"

#include <atomic>
#include <cctype>
#include <functional>
#include <map>
#include <sqlite3.h>

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <memory>
#include <fstream>
#include <iterator>
#include <sstream>
#include <string>
#include <ctime>
#include <unordered_map>
#include <vector>

#include "totalteca/analysis.hpp"
#include "totalteca/archive.hpp"
#include "totalteca/optical.hpp"
#include "totalteca/usb_drive.hpp"
#include "totalteca/catalog.hpp"
#include "totalteca/cdbank.hpp"
#include "totalteca/collection.hpp"
#include "totalteca/loans_io.hpp"
#include "totalteca/repair.hpp"
#include "totalteca/romdat.hpp"
#include "totalteca/report.hpp"
#include "totalteca/stats.hpp"
#include "totalteca/scanner.hpp"
#include "totalteca/text.hpp"
#include "totalteca/idioma.hpp"

using totalteca::tr;
using totalteca::trf;
#include "totalteca/undo.hpp"

// Recuentos que obligan a recorrer todas las entradas (archivos y carpetas por unidad, totales del catálogo,
// discos de vídeo): con millones de archivos tardan segundos, así que se guardan y solo se rehacen si el
// catálogo cambió desde entonces (sqlite3_total_changes). Lo que no toca las entradas (ordenar, cambiar
// nombres, mover grupos y unidades, etiquetas…) los deja valer (ver MismasEntradas).
struct Recuentos {
    bool valido = false;
    long long cambios = 0;
    std::map<int64_t, std::pair<int64_t, int64_t>> por_unidad;
    std::map<int64_t, std::string> video;
    totalteca::CatalogStats totales{};
};

struct TTCatalog {
    std::unique_ptr<totalteca::Catalog> cat;
    Recuentos recuentos;
    // Filtro de archivos (*.mp3, -*.tmp…) para lo siguiente que se pida: tt_set_name_filter.
    totalteca::NameFilter filtro;
    // Va después de cat: se destruye antes (quita sus disparadores mientras la base sigue abierta).
    std::unique_ptr<totalteca::UndoLog> undo;
};

namespace {

long long cambios_de(TTCatalog* c) { return static_cast<long long>(sqlite3_total_changes64(c->cat->handle())); }

// Los recuentos, al día.
Recuentos& recuentos(TTCatalog* c) {
    auto& r = c->recuentos;
    if (!r.valido || r.cambios != cambios_de(c)) {
        r.por_unidad = c->cat->unit_counts(&r.totales);
        r.video = c->cat->video_discs();
        r.valido = true;
        r.cambios = cambios_de(c);
    }
    return r;
}

// Los recuentos van también dentro del catálogo comprimido (tabla tt_recuentos), para no tener que recorrer
// todas las entradas al abrirlo: con 2,6 M de archivos, en una tableta de 2013, eran unos 12 s parados en el
// 98 % (APK 8, 23/12/2026). Fila -1: totales del catálogo (carpetas, archivos y bytes).
const char* const kTablaRecuentos = "tt_recuentos";

std::string sql_recuentos(TTCatalog* c) {
    const auto& r = recuentos(c);
    std::string sql = std::string("DROP TABLE IF EXISTS ") + kTablaRecuentos + "; CREATE TABLE " + kTablaRecuentos +
                      "(unit_id INTEGER PRIMARY KEY, folders INTEGER, files INTEGER, bytes INTEGER);"
                      "INSERT INTO " + kTablaRecuentos + " VALUES(-1," + std::to_string(r.totales.folders) + "," +
                      std::to_string(r.totales.files) + "," + std::to_string(r.totales.bytes) + ")";
    for (const auto& [u, n] : r.por_unidad)
        sql += ",(" + std::to_string(u) + "," + std::to_string(n.first) + "," + std::to_string(n.second) + ",0)";
    return sql + ";";
}

// Al abrir un catálogo comprimido: si trae los recuentos guardados, valen sin recorrer las entradas.
void cargar_recuentos(TTCatalog* c) {
    sqlite3* db = c->cat->handle();
    sqlite3_stmt* s = nullptr;
    const std::string q = std::string("SELECT unit_id, folders, files, bytes FROM ") + kTablaRecuentos;
    if (sqlite3_prepare_v2(db, q.c_str(), -1, &s, nullptr) != SQLITE_OK) {
        sqlite3_finalize(s);
        return;  // guardado con una versión anterior: se cuentan cuando hagan falta
    }
    Recuentos r;
    bool totales = false;
    while (sqlite3_step(s) == SQLITE_ROW) {
        const int64_t u = sqlite3_column_int64(s, 0);
        if (u == -1) {
            r.totales.folders = sqlite3_column_int64(s, 1);
            r.totales.files = sqlite3_column_int64(s, 2);
            r.totales.bytes = sqlite3_column_int64(s, 3);
            totales = true;
        } else {
            r.por_unidad[u] = {sqlite3_column_int64(s, 1), sqlite3_column_int64(s, 2)};
        }
    }
    sqlite3_finalize(s);
    if (!totales) return;
    sqlite3_stmt* a = nullptr;
    if (sqlite3_prepare_v2(db, "SELECT (SELECT COUNT(*) FROM groups),(SELECT COUNT(*) FROM units)", -1, &a, nullptr) ==
            SQLITE_OK &&
        sqlite3_step(a) == SQLITE_ROW) {
        r.totales.groups = sqlite3_column_int64(a, 0);
        r.totales.units = sqlite3_column_int64(a, 1);
    }
    sqlite3_finalize(a);
    r.video = c->cat->video_discs();  // por el índice de las carpetas de primer nivel: rápido
    r.valido = true;
    r.cambios = cambios_de(c);
    c->recuentos = std::move(r);
}

// Para las órdenes que no cambian las entradas: si los recuentos valían antes, siguen valiendo después.
struct MismasEntradas {
    explicit MismasEntradas(TTCatalog* c, bool tocan = false) : c_(c), tocan_(tocan) {
        valian_ = c->recuentos.valido && c->recuentos.cambios == cambios_de(c);
    }
    ~MismasEntradas() {
        if (valian_ && !tocan_) c_->recuentos.cambios = cambios_de(c_);
    }
    MismasEntradas(const MismasEntradas&) = delete;
    MismasEntradas& operator=(const MismasEntradas&) = delete;
    TTCatalog* c_;
    bool tocan_;
    bool valian_ = false;
};

// Fecha y hora actuales en UTC, como las demás fechas del catálogo ("2026-12-08T10:30:00").
std::string ahora_utc() {
    std::time_t t = std::time(nullptr);
    std::tm tm{};
#ifdef _WIN32
    gmtime_s(&tm, &t);
#else
    gmtime_r(&t, &tm);
#endif
    char buf[32];
    std::strftime(buf, sizeof buf, "%Y-%m-%dT%H:%M:%SZ", &tm);
    return buf;
}


thread_local std::string g_error;

char* dup(const std::string& s) {
    char* p = static_cast<char*>(std::malloc(s.size() + 1));
    if (p) std::memcpy(p, s.c_str(), s.size() + 1);
    return p;
}

// --- JSON mínimo -------------------------------------------------------------

std::string js(const std::string& s) {
    std::string o = "\"";
    for (unsigned char c : s) {
        switch (c) {
            case '"': o += "\\\""; break;
            case '\\': o += "\\\\"; break;
            case '\n': o += "\\n"; break;
            case '\r': o += "\\r"; break;
            case '\t': o += "\\t"; break;
            default:
                if (c < 0x20) {
                    char b[8];
                    std::snprintf(b, sizeof b, "\\u%04x", c);
                    o += b;
                } else o += static_cast<char>(c);
        }
    }
    return o + "\"";
}

std::string jn(int64_t v) { return std::to_string(v); }

class Obj {
public:
    Obj& add(const char* k, const std::string& raw_json) {
        s_ += (s_.size() > 1 ? "," : "") + js(k) + ":" + raw_json;
        return *this;
    }
    Obj& str(const char* k, const std::string& v) { return add(k, js(v)); }
    Obj& num(const char* k, int64_t v) { return add(k, jn(v)); }
    Obj& boolean(const char* k, bool v) { return add(k, v ? "true" : "false"); }
    std::string done() const { return s_ + "}"; }

private:
    std::string s_ = "{";
};

template <class F>
char* guard(F&& f) {
    try {
        g_error.clear();
        return dup(f());
    } catch (const std::exception& e) {
        g_error = e.what();
        return nullptr;
    }
}

template <class F>
int guard_int(F&& f) {
    try {
        g_error.clear();
        f();
        return 0;
    } catch (const std::exception& e) {
        g_error = e.what();
        return -1;
    }
}

bool check(TTCatalog* c) {
    if (c && c->cat) return true;
    g_error = tr("Catálogo no abierto.");
    return false;
}

std::string ids_json(const std::vector<int64_t>& ids) {
    std::string o = "[";
    for (auto id : ids) o += (o.size() > 1 ? "," : "") + jn(id);
    return o + "]";
}

// "3,7,9" → {3, 7, 9}
std::vector<int64_t> parse_ids(const std::string& s) {
    std::vector<int64_t> out;
    size_t i = 0;
    while (i < s.size()) {
        size_t c = s.find(',', i);
        if (c == std::string::npos) c = s.size();
        const std::string t = s.substr(i, c - i);
        if (t.find_first_of("0123456789") != std::string::npos) out.push_back(std::stoll(t));
        i = c + 1;
    }
    return out;
}

std::string entry_json(const totalteca::Entry& e) {
    Obj o;
    o.num("id", e.id).num("unit_id", e.unit_id).add("parent_id", e.parent_id ? jn(*e.parent_id) : "null");
    o.boolean("is_dir", e.is_dir).str("name", e.name).str("ext", e.ext).num("size", e.size).num("mtime", e.mtime);
    o.num("attr", e.attr).num("duration", e.duration_ms).str("comment", e.comment).str("aliases", e.aliases);
    o.str("media", e.media);
    o.str("type", totalteca::type_label(e.ext, e.is_dir));
    o.num("rating", e.rating).add("tags", ids_json(e.tags));
    return o.done();
}

// Lee las entradas que devuelve una consulta (columnas id,unit_id,parent_id,is_dir,name,ext,size,mtime,
// attr,duration,comment,media y, opcionalmente, los alias).
std::string entries_json(sqlite3* db, const char* sql, int64_t a, int64_t b, bool single) {
    sqlite3_stmt* st = nullptr;
    if (sqlite3_prepare_v2(db, sql, -1, &st, nullptr) != SQLITE_OK) throw std::runtime_error(sqlite3_errmsg(db));
    sqlite3_bind_int64(st, 1, a);
    sqlite3_bind_int64(st, 2, b);
    std::string out = "[";
    while (sqlite3_step(st) == SQLITE_ROW) {
        totalteca::Entry e;
        e.id = sqlite3_column_int64(st, 0);
        e.unit_id = sqlite3_column_int64(st, 1);
        if (sqlite3_column_type(st, 2) != SQLITE_NULL) e.parent_id = sqlite3_column_int64(st, 2);
        e.is_dir = sqlite3_column_int(st, 3) != 0;
        e.name = reinterpret_cast<const char*>(sqlite3_column_text(st, 4));
        e.ext = reinterpret_cast<const char*>(sqlite3_column_text(st, 5));
        e.size = sqlite3_column_int64(st, 6);
        e.mtime = sqlite3_column_int64(st, 7);
        e.attr = sqlite3_column_int(st, 8);
        e.duration_ms = sqlite3_column_int64(st, 9);
        if (auto* t = sqlite3_column_text(st, 10)) e.comment = reinterpret_cast<const char*>(t);
        if (sqlite3_column_count(st) > 11)
            if (auto* t = sqlite3_column_text(st, 11)) e.media = reinterpret_cast<const char*>(t);
        if (sqlite3_column_count(st) > 12)
            if (auto* t = sqlite3_column_text(st, 12)) e.aliases = reinterpret_cast<const char*>(t);
        if (sqlite3_column_count(st) > 13) e.rating = sqlite3_column_int(st, 13);
        if (sqlite3_column_count(st) > 14)
            if (auto* t = sqlite3_column_text(st, 14)) e.tags = parse_ids(reinterpret_cast<const char*>(t));
        if (single) {
            sqlite3_finalize(st);
            return entry_json(e);
        }
        out += (out.size() > 1 ? "," : "") + entry_json(e);
    }
    sqlite3_finalize(st);
    if (single) throw std::runtime_error(tr("No existe ese archivo o carpeta en el catálogo."));
    return out + "]";
}

}  // namespace

extern "C" {

const char* tt_version(void) { return "TotalTeca 2026 · 1.1.0 (20261219)"; }

void tt_set_language(int language) {
    totalteca::set_language(language == 1 ? totalteca::Idioma::Ingles : totalteca::Idioma::Castellano);
}
const char* tt_last_error(void) { return g_error.c_str(); }
void tt_free(char* p) { std::free(p); }

TTCatalog* tt_open(const char* path) {
    try {
        g_error.clear();
        auto* c = new TTCatalog;
        c->cat = std::make_unique<totalteca::Catalog>(path);
        return c;
    } catch (const std::exception& e) {
        g_error = e.what();
        return nullptr;
    }
}

TTCatalog* tt_open_compressed(const char* ttcz_path, const char* work_path) {
    return tt_open_compressed_ex(ttcz_path, work_path, 0);
}

TTCatalog* tt_open_compressed_ex(const char* ttcz_path, const char* work_path, int defer_index) {
    try {
        g_error.clear();
        totalteca::decompress_catalog(ttcz_path, work_path, defer_index == 0);
    } catch (const std::exception& e) {
        g_error = e.what();
        return nullptr;
    }
    TTCatalog* c = tt_open(work_path);
    if (c) {
        try {
            cargar_recuentos(c);
        } catch (...) {
            c->recuentos = Recuentos{};
        }
    }
    return c;
}

void tt_close(TTCatalog* c) { delete c; }

int tt_rebuild_index_at(const char* work_path) {
    try {
        g_error.clear();
        totalteca::rebuild_search_index_at(work_path ? work_path : "");
        return 0;
    } catch (const std::exception& e) {
        g_error = e.what();
        return -1;
    }
}

int tt_open_progress(void) { return totalteca::decompress_progress(); }
int tt_save_progress(void) { return totalteca::save_progress(); }

char* tt_optical_drives(void) {
    return guard([&] {
        std::string out = "[";
        for (auto& d : totalteca::optical_drives()) {
            Obj o;
            o.str("root", d.root).boolean("media", d.media).boolean("blank", d.blank).num("profile", d.profile)
                .str("profile_name", totalteca::profile_name(d.profile))
                .num("blank_capacity", d.blank ? totalteca::blank_capacity(d.profile) : 0)
                .num("audio_tracks", d.audio_tracks).boolean("data_tracks", d.data_tracks).num("audio_ms", d.audio_ms)
                .str("label", d.label).boolean("readable", d.readable).str("name", d.name)
                .boolean("preparing", d.preparing);
            out += (out.size() > 1 ? "," : "") + o.done();
        }
        return out + "]";
    });
}

static std::string lista_json(const std::vector<std::string>& v) {
    std::string out = "[";
    for (auto& x : v) out += (out.size() > 1 ? "," : "") + js(x);
    return out + "]";
}

static std::string info_usb(const totalteca::UsbDriveInfo& i, const char* root) {
    return Obj().boolean("optical", i.optical).boolean("disk", i.disk).add("volumes", lista_json(i.volumes))
        .str("vendor", i.vendor).str("product", i.product).str("root", root ? root : "").done();
}

char* tt_usb_drive_attach(const char* root, int fd, int ep_in, int ep_out, int interface_number) {
    return guard([&] {
        totalteca::UsbDriveInfo i;
#if defined(__linux__)
        i = totalteca::attach_usb_drive(root ? root : "", totalteca::bulk_only_transport(
                                                              totalteca::usbdevfs_bulk(fd, ep_in, ep_out, interface_number)));
#else
        (void)fd, (void)ep_in, (void)ep_out, (void)interface_number;
#endif
        return info_usb(i, root);
    });
}

char* tt_usb_test_attach(const char* root, const char* iso_path) {
    return guard([&] {
        auto i = totalteca::attach_usb_drive(root ? root : "",
                                             totalteca::image_scsi_transport(iso_path ? iso_path : ""));
        return info_usb(i, root);
    });
}

char* tt_usb_test_attach_disk(const char* root, const char* image_path) {
    return guard([&] {
        auto i = totalteca::attach_usb_drive(root ? root : "", totalteca::image_disk_transport(image_path ? image_path : ""));
        return info_usb(i, root);
    });
}

char* tt_usb_disk_volumes(void) {
    return guard([&] { return lista_json(totalteca::usb_disk_volumes()); });
}

char* tt_list_virtual_dir(const char* path) {
    return guard([&] {
        std::vector<totalteca::ScannedEntry> v;
        if (!totalteca::list_virtual_dir(path ? path : "", v)) return std::string("null");
        std::string out = "[";
        for (auto& e : v) {
            out += (out.size() > 1 ? "," : "") +
                   Obj().str("name", e.rel_path).boolean("dir", e.is_dir).num("size", e.size).done();
        }
        return out + "]";
    });
}

char* tt_game_disc_kind(const char* path) {
    return guard([&] { return totalteca::game_disc_kind(path ? path : ""); });
}

char* tt_video_disc_kind(const char* path) {
    return guard([&] { return totalteca::video_disc_kind(path ? path : ""); });
}

void tt_usb_drive_detach(const char* root) { totalteca::detach_usb_drive(root ? root : ""); }

int tt_eject(const char* root) {
    g_error = totalteca::eject_drive(root ? root : "");
    return g_error.empty() ? 0 : -1;
}

int tt_save_as(TTCatalog* c, const char* dest, int compressed) {
    if (!check(c)) return -1;
    return guard_int([&] {
        totalteca::save_catalog_as(*c->cat, dest,
                                   compressed ? totalteca::SaveFormat::Compressed : totalteca::SaveFormat::Uncompressed,
                                   compressed ? sql_recuentos(c) : std::string());
    });
}

int64_t tt_group_add(TTCatalog* c, const char* name, int64_t parent_id) {
    if (!check(c)) return -1;
    MismasEntradas mismas(c);
    try {
        g_error.clear();
        std::string n = name ? name : "";
        if (n.empty()) throw std::runtime_error(tr("El grupo necesita un nombre."));
        totalteca::Group g;
        g.name = n;
        if (parent_id > 0) g.parent_id = parent_id;
        g.created = g.modified = ahora_utc();
        return c->cat->add_group(g);
    } catch (const std::exception& e) {
        g_error = e.what();
        return -1;
    }
}

int tt_group_add_unit(TTCatalog* c, int64_t unit_id, int64_t group_id) {
    if (!check(c)) return -1;
    MismasEntradas mismas(c);
    return guard_int([&] {
        c->cat->add_unit_to_group(unit_id, group_id);
        const std::string sql = "UPDATE groups SET modified=strftime('%Y-%m-%dT%H:%M:%SZ','now') WHERE id=" +
                                std::to_string(group_id);
        sqlite3_exec(c->cat->handle(), sql.c_str(), nullptr, nullptr, nullptr);
    });
}

// --- cambios: nombres, borrar y mover ------------------------------------------

}  // extern "C"

namespace {

// Ejecuta una orden SQL con parámetros enteros/texto; devuelve las filas cambiadas.
struct Sql {
    sqlite3* db;
    sqlite3_stmt* st = nullptr;
    Sql(sqlite3* d, const char* sql) : db(d) {
        if (sqlite3_prepare_v2(db, sql, -1, &st, nullptr) != SQLITE_OK)
            throw std::runtime_error(std::string(tr("Error de la base de datos: ")) + sqlite3_errmsg(db));
    }
    ~Sql() { sqlite3_finalize(st); }
    Sql& i(int n, int64_t v) { sqlite3_bind_int64(st, n, v); return *this; }
    Sql& t(int n, const std::string& v) { sqlite3_bind_text(st, n, v.c_str(), -1, SQLITE_TRANSIENT); return *this; }
    bool row() {
        int r = sqlite3_step(st);
        if (r == SQLITE_ROW) return true;
        if (r != SQLITE_DONE) throw std::runtime_error(std::string(tr("Error de la base de datos: ")) + sqlite3_errmsg(db));
        return false;
    }
    int64_t run() { row(); return sqlite3_changes(db); }
    void reset() { sqlite3_reset(st); sqlite3_clear_bindings(st); }
    int64_t col(int n) { return sqlite3_column_int64(st, n); }
    std::string text(int n) {
        auto* t = sqlite3_column_text(st, n);
        return t ? reinterpret_cast<const char*>(t) : "";
    }
};

// Todo o nada: si algo falla a mitad, el catálogo queda como estaba.
template <class F>
void in_transaction(totalteca::Catalog& cat, F&& f) {
    const bool own = sqlite3_get_autocommit(cat.handle()) != 0;
    if (own) cat.begin();
    try {
        f(cat.handle());
        if (own) cat.commit();
    } catch (...) {
        if (own) cat.rollback();
        throw;
    }
}

std::string clean_name(const char* name, const char* what) {
    std::string n = name ? name : "";
    while (!n.empty() && (n.back() == ' ' || n.back() == '\t')) n.pop_back();
    while (!n.empty() && (n.front() == ' ' || n.front() == '\t')) n.erase(n.begin());
    if (n.empty()) throw std::runtime_error(std::string(what) + tr(" necesita un nombre."));
    return n;
}

// «Último cambio» de los grupos que contienen la unidad (al añadirla, quitarla, moverla o actualizarla).
void tocar_grupos_de_unidad(sqlite3* db, int64_t unit_id) {
    Sql(db, "UPDATE groups SET modified=strftime('%Y-%m-%dT%H:%M:%SZ','now') "
            "WHERE id IN (SELECT group_id FROM unit_groups WHERE unit_id=?)")
        .i(1, unit_id).run();
}

void tocar_grupo(sqlite3* db, int64_t group_id) {
    Sql(db, "UPDATE groups SET modified=strftime('%Y-%m-%dT%H:%M:%SZ','now') WHERE id=?").i(1, group_id).run();
}

void delete_units(sqlite3* db, const std::vector<int64_t>& ids) {
    for (int64_t id : ids) {
        tocar_grupos_de_unidad(db, id);
        // El índice de búsqueda es externo: hay que quitar sus filas antes que las entradas.
        Sql(db, "INSERT INTO entries_fts(entries_fts,rowid,name) SELECT 'delete',id,name FROM entries WHERE unit_id=?")
            .i(1, id).run();
        // Las carpetas y archivos se borran en cascada (así deshacer guarda la unidad entera de una vez).
        if (Sql(db, "DELETE FROM units WHERE id=?").i(1, id).run() == 0)
            throw std::runtime_error(tr("La unidad no existe en el catálogo."));
    }
}

// Lectura en curso: cuántos elementos van y si se ha pedido cancelar.
std::atomic<long long> g_leidos{-1};
std::atomic<bool> g_cancelar_lectura{false};
// Leer propiedades y etiquetas de audio y vídeo al leer unidades (se puede desactivar).
std::atomic<int> g_leer_multimedia{2};
std::atomic<bool> g_incluir_sistema{false};  // leer System Volume Information, papeleras…  // 0 nada, 1 duración y calidad, 2 también etiquetas

totalteca::ScanResult escanear(const char* path, const totalteca::ScanOptions& opt) {
    g_cancelar_lectura = false;
    g_leidos = 0;
    struct Fin {
        ~Fin() { g_leidos = -1; }
    } fin;
    auto r = totalteca::scan(path, opt);
    if (g_cancelar_lectura.exchange(false)) throw std::runtime_error("Lectura cancelada.");
    return r;
}

// Lista de carpetas separadas por saltos de línea → ScanOptions.
totalteca::ScanOptions only_options(const char* only) {
    totalteca::ScanOptions o;
    o.media = g_leer_multimedia.load();
    o.include_system = g_incluir_sistema.load();
    o.progress = [](int64_t n, const std::string&) {
        g_leidos = n;
        return !g_cancelar_lectura.load();
    };
    std::string all = only ? only : "", line;
    for (size_t i = 0; i <= all.size(); ++i) {
        if (i == all.size() || all[i] == '\n') {
            if (!line.empty() && line.back() == '\r') line.pop_back();
            if (!line.empty()) o.only.push_back(line);
            line.clear();
        } else {
            line += all[i];
        }
    }
    return o;
}
}  // namespace

extern "C" {

int tt_rename(TTCatalog* c, const char* kind, int64_t id, const char* name) {
    if (!check(c)) return -1;
    MismasEntradas mismas(c, kind && std::string(kind) == "entrada");
    return guard_int([&] {
        const std::string k = kind ? kind : "";
        in_transaction(*c->cat, [&](sqlite3* db) {
            int64_t n = 0;
            if (k == "grupo") {
                n = Sql(db, "UPDATE groups SET name=?, modified=strftime('%Y-%m-%dT%H:%M:%SZ','now') WHERE id=?").t(1, clean_name(name, "El grupo")).i(2, id).run();
            } else if (k == "unidad") {
                n = Sql(db, "UPDATE units SET name=? WHERE id=?").t(1, clean_name(name, "La unidad")).i(2, id).run();
            } else if (k == "entrada") {
                const std::string nn = clean_name(name, tr("El archivo o carpeta"));
                if (nn.find_first_of("\\/") != std::string::npos)
                    throw std::runtime_error(tr("El nombre no puede llevar «\\» ni «/»."));
                Sql(db, "INSERT INTO entries_fts(entries_fts,rowid,name) SELECT 'delete',id,name FROM entries WHERE id=?")
                    .i(1, id).run();
                // Una pista de CD de audio sigue siéndolo aunque se llame «01 - Título» (sin extensión en el nombre).
                n = Sql(db, "UPDATE entries SET name=?, ext=CASE WHEN is_dir THEN '' WHEN ext='cda' THEN 'cda' ELSE ? END WHERE id=?")
                        .t(1, nn).t(2, totalteca::extension_of(nn)).i(3, id).run();
                Sql(db, "INSERT INTO entries_fts(rowid,name) SELECT id,name FROM entries WHERE id=?").i(1, id).run();
            } else {
                throw std::runtime_error(tr("Tipo desconocido: ") + k);
            }
            if (n == 0) throw std::runtime_error(tr("Ya no está en el catálogo."));
        });
    });
}

int tt_set_aliases(TTCatalog* c, int64_t entry_id, const char* aliases) {
    if (!check(c)) return -1;
    MismasEntradas mismas(c);
    return guard_int([&] {
        in_transaction(*c->cat, [&](sqlite3* db) {
            Sql(db, "DELETE FROM aliases WHERE entry_id=?").i(1, entry_id).run();
            std::string todo = aliases ? aliases : "", linea;
            size_t i = 0;
            while (i <= todo.size()) {
                size_t f = todo.find('\n', i);
                if (f == std::string::npos) f = todo.size();
                linea = todo.substr(i, f - i);
                while (!linea.empty() && (linea.back() == ' ' || linea.back() == '\r')) linea.pop_back();
                while (!linea.empty() && linea.front() == ' ') linea.erase(linea.begin());
                if (!linea.empty())
                    Sql(db, "INSERT OR IGNORE INTO aliases(entry_id,alias) VALUES(?,?)").i(1, entry_id).t(2, linea).run();
                i = f + 1;
            }
        });
    });
}

int tt_set_comment(TTCatalog* c, int64_t entry_id, const char* comment) {
    if (!check(c)) return -1;
    MismasEntradas mismas(c);
    return guard_int([&] {
        if (Sql(c->cat->handle(), "UPDATE entries SET comment=? WHERE id=?").t(1, comment ? comment : "").i(2, entry_id)
                .run() == 0)
            throw std::runtime_error(tr("Ya no está en el catálogo."));
    });
}

int tt_set_media(TTCatalog* c, int64_t entry_id, const char* media) {
    if (!check(c)) return -1;
    MismasEntradas mismas(c);
    return guard_int([&] {
        if (Sql(c->cat->handle(), "UPDATE entries SET media=? WHERE id=?").t(1, media ? media : "").i(2, entry_id)
                .run() == 0)
            throw std::runtime_error(tr("Ya no está en el catálogo."));
    });
}

int tt_unit_set_barcode(TTCatalog* c, int64_t unit_id, const char* barcode) {
    if (!check(c)) return -1;
    MismasEntradas mismas(c);
    return guard_int([&] {
        if (Sql(c->cat->handle(), "UPDATE units SET barcode=? WHERE id=?").t(1, barcode ? barcode : "").i(2, unit_id)
                .run() == 0)
            throw std::runtime_error(tr("Ya no está en el catálogo."));
    });
}

char* tt_disc_id(const char* root) {
    return guard([&] { return totalteca::musicbrainz_disc_id(totalteca::read_toc(root ? root : "")); });
}

char* tt_folder_totals(TTCatalog* c, int64_t entry_id) {
    if (!check(c)) return nullptr;
    return guard([&] {
        Sql q(c->cat->handle(),
              "WITH RECURSIVE sub(id) AS (SELECT id FROM entries WHERE parent_id=? UNION ALL "
              "SELECT e.id FROM entries e JOIN sub ON e.parent_id=sub.id) "
              "SELECT COALESCE(SUM(e.is_dir),0), COALESCE(SUM(1-e.is_dir),0), "
              "COALESCE(SUM(CASE WHEN e.is_dir THEN 0 ELSE e.size END),0), "
              "COALESCE(MAX(CASE WHEN e.is_dir THEN 0 ELSE e.mtime END),0) FROM sub JOIN entries e ON e.id=sub.id");
        q.i(1, entry_id).row();
        return Obj().num("folders", q.col(0)).num("files", q.col(1)).num("bytes", q.col(2)).num("newest", q.col(3))
            .done();
    });
}

char* tt_unit_newest(TTCatalog* c, int64_t unit_id) {
    if (!check(c)) return nullptr;
    return guard([&] {
        // Se recorre solo esa unidad, desde sus raíces (índices entries_roots y entries_children).
        Sql q(c->cat->handle(),
              "WITH RECURSIVE sub(id) AS (SELECT id FROM entries WHERE unit_id=? AND parent_id IS NULL UNION ALL "
              "SELECT e.id FROM entries e JOIN sub ON e.parent_id=sub.id) "
              "SELECT COALESCE(MAX(CASE WHEN e.is_dir THEN 0 ELSE e.mtime END),0) FROM sub JOIN entries e ON e.id=sub.id");
        q.i(1, unit_id).row();
        return Obj().num("newest", q.col(0)).done();
    });
}

int tt_delete_unit(TTCatalog* c, int64_t unit_id) {
    if (!check(c)) return -1;
    return guard_int([&] { in_transaction(*c->cat, [&](sqlite3* db) { delete_units(db, {unit_id}); }); });
}

int tt_delete_group(TTCatalog* c, int64_t group_id, int with_units) {
    if (!check(c)) return -1;
    return guard_int([&] {
        in_transaction(*c->cat, [&](sqlite3* db) {
            if (with_units) delete_units(db, c->cat->units_in_group(group_id));
            // Los subgrupos se borran en cascada; las unidades que quedan pasan a «Sin grupo».
            if (Sql(db, "DELETE FROM groups WHERE id=?").i(1, group_id).run() == 0)
                throw std::runtime_error(tr("El grupo no existe en el catálogo."));
        });
    });
}

int tt_delete_entry(TTCatalog* c, int64_t entry_id) {
    if (!check(c)) return -1;
    return guard_int([&] {
        in_transaction(*c->cat, [&](sqlite3* db) {
            Sql q(db, "SELECT 1 FROM entries WHERE id=?");
            if (!q.i(1, entry_id).row()) throw std::runtime_error(tr("Ya no está en el catálogo."));
            c->cat->delete_entries(c->cat->subtree_ids(entry_id));
        });
    });
}

int64_t tt_copy_unit(TTCatalog* src, TTCatalog* dst, int64_t unit_id, int64_t folder_id, int64_t group_id,
                     const char* name) {
    if (!check(src) || !check(dst)) return -1;
    try {
        g_error.clear();
        using namespace totalteca;
        auto u = src->cat->unit(unit_id);
        if (!u) throw std::runtime_error(tr("La unidad no existe en el catálogo."));
        // Todo se lee antes de escribir: así también sirve para duplicar dentro del mismo catálogo.
        const auto entries = src->cat->unit_entries(unit_id);
        std::unordered_map<int64_t, const Entry*> by_id;
        for (auto& e : entries) by_id[e.id] = &e;

        Unit nu = *u;
        nu.id = 0;
        nu.location_id.reset();  // las ubicaciones son de cada catálogo
        // Etiquetas propias: se copian por nombre (y color), porque cada catálogo tiene las suyas.
        std::unordered_map<int64_t, std::pair<std::string, int64_t>> src_tags;
        for (auto& t : src->cat->tags()) src_tags[t.id] = {t.name, t.color};
        const auto entry_tags = src->cat->entry_tags_of_unit(unit_id);
        std::vector<int64_t> unit_tag_ids = u->tags;
        std::vector<const Entry*> chosen;
        std::optional<int64_t> top;  // carpeta copiada: sus hijos pasan a ser la raíz
        if (folder_id >= 0) {
            auto it = by_id.find(folder_id);
            if (it == by_id.end() || !it->second->is_dir)
                throw std::runtime_error(tr("La carpeta no está en esa unidad."));
            top = folder_id;
            // Ruta de la carpeta dentro de la unidad, para «Carpeta leída».
            std::string rel;
            for (const Entry* e = it->second; e;) {
                rel = rel.empty() ? e->name : e->name + "/" + rel;
                e = e->parent_id && by_id.count(*e->parent_id) ? by_id[*e->parent_id] : nullptr;
            }
            nu.source_path = nu.source_path.empty() ? rel : nu.source_path + "/" + rel;
            nu.name = it->second->name;
            // La carpeta pasa a ser la unidad: lleva su valoración y sus etiquetas.
            nu.rating = it->second->rating;
            auto ft = entry_tags.find(folder_id);
            unit_tag_ids = ft != entry_tags.end() ? ft->second : std::vector<int64_t>{};
            // Selección de carpetas relativa a la nueva raíz (las que quedan dentro de ella).
            std::string kept;
            size_t from = 0;
            while (from <= nu.only_paths.size() && !nu.only_paths.empty()) {
                size_t nl = nu.only_paths.find('\n', from);
                std::string o = nu.only_paths.substr(from, nl == std::string::npos ? std::string::npos : nl - from);
                if (o.rfind(rel + "/", 0) == 0) kept += (kept.empty() ? "" : "\n") + o.substr(rel.size() + 1);
                if (nl == std::string::npos) break;
                from = nl + 1;
            }
            nu.only_paths = kept;
            std::unordered_map<int64_t, std::vector<const Entry*>> kids;
            for (auto& e : entries)
                if (e.parent_id) kids[*e.parent_id].push_back(&e);
            std::vector<int64_t> pend{folder_id};
            while (!pend.empty()) {
                int64_t id = pend.back();
                pend.pop_back();
                for (const Entry* k : kids[id]) {
                    chosen.push_back(k);
                    if (k->is_dir) pend.push_back(k->id);
                }
            }
            nu.used = 0;
            for (const Entry* e : chosen)
                if (!e->is_dir) nu.used += e->size;
        } else {
            for (auto& e : entries) chosen.push_back(&e);
        }
        if (name && *name) nu.name = clean_name(name, tr("La unidad"));

        int64_t new_id = -1;
        in_transaction(*dst->cat, [&](sqlite3*) {
            new_id = dst->cat->add_unit(nu);
            std::unordered_map<int64_t, int64_t> tag_map;  // id en src → id en dst
            auto dst_tag = [&](int64_t t) -> int64_t {
                auto it = tag_map.find(t);
                if (it != tag_map.end()) return it->second;
                auto st = src_tags.find(t);
                if (st == src_tags.end()) return tag_map[t] = 0;
                return tag_map[t] = dst->cat->ensure_tag(st->second.first, st->second.second);
            };
            for (int64_t t : unit_tag_ids)
                if (int64_t d = dst_tag(t)) dst->cat->set_tag({new_id}, {}, d, true);
            const int64_t base = dst->cat->next_entry_id();
            std::unordered_map<int64_t, int64_t> new_ids;
            int64_t next = base;
            for (const Entry* e : chosen) new_ids[e->id] = next++;
            for (const Entry* e : chosen) {
                Entry ne = *e;
                ne.id = new_ids[e->id];
                ne.unit_id = new_id;
                if (e->parent_id && *e->parent_id != top.value_or(-1) && new_ids.count(*e->parent_id))
                    ne.parent_id = new_ids[*e->parent_id];
                else
                    ne.parent_id.reset();
                dst->cat->add_entry(ne);
            }
            for (const Entry* e : chosen) {
                auto it = entry_tags.find(e->id);
                if (it == entry_tags.end()) continue;
                for (int64_t t : it->second)
                    if (int64_t d = dst_tag(t)) dst->cat->set_tag({}, {new_ids[e->id]}, d, true);
            }
            dst->cat->index_entries_from(base);
            if (group_id > 0) {
                dst->cat->add_unit_to_group(new_id, group_id);
                tocar_grupo(dst->cat->handle(), group_id);
            }
        });
        return new_id;
    } catch (const std::exception& e) {
        g_error = e.what();
        return -1;
    }
}

char* tt_merge_unit(TTCatalog* src, TTCatalog* dst, int64_t unit_id, int64_t folder_id, int64_t into_unit) {
    return tt_merge_into(src, dst, unit_id, folder_id, into_unit, -1);
}

char* tt_merge_into(TTCatalog* src, TTCatalog* dst, int64_t unit_id, int64_t folder_id, int64_t into_unit,
                    int64_t into_folder) {
    if (!check(src) || !check(dst)) return nullptr;
    return guard([&] {
        using namespace totalteca;
        if (src == dst && folder_id < 0 && unit_id == into_unit)
            throw std::runtime_error(tr("No se puede juntar una unidad consigo misma."));
        auto into = dst->cat->unit(into_unit);
        if (!into) throw std::runtime_error(tr("La unidad de destino no existe."));
        if (!src->cat->unit(unit_id)) throw std::runtime_error(tr("La unidad no existe en el catálogo."));
        // Todo se lee antes de escribir (también sirve dentro del mismo catálogo).
        const auto entries = src->cat->unit_entries(unit_id);
        const auto mine = dst->cat->unit_entries(into_unit);
        std::unordered_map<int64_t, std::vector<const Entry*>> kids;
        bool hay_carpeta = folder_id < 0;
        for (auto& e : entries) {
            if (e.parent_id) kids[*e.parent_id].push_back(&e);
            else kids[-1].push_back(&e);
            if (e.id == folder_id && e.is_dir) hay_carpeta = true;
        }
        if (!hay_carpeta) throw std::runtime_error(tr("La carpeta no está en esa unidad."));
        if (src == dst && unit_id == into_unit && (folder_id < 0 || into_folder < 0))
            throw std::runtime_error(folder_id < 0 ? tr("No se puede juntar una unidad dentro de sí misma.")
                                                   : tr("La carpeta ya está en esa unidad."));
        if (into_folder >= 0) {
            const Entry* dest = nullptr;
            for (auto& e : mine)
                if (e.id == into_folder) dest = &e;
            if (!dest || !dest->is_dir) throw std::runtime_error(tr("La carpeta de destino no está en esa unidad."));
            // Dentro de la misma unidad, una carpeta no puede ir a parar dentro de sí misma.
            if (src == dst && unit_id == into_unit) {
                std::unordered_map<int64_t, std::optional<int64_t>> padre;
                for (auto& e : mine) padre[e.id] = e.parent_id;
                for (std::optional<int64_t> x = into_folder; x; x = padre[*x])
                    if (*x == folder_id) throw std::runtime_error(tr("No se puede juntar una carpeta dentro de sí misma."));
            }
        }
        // Lo que ya hay en el destino, por carpeta y nombre (sin distinguir mayúsculas, como Windows).
        auto lower = [](std::string s) {
            for (auto& ch : s) ch = static_cast<char>(std::tolower(static_cast<unsigned char>(ch)));
            return s;
        };
        std::map<std::pair<int64_t, std::string>, const Entry*> existing;
        for (auto& e : mine) existing[{e.parent_id.value_or(-1), lower(e.name)}] = &e;
        std::unordered_map<int64_t, std::pair<std::string, int64_t>> src_tags;
        for (auto& t : src->cat->tags()) src_tags[t.id] = {t.name, t.color};
        const auto entry_tags = src->cat->entry_tags_of_unit(unit_id);

        int64_t added = 0, replaced = 0, kept = 0;
        in_transaction(*dst->cat, [&](sqlite3*) {
            std::unordered_map<int64_t, int64_t> tag_map;
            auto dst_tag = [&](int64_t t) -> int64_t {
                auto it = tag_map.find(t);
                if (it != tag_map.end()) return it->second;
                auto st = src_tags.find(t);
                if (st == src_tags.end()) return tag_map[t] = 0;
                return tag_map[t] = dst->cat->ensure_tag(st->second.first, st->second.second);
            };
            const int64_t base = dst->cat->next_entry_id();
            int64_t next = base;
            std::vector<std::pair<int64_t, int64_t>> copied;  // id en src → id nuevo (para las etiquetas)
            std::vector<int64_t> to_delete;
            // Copia [e] (y, si es carpeta, todo lo de dentro) bajo [parent] del destino.
            std::function<void(const Entry&, std::optional<int64_t>)> copy = [&](const Entry& e,
                                                                                  std::optional<int64_t> parent) {
                Entry ne = e;
                ne.id = next++;
                ne.unit_id = into_unit;
                ne.parent_id = parent;
                dst->cat->add_entry(ne);
                copied.push_back({e.id, ne.id});
                if (!e.is_dir) ++added;
                if (e.is_dir)
                    for (const Entry* k : kids[e.id]) copy(*k, ne.id);
            };
            std::function<void(int64_t, std::optional<int64_t>)> merge = [&](int64_t from,
                                                                              std::optional<int64_t> to) {
                for (const Entry* k : kids[from]) {
                    auto it = existing.find({to.value_or(-1), lower(k->name)});
                    const Entry* d = it == existing.end() ? nullptr : it->second;
                    if (d && d->is_dir && k->is_dir) {
                        merge(k->id, d->id);  // la misma carpeta: se juntan sus contenidos
                    } else if (d && !d->is_dir && !k->is_dir) {
                        // El mismo archivo: se queda el más reciente.
                        if (k->mtime > d->mtime) {
                            to_delete.push_back(d->id);
                            copy(*k, to);
                            --added;
                            ++replaced;
                        } else {
                            ++kept;
                        }
                    } else {
                        copy(*k, to);
                    }
                }
            };
            merge(folder_id >= 0 ? folder_id : -1,
                  into_folder >= 0 ? std::optional<int64_t>(into_folder) : std::nullopt);
            if (!to_delete.empty()) dst->cat->delete_entries(to_delete);
            for (auto [old_id, new_id] : copied) {
                auto it = entry_tags.find(old_id);
                if (it == entry_tags.end()) continue;
                for (int64_t t : it->second)
                    if (int64_t d = dst_tag(t)) dst->cat->set_tag({}, {new_id}, d, true);
            }
            dst->cat->index_entries_from(base);
            // Lo usado pasa a ser lo que suman ahora sus archivos.
            Sql q(dst->cat->handle(), "SELECT COALESCE(SUM(size),0) FROM entries WHERE unit_id=? AND is_dir=0");
            q.i(1, into_unit).row();
            dst->cat->update_unit_space(into_unit, q.col(0), into->free_space, into->capacity, into->modified_at);
            tocar_grupos_de_unidad(dst->cat->handle(), into_unit);
        });
        return Obj().num("added", added).num("replaced", replaced).num("kept", kept).done();
    });
}

int tt_unit_set_group(TTCatalog* c, int64_t unit_id, int64_t group_id) {
    if (!check(c)) return -1;
    MismasEntradas mismas(c);
    return guard_int([&] {
        in_transaction(*c->cat, [&](sqlite3* db) {
            tocar_grupos_de_unidad(db, unit_id);
            Sql(db, "DELETE FROM unit_groups WHERE unit_id=?").i(1, unit_id).run();
            if (group_id > 0) {
                c->cat->add_unit_to_group(unit_id, group_id);
                tocar_grupo(db, group_id);
            }
        });
    });
}

int tt_group_set_parent(TTCatalog* c, int64_t group_id, int64_t parent_id) {
    if (!check(c)) return -1;
    MismasEntradas mismas(c);
    return guard_int([&] {
        in_transaction(*c->cat, [&](sqlite3* db) {
            if (parent_id > 0) {
                // No se puede meter un grupo dentro de sí mismo ni de uno de sus subgrupos.
                Sql q(db,
                      "WITH RECURSIVE g(id) AS (SELECT ? UNION ALL SELECT groups.id FROM groups JOIN g ON "
                      "groups.parent_id=g.id) SELECT 1 FROM g WHERE id=?");
                q.i(1, group_id).i(2, parent_id);
                if (q.row()) throw std::runtime_error(tr("Un grupo no puede ir dentro de sí mismo ni de sus subgrupos."));
            }
            Sql u(db, "UPDATE groups SET parent_id=?, modified=strftime('%Y-%m-%dT%H:%M:%SZ','now') WHERE id=?");
            if (parent_id > 0) u.i(1, parent_id);
            else sqlite3_bind_null(u.st, 1);
            if (u.i(2, group_id).run() == 0) throw std::runtime_error(tr("El grupo no existe en el catálogo."));
        });
    });
}

char* tt_stats(TTCatalog* c) {
    if (!check(c)) return nullptr;
    return guard([&] {
        const auto s = recuentos(c).totales;
        std::string creado;
        {
            Sql q(c->cat->handle(), "SELECT value FROM meta WHERE key='created'");
            if (q.row()) creado = q.text(0);
        }
        return Obj().num("groups", s.groups).num("units", s.units).num("folders", s.folders).num("files", s.files)
            .num("bytes", s.bytes).str("created", creado).done();
    });
}

namespace {
// Orden manual de un grupo o unidad (0 = sin orden propio).
int64_t orden_de(TTCatalog* c, const char* tabla, int64_t id) {
    const std::string sql = std::string("SELECT sort_order FROM ") + tabla + " WHERE id=?";
    Sql q(c->cat->handle(), sql.c_str());
    q.i(1, id);
    return q.row() ? q.col(0) : 0;
}
}  // namespace

int tt_set_order(TTCatalog* c, const char* kind, const char* ids) {
    if (!check(c)) return -1;
    MismasEntradas mismas(c);
    return guard_int([&] {
        const std::string k = kind ? kind : "";
        if (k != "group" && k != "unit") throw std::runtime_error(tr("Tipo desconocido."));
        const std::string sql = std::string("UPDATE ") + (k == "group" ? "groups" : "units") + " SET sort_order=? WHERE id=?";
        const std::string t = ids ? ids : "";
        in_transaction(*c->cat, [&](sqlite3* db) {
            Sql q(db, sql.c_str());
            int64_t n = 0;
            for (size_t i = 0; i < t.size();) {
                size_t f = t.find('\n', i);
                if (f == std::string::npos) f = t.size();
                const std::string linea = t.substr(i, f - i);
                i = f + 1;
                if (linea.empty()) continue;
                q.reset();
                q.i(1, ++n).i(2, std::stoll(linea)).run();
            }
        });
    });
}

char* tt_groups(TTCatalog* c) {
    if (!check(c)) return nullptr;
    return guard([&] {
        std::string out = "[";
        for (auto& g : c->cat->groups()) {
            std::string ids = "[";
            for (auto id : c->cat->units_in_group(g.id)) ids += (ids.size() > 1 ? "," : "") + jn(id);
            ids += "]";
            std::string direct = "[";
            {
                sqlite3_stmt* st = nullptr;
                if (sqlite3_prepare_v2(c->cat->handle(),
                                       "SELECT unit_id FROM unit_groups WHERE group_id=? ORDER BY unit_id", -1, &st,
                                       nullptr) != SQLITE_OK)
                    throw std::runtime_error(sqlite3_errmsg(c->cat->handle()));
                sqlite3_bind_int64(st, 1, g.id);
                while (sqlite3_step(st) == SQLITE_ROW)
                    direct += (direct.size() > 1 ? "," : "") + jn(sqlite3_column_int64(st, 0));
                sqlite3_finalize(st);
            }
            direct += "]";
            Obj o;
            o.num("id", g.id).add("parent_id", g.parent_id ? jn(*g.parent_id) : "null").str("name", g.name)
                .str("description", g.description).str("created", g.created).str("modified", g.modified).add("units", ids)
                .add("direct_units", direct)
                .num("order", orden_de(c, "groups", g.id));
            out += (out.size() > 1 ? "," : "") + o.done();
        }
        return out + "]";
    });
}

char* tt_units(TTCatalog* c) {
    if (!check(c)) return nullptr;
    return guard([&] {
        auto& rc = recuentos(c);
        auto& counts = rc.por_unidad;
        auto& video = rc.video;
        std::string out = "[";
        for (auto& u : c->cat->units()) {
            Obj o;
            o.num("id", u.id).str("name", u.name).str("label", u.label).str("serial", u.serial)
                .str("filesystem", u.filesystem).str("source_path", u.source_path).num("media_type", u.media_type)
                .num("capacity", u.capacity).num("used", u.used).num("free", u.free_space)
                .str("cataloged_at", u.cataloged_at).str("modified_at", u.modified_at)
                .str("description", u.description).str("location", u.location).str("barcode", u.barcode)
                .str("code", u.code).str("alias", u.alias).str("only_paths", u.only_paths)
                .add("price", [&] {
                    if (!u.price) return std::string("null");
                    char b[40];
                    std::snprintf(b, sizeof b, "%.15g", *u.price);
                    return std::string(b);
                }())
                .num("rating", u.rating).add("tags", ids_json(u.tags))
                .num("location_id", u.location_id.value_or(0))
                .num("order", orden_de(c, "units", u.id))
                .num("folders", counts.count(u.id) ? counts[u.id].first : 0)
                .num("files", counts.count(u.id) ? counts[u.id].second : 0)
                .str("video_disc", video.count(u.id) ? video[u.id] : "");
            out += (out.size() > 1 ? "," : "") + o.done();
        }
        return out + "]";
    });
}

char* tt_children(TTCatalog* c, int64_t unit_id, int64_t parent_id) {
    if (!check(c)) return nullptr;
    return guard([&] {
        const char* sql = parent_id < 0
            ? "SELECT id,unit_id,parent_id,is_dir,name,ext,size,mtime,attr,duration,comment,media,"
              "(SELECT group_concat(alias,'; ') FROM aliases a WHERE a.entry_id=entries.id),rating,"
              "(SELECT group_concat(tag_id) FROM entry_tags t WHERE t.entry_id=entries.id) FROM entries WHERE unit_id=?1 AND parent_id IS NULL "
              "ORDER BY is_dir DESC, name COLLATE TTNATURAL"
            : "SELECT id,unit_id,parent_id,is_dir,name,ext,size,mtime,attr,duration,comment,media,"
              "(SELECT group_concat(alias,'; ') FROM aliases a WHERE a.entry_id=entries.id),rating,"
              "(SELECT group_concat(tag_id) FROM entry_tags t WHERE t.entry_id=entries.id) FROM entries WHERE parent_id=?2 "
              "ORDER BY is_dir DESC, name COLLATE TTNATURAL";
        return entries_json(c->cat->handle(), sql, unit_id, parent_id, false);
    });
}

char* tt_entry(TTCatalog* c, int64_t entry_id) {
    if (!check(c)) return nullptr;
    return guard([&] {
        return entries_json(c->cat->handle(),
                            "SELECT id,unit_id,parent_id,is_dir,name,ext,size,mtime,attr,duration,comment,media,"
              "(SELECT group_concat(alias,'; ') FROM aliases a WHERE a.entry_id=entries.id),rating,"
              "(SELECT group_concat(tag_id) FROM entry_tags t WHERE t.entry_id=entries.id) FROM entries WHERE id=?1", entry_id,
                            0, true);
    });
}

char* tt_path_of(TTCatalog* c, int64_t entry_id) {
    if (!check(c)) return nullptr;
    return guard([&] { return js(c->cat->path_of(entry_id)); });
}

char* tt_search(TTCatalog* c, const char* query, int64_t unit_id, int64_t within_folder, const char* extensions,
                int what, int limit) {
    return tt_search_ex(c, query, unit_id, within_folder, extensions, what, limit, -1, -1);
}

char* tt_search_ex(TTCatalog* c, const char* query, int64_t unit_id, int64_t within_folder, const char* extensions,
                   int what, int limit, int64_t min_size, int64_t max_size) {
    return tt_search_marks(c, query, unit_id, within_folder, extensions, what, limit, min_size, max_size, nullptr, 0);
}

char* tt_search_marks(TTCatalog* c, const char* query, int64_t unit_id, int64_t within_folder, const char* extensions,
                      int what, int limit, int64_t min_size, int64_t max_size, const char* tag_ids, int min_rating) {
    if (!check(c)) return nullptr;
    return guard([&] {
        totalteca::SearchOptions o;
        o.query = query ? query : "";
        if (unit_id >= 0) o.unit_ids.push_back(unit_id);
        if (within_folder >= 0) o.within_folder = within_folder;
        if (extensions && *extensions) {
            std::stringstream ss(extensions);
            std::string e;
            while (std::getline(ss, e, ','))
                if (!e.empty()) o.extensions.push_back(e);
        }
        o.files = what != 2;
        o.folders = what != 1;
        o.limit = limit > 0 ? limit : 500;
        if (min_size >= 0) o.min_size = min_size;
        if (max_size >= 0) o.max_size = max_size;
        o.tag_ids = parse_ids(tag_ids ? tag_ids : "");
        o.min_rating = min_rating > 0 ? min_rating : 0;
        o.name_filter = c->filtro;
        std::string out = "[";
        for (auto& h : c->cat->search(o)) {
            std::string e = entry_json(h.entry);
            e.pop_back();  // quitar '}' para añadir campos
            e += "," + js("unit_name") + ":" + js(h.unit_name) + "," + js("path") + ":" + js(h.path) + "}";
            out += (out.size() > 1 ? "," : "") + e;
        }
        return out + "]";
    });
}

char* tt_import_cdbank(TTCatalog* c, const char* cba_path) {
    if (!check(c)) return nullptr;
    return guard([&] {
        g_cancelar_lectura = false;
        g_leidos = 0;
        struct Fin { ~Fin() { g_leidos = -1; g_cancelar_lectura = false; } } fin;
        // Se cuenta por discos; al cancelar se lanza una excepción y la importación se deshace entera.
        auto r = totalteca::import_cdbank(cba_path, *c->cat, [](const std::string&, int i, int) {
            if (g_cancelar_lectura) throw std::runtime_error("Lectura cancelada.");
            g_leidos = i;
        });
        return Obj().num("groups", r.groups).num("units", r.units).num("folders", r.folders).num("files", r.files)
            .num("bytes", r.bytes).num("mismatches", r.units_with_mismatch).num("aliases", r.aliases)
            .num("borrowers", r.borrowers).num("loans", r.loans).done();
    });
}

char* tt_name_repairs(TTCatalog* c) {
    if (!check(c)) return nullptr;
    return guard([&] {
        std::string a = "[";
        for (const auto& r : totalteca::find_name_repairs(*c->cat)) {
            if (a.size() > 1) a += ",";
            a += Obj().str("kind", r.kind).num("id", r.id).str("where", r.where).str("what", r.what)
                     .str("from", r.original).str("to", r.repaired).boolean("guessed", r.guessed).done();
        }
        return a + "]";
    });
}

int64_t tt_repair_names(TTCatalog* c, const char* only) {
    if (!check(c)) return -1;
    int64_t n = 0;
    int rc = guard_int([&] {
        std::vector<std::pair<std::string, int64_t>> lista;
        std::string t = only ? only : "";
        size_t i = 0;
        while (i < t.size()) {
            size_t fin = t.find('\n', i);
            if (fin == std::string::npos) fin = t.size();
            std::string linea = t.substr(i, fin - i);
            i = fin + 1;
            auto dos = linea.find(':');
            if (dos == std::string::npos) continue;
            lista.emplace_back(linea.substr(0, dos), std::stoll(linea.substr(dos + 1)));
        }
        if (!t.empty() && lista.empty()) return;  // nada elegido
        n = totalteca::apply_name_repairs(*c->cat, lista);
    });
    return rc < 0 ? -1 : n;
}

char* tt_export_cdbank(TTCatalog* c, const char* cba_path) {
    if (!check(c)) return nullptr;
    return guard([&] {
        g_cancelar_lectura = false;
        g_leidos = 0;
        struct Fin { ~Fin() { g_leidos = -1; g_cancelar_lectura = false; } } fin;
        auto r = totalteca::export_cdbank(*c->cat, std::string(cba_path ? cba_path : ""), [](const std::string&, int i, int) {
            if (g_cancelar_lectura) throw std::runtime_error("Exportación cancelada.");
            g_leidos = i;
        });
        return Obj().num("groups", r.groups).num("units", r.units).num("folders", r.folders).num("files", r.files)
            .num("aliases", r.aliases).num("borrowers", r.borrowers).num("loans", r.loans)
            .num("locations", r.locations).num("specimens", r.specimens)
            .num("lost_entry_comments", r.lost_entry_comments).num("lost_tags", r.lost_tags)
            .num("lost_ratings", r.lost_ratings).num("lost_media", r.lost_media)
            .num("lost_folder_aliases", r.lost_folder_aliases).num("lost_extra_aliases", r.lost_extra_aliases)
            .num("lost_unit_aliases", r.lost_unit_aliases).num("lost_borrower_contacts", r.lost_borrower_contacts)
            .num("lost_location_descriptions", r.lost_location_descriptions)
            .num("unmapped_chars", r.unmapped_chars).num("truncated", r.truncated)
            .num("changed_texts", r.changed_texts)
            .add("changes", [&] {
                std::string a = "[";
                for (const auto& ch : r.changes) {
                    if (a.size() > 1) a += ",";
                    a += Obj().str("where", ch.where).str("what", ch.what).str("from", ch.original)
                             .str("to", ch.result).done();
                }
                return a + "]";
            }())
            .done();
    });
}


char* tt_scan_plan(TTCatalog* c, const char* path) { return tt_scan_plan_ex(c, path, nullptr); }

char* tt_scan_plan_ex(TTCatalog* c, const char* path, const char* only) {
    if (!check(c)) return nullptr;
    return guard([&] {
        // Para examinar basta con los nombres, tamaños y fechas: sin leer la cabecera de cada archivo de
        // audio o vídeo (eso se hace al añadir), que en una unidad con mucha música o vídeo tarda mucho.
        auto opt = only_options(only);
        opt.media = false;
        auto s = escanear(path, opt);
        Obj o;
        o.str("label", s.volume.label).str("serial", s.volume.serial).str("filesystem", s.volume.filesystem)
            .str("source_path", s.source_path).str("only_paths", s.only_paths)
            .num("items", static_cast<int64_t>(s.entries.size()))
            .num("errors", s.errors);
        int64_t match = totalteca::find_matching_unit(*c->cat, s);
        o.num("match_unit_id", match);
        std::string same = "[";
        for (auto& u : totalteca::units_on_same_volume(*c->cat, s))
            same += (same.size() > 1 ? "," : "") +
                    Obj().num("id", u.id).str("name", u.name).str("source_path", u.source_path).done();
        o.add("same_volume", same + "]");
        if (match) {
            auto p = totalteca::plan_update(*c->cat, match, s);
            o.add("plan", Obj().num("added", p.added).num("removed", p.removed).num("modified", p.modified)
                              .num("unchanged", p.unchanged).boolean("scope_mismatch", p.scope_mismatch)
                              .str("warning", p.warning).done());
        }
        return o.done();
    });
}

int tt_set_volume_hints(const char* lines) {
    return guard_int([&] {
        std::vector<totalteca::VolumeInfo> out;
        std::string todo = lines ? lines : "";
        size_t i = 0;
        while (i < todo.size()) {
            size_t fin = todo.find('\n', i);
            if (fin == std::string::npos) fin = todo.size();
            const std::string linea = todo.substr(i, fin - i);
            i = fin + 1;
            std::vector<std::string> campos;
            size_t a = 0;
            while (true) {
                const size_t t = linea.find('\t', a);
                campos.push_back(linea.substr(a, t == std::string::npos ? std::string::npos : t - a));
                if (t == std::string::npos) break;
                a = t + 1;
            }
            if (campos.size() < 5 || campos[0].empty()) continue;
            totalteca::VolumeInfo v;
            v.root = campos[0];
            v.label = campos[1];
            v.serial = campos[2];
            v.media_type = std::atoi(campos[3].c_str());
            v.external = campos[4] == "1";
            out.push_back(std::move(v));
        }
        totalteca::replace_volume_hints(out);
    });
}

char* tt_volume_of(const char* path) {
    return guard([&] {
        auto v = totalteca::volume_of(path ? path : "");
        return Obj().str("root", v.root).str("label", v.label).str("serial", v.serial).str("filesystem", v.filesystem)
            .num("media_type", v.media_type)
            .boolean("external", v.external)
            .num("capacity", v.capacity).num("free", v.free_space).done();
    });
}

int64_t tt_scan_add(TTCatalog* c, const char* path, const char* name, int64_t group_id) {
    return tt_scan_add_ex(c, path, name, group_id, nullptr);
}

int64_t tt_scan_add_ex(TTCatalog* c, const char* path, const char* name, int64_t group_id, const char* only) {
    if (!check(c)) return -1;
    try {
        g_error.clear();
        auto s = escanear(path, only_options(only));
        std::string n = name && *name ? name : (s.source_path.empty() ? s.volume.label : s.source_path);
        auto id = totalteca::add_scan_as_unit(*c->cat, s, n,
                                              group_id > 0 ? std::optional<int64_t>(group_id) : std::nullopt);
        if (group_id > 0) tocar_grupo(c->cat->handle(), group_id);
        return id;
    } catch (const std::exception& e) {
        g_error = e.what();
        return -1;
    }
}

int64_t tt_add_audio_cd(TTCatalog* c, const char* name, int64_t group_id, const char* track_ms) {
    if (!check(c)) return -1;
    try {
        g_error.clear();
        totalteca::ScanResult s;
        s.volume.media_type = 5;
        std::istringstream in(track_ms ? track_ms : "");
        std::string linea;
        int n = 0;
        while (std::getline(in, linea)) {
            while (!linea.empty() && std::isspace(static_cast<unsigned char>(linea.back()))) linea.pop_back();
            if (linea.empty()) continue;
            char* fin = nullptr;
            const long long ms = std::strtoll(linea.c_str(), &fin, 10);
            if (fin == linea.c_str() || *fin || ms < 0) throw std::runtime_error(tr("Duración de pista no válida: ") + linea);
            // Como al leer el disco: sectores de 1/75 s, de 2352 bytes cada uno.
            totalteca::AudioTrack a;
            a.number = ++n;
            a.sectors = (static_cast<int64_t>(ms) * 75 + 500) / 1000;
            char nombre[32];
            std::snprintf(nombre, sizeof nombre, "Pista %02d", a.number);
            totalteca::ScannedEntry se;
            se.rel_path = nombre;
            se.size = a.bytes();
            se.duration_ms = ms;
            se.ext = "cda";
            s.entries.push_back(std::move(se));
        }
        if (s.entries.empty()) throw std::runtime_error(tr("El disco no tiene pistas."));
        const std::string n_unidad = name && *name ? name : "CD de audio";
        auto id = totalteca::add_scan_as_unit(*c->cat, s, n_unidad,
                                              group_id > 0 ? std::optional<int64_t>(group_id) : std::nullopt);
        if (group_id > 0) tocar_grupo(c->cat->handle(), group_id);
        return id;
    } catch (const std::exception& e) {
        g_error = e.what();
        return -1;
    }
}

int64_t tt_add_item(TTCatalog* c, const char* name, int64_t group_id, int media_type, const char* notes) {
    if (!check(c)) return -1;
    try {
        g_error.clear();
        if (media_type < 8 || media_type > 10) throw std::runtime_error(tr("Tipo de soporte no válido."));
        totalteca::ScanResult s;
        s.volume.media_type = media_type;
        const std::string n = name && *name ? name : (media_type == 8 ? tr("Juego") : media_type == 9 ? tr("Libro o revista") : tr("Película"));
        auto id = totalteca::add_scan_as_unit(*c->cat, s, n,
                                              group_id > 0 ? std::optional<int64_t>(group_id) : std::nullopt,
                                              notes ? notes : "");
        if (group_id > 0) tocar_grupo(c->cat->handle(), group_id);
        return id;
    } catch (const std::exception& e) {
        g_error = e.what();
        return -1;
    }
}

int tt_scan_update(TTCatalog* c, const char* path, int64_t unit_id) { return tt_scan_update_ex(c, path, unit_id, nullptr); }

int tt_scan_update_ex(TTCatalog* c, const char* path, int64_t unit_id, const char* only) {
    if (!check(c)) return -1;
    return guard_int([&] {
        // Sin «only», si la unidad solo incluía algunas carpetas, se vuelven a leer solo esas.
        // Con «only» (también "" = toda la unidad), se leen esas y la unidad las recuerda.
        auto u = c->cat->unit(unit_id);
        auto opt = only_options(only ? only : (u ? u->only_paths.c_str() : nullptr));
        auto s = escanear(path, opt);
        totalteca::apply_update(*c->cat, unit_id, s);
        if (only) Sql(c->cat->handle(), "UPDATE units SET only_paths=? WHERE id=?").t(1, s.only_paths).i(2, unit_id).run();
        tocar_grupos_de_unidad(c->cat->handle(), unit_id);
    });
}

}  // extern "C"

namespace {

totalteca::ReportFormat formato_informe(const char* format) {
    using totalteca::ReportFormat;
    const std::string f = format ? format : "html";
    return f == "csv"    ? ReportFormat::Csv
           : f == "txt"  ? ReportFormat::Text
           : f == "rtf"  ? ReportFormat::Rtf
           : f == "xlsx" ? ReportFormat::Xlsx
           : f == "docx" ? ReportFormat::Docx
           : f == "ods"  ? ReportFormat::Ods
           : f == "odt"  ? ReportFormat::Odt
                         : ReportFormat::Html;
}

totalteca::DuplicateOptions opciones_duplicados(int what, int64_t min_size, int64_t size_only_min,
                                                const char* unit_ids) {
    if (!(what & 7)) throw std::runtime_error(tr("Elige qué duplicados buscar."));
    totalteca::DuplicateOptions o;
    o.by_name_and_size = (what & 1) != 0;
    o.by_size_only = (what & 2) != 0;
    o.folders = (what & 4) != 0;
    if (min_size > 0) {
        o.min_file_size = min_size;
        o.folder_min_bytes = min_size;
    }
    if (size_only_min >= 0) o.size_only_min_bytes = size_only_min;
    std::stringstream ss(unit_ids ? unit_ids : "");
    std::string id;
    while (std::getline(ss, id, ','))
        if (!id.empty()) o.unit_ids.push_back(std::stoll(id));
    return o;
}

}  // namespace

extern "C" {

char* tt_duplicates(TTCatalog* c, int what, int64_t min_size, int64_t size_only_min, const char* unit_ids,
                    int max_groups) {
    if (!check(c)) return nullptr;
    return guard([&] {
        using namespace totalteca;
        auto o = opciones_duplicados(what, min_size, size_only_min, unit_ids);
        if (max_groups > 0) o.max_groups = static_cast<size_t>(max_groups);
        o.name_filter = c->filtro;
        auto r = find_duplicates(*c->cat, o);
        std::unordered_map<int64_t, std::string> unidades;
        for (auto& u : c->cat->units()) unidades[u.id] = u.name;
        Sql padre(c->cat->handle(), "SELECT parent_id FROM entries WHERE id=?");
        std::string grupos = "[";
        for (auto& g : r.groups) {
            std::string items = "[";
            for (auto& it : g.items) {
                std::string pid = "null";
                sqlite3_reset(padre.st);
                if (padre.i(1, it.entry_id).row() && sqlite3_column_type(padre.st, 0) != SQLITE_NULL)
                    pid = jn(sqlite3_column_int64(padre.st, 0));
                const std::string& un = unidades[it.unit_id];
                const std::string pre = un + ":";
                std::string rel = it.path.compare(0, pre.size(), pre) == 0 ? it.path.substr(pre.size()) : it.path;
                Obj o;
                o.num("entry_id", it.entry_id).num("unit_id", it.unit_id).str("unit_name", un).add("parent_id", pid)
                    .str("path", it.path).str("relative", rel).num("size", it.size).num("mtime", it.mtime)
                    .num("files", it.files);
                items += (items.size() > 1 ? "," : "") + o.done();
            }
            Obj o;
            o.str("kind", g.kind == DuplicateKind::NameAndSize ? "name_size"
                          : g.kind == DuplicateKind::SizeOnly  ? "size"
                                                               : "folder")
                .str("name", g.name).num("size", g.size).num("files", g.files).num("wasted", g.wasted)
                .add("items", items + "]");
            grupos += (grupos.size() > 1 ? "," : "") + o.done();
        }
        return Obj().num("groups_found", static_cast<int64_t>(r.groups_found)).num("total_wasted", r.total_wasted)
            .num("duplicate_items", r.duplicate_items).add("groups", grupos + "]").done();
    });
}

int tt_report_duplicates(TTCatalog* c, int what, int64_t min_size, int64_t size_only_min, const char* unit_ids,
                         const char* format, const char* out_path, int layout) {
    if (!check(c)) return -1;
    return guard_int([&] {
        using namespace totalteca;
        auto o = opciones_duplicados(what, min_size, size_only_min, unit_ids);
        o.name_filter = c->filtro;
        auto r = find_duplicates(*c->cat, o);
        DuplicatesReportOptions ro;
        ro.tree = layout == 1 && std::string(format ? format : "") != "csv";
        if (!o.unit_ids.empty()) {
            std::unordered_map<int64_t, std::string> unidades;
            for (auto& u : c->cat->units()) unidades[u.id] = u.name;
            ro.scope = o.unit_ids.size() == 1 ? tr("Unidad: ") : tr("Unidades: ");
            for (size_t i = 0; i < o.unit_ids.size(); ++i) ro.scope += (i ? ", " : "") + unidades[o.unit_ids[i]];
        }
        TextOptions txt;
        save_report(report_duplicates(*c->cat, r, ro, txt), formato_informe(format), out_path);
    });
}

int tt_report_selection(TTCatalog** cats, const char* names, int ncats, const char* items, const char* format,
                        const char* out_path, int layout) {
    return guard_int([&] {
        using namespace totalteca;
        std::vector<SelectionCatalog> cs;
        std::string ns = names ? names : "";
        size_t pos = 0;
        for (int i = 0; i < ncats; ++i) {
            if (!cats || !cats[i] || !cats[i]->cat) throw std::runtime_error(tr("Catálogo no válido."));
            size_t f = ns.find('\n', pos);
            std::string n = ns.substr(pos, f == std::string::npos ? std::string::npos : f - pos);
            pos = f == std::string::npos ? ns.size() : f + 1;
            cs.push_back({cats[i]->cat.get(), n});
        }
        std::vector<SelectionItem> sel;
        std::istringstream in(items ? items : "");
        std::string linea;
        while (std::getline(in, linea)) {
            std::istringstream l(linea);
            SelectionItem it;
            if (l >> it.catalog >> it.kind >> it.id) {
                if (it.catalog >= cs.size()) throw std::runtime_error(tr("Selección no válida."));
                sel.push_back(it);
            }
        }
        if (sel.empty()) throw std::runtime_error(tr("No hay nada seleccionado para el informe."));
        SelectionReportOptions o;
        o.tree = layout == 1 && std::string(format ? format : "") != "csv";
        o.filter = cats[0]->filtro;
        TextOptions txt;
        auto t = report_selection(cs, sel, o, txt);
        save_report(t, formato_informe(format), out_path);
    });
}

int tt_report(TTCatalog* c, const char* kind, const char* format, const char* out_path, int64_t unit_id,
              int64_t folder_id, int recursive) {
    return tt_report_ex(c, kind, format, out_path, unit_id, folder_id, recursive, 0);
}

int tt_report_ex(TTCatalog* c, const char* kind, const char* format, const char* out_path, int64_t unit_id,
                 int64_t folder_id, int recursive, int layout) {
    if (!check(c)) return -1;
    return guard_int([&] {
        using namespace totalteca;
        TextOptions txt;
        std::string k = kind ? kind : "";
        ReportTable t;
        if (k == "unidades") t = report_units(*c->cat, {}, txt);
        else if (k == "espacio") t = report_space(*c->cat, txt);
        else if (k == "lista") {
            ListingOptions lo;
            lo.unit_id = unit_id;
            if (folder_id >= 0) lo.folder_id = folder_id;
            lo.recursive = recursive != 0;
            lo.filter = c->filtro;
            const std::string fmt = format ? format : "";
            // El CSV es para hojas de cálculo y programas: mejor una columna «Carpeta» que sangría.
            if (lo.recursive && layout == 1 && fmt != "csv") lo.tree = true;
            else if (lo.recursive) lo.col_path = true;
            t = report_listing(*c->cat, lo, txt);
        } else throw std::runtime_error(tr("Tipo de informe desconocido: ") + k);
        save_report(t, formato_informe(format), out_path);
    });
}

int tt_report_units(TTCatalog* c, const char* kind, const char* format, const char* out_path, const char* unit_ids) {
    if (!check(c)) return -1;
    return guard_int([&] {
        using namespace totalteca;
        TextOptions txt;
        std::set<int64_t> only;
        std::stringstream ss(unit_ids ? unit_ids : "");
        std::string x;
        while (std::getline(ss, x, ','))
            if (!x.empty()) only.insert(std::stoll(x));
        const std::string k = kind ? kind : "";
        ReportTable t;
        if (k == "unidades") {
            UnitsReportOptions o;
            o.only_units = only;
            t = report_units(*c->cat, o, txt);
        } else if (k == "espacio") t = report_space(*c->cat, txt, only);
        else throw std::runtime_error(tr("Tipo de informe desconocido: ") + k);
        if (!only.empty()) {
            const auto total = c->cat->units().size();
            t.subtitle += " · " + trf("{0} de {1} unidades", {std::to_string(t.rows.size()), std::to_string(total)});
        }
        save_report(t, formato_informe(format), out_path);
    });
}

// --- Etiquetas propias, valoración y notas ------------------------------------

}  // extern "C"

namespace {
// «unit 3», «entry 7» (también «folder»/«file»), una por línea → ids de unidades y de entradas.
void parse_items(const char* items, std::vector<int64_t>& units, std::vector<int64_t>& entries) {
    std::stringstream ss(items ? items : "");
    std::string line;
    while (std::getline(ss, line)) {
        std::stringstream ls(line);
        std::string kind;
        int64_t id = 0;
        if (!(ls >> kind >> id)) continue;
        if (kind == "unit") units.push_back(id);
        else if (kind == "entry" || kind == "folder" || kind == "file") entries.push_back(id);
        else throw std::runtime_error(tr("Tipo desconocido: ") + kind);
    }
}
}  // namespace

extern "C" {

char* tt_tags(TTCatalog* c) {
    if (!check(c)) return nullptr;
    return guard([&] {
        std::string out = "[";
        for (auto& t : c->cat->tags())
            out += (out.size() > 1 ? "," : "") +
                   Obj().num("id", t.id).str("name", t.name).num("color", t.color).num("uses", t.uses).done();
        return out + "]";
    });
}

int64_t tt_tag_add(TTCatalog* c, const char* name, int64_t color) {
    if (!check(c)) return -1;
    MismasEntradas mismas(c);
    try {
        g_error.clear();
        return c->cat->add_tag(name ? name : "", color);
    } catch (const std::exception& e) {
        g_error = e.what();
        return -1;
    }
}

int tt_tag_update(TTCatalog* c, int64_t tag_id, const char* name, int64_t color) {
    if (!check(c)) return -1;
    MismasEntradas mismas(c);
    return guard_int([&] { c->cat->update_tag(tag_id, name ? name : "", color); });
}

int tt_tag_delete(TTCatalog* c, int64_t tag_id) {
    if (!check(c)) return -1;
    return guard_int([&] { in_transaction(*c->cat, [&](sqlite3*) { c->cat->delete_tag(tag_id); }); });
}

int tt_set_tag(TTCatalog* c, const char* items, int64_t tag_id, int on) {
    if (!check(c)) return -1;
    MismasEntradas mismas(c);
    return guard_int([&] {
        std::vector<int64_t> units, entries;
        parse_items(items, units, entries);
        in_transaction(*c->cat, [&](sqlite3*) { c->cat->set_tag(units, entries, tag_id, on != 0); });
    });
}

int tt_set_rating(TTCatalog* c, const char* items, int rating) {
    if (!check(c)) return -1;
    MismasEntradas mismas(c);
    return guard_int([&] {
        std::vector<int64_t> units, entries;
        parse_items(items, units, entries);
        in_transaction(*c->cat, [&](sqlite3*) { c->cat->set_rating(units, entries, rating); });
    });
}

int tt_unit_set_notes(TTCatalog* c, int64_t unit_id, const char* notes) {
    if (!check(c)) return -1;
    MismasEntradas mismas(c);
    return guard_int([&] { c->cat->set_unit_notes(unit_id, notes ? notes : ""); });
}


long long tt_scan_progress(void) { return g_leidos.load(); }

void tt_set_name_filter(TTCatalog* c, const char* text) {
    if (!check(c)) return;
    c->filtro = totalteca::parse_name_filter(text ? text : "");
}

void tt_set_include_system(int include) { g_incluir_sistema = include != 0; }
void tt_set_read_media(int level) { g_leer_multimedia = level < 0 ? 0 : level > 2 ? 2 : level; }
void tt_cancel_scan(void) { g_cancelar_lectura = true; }

char* tt_stats_detail(TTCatalog* c) {
    if (!check(c)) return nullptr;
    return guard([&] { return totalteca::detailed_stats_json(totalteca::detailed_stats(*c->cat, c->filtro)); });
}

int tt_report_stats(TTCatalog* c, const char* format, const char* out_path) {
    if (!check(c)) return -1;
    return guard_int([&] {
        using namespace totalteca;
        if (!out_path || !*out_path) throw std::runtime_error(tr("Falta el archivo del informe."));
        TextOptions txt;
        save_report(report_stats(detailed_stats(*c->cat, c->filtro), txt), formato_informe(format), out_path);
    });
}

int tt_report_stats_img(TTCatalog* c, const char* format, const char* out_path, unsigned sections, int by_files,
                        const char* images) {
    if (!check(c)) return -1;
    return guard_int([&] {
        using namespace totalteca;
        if (!out_path || !*out_path) throw std::runtime_error(tr("Falta el archivo del informe."));
        if ((sections & kSecAll) == 0) throw std::runtime_error(tr("No se ha elegido ningún apartado."));
        TextOptions txt;
        StatsReportOptions o;
        o.sections = sections & kSecAll;
        o.by_files = by_files != 0;
        std::istringstream lines(images ? images : "");
        std::string line;
        while (std::getline(lines, line)) {
            std::istringstream f(line);
            std::string bit, w, h, path;
            if (!std::getline(f, bit, '\t') || !std::getline(f, w, '\t') || !std::getline(f, h, '\t') ||
                !std::getline(f, path))
                continue;
            std::ifstream in(ruta_utf8(path), std::ios::binary);
            if (!in) continue;  // sin la imagen, el apartado sale igual (con sus cifras)
            ReportTable::Image im;
            im.png.assign(std::istreambuf_iterator<char>(in), {});
            im.width = std::stoi(w);
            im.height = std::stoi(h);
            o.images[static_cast<unsigned>(std::stoul(bit))] = std::move(im);
        }
        save_report(report_stats(detailed_stats(*c->cat, c->filtro), txt, o), formato_informe(format), out_path);
    });
}

int tt_report_table(const char* spec, const char* format, const char* out_path) {
    return guard_int([&] {
        using namespace totalteca;
        if (!out_path || !*out_path) throw std::runtime_error(tr("Falta el archivo del informe."));
        ReportTable t;
        std::istringstream lines(spec ? spec : "");
        std::string line;
        while (std::getline(lines, line)) {
            if (!line.empty() && line.back() == '\r') line.pop_back();
            if (line.empty()) continue;
            std::vector<std::string> f;
            {
                size_t a = 0;
                for (;;) {
                    const size_t b = line.find('\t', a);
                    f.push_back(line.substr(a, b == std::string::npos ? std::string::npos : b - a));
                    if (b == std::string::npos) break;
                    a = b + 1;
                }
            }
            const std::string k = f[0];
            std::vector<std::string> resto(f.begin() + 1, f.end());
            auto uno = [&] { return resto.empty() ? std::string() : resto[0]; };
            if (k == "T") t.title = uno();
            else if (k == "S") t.subtitle = uno();
            else if (k == "H") t.headers = resto;
            else if (k == "A") {
                t.right_align.clear();
                for (auto& x : resto) t.right_align.push_back(x == "1");
            } else if (k == "R" || k == "B") {
                resto.resize(std::max(resto.size(), t.headers.size()));
                t.rows.push_back(resto);
                t.row_bold.resize(t.rows.size() - 1, false);
                t.row_bold.push_back(k == "B");
            } else if (k == "X") {
                resto.resize(std::max(resto.size(), t.headers.size()));
                t.totals = resto;
            } else if (k == "N") t.notes.push_back(uno());
            else if (k == "I" && resto.size() >= 3 && !t.rows.empty()) {
                std::ifstream in(ruta_utf8(resto[2]), std::ios::binary);
                if (!in) continue;  // sin la imagen, el informe sale igual
                ReportTable::Image im;
                im.png.assign(std::istreambuf_iterator<char>(in), {});
                im.width = std::stoi(resto[0]);
                im.height = std::stoi(resto[1]);
                im.row = t.rows.size() - 1;
                t.images.push_back(std::move(im));
            }
        }
        if (t.headers.empty()) throw std::runtime_error(tr("La tabla no tiene columnas."));
        t.row_bold.resize(t.rows.size(), false);
        save_report(t, formato_informe(format), out_path);
    });
}

int tt_report_stats_ex(TTCatalog* c, const char* format, const char* out_path, unsigned sections, int by_files) {
    if (!check(c)) return -1;
    return guard_int([&] {
        using namespace totalteca;
        if (!out_path || !*out_path) throw std::runtime_error(tr("Falta el archivo del informe."));
        if ((sections & kSecAll) == 0) throw std::runtime_error(tr("No se ha elegido ningún apartado."));
        TextOptions txt;
        StatsReportOptions o;
        o.sections = sections & kSecAll;
        o.by_files = by_files != 0;
        save_report(report_stats(detailed_stats(*c->cat, c->filtro), txt, o), formato_informe(format), out_path);
    });
}

}  // extern "C"


// --- ubicaciones y préstamos -------------------------------------------------------

namespace {

std::string opt_text(const char* s) { return s ? s : ""; }

std::string loan_json(const totalteca::Loan& l, const std::string& today) {
    Obj o;
    o.num("id", l.id).num("unit_id", l.unit_id).str("unit_name", l.unit_name).num("borrower_id", l.borrower_id)
        .str("borrower_name", l.borrower_name).str("lent_at", l.lent_at).str("due_at", l.due_at)
        .add("returned_at", l.returned_at ? js(*l.returned_at) : "null").str("notes", l.notes)
        .num("direction", l.direction).boolean("overdue", !l.returned_at && l.due_at.substr(0, 10) < today);
    return o.done();
}

}  // namespace

extern "C" {

char* tt_locations(TTCatalog* c) {
    if (!check(c)) return nullptr;
    return guard([&] {
        std::unordered_map<int64_t, int64_t> n;
        Sql q(c->cat->handle(), "SELECT location_id,count(*) FROM units WHERE location_id IS NOT NULL GROUP BY location_id");
        while (q.row()) n[q.col(0)] = q.col(1);
        std::string out = "[";
        for (auto& l : totalteca::locations(*c->cat)) {
            Obj o;
            o.num("id", l.id).str("name", l.name).str("description", l.description).num("units", n[l.id]);
            out += (out.size() > 1 ? "," : "") + o.done();
        }
        return out + "]";
    });
}

int64_t tt_location_add(TTCatalog* c, const char* name, const char* description) {
    if (!check(c)) return -1;
    try {
        g_error.clear();
        return totalteca::add_location(*c->cat, {0, clean_name(name, tr("La ubicación")), opt_text(description)});
    } catch (const std::exception& e) {
        g_error = e.what();
        return -1;
    }
}

int tt_location_update(TTCatalog* c, int64_t id, const char* name, const char* description) {
    if (!check(c)) return -1;
    return guard_int([&] {
        totalteca::update_location(*c->cat, {id, clean_name(name, tr("La ubicación")), opt_text(description)});
    });
}

int tt_location_delete(TTCatalog* c, int64_t id) {
    if (!check(c)) return -1;
    return guard_int([&] { totalteca::delete_location(*c->cat, id); });
}

int tt_unit_set_location(TTCatalog* c, int64_t unit_id, int64_t location_id) {
    if (!check(c)) return -1;
    MismasEntradas mismas(c);
    return guard_int([&] {
        totalteca::set_unit_location(*c->cat, unit_id,
                                     location_id > 0 ? std::optional<int64_t>(location_id) : std::nullopt);
    });
}

char* tt_borrowers(TTCatalog* c) {
    if (!check(c)) return nullptr;
    return guard([&] {
        std::unordered_map<int64_t, std::pair<int64_t, int64_t>> n;
        Sql q(c->cat->handle(), "SELECT borrower_id,sum(returned_at IS NULL),count(*) FROM loans GROUP BY borrower_id");
        while (q.row()) n[q.col(0)] = {q.col(1), q.col(2)};
        std::string out = "[";
        for (auto& b : totalteca::borrowers(*c->cat)) {
            Obj o;
            o.num("id", b.id).str("name", b.name).str("contact", b.contact).str("notes", b.notes)
                .num("active", n[b.id].first).num("loans", n[b.id].second);
            out += (out.size() > 1 ? "," : "") + o.done();
        }
        return out + "]";
    });
}

int64_t tt_borrower_add(TTCatalog* c, const char* name, const char* contact, const char* notes) {
    if (!check(c)) return -1;
    try {
        g_error.clear();
        return totalteca::add_borrower(*c->cat,
                                       {0, clean_name(name, tr("La persona")), opt_text(contact), opt_text(notes)});
    } catch (const std::exception& e) {
        g_error = e.what();
        return -1;
    }
}

int tt_borrower_update(TTCatalog* c, int64_t id, const char* name, const char* contact, const char* notes) {
    if (!check(c)) return -1;
    return guard_int([&] {
        totalteca::update_borrower(*c->cat, {id, clean_name(name, tr("La persona")), opt_text(contact), opt_text(notes)});
    });
}

int tt_borrower_delete(TTCatalog* c, int64_t id) {
    if (!check(c)) return -1;
    return guard_int([&] { totalteca::delete_borrower(*c->cat, id); });
}

int64_t tt_lend(TTCatalog* c, int64_t unit_id, int64_t borrower_id, const char* lent_at, int days, const char* notes) {
    if (!check(c)) return -1;
    try {
        g_error.clear();
        return totalteca::lend_unit(*c->cat, unit_id, borrower_id, opt_text(lent_at), days, opt_text(notes));
    } catch (const std::exception& e) {
        g_error = e.what();
        return -1;
    }
}

int tt_loan_return(TTCatalog* c, int64_t loan_id, const char* returned_at) {
    if (!check(c)) return -1;
    return guard_int([&] { totalteca::return_loan(*c->cat, loan_id, opt_text(returned_at)); });
}

int tt_loan_update(TTCatalog* c, int64_t loan_id, const char* due_at, const char* notes) {
    if (!check(c)) return -1;
    return guard_int([&] { totalteca::update_loan(*c->cat, loan_id, opt_text(due_at), opt_text(notes)); });
}

int tt_loan_set_direction(TTCatalog* c, int64_t loan_id, int direction) {
    if (!check(c)) return -1;
    return guard_int([&] { totalteca::set_loan_direction(*c->cat, loan_id, direction); });
}

int tt_loan_delete(TTCatalog* c, int64_t loan_id) {
    if (!check(c)) return -1;
    return guard_int([&] { totalteca::delete_loan(*c->cat, loan_id); });
}

char* tt_loans(TTCatalog* c, int which, int64_t unit_id, const char* as_of) {
    if (!check(c)) return nullptr;
    return guard([&] {
        using namespace totalteca;
        const std::string today = today_iso();
        std::vector<Loan> v;
        switch (which) {
            case 0: v = active_loans(*c->cat); break;
            case 1: v = overdue_loans(*c->cat, as_of && *as_of ? std::string(as_of) : today); break;
            case 2: v = unit_loan_history(*c->cat, unit_id); break;
            case 3: v = all_loans(*c->cat); break;
            default: throw std::runtime_error(tr("Consulta de préstamos desconocida."));
        }
        std::string out = "[";
        for (auto& l : v) out += (out.size() > 1 ? "," : "") + loan_json(l, today);
        return out + "]";
    });
}

int tt_loans_export(TTCatalog* c, const char* format, const char* out_path) {
    if (!check(c)) return -1;
    return guard_int([&] { totalteca::export_loans(*c->cat, opt_text(format), opt_text(out_path)); });
}

char* tt_loans_import(TTCatalog* c, const char* path, int apply) {
    if (!check(c)) return nullptr;
    return guard([&] {
        auto r = totalteca::import_loans(*c->cat, totalteca::read_sheet(opt_text(path)), apply != 0);
        std::string acts = "[";
        for (auto& a : r.actions) {
            Obj o;
            o.str("kind", a.kind).str("action", a.action).str("name", a.name).str("detail", a.detail).num("row", a.row);
            acts += (acts.size() > 1 ? "," : "") + o.done();
        }
        return Obj().num("add", r.add).num("update", r.update).num("same", r.same).num("skip", r.skip)
            .add("actions", acts + "]").done();
    });
}

char* tt_compare_unit(TTCatalog* c, const char* path, int64_t unit_id) {
    if (!check(c)) return nullptr;
    return guard([&] {
        auto u = c->cat->unit(unit_id);
        if (!u) throw std::runtime_error(tr("La unidad no existe en el catálogo."));
        auto s = escanear(path, only_options(u->only_paths.c_str()));
        auto r = totalteca::compare_with_catalog(*c->cat, unit_id, s);
        const size_t kMax = 100000;
        bool truncated = false;
        auto list = [&](const std::vector<totalteca::ComparedItem>& v, int which) {
            std::string out = "[";
            size_t n = 0;
            for (auto& it : v) {
                if (n++ == kMax) {
                    truncated = true;
                    break;
                }
                Obj o;
                o.str("path", it.path).boolean("is_dir", it.is_dir);
                if (which == 0) o.num("size", it.size_now).num("mtime", it.mtime_now);
                else if (which == 1) o.num("size", it.size_before).num("mtime", it.mtime_before);
                else
                    o.num("size_before", it.size_before).num("size_now", it.size_now)
                        .num("mtime_before", it.mtime_before).num("mtime_now", it.mtime_now);
                out += (out.size() > 1 ? "," : "") + o.done();
            }
            return out + "]";
        };
        Obj o;
        o.num("unit_id", unit_id).str("unit_name", u->name).str("path", opt_text(path))
            .num("items", static_cast<int64_t>(s.entries.size())).num("errors", s.errors)
            .boolean("scope_mismatch", r.scope_mismatch).str("warning", r.warning)
            .num("unchanged", r.unchanged).num("unchanged_bytes", r.unchanged_bytes)
            .add("added", list(r.added, 0)).add("removed", list(r.removed, 1)).add("changed", list(r.changed, 2))
            .add("same", list(r.same, 0))
            .num("added_count", static_cast<int64_t>(r.added.size()))
            .num("removed_count", static_cast<int64_t>(r.removed.size()))
            .num("changed_count", static_cast<int64_t>(r.changed.size()))
            .boolean("truncated", truncated);
        return o.done();
    });
}

}  // extern "C"

// --- Deshacer y rehacer ---------------------------------------------------------

extern "C" {

int tt_undo_enable(TTCatalog* c, const char* log_path, int max_steps) {
    if (!check(c)) return -1;
    return guard_int([&] {
        c->undo.reset();
        c->undo = std::make_unique<totalteca::UndoLog>(c->cat->handle(), log_path ? log_path : "", max_steps);
    });
}

int tt_undo_begin(TTCatalog* c, const char* label) {
    if (!check(c)) return -1;
    // Apuntar el paso escribe en el registro de deshacer, no en las entradas: los recuentos siguen valiendo.
    MismasEntradas mismas(c);
    return guard_int([&] {
        if (c->undo) c->undo->begin(label ? label : "");
    });
}

int tt_undo_pause(TTCatalog* c) {
    if (!check(c)) return -1;
    MismasEntradas mismas(c);
    return guard_int([&] {
        if (c->undo) c->undo->pause();
    });
}

char* tt_undo(TTCatalog* c) {
    if (!check(c)) return nullptr;
    return guard([&] {
        MismasEntradas mismas(c);
        auto r = c->undo ? c->undo->undo().value_or("") : std::string();
        mismas.tocan_ = !c->undo || c->undo->toco_entradas();
        return r;
    });
}

char* tt_redo(TTCatalog* c) {
    if (!check(c)) return nullptr;
    return guard([&] {
        MismasEntradas mismas(c);
        auto r = c->undo ? c->undo->redo().value_or("") : std::string();
        mismas.tocan_ = !c->undo || c->undo->toco_entradas();
        return r;
    });
}

char* tt_undo_state(TTCatalog* c) {
    if (!check(c)) return nullptr;
    return guard([&] {
        Obj o;
        if (c->undo) {
            o.str("undo", c->undo->next_undo()).str("redo", c->undo->next_redo())
                .num("undo_count", c->undo->undo_count()).num("redo_count", c->undo->redo_count());
        } else {
            o.str("undo", "").str("redo", "").num("undo_count", 0).num("redo_count", 0);
        }
        return o.done();
    });
}

// --- Juegos: huellas de una ROM y búsqueda en DAT (No-Intro, Redump) -------------------------------------

char* tt_rom_hashes(const char* path, int64_t max_bytes) {
    return guard([&] {
        using namespace totalteca;
        const std::string ruta = path ? path : "";
        std::error_code ec;
        const auto tam = std::filesystem::file_size(ruta_utf8(ruta), ec);
        if (ec) throw std::runtime_error(tr("No se puede leer el archivo."));
        Obj o;
        // Un .zip o .7z con una sola ROM: el CRC de su cabecera o de su índice (sin descomprimir). Los archivos enormes (imágenes de
        // disco de varios GB) no se leen enteros: solo su tamaño.
        const auto punto = ruta.find_last_of("./\\");
        std::string ext = punto != std::string::npos && ruta[punto] == '.' ? ruta.substr(punto) : std::string();
        for (auto& ch : ext) ch = static_cast<char>(std::tolower(static_cast<unsigned char>(ch)));
        const bool zip = ext == ".zip" || ext == ".7z";
        if (!zip && max_bytes > 0 && static_cast<int64_t>(tam) > max_bytes) {
            return o.num("size", static_cast<int64_t>(tam)).str("crc32", "").str("md5", "").str("sha1", "")
                .str("inner", "").boolean("zip", false).boolean("partial", true).done();
        }
        auto c = make_rom_candidate(ruta, true);
        if (!c) throw std::runtime_error(tr("No se puede leer el archivo."));
        return o.num("size", c->size).str("crc32", c->crc32).str("md5", c->md5).str("sha1", c->sha1)
            .str("inner", c->inner_name).boolean("zip", c->from_zip_header).boolean("partial", false).done();
    });
}

}  // extern "C"

namespace {

struct DatEnCache {
    std::filesystem::file_time_type cuando;
    uintmax_t tam = 0;
    std::shared_ptr<totalteca::DatFile> dat;
};

std::map<std::string, DatEnCache>& cache_dats() {
    static std::map<std::string, DatEnCache> c;
    return c;
}

std::vector<std::shared_ptr<totalteca::DatFile>> dats_de_carpeta(const std::string& carpeta) {
    using namespace totalteca;
    std::vector<std::shared_ptr<DatFile>> out;
    std::error_code ec;
    // También en las subcarpetas (el paquete de No-Intro trae varias), hasta 3 niveles por debajo.
    using It = std::filesystem::recursive_directory_iterator;
    for (It it(ruta_utf8(carpeta), std::filesystem::directory_options::skip_permission_denied, ec); !ec && it != It();
         it.increment(ec)) {
        if (it.depth() >= 3) it.disable_recursion_pending();
        if (!it->is_regular_file(ec)) continue;
        auto ext = it->path().extension().string();
        for (auto& ch : ext) ch = static_cast<char>(std::tolower(static_cast<unsigned char>(ch)));
        if (ext != ".dat" && ext != ".xml") continue;
        const auto clave = it->path().u8string();
        const std::string k(clave.begin(), clave.end());
        const auto cuando = it->last_write_time(ec);
        const auto tam = it->file_size(ec);
        auto& cache = cache_dats();
        auto f = cache.find(k);
        if (f != cache.end() && f->second.cuando == cuando && f->second.tam == tam) {
            out.push_back(f->second.dat);
            continue;
        }
        try {
            auto d = std::make_shared<DatFile>(load_dat(k));
            cache[k] = {cuando, tam, d};
            out.push_back(d);
        } catch (const std::exception&) {
            // No es un DAT: se salta.
        }
    }
    return out;
}

}  // namespace

extern "C" {

char* tt_dat_find(const char* folder, const char* crc32, const char* md5, const char* sha1, int64_t size) {
    return guard([&] {
        using namespace totalteca;
        const auto c = normalize_hash(crc32 ? crc32 : "", 8), m = normalize_hash(md5 ? md5 : ""),
                   s = normalize_hash(sha1 ? sha1 : "");
        std::string out = "[";
        if (c.empty() && m.empty() && s.empty()) return out + "]";
        for (const auto& dat : dats_de_carpeta(folder ? folder : "")) {
            for (const auto& g : dat->games) {
                for (const auto& r : g.roms) {
                    const char* como = nullptr;
                    if (!s.empty() && r.sha1 == s) como = "sha1";
                    else if (!m.empty() && r.md5 == m) como = "md5";
                    else if (!c.empty() && r.crc == c && (size < 0 || r.size < 0 || r.size == size)) como = "crc32";
                    if (!como) continue;
                    out += (out.size() > 1 ? "," : "") + Obj().str("dat", dat->name).str("game", g.name)
                        .str("description", g.description).str("rom", r.name).str("status", r.status)
                        .str("by", como).done();
                    break;
                }
            }
        }
        return out + "]";
    });
}

}  // extern "C"

