// TotalTeca 2026 – interfaz en C del núcleo (ver capi.h).
#include "totalteca/capi.h"

#include <sqlite3.h>

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <memory>
#include <sstream>
#include <string>

#include "totalteca/archive.hpp"
#include "totalteca/catalog.hpp"
#include "totalteca/cdbank.hpp"
#include "totalteca/report.hpp"
#include "totalteca/scanner.hpp"

struct TTCatalog {
    std::unique_ptr<totalteca::Catalog> cat;
};

namespace {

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
    g_error = "Catálogo no abierto.";
    return false;
}

std::string entry_json(const totalteca::Entry& e) {
    Obj o;
    o.num("id", e.id).num("unit_id", e.unit_id).add("parent_id", e.parent_id ? jn(*e.parent_id) : "null");
    o.boolean("is_dir", e.is_dir).str("name", e.name).str("ext", e.ext).num("size", e.size).num("mtime", e.mtime);
    o.str("type", totalteca::type_label(e.ext, e.is_dir));
    return o.done();
}

// Lee las entradas que devuelve una consulta (columnas id,unit_id,parent_id,is_dir,name,ext,size,mtime).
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
        if (single) {
            sqlite3_finalize(st);
            return entry_json(e);
        }
        out += (out.size() > 1 ? "," : "") + entry_json(e);
    }
    sqlite3_finalize(st);
    if (single) throw std::runtime_error("No existe ese archivo o carpeta en el catálogo.");
    return out + "]";
}

}  // namespace

extern "C" {

const char* tt_version(void) { return "TotalTeca 2026 · 1.0.0 (20261207)"; }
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
    try {
        g_error.clear();
        totalteca::decompress_catalog(ttcz_path, work_path);
    } catch (const std::exception& e) {
        g_error = e.what();
        return nullptr;
    }
    return tt_open(work_path);
}

void tt_close(TTCatalog* c) { delete c; }

int tt_save_as(TTCatalog* c, const char* dest, int compressed) {
    if (!check(c)) return -1;
    return guard_int([&] {
        totalteca::save_catalog_as(*c->cat, dest,
                                   compressed ? totalteca::SaveFormat::Compressed : totalteca::SaveFormat::Uncompressed);
    });
}

int64_t tt_group_add(TTCatalog* c, const char* name, int64_t parent_id) {
    if (!check(c)) return -1;
    try {
        g_error.clear();
        std::string n = name ? name : "";
        if (n.empty()) throw std::runtime_error("El grupo necesita un nombre.");
        totalteca::Group g;
        g.name = n;
        if (parent_id > 0) g.parent_id = parent_id;
        return c->cat->add_group(g);
    } catch (const std::exception& e) {
        g_error = e.what();
        return -1;
    }
}

int tt_group_add_unit(TTCatalog* c, int64_t unit_id, int64_t group_id) {
    if (!check(c)) return -1;
    return guard_int([&] { c->cat->add_unit_to_group(unit_id, group_id); });
}

char* tt_stats(TTCatalog* c) {
    if (!check(c)) return nullptr;
    return guard([&] {
        auto s = c->cat->stats();
        return Obj().num("groups", s.groups).num("units", s.units).num("folders", s.folders).num("files", s.files)
            .num("bytes", s.bytes).done();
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
                .str("description", g.description).str("created", g.created).add("units", ids)
                .add("direct_units", direct);
            out += (out.size() > 1 ? "," : "") + o.done();
        }
        return out + "]";
    });
}

char* tt_units(TTCatalog* c) {
    if (!check(c)) return nullptr;
    return guard([&] {
        auto counts = c->cat->unit_counts();
        std::string out = "[";
        for (auto& u : c->cat->units()) {
            Obj o;
            o.num("id", u.id).str("name", u.name).str("label", u.label).str("serial", u.serial)
                .str("filesystem", u.filesystem).str("source_path", u.source_path).num("media_type", u.media_type)
                .num("capacity", u.capacity).num("used", u.used).num("free", u.free_space)
                .str("cataloged_at", u.cataloged_at).str("modified_at", u.modified_at)
                .str("description", u.description).str("location", u.location).str("barcode", u.barcode)
                .str("code", u.code).str("alias", u.alias)
                .num("folders", counts.count(u.id) ? counts[u.id].first : 0)
                .num("files", counts.count(u.id) ? counts[u.id].second : 0);
            out += (out.size() > 1 ? "," : "") + o.done();
        }
        return out + "]";
    });
}

char* tt_children(TTCatalog* c, int64_t unit_id, int64_t parent_id) {
    if (!check(c)) return nullptr;
    return guard([&] {
        const char* sql = parent_id < 0
            ? "SELECT id,unit_id,parent_id,is_dir,name,ext,size,mtime FROM entries WHERE unit_id=?1 AND parent_id IS NULL "
              "ORDER BY is_dir DESC, name COLLATE NOCASE"
            : "SELECT id,unit_id,parent_id,is_dir,name,ext,size,mtime FROM entries WHERE parent_id=?2 "
              "ORDER BY is_dir DESC, name COLLATE NOCASE";
        return entries_json(c->cat->handle(), sql, unit_id, parent_id, false);
    });
}

char* tt_entry(TTCatalog* c, int64_t entry_id) {
    if (!check(c)) return nullptr;
    return guard([&] {
        return entries_json(c->cat->handle(),
                            "SELECT id,unit_id,parent_id,is_dir,name,ext,size,mtime FROM entries WHERE id=?1", entry_id,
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
        auto r = totalteca::import_cdbank(cba_path, *c->cat);
        return Obj().num("groups", r.groups).num("units", r.units).num("folders", r.folders).num("files", r.files)
            .num("bytes", r.bytes).num("mismatches", r.units_with_mismatch).done();
    });
}

char* tt_scan_plan(TTCatalog* c, const char* path) {
    if (!check(c)) return nullptr;
    return guard([&] {
        auto s = totalteca::scan(path);
        Obj o;
        o.str("label", s.volume.label).str("serial", s.volume.serial).str("filesystem", s.volume.filesystem)
            .str("source_path", s.source_path).num("items", static_cast<int64_t>(s.entries.size()))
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

char* tt_volume_of(const char* path) {
    return guard([&] {
        auto v = totalteca::volume_of(path ? path : "");
        return Obj().str("root", v.root).str("label", v.label).str("serial", v.serial).str("filesystem", v.filesystem)
            .num("capacity", v.capacity).num("free", v.free_space).done();
    });
}

int64_t tt_scan_add(TTCatalog* c, const char* path, const char* name, int64_t group_id) {
    if (!check(c)) return -1;
    try {
        g_error.clear();
        auto s = totalteca::scan(path);
        std::string n = name && *name ? name : (s.source_path.empty() ? s.volume.label : s.source_path);
        return totalteca::add_scan_as_unit(*c->cat, s, n,
                                           group_id > 0 ? std::optional<int64_t>(group_id) : std::nullopt);
    } catch (const std::exception& e) {
        g_error = e.what();
        return -1;
    }
}

int tt_scan_update(TTCatalog* c, const char* path, int64_t unit_id) {
    if (!check(c)) return -1;
    return guard_int([&] { totalteca::apply_update(*c->cat, unit_id, totalteca::scan(path)); });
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
            const std::string fmt = format ? format : "";
            // El CSV es para hojas de cálculo y programas: mejor una columna «Carpeta» que sangría.
            if (lo.recursive && layout == 1 && fmt != "csv") lo.tree = true;
            else if (lo.recursive) lo.col_path = true;
            t = report_listing(*c->cat, lo, txt);
        } else throw std::runtime_error("Tipo de informe desconocido: " + k);
        std::string f = format ? format : "html";
        ReportFormat rf = f == "csv"    ? ReportFormat::Csv
                          : f == "txt"  ? ReportFormat::Text
                          : f == "rtf"  ? ReportFormat::Rtf
                          : f == "xlsx" ? ReportFormat::Xlsx
                          : f == "docx" ? ReportFormat::Docx
                          : f == "ods"  ? ReportFormat::Ods
                          : f == "odt"  ? ReportFormat::Odt
                                        : ReportFormat::Html;
        save_report(t, rf, out_path);
    });
}

}  // extern "C"
