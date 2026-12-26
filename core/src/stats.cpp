// TotalTeca 2026 – estadísticas detalladas del catálogo.
#include "totalteca/stats.hpp"
#include "totalteca/idioma.hpp"

#include <sqlite3.h>

#include <algorithm>
#include <cctype>
#include <climits>
#include <cstdint>
#include <cstdio>
#include <ctime>
#include <map>
#include <set>
#include <stdexcept>
#include <unordered_map>

namespace totalteca {

namespace {

struct Q {
    sqlite3* db;
    sqlite3_stmt* st = nullptr;
    Q(sqlite3* d, const std::string& sql) : Q(d, sql.c_str()) {}
    Q(sqlite3* d, const char* sql) : db(d) {
        if (sqlite3_prepare_v2(db, sql, -1, &st, nullptr) != SQLITE_OK)
            throw std::runtime_error(std::string(tr("Error de la base de datos: ")) + sqlite3_errmsg(db));
    }
    ~Q() { sqlite3_finalize(st); }
    bool row() {
        int r = sqlite3_step(st);
        if (r == SQLITE_ROW) return true;
        if (r != SQLITE_DONE) throw std::runtime_error(std::string(tr("Error de la base de datos: ")) + sqlite3_errmsg(db));
        return false;
    }
    int64_t i(int n) { return sqlite3_column_int64(st, n); }
    std::string t(int n) {
        auto* p = sqlite3_column_text(st, n);
        return p ? reinterpret_cast<const char*>(p) : "";
    }
};

// Más de 9 GB en un disco óptico: Blu-ray (los DVD de doble capa llegan a 8,5 GB).
constexpr int64_t kDvdLimit = 9000000000LL;

std::string lower(std::string s) {
    for (auto& c : s) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
    return s;
}

std::string js(const std::string& s) {
    std::string o = "\"";
    for (unsigned char c : s) {
        if (c == '"') o += "\\\"";
        else if (c == '\\') o += "\\\\";
        else if (c < 0x20) {
            char b[8];
            std::snprintf(b, sizeof b, "\\u%04x", c);
            o += b;
        } else o += static_cast<char>(c);
    }
    return o + "\"";
}

std::string bucket_json(const StatsBucket& b) {
    std::string o = "{\"key\":" + js(b.key) + ",\"id\":" + std::to_string(b.id) +
                    ",\"bluray\":" + (b.bluray ? "true" : "false") + ",\"units\":" + std::to_string(b.units) +
                    ",\"files\":" + std::to_string(b.files) + ",\"bytes\":" + std::to_string(b.bytes) +
                    ",\"capacity\":" + std::to_string(b.capacity) + "}";
    return o;
}

std::string list_json(const std::vector<StatsBucket>& v) {
    std::string o = "[";
    for (size_t k = 0; k < v.size(); ++k) o += (k ? "," : "") + bucket_json(v[k]);
    return o + "]";
}

std::string media_label(int t, bool bluray) {
    if (bluray) return "Blu-ray";
    switch (t) {
        case 1: return "CD";
        case 2: return "DVD";
        case 3: return tr("Extraíble");
        case 4: return tr("Disco duro");
        case 5: return tr("Audio CD");
        case 6: return tr("CD mixto");
        case 8: return tr("Juego");
        case 9: return tr("Libro o revista");
        case 10: return tr("Película");
        default: return tr("Sin indicar");
    }
}

// Año (UTC) de un instante en segundos desde 1970, como strftime('%Y',x,'unixepoch') (H. Hinnant, civil_from_days).
int64_t anio_utc(int64_t t) {
    int64_t z = (t >= 0 ? t : t - 86399) / 86400 + 719468;
    const int64_t era = (z >= 0 ? z : z - 146096) / 146097;
    const int64_t doe = z - era * 146097;
    const int64_t yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
    const int64_t doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    const int64_t mp = (5 * doy + 2) / 153;
    const int64_t m = mp < 10 ? mp + 3 : mp - 9;
    return yoe + era * 400 + (m <= 2 ? 1 : 0);
}

bool by_bytes(const StatsBucket& a, const StatsBucket& b) {
    if (a.bytes != b.bytes) return a.bytes > b.bytes;
    if (a.files != b.files) return a.files > b.files;
    return a.key < b.key;
}

}  // namespace

const char* stats_category_key(StatsCategory c) {
    switch (c) {
        case StatsCategory::Video: return "video";
        case StatsCategory::Audio: return "audio";
        case StatsCategory::Image: return "image";
        case StatsCategory::Document: return "document";
        case StatsCategory::Archive: return "archive";
        case StatsCategory::Program: return "program";
        default: return "other";
    }
}

const char* stats_category_label(StatsCategory c) {
    switch (c) {
        case StatsCategory::Video: return tr("Vídeo");
        case StatsCategory::Audio: return tr("Audio");
        case StatsCategory::Image: return tr("Imágenes");
        case StatsCategory::Document: return tr("Documentos");
        case StatsCategory::Archive: return tr("Comprimidos");
        case StatsCategory::Program: return tr("Programas");
        default: return tr("Otros");
    }
}

StatsCategory stats_category_of(const std::string& ext) {
    switch (category_of(lower(ext))) {
        case FileCategory::Video: return StatsCategory::Video;
        case FileCategory::Music: return StatsCategory::Audio;
        case FileCategory::Image: return StatsCategory::Image;
        case FileCategory::Document:
        case FileCategory::Text:
        case FileCategory::Source: return StatsCategory::Document;
        case FileCategory::Archive: return StatsCategory::Archive;
        case FileCategory::Executable: return StatsCategory::Program;
        default: return StatsCategory::Other;
    }
}

DetailedStats detailed_stats(Catalog& cat, const NameFilter& filtro) {
    // Con filtro de archivos (*.mp3…), solo cuentan los archivos que lo cumplen; las unidades sin
    // ninguno no salen en soportes, grupos ni unidades más grandes.
    const std::string f = filtro.sql();
    const bool filtrado = !filtro.empty();
    DetailedStats s;
    s.filter = filtro.describe();
    sqlite3* db = cat.handle();
    {
        Q q(db, "SELECT COUNT(*) FROM groups");
        if (q.row()) s.groups = q.i(0);
    }

    // 1) Unidades.
    struct PerUnit {
        StatsBucket b;
        int media = 0;
    };
    std::vector<PerUnit> units;
    std::unordered_map<int64_t, size_t> unit_index;
    {
        Q q(db, "SELECT id,name,media_type,capacity FROM units");
        while (q.row()) {
            PerUnit p;
            p.b.id = q.i(0);
            p.b.key = q.t(1);
            p.media = static_cast<int>(q.i(2));
            p.b.capacity = q.i(3);
            p.b.units = 1;
            unit_index[p.b.id] = units.size();
            units.push_back(p);
        }
        s.units = static_cast<int64_t>(units.size());
    }

    // 2) Una sola pasada por la tabla de archivos: por unidad, por extensión y por año. Antes eran tres
    // consultas con GROUP BY, que ordenaban los 2,6 M de archivos cada una (65 s en una tableta de 2014).
    std::unordered_map<std::string, StatsBucket> por_ext;
    std::unordered_map<int64_t, StatsBucket> por_anio;
    {
        Q q(db, "SELECT unit_id,is_dir,size,ext,mtime FROM entries WHERE 1" + f);
        int64_t ultima = INT64_MIN;
        PerUnit* u = nullptr;
        std::string ext;
        StatsBucket* b_ext = nullptr;
        std::string ext_ant = "\x01";  // ninguna extensión es así
        int64_t anio_ant = INT64_MIN, mtime_ant = INT64_MIN;
        StatsBucket* b_anio = nullptr;
        while (q.row()) {
            const int64_t uid = q.i(0);
            if (uid != ultima) {
                ultima = uid;
                auto it = unit_index.find(uid);
                u = it == unit_index.end() ? nullptr : &units[it->second];
            }
            if (!u) continue;  // de una unidad que ya no está (como antes, con el JOIN con units)
            if (q.i(1)) {
                s.folders += 1;
                continue;
            }
            const int64_t size = q.i(2);
            s.files += 1;
            s.bytes += size;
            u->b.files += 1;
            u->b.bytes += size;
            const auto* pe = reinterpret_cast<const char*>(sqlite3_column_text(q.st, 3));
            const int ne = sqlite3_column_bytes(q.st, 3);
            ext.assign(pe ? pe : "", pe ? static_cast<size_t>(ne) : 0);
            if (!b_ext || ext != ext_ant) {
                ext_ant = ext;
                b_ext = &por_ext[ext];
            }
            b_ext->files += 1;
            b_ext->bytes += size;
            const int64_t mt = q.i(4);
            if (mt != mtime_ant || !b_anio) {
                mtime_ant = mt;
                const int64_t y = mt > 0 ? anio_utc(mt) : 0;
                if (y != anio_ant || !b_anio) {
                    anio_ant = y;
                    b_anio = &por_anio[y];
                }
            }
            b_anio->files += 1;
            b_anio->bytes += size;
        }
    }

    // Por extensión (las mayúsculas cuentan como la misma) y de ahí, por categoría.
    s.categories.resize(kStatsCategories);
    for (int k = 0; k < kStatsCategories; ++k) {
        s.categories[k].key = stats_category_key(static_cast<StatsCategory>(k));
        s.categories[k].id = k;
    }
    std::map<std::string, StatsBucket> exts;
    for (auto& [e0, b0] : por_ext) {
        const std::string e = lower(e0);
        auto& b = exts[e];
        b.key = e;
        b.files += b0.files;
        b.bytes += b0.bytes;
    }
    for (auto& [e, b] : exts) {
        auto& c = s.categories[static_cast<int>(stats_category_of(e))];
        c.files += b.files;
        c.bytes += b.bytes;
    }
    {
        std::vector<StatsBucket> all;
        for (auto& [e, b] : exts) all.push_back(b);
        std::set<std::string> chosen;
        std::sort(all.begin(), all.end(), by_bytes);
        for (size_t k = 0; k < all.size() && k < 15; ++k) chosen.insert(all[k].key);
        std::sort(all.begin(), all.end(), [](const StatsBucket& a, const StatsBucket& b) {
            if (a.files != b.files) return a.files > b.files;
            return by_bytes(a, b);
        });
        for (size_t k = 0; k < all.size() && k < 15; ++k) chosen.insert(all[k].key);
        for (auto& k : chosen) s.extensions.push_back(exts[k]);
        std::sort(s.extensions.begin(), s.extensions.end(), by_bytes);
    }

    // 3) Por soporte.
    {
        std::map<std::pair<int, bool>, StatsBucket> m;
        for (auto& u : units) {
            if (filtrado && u.b.files == 0) continue;
            const bool br = (u.media == 1 || u.media == 2) && u.b.capacity > kDvdLimit;
            auto& b = m[{u.media, br}];
            b.id = u.media;
            b.bluray = br;
            b.key = media_label(u.media, br);
            b.units += 1;
            b.files += u.b.files;
            b.bytes += u.b.bytes;
        }
        for (auto& [k, b] : m) s.media.push_back(b);
        std::sort(s.media.begin(), s.media.end(), by_bytes);
    }

    // 4) Por grupo de primer nivel (cada unidad cuenta una vez en cada grupo en que esté).
    {
        std::vector<std::pair<int64_t, std::string>> top;
        {
            Q q(db, "SELECT id,name FROM groups WHERE parent_id IS NULL ORDER BY name COLLATE TTNATURAL");
            while (q.row()) top.push_back({q.i(0), q.t(1)});
        }
        for (auto& [gid, name] : top) {
            StatsBucket b;
            b.id = gid;
            b.key = name;
            for (auto uid : cat.units_in_group(gid)) {
                auto it = unit_index.find(uid);
                if (it == unit_index.end() || (filtrado && units[it->second].b.files == 0)) continue;
                b.units += 1;
                b.files += units[it->second].b.files;
                b.bytes += units[it->second].b.bytes;
            }
            s.groups_top.push_back(b);
        }
        StatsBucket sin;
        sin.key = tr("Sin grupo");
        Q q(db, "SELECT id FROM units WHERE id NOT IN (SELECT unit_id FROM unit_groups)");
        while (q.row()) {
            auto it = unit_index.find(q.i(0));
            if (it == unit_index.end() || (filtrado && units[it->second].b.files == 0)) continue;
            sin.units += 1;
            sin.files += units[it->second].b.files;
            sin.bytes += units[it->second].b.bytes;
        }
        if (sin.units) s.groups_top.push_back(sin);
        std::sort(s.groups_top.begin(), s.groups_top.end(), by_bytes);
    }

    // 5) Por año de modificación ("0" = sin fecha), ya contado en la pasada de arriba.
    {
        std::map<int64_t, StatsBucket> orden(por_anio.begin(), por_anio.end());
        for (auto& [y, b0] : orden) {
            StatsBucket b = b0;
            b.id = y;
            b.key = std::to_string(y);
            s.years.push_back(b);
        }
    }

    // 6) Las 10 unidades con más bytes.
    {
        for (auto& u : units) {
            if (filtrado && u.b.files == 0) continue;
            StatsBucket b = u.b;
            b.bluray = (u.media == 1 || u.media == 2) && u.b.capacity > kDvdLimit;
            b.units = u.media;  // aquí «units» no tiene sentido: se guarda el soporte
            s.largest_units.push_back(b);
        }
        std::sort(s.largest_units.begin(), s.largest_units.end(), by_bytes);
        if (s.largest_units.size() > 10) s.largest_units.resize(10);
    }
    return s;
}

std::string detailed_stats_json(const DetailedStats& s) {
    std::string units = "[";
    for (size_t k = 0; k < s.largest_units.size(); ++k) {
        auto& b = s.largest_units[k];
        units += std::string(k ? "," : "") + "{\"id\":" + std::to_string(b.id) + ",\"name\":" + js(b.key) +
                 ",\"media_type\":" + std::to_string(b.units) + ",\"bluray\":" + (b.bluray ? "true" : "false") +
                 ",\"files\":" + std::to_string(b.files) + ",\"bytes\":" + std::to_string(b.bytes) +
                 ",\"capacity\":" + std::to_string(b.capacity) + "}";
    }
    units += "]";
    return "{\"groups\":" + std::to_string(s.groups) + ",\"units\":" + std::to_string(s.units) +
           ",\"folders\":" + std::to_string(s.folders) + ",\"files\":" + std::to_string(s.files) +
           ",\"bytes\":" + std::to_string(s.bytes) + ",\"categories\":" + list_json(s.categories) +
           ",\"extensions\":" + list_json(s.extensions) + ",\"media\":" + list_json(s.media) +
           ",\"by_group\":" + list_json(s.groups_top) + ",\"years\":" + list_json(s.years) +
           ",\"largest_units\":" + units + "}";
}

ReportTable report_stats(const DetailedStats& s, const TextOptions& txt, const StatsReportOptions& opt) {
    ReportTable t;
    t.title = tr("Estadísticas del catálogo");
    t.subtitle = trf("Generado el {0} por TotalTeca 2026", {format_date(std::time(nullptr), txt.date_format)});
    if (!s.filter.empty()) t.subtitle += tr(" · Solo: ") + s.filter;
    t.headers = {tr("Apartado"), tr("Unidades"), tr("Archivos"), tr("Tamaño"), tr("% del tamaño"), tr("% de archivos")};
    t.right_align = {false, true, true, true, true, true};
    t.bar_header = opt.by_files ? tr("Gráfico (archivos)") : tr("Gráfico (tamaño)");
    auto num = [&](int64_t n) { return group_thousands(n, txt.numbers); };
    auto size = [&](int64_t b) { return human_size(b, txt.size_base, txt.numbers); };
    auto pct = [&](int64_t part, int64_t total) {
        const char* signo = in_english() ? "%" : " %";
        if (total <= 0) return std::string("0") + txt.numbers.decimal_sep + "0" + signo;
        char b[32];
        std::snprintf(b, sizeof b, "%.1f%s", 100.0 * static_cast<double>(part) / static_cast<double>(total), signo);
        std::string o = b;
        for (auto& c : o)
            if (c == '.') c = txt.numbers.decimal_sep;
        return o;
    };
    bool by_files = opt.by_files;
    auto value = [&](const StatsBucket& b) { return by_files ? b.files : b.bytes; };
    auto sorted = [&](std::vector<StatsBucket> v) {
        std::stable_sort(v.begin(), v.end(), [&](const StatsBucket& a, const StatsBucket& z) { return value(a) > value(z); });
        return v;
    };
    auto plain = [&](std::vector<std::string> r) {
        t.rows.push_back(std::move(r));
        t.row_levels.push_back(1);
        t.row_bold.push_back(false);
        t.row_bar.push_back(-1);
    };
    // Cada apartado: título en negrita y sus filas, con la barra en proporción a la mayor del apartado.
    auto image = [&](unsigned bit) {
        auto it = opt.images.find(bit);
        if (it == opt.images.end() || it->second.png.empty()) return;
        auto im = it->second;
        im.row = t.rows.size() - 1;  // debajo del título del apartado
        t.images.push_back(std::move(im));
    };
    unsigned current = 0;  // apartado que se está escribiendo (para su gráfico)
    auto section = [&](const std::string& name, const std::vector<std::pair<std::string, const StatsBucket*>>& rows,
                       bool with_units) {
        t.rows.push_back({name, "", "", "", "", ""});
        t.row_levels.push_back(0);
        t.row_bold.push_back(true);
        t.row_bar.push_back(-1);
        image(current);
        int64_t max = 0;
        for (auto& [k, b] : rows) max = std::max(max, value(*b));
        for (auto& [k, b] : rows) {
            t.rows.push_back({k, with_units ? num(b->units) : "", num(b->files), size(b->bytes), pct(b->bytes, s.bytes),
                              pct(b->files, s.files)});
            t.row_levels.push_back(1);
            t.row_bold.push_back(false);
            t.row_bar.push_back(max > 0 ? static_cast<double>(value(*b)) / static_cast<double>(max) : 0.0);
        }
    };

    if (opt.sections & kSecTotals) {
        t.rows.push_back({tr("Totales"), "", "", "", "", ""});
        t.row_levels.push_back(0);
        t.row_bold.push_back(true);
        t.row_bar.push_back(-1);
        image(kSecTotals);
        plain({tr("Grupos: ") + num(s.groups) + tr(" · Carpetas: ") + num(s.folders), num(s.units), num(s.files), size(s.bytes),
               "", ""});
    }
    if (opt.sections & kSecCategories) {
        current = kSecCategories;
        std::vector<std::pair<std::string, const StatsBucket*>> r;
        for (int k = 0; k < kStatsCategories && k < static_cast<int>(s.categories.size()); ++k)
            r.push_back({stats_category_label(static_cast<StatsCategory>(k)), &s.categories[k]});
        section(tr("Por tipo de archivo"), r, false);
    }
    if (opt.sections & kSecExtensions) {
        current = kSecExtensions;
        auto ext = sorted(s.extensions);
        if (ext.size() > 15) ext.resize(15);
        std::vector<std::pair<std::string, const StatsBucket*>> r;
        for (auto& b : ext) r.push_back({b.key.empty() ? tr("(sin extensión)") : "." + b.key, &b});
        section(opt.by_files ? tr("Extensiones con más archivos") : tr("Extensiones con más tamaño"), r, false);
    }
    if (opt.sections & kSecMedia) {
        current = kSecMedia;
        auto v = sorted(s.media);
        std::vector<std::pair<std::string, const StatsBucket*>> r;
        for (auto& b : v) r.push_back({b.key, &b});
        section(tr("Por soporte"), r, true);
    }
    if (opt.sections & kSecGroups) {
        current = kSecGroups;
        auto v = sorted(s.groups_top);
        std::vector<std::pair<std::string, const StatsBucket*>> r;
        for (auto& b : v) r.push_back({b.key, &b});
        section(tr("Por grupo"), r, true);
    }
    if (opt.sections & kSecYears) {
        current = kSecYears;
        std::vector<std::pair<std::string, const StatsBucket*>> r;
        for (auto& b : s.years) r.push_back({b.id == 0 ? tr("Sin fecha") : b.key, &b});
        section(tr("Por año de modificación"), r, false);
    }
    if (opt.sections & kSecLargest) {
        current = kSecLargest;
        // Siempre por tamaño (son las que más ocupan); la barra también.
        std::vector<std::pair<std::string, const StatsBucket*>> r;
        for (auto& b : s.largest_units)
            r.push_back({b.key + " (" + media_label(static_cast<int>(b.units), b.bluray) + ")", &b});
        by_files = false;
        section(tr("Unidades más grandes"), r, false);
    }

    t.notes.push_back(tr("Tamaños en unidades decimales (1 KB = 1000 bytes)."));
    return t;
}

}  // namespace totalteca
