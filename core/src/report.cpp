// TotalTeca 2026 – informes.
#include "totalteca/ruta.hpp"
#include "totalteca/report.hpp"

#include "totalteca/idioma.hpp"
#include "totalteca/zipwriter.hpp"
#include "totalteca/text.hpp"

#include <sqlite3.h>

#include <algorithm>
#include <cctype>
#include <cmath>
#include <cstdio>
#include <ctime>
#include <functional>
#include <fstream>
#include <map>
#include <set>
#include <stdexcept>
#include <unordered_map>

namespace totalteca {

namespace {

// --- UTF-8 ------------------------------------------------------------------

std::u32string decode(const std::string& s) {
    std::u32string out;
    for (size_t i = 0; i < s.size();) {
        unsigned char c = s[i];
        char32_t cp;
        int n;
        if (c < 0x80) { cp = c; n = 1; }
        else if ((c >> 5) == 6 && i + 1 < s.size()) { cp = ((c & 0x1F) << 6) | (s[i + 1] & 0x3F); n = 2; }
        else if ((c >> 4) == 14 && i + 2 < s.size()) { cp = ((c & 0x0F) << 12) | ((s[i + 1] & 0x3F) << 6) | (s[i + 2] & 0x3F); n = 3; }
        else if ((c >> 3) == 30 && i + 3 < s.size()) { cp = ((c & 0x07) << 18) | ((s[i + 1] & 0x3F) << 12) | ((s[i + 2] & 0x3F) << 6) | (s[i + 3] & 0x3F); n = 4; }
        else { cp = 0xFFFD; n = 1; }
        out += cp;
        i += n;
    }
    return out;
}

std::string encode(const std::u32string& s) {
    std::string out;
    for (char32_t cp : s) {
        if (cp < 0x80) out += static_cast<char>(cp);
        else if (cp < 0x800) { out += static_cast<char>(0xC0 | (cp >> 6)); out += static_cast<char>(0x80 | (cp & 0x3F)); }
        else if (cp < 0x10000) { out += static_cast<char>(0xE0 | (cp >> 12)); out += static_cast<char>(0x80 | ((cp >> 6) & 0x3F)); out += static_cast<char>(0x80 | (cp & 0x3F)); }
        else { out += static_cast<char>(0xF0 | (cp >> 18)); out += static_cast<char>(0x80 | ((cp >> 12) & 0x3F)); out += static_cast<char>(0x80 | ((cp >> 6) & 0x3F)); out += static_cast<char>(0x80 | (cp & 0x3F)); }
    }
    return out;
}

// Mayúsculas/minúsculas para ASCII y Latin-1 (cubre castellano, catalán, francés, portugués, alemán...).
char32_t lower(char32_t c) {
    if (c >= 'A' && c <= 'Z') return c + 32;
    if (c >= 0xC0 && c <= 0xDE && c != 0xD7) return c + 32;
    return c;
}
char32_t upper(char32_t c) {
    if (c >= 'a' && c <= 'z') return c - 32;
    if (c >= 0xE0 && c <= 0xFE && c != 0xF7) return c - 32;
    return c;
}
bool is_letter(char32_t c) {
    return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= 0xC0 && c <= 0x24F && c != 0xD7 && c != 0xF7);
}

size_t display_width(const std::string& s) { return decode(s).size(); }

std::string pad(const std::string& s, size_t width, bool right) {
    size_t w = display_width(s);
    if (w >= width) return s;
    std::string fill(width - w, ' ');
    return right ? fill + s : s + fill;
}

std::string html_escape(const std::string& s) {
    std::string out;
    for (char c : s) {
        switch (c) {
            case '&': out += "&amp;"; break;
            case '<': out += "&lt;"; break;
            case '>': out += "&gt;"; break;
            case '"': out += "&quot;"; break;
            default: out += c;
        }
    }
    return out;
}

std::string csv_field(const std::string& s) {
    if (s.find_first_of(";\"\n\r") == std::string::npos) return s;
    std::string out = "\"";
    for (char c : s) out += (c == '"') ? std::string("\"\"") : std::string(1, c);
    return out + "\"";
}

std::string rtf_escape(const std::string& s) {
    std::string out;
    for (char32_t cp : decode(s)) {
        if (cp == '\\' || cp == '{' || cp == '}') { out += '\\'; out += static_cast<char>(cp); }
        else if (cp < 0x80) out += static_cast<char>(cp);
        else if (cp < 0x10000) {
            // \uN con valor con signo de 16 bits, seguido de un carácter alternativo.
            out += "\\u" + std::to_string(static_cast<int16_t>(cp)) + "?";
        } else out += "?";
    }
    return out;
}

std::string today_label(const TextOptions& txt) { return format_date(std::time(nullptr), txt.date_format); }

std::string pct(int64_t part, int64_t whole, const NumberFormat& nf) {
    if (whole <= 0) return "";
    char buf[16];
    std::snprintf(buf, sizeof buf, "%.1f", 100.0 * static_cast<double>(part) / static_cast<double>(whole));
    std::string s = buf;
    for (auto& c : s)
        if (c == '.') c = nf.decimal_sep;
    return s + (in_english() ? "%" : " %");
}

std::string size_note(const TextOptions& txt) {
    return txt.size_base == SizeBase::Decimal
               ? tr("Tamaños en unidades decimales, como las indica el fabricante (1 GB = 1.000.000.000 bytes).")
               : tr("Tamaños en unidades binarias, como las muestra Windows (1 GB = 1.073.741.824 bytes).");
}

std::string txtf(const std::string& s, const TextOptions& t) {
    return apply_case(strip_marks(s, t.accents, t.enye), t.case_mode);
}

}  // namespace

// --- Transformaciones de texto ----------------------------------------------

std::string apply_case(const std::string& utf8, CaseMode mode) {
    if (mode == CaseMode::Original) return utf8;
    auto s = decode(utf8);
    bool start = true;
    bool sentence_start = true;
    for (auto& c : s) {
        switch (mode) {
            case CaseMode::Upper: c = upper(c); break;
            case CaseMode::Title:
                c = start ? upper(c) : lower(c);
                break;
            case CaseMode::Sentence:
                c = sentence_start && is_letter(c) ? upper(c) : lower(c);
                if (is_letter(c)) sentence_start = false;
                break;
            default: break;
        }
        start = !is_letter(c) && !(c >= '0' && c <= '9') && c != '\'';
    }
    return encode(s);
}

std::string strip_marks(const std::string& utf8, AccentMode mode, EnyeAs enye) {
    if (mode == AccentMode::Original) return utf8;
    static const std::map<char32_t, const char*> kBase = {
        {0xC0, "A"}, {0xC1, "A"}, {0xC2, "A"}, {0xC3, "A"}, {0xC4, "A"}, {0xC5, "A"}, {0xC7, "C"},
        {0xC8, "E"}, {0xC9, "E"}, {0xCA, "E"}, {0xCB, "E"}, {0xCC, "I"}, {0xCD, "I"}, {0xCE, "I"},
        {0xCF, "I"}, {0xD2, "O"}, {0xD3, "O"}, {0xD4, "O"}, {0xD5, "O"}, {0xD6, "O"}, {0xD9, "U"},
        {0xDA, "U"}, {0xDB, "U"}, {0xDC, "U"}, {0xDD, "Y"}, {0xE0, "a"}, {0xE1, "a"}, {0xE2, "a"},
        {0xE3, "a"}, {0xE4, "a"}, {0xE5, "a"}, {0xE7, "c"}, {0xE8, "e"}, {0xE9, "e"}, {0xEA, "e"},
        {0xEB, "e"}, {0xEC, "i"}, {0xED, "i"}, {0xEE, "i"}, {0xEF, "i"}, {0xF2, "o"}, {0xF3, "o"},
        {0xF4, "o"}, {0xF5, "o"}, {0xF6, "o"}, {0xF9, "u"}, {0xFA, "u"}, {0xFB, "u"}, {0xFC, "u"},
        {0xFD, "y"}, {0xFF, "y"}};
    std::string out;
    for (char32_t c : decode(utf8)) {
        if (c == 0xF1 || c == 0xD1) {  // ñ Ñ
            if (mode == AccentMode::NoAccents) out += encode(std::u32string(1, c));
            else if (enye == EnyeAs::NY) out += (c == 0xD1 ? "NY" : "ny");
            else out += (c == 0xD1 ? "N" : "n");
            continue;
        }
        if (c == 0xC7 || c == 0xE7) {  // Ç ç: solo se quita en «sin ningún signo»
            if (mode == AccentMode::NoAccents) { out += encode(std::u32string(1, c)); continue; }
        }
        auto it = kBase.find(c);
        if (it != kBase.end()) out += it->second;
        else out += encode(std::u32string(1, c));
    }
    return out;
}

std::string format_date(int64_t unix_secs, const std::string& pattern) {
    if (unix_secs == 0) return "";
    std::time_t t = static_cast<std::time_t>(unix_secs);
    std::tm tm{};
#ifdef _WIN32
    gmtime_s(&tm, &t);
#else
    gmtime_r(&t, &tm);
#endif
    char y4[16], y2[16], mm[16], dd[16];
    std::snprintf(y4, sizeof y4, "%04d", tm.tm_year + 1900);
    std::snprintf(y2, sizeof y2, "%02d", (tm.tm_year + 1900) % 100);
    std::snprintf(mm, sizeof mm, "%02d", tm.tm_mon + 1);
    std::snprintf(dd, sizeof dd, "%02d", tm.tm_mday);
    std::string out;
    for (size_t i = 0; i < pattern.size();) {
        if (pattern.compare(i, 4, "aaaa") == 0) { out += y4; i += 4; }
        else if (pattern.compare(i, 2, "aa") == 0) { out += y2; i += 2; }
        else if (pattern.compare(i, 2, "mm") == 0) { out += mm; i += 2; }
        else if (pattern.compare(i, 2, "dd") == 0) { out += dd; i += 2; }
        else out += pattern[i++];
    }
    return out;
}

FileCategory category_of(const std::string& ext, bool is_dir) {
    if (is_dir) return FileCategory::Folder;
    static const std::unordered_map<std::string, FileCategory> kMap = [] {
        std::unordered_map<std::string, FileCategory> m;
        for (auto e : {"mp3", "flac", "wav", "aiff", "aif", "ogg", "opus", "m4a", "aac", "wma", "ape", "wv", "alac",
                       "dsf", "dff", "mpc", "shn", "vqf", "mid", "midi", "cue", "m3u", "m3u8"})
            m[e] = FileCategory::Music;
        for (auto e : {"jpg", "jpeg", "png", "gif", "bmp", "tif", "tiff", "webp", "heic", "raw", "cr2", "nef", "dng",
                       "svg", "ico", "psd"})
            m[e] = FileCategory::Image;
        for (auto e : {"mp4", "mkv", "avi", "mov", "wmv", "mpg", "mpeg", "m2ts", "ts", "vob", "webm", "flv", "3gp",
                       "m4v", "ifo", "srt", "sub", "ass"})
            m[e] = FileCategory::Video;
        for (auto e : {"zip", "rar", "7z", "tar", "gz", "bz2", "xz", "iso", "img", "bin", "chd", "rvz", "cab"})
            m[e] = FileCategory::Archive;
        for (auto e : {"pdf", "doc", "docx", "odt", "rtf", "xls", "xlsx", "ods", "ppt", "pptx", "odp", "epub", "mobi",
                       "azw3", "cbr", "cbz"})
            m[e] = FileCategory::Document;
        for (auto e : {"txt", "nfo", "log", "md", "csv", "ini", "xml", "json", "htm", "html", "diz", "lng"})
            m[e] = FileCategory::Text;
        for (auto e : {"c", "cpp", "h", "hpp", "cs", "java", "py", "js", "ts", "pas", "bas", "dart", "go", "rs", "php",
                       "rb", "sh", "bat", "ps1", "sql"})
            m[e] = FileCategory::Source;
        for (auto e : {"exe", "msi", "com", "dll", "apk", "appx", "msix", "jar"})
            m[e] = FileCategory::Executable;
        return m;
    }();
    auto it = kMap.find(ext);
    return it == kMap.end() ? FileCategory::Other : it->second;
}

std::string type_label(const std::string& ext, bool is_dir) {
    if (is_dir) return tr("Carpeta");
    std::string up;
    for (char c : ext) up += static_cast<char>(c >= 'a' && c <= 'z' ? c - 32 : c);
    switch (category_of(ext)) {
        case FileCategory::Music: return tr("Audio ") + up;
        case FileCategory::Image: return tr("Imagen ") + up;
        case FileCategory::Video: return tr("Vídeo ") + up;
        case FileCategory::Archive: return tr("Comprimido ") + up;
        case FileCategory::Document: return tr("Documento ") + up;
        case FileCategory::Text: return tr("Texto ") + up;
        case FileCategory::Source: return tr("Código ") + up;
        case FileCategory::Executable: return tr("Aplicación ") + up;
        default: return up.empty() ? tr("Archivo") : tr("Archivo ") + up;
    }
}

// --- Informes ---------------------------------------------------------------

namespace {
// Valoración en estrellas («★★★☆☆»; vacío = sin valorar) y nombres de las etiquetas propias.
std::string stars_label(int rating) {
    if (rating <= 0) return "";
    std::string s;
    for (int i = 0; i < 5; ++i) s += i < rating ? "\xE2\x98\x85" : "\xE2\x98\x86";  // ★ y ☆
    return s;
}

std::string tags_label(const std::vector<int64_t>& ids, const std::map<int64_t, std::string>& names) {
    std::string s;
    for (int64_t id : ids) {
        auto it = names.find(id);
        if (it != names.end()) s += (s.empty() ? "" : ", ") + it->second;
    }
    return s;
}

std::map<int64_t, std::string> tag_names(Catalog& cat) {
    std::map<int64_t, std::string> out;
    for (auto& t : cat.tags()) out[t.id] = t.name;
    return out;
}

// Añade las columnas «Valoración» y «Etiquetas» solo si alguna fila las usa.
void add_marks_columns(ReportTable& t, const std::vector<std::string>& stars, const std::vector<std::string>& tags,
                       const TextOptions& txt) {
    bool any_stars = false, any_tags = false;
    for (auto& v : stars) any_stars = any_stars || !v.empty();
    for (auto& v : tags) any_tags = any_tags || !v.empty();
    if (!any_stars && !any_tags) return;
    for (int k = 0; k < 2; ++k) {
        if ((k == 0 && !any_stars) || (k == 1 && !any_tags)) continue;
        const auto& col = k == 0 ? stars : tags;
        t.headers.push_back(k == 0 ? tr("Valoración") : tr("Etiquetas"));
        t.right_align.push_back(false);
        for (size_t i = 0; i < t.rows.size() && i < col.size(); ++i) t.rows[i].push_back(txtf(col[i], txt));
        if (!t.totals.empty()) t.totals.push_back("");
    }
}
}  // namespace

ReportTable report_units(Catalog& cat, const UnitsReportOptions& opt, const TextOptions& txt) {
    ReportTable t;
    t.title = tr("Informe por unidades");
    t.subtitle = trf("Generado el {0} por TotalTeca 2026", {today_label(txt)});
    t.headers = {tr("Grupo"), tr("Unidad"), tr("Código"), tr("Ubicación"), tr("Sistema"), tr("Capacidad"), tr("Usado"), tr("Libre"), tr("% usado"),
                 tr("Carpetas"), tr("Archivos"), tr("Catalogada")};
    t.right_align = {false, false, false, false, false, true, true, true, true, true, true, false};

    std::map<int64_t, std::string> group_name;
    for (auto& g : cat.groups()) group_name[g.id] = g.name;
    std::set<int64_t> allowed;
    if (opt.group_id)
        for (auto id : cat.units_in_group(*opt.group_id)) allowed.insert(id);

    // Grupo principal y recuentos por unidad.
    std::map<int64_t, std::string> unit_group;
    for (auto& [gid, name] : group_name)
        for (auto uid : cat.units_in_group(gid))
            if (!unit_group.count(uid)) unit_group[uid] = name;

    auto counts = cat.unit_counts();
    const auto names = tag_names(cat);
    std::vector<std::string> col_stars, col_tags;
    int64_t tc = 0, tu = 0, tf = 0, tfo = 0, tfi = 0;
    int n = 0;
    std::string last_group = "\x01";
    // Ordenadas por grupo (los grupos por nombre y «Sin grupo» al final): el nombre del grupo solo se pone en su
    // primera fila y, antes, al ir por nombre de unidad, una fila en blanco parecía del grupo de la anterior.
    auto unidades = cat.units();
    std::stable_sort(unidades.begin(), unidades.end(), [&](const Unit& a, const Unit& b) {
        const bool ga = unit_group.count(a.id), gb = unit_group.count(b.id);
        if (ga != gb) return ga;
        return ga && natural_less(unit_group[a.id], unit_group[b.id]);
    });
    for (auto& u : unidades) {
        if (opt.group_id && !allowed.count(u.id)) continue;
        if (!opt.only_units.empty() && !opt.only_units.count(u.id)) continue;
        int64_t folders = counts.count(u.id) ? counts[u.id].first : 0;
        int64_t files = counts.count(u.id) ? counts[u.id].second : 0;
        std::string g = unit_group.count(u.id) ? unit_group[u.id] : tr("Sin grupo");
        std::string g_cell = (opt.group_name_every_row || g != last_group) ? txtf(g, txt) : "";
        last_group = g;
        int64_t when = 0;
        {
            std::tm tm{};
            if (u.cataloged_at.size() >= 10 &&
                std::sscanf(u.cataloged_at.c_str(), "%d-%d-%d", &tm.tm_year, &tm.tm_mon, &tm.tm_mday) == 3) {
                tm.tm_year -= 1900;
                tm.tm_mon -= 1;
                tm.tm_hour = 12;
#ifdef _WIN32
                when = _mkgmtime(&tm);
#else
                when = timegm(&tm);
#endif
            }
        }
        t.rows.push_back({g_cell, txtf(u.name, txt), u.code, txtf(u.location, txt), u.filesystem,
                          // Sin capacidad conocida (p. ej. un CD de audio): en blanco, no «0 B».
                          u.capacity > 0 ? human_size(u.capacity, txt.size_base, txt.numbers) : "",
                          human_size(u.used, txt.size_base, txt.numbers),
                          u.capacity > 0 ? human_size(u.free_space, txt.size_base, txt.numbers) : "",
                          pct(u.used, u.capacity, txt.numbers),
                          group_thousands(folders, txt.numbers), group_thousands(files, txt.numbers),
                          format_date(when, txt.date_format)});
        col_stars.push_back(stars_label(u.rating));
        col_tags.push_back(tags_label(u.tags, names));
        tc += u.capacity;
        tu += u.used;
        tf += u.free_space;
        tfo += folders;
        tfi += files;
        ++n;
    }
    t.totals = {tr("Total"), std::to_string(n) + (n == 1 ? tr(" unidad") : tr(" unidades")), "", "", "",
                human_size(tc, txt.size_base, txt.numbers), human_size(tu, txt.size_base, txt.numbers),
                human_size(tf, txt.size_base, txt.numbers), pct(tu, tc, txt.numbers),
                group_thousands(tfo, txt.numbers), group_thousands(tfi, txt.numbers), ""};
    add_marks_columns(t, col_stars, col_tags, txt);
    t.notes.push_back(size_note(txt));
    return t;
}

ReportTable report_listing(Catalog& cat, const ListingOptions& opt, const TextOptions& txt) {
    ReportTable t;
    auto u = cat.unit(opt.unit_id);
    if (!u) throw std::runtime_error(tr("La unidad no existe en el catálogo."));
    t.title = tr("Lista de archivos");
    t.subtitle = trf("Generado el {0} por TotalTeca 2026", {today_label(txt)});

    auto entries = cat.unit_entries(opt.unit_id);
    std::unordered_map<int64_t, const Entry*> by_id;
    std::unordered_map<int64_t, std::vector<const Entry*>> children;
    std::vector<const Entry*> roots;
    for (auto& e : entries) {
        by_id[e.id] = &e;
        if (e.parent_id) children[*e.parent_id].push_back(&e);
        else roots.push_back(&e);
    }
    auto sort_level = [](std::vector<const Entry*>& v) {
        std::sort(v.begin(), v.end(), [](const Entry* a, const Entry* b) {
            if (a->is_dir != b->is_dir) return a->is_dir;  // carpetas primero, como CD Bank
            return natural_less(a->name, b->name);
        });
    };
    std::set<int64_t> only(opt.only_ids.begin(), opt.only_ids.end());
    const auto names = tag_names(cat);
    const auto entry_tags = cat.entry_tags_of_unit(opt.unit_id);
    std::vector<std::string> col_stars, col_tags;

    std::string base_label = u->name + ":\\";
    if (opt.folder_id && by_id.count(*opt.folder_id)) base_label = cat.path_of(*opt.folder_id);
    t.subtitle += " · " + base_label +
                  (opt.tree ? tr(" (en árbol, con subcarpetas)") : opt.recursive ? tr(" (con subcarpetas)") : "");

    t.headers.push_back(tr("Nombre"));
    t.right_align.push_back(false);
    if (opt.col_path) { t.headers.push_back(tr("Carpeta")); t.right_align.push_back(false); }
    if (opt.col_size) { t.headers.push_back(tr("Tamaño")); t.right_align.push_back(true); }
    if (opt.col_type) { t.headers.push_back(tr("Tipo")); t.right_align.push_back(false); }
    if (opt.col_date) { t.headers.push_back(tr("Fecha")); t.right_align.push_back(false); }

    const bool recursive = opt.recursive || opt.tree;
    // Con filtro (*.mp3…): solo los archivos que lo cumplen y las carpetas que tienen alguno dentro.
    const bool filtrado = !opt.filter.empty();
    if (filtrado) t.subtitle += tr(" · Solo: ") + opt.filter.describe();
    // Tamaño de cada carpeta con todo su contenido (para el árbol) y cuántos archivos que pasan el filtro tiene.
    std::unordered_map<int64_t, int64_t> dir_size, dir_hits;
    if (opt.tree || filtrado) {
        std::function<std::pair<int64_t, int64_t>(const Entry*)> sum = [&](const Entry* d) {
            int64_t s = 0, n = 0;
            auto it = children.find(d->id);
            if (it != children.end())
                for (const Entry* ch : it->second) {
                    if (ch->is_dir) {
                        auto [cs, cn] = sum(ch);
                        s += cs;
                        n += cn;
                    } else if (!filtrado || opt.filter.matches(ch->name)) {
                        s += ch->size;
                        ++n;
                    }
                }
            dir_size[d->id] = s;
            dir_hits[d->id] = n;
            return std::pair<int64_t, int64_t>{s, n};
        };
        for (auto& e : entries)
            if (e.is_dir && !e.parent_id) sum(&e);
    }

    int64_t total = 0, nfiles = 0, nfolders = 0;
    std::function<void(std::vector<const Entry*>, const std::string&, int)> walk =
        [&](std::vector<const Entry*> level, const std::string& folder, int depth) {
            sort_level(level);
            for (const Entry* e : level) {
                if (filtrado && (e->is_dir ? dir_hits[e->id] == 0 : !opt.filter.matches(e->name))) continue;
                bool include = only.empty() || only.count(e->id);
                if (include) {
                    std::string name = txtf(e->name, txt);
                    if (e->is_dir && opt.folders_uppercase) name = apply_case(name, CaseMode::Upper);
                    std::vector<std::string> row{name};
                    if (opt.col_path) row.push_back(txtf(folder, txt));
                    if (opt.col_size) {
                        if (opt.tree && e->is_dir) row.push_back(human_size(dir_size[e->id], txt.size_base, txt.numbers));
                        else row.push_back(human_size(e->size, txt.size_base, txt.numbers));
                    }
                    if (opt.col_type) row.push_back(type_label(e->ext, e->is_dir));
                    if (opt.col_date) row.push_back(format_date(e->mtime, txt.date_format));
                    t.rows.push_back(std::move(row));
                    col_stars.push_back(stars_label(e->rating));
                    auto et = entry_tags.find(e->id);
                    col_tags.push_back(et == entry_tags.end() ? "" : tags_label(et->second, names));
                    if (opt.tree) t.row_levels.push_back(depth);
                    t.row_bold.push_back(e->is_dir);  // carpetas en negrita (en árbol y en lista)
                    if (e->is_dir) ++nfolders;
                    else { ++nfiles; total += e->size; }
                }
                if (recursive && e->is_dir && children.count(e->id))
                    walk(children[e->id], folder.empty() ? e->name : folder + "\\" + e->name, depth + 1);
            }
        };
    if (opt.folder_id) walk(children[*opt.folder_id], "", 0);
    else walk(roots, "", 0);

    t.totals.assign(t.headers.size(), "");
    t.totals[0] = tr("Total: ") + group_thousands(nfolders, txt.numbers) + (nfolders == 1 ? tr(" carpeta, ") : tr(" carpetas, ")) +
                  group_thousands(nfiles, txt.numbers) + (nfiles == 1 ? tr(" archivo") : tr(" archivos"));
    if (opt.col_size) {
        size_t idx = 1 + (opt.col_path ? 1 : 0);
        t.totals[idx] = human_size(total, txt.size_base, txt.numbers);
    }
    add_marks_columns(t, col_stars, col_tags, txt);
    t.notes.push_back(size_note(txt));
    return t;
}

ReportTable report_selection(const std::vector<SelectionCatalog>& cats, const std::vector<SelectionItem>& items,
                             const SelectionReportOptions& opt, const TextOptions& txt) {
    ReportTable t;
    t.title = tr("Informe de lo seleccionado");
    t.subtitle = trf("Generado el {0} por TotalTeca 2026", {today_label(txt)}) + (opt.tree ? tr(" · en árbol") : tr(" · en lista"));
    // Con filtro (*.mp3…): solo los archivos que lo cumplen; carpetas, unidades y grupos sin ninguno no salen.
    const bool filtrado = !opt.filter.empty();
    if (filtrado) t.subtitle += tr(" · Solo: ") + opt.filter.describe();
    t.headers.push_back(tr("Nombre"));
    t.right_align.push_back(false);
    if (!opt.tree) { t.headers.push_back(tr("Ruta")); t.right_align.push_back(false); }
    t.headers.insert(t.headers.end(), {tr("Tamaño"), tr("Tipo"), tr("Fecha")});
    t.right_align.insert(t.right_align.end(), {true, false, false});
    const size_t col_size = opt.tree ? 1 : 2;

    int64_t nfiles = 0, nfolders = 0, total = 0;

    // Añade una fila; devuelve su posición (para poner luego el tamaño de los contenedores).
    auto add = [&](const std::string& name, const std::string& path, int level, bool bold, int64_t size,
                   const std::string& type, const std::string& date) {
        std::vector<std::string> row{name};
        if (!opt.tree) row.push_back(path);
        row.push_back(size < 0 ? "" : human_size(size, txt.size_base, txt.numbers));
        row.push_back(type);
        row.push_back(date);
        t.rows.push_back(std::move(row));
        if (opt.tree) t.row_levels.push_back(level);
        t.row_bold.push_back(bold);
        return t.rows.size() - 1;
    };
    auto set_size = [&](size_t row, int64_t size) { t.rows[row][col_size] = human_size(size, txt.size_base, txt.numbers); };
    // Con filtro, quita la fila r y lo que va debajo si no se listó ningún archivo desde entonces.
    auto podar = [&](size_t r, int64_t archivos_antes, int64_t carpetas_antes) {
        if (!filtrado || nfiles != archivos_antes) return false;
        t.rows.resize(r);
        if (opt.tree) t.row_levels.resize(r);
        t.row_bold.resize(r);
        nfolders = carpetas_antes;
        return true;
    };

    for (size_t ci = 0; ci < cats.size(); ++ci) {
        Catalog& cat = *cats[ci].cat;
        std::vector<const SelectionItem*> mine;
        for (auto& it : items)
            if (it.catalog == ci) mine.push_back(&it);
        if (mine.empty()) continue;

        // Datos del catálogo que hacen falta.
        auto groups = cat.groups();
        std::map<int64_t, const Group*> group_by_id;
        std::map<int64_t, std::vector<const Group*>> subgroups;
        std::vector<const Group*> top_groups;
        for (auto& g : groups) {
            group_by_id[g.id] = &g;
            if (g.parent_id) subgroups[*g.parent_id].push_back(&g);
            else top_groups.push_back(&g);
        }
        auto by_name = [&](std::vector<const Group*>& v) {
            std::sort(v.begin(), v.end(), [&](const Group* a, const Group* b) { return natural_less(a->name, b->name); });
        };
        by_name(top_groups);
        for (auto& [k, v] : subgroups) by_name(v);
        auto units = cat.units();
        std::map<int64_t, const Unit*> unit_by_id;
        for (auto& u : units) unit_by_id[u.id] = &u;
        std::map<int64_t, std::vector<int64_t>> units_of_group;
        std::set<int64_t> grouped;
        {
            sqlite3_stmt* st = nullptr;
            sqlite3_prepare_v2(cat.handle(), "SELECT group_id, unit_id FROM unit_groups", -1, &st, nullptr);
            while (st && sqlite3_step(st) == SQLITE_ROW) {
                units_of_group[sqlite3_column_int64(st, 0)].push_back(sqlite3_column_int64(st, 1));
                grouped.insert(sqlite3_column_int64(st, 1));
            }
            sqlite3_finalize(st);
        }
        auto sort_units = [&](std::vector<int64_t>& v) {
            std::sort(v.begin(), v.end(), [&](int64_t a, int64_t b) {
                return natural_less(unit_by_id.count(a) ? unit_by_id[a]->name : "",
                                    unit_by_id.count(b) ? unit_by_id[b]->name : "");
            });
        };
        auto unit_of_entry = [&](int64_t entry_id) -> int64_t {
            sqlite3_stmt* st = nullptr;
            int64_t u = 0;
            sqlite3_prepare_v2(cat.handle(), "SELECT unit_id FROM entries WHERE id=?", -1, &st, nullptr);
            sqlite3_bind_int64(st, 1, entry_id);
            if (st && sqlite3_step(st) == SQLITE_ROW) u = sqlite3_column_int64(st, 0);
            sqlite3_finalize(st);
            return u;
        };

        // Contenido de una unidad (se carga una sola vez por unidad).
        struct Arbol {
            std::vector<Entry> entries;
            std::unordered_map<int64_t, const Entry*> by_id;
            std::unordered_map<int64_t, std::vector<const Entry*>> children;
            std::vector<const Entry*> roots;
        };
        std::map<int64_t, Arbol> arboles;
        auto arbol = [&](int64_t unit_id) -> Arbol& {
            auto it = arboles.find(unit_id);
            if (it != arboles.end()) return it->second;
            Arbol& a = arboles[unit_id];
            a.entries = cat.unit_entries(unit_id);
            for (auto& e : a.entries) a.by_id[e.id] = &e;
            for (auto& e : a.entries) {
                if (e.parent_id) a.children[*e.parent_id].push_back(&e);
                else a.roots.push_back(&e);
            }
            auto ordenar = [&](std::vector<const Entry*>& v) {
                std::sort(v.begin(), v.end(), [&](const Entry* x, const Entry* y) {
                    if (x->is_dir != y->is_dir) return x->is_dir;
                    return natural_less(x->name, y->name);
                });
            };
            ordenar(a.roots);
            for (auto& [k, v] : a.children) ordenar(v);
            return a;
        };

        const std::string cat_label = tr("Catálogo: ") + cats[ci].name;
        // ¿Hay dentro (o es) algún archivo que cumpla el filtro?
        std::function<bool(Arbol&, const Entry*)> tiene = [&](Arbol& a, const Entry* e) -> bool {
            if (!e->is_dir) return opt.filter.matches(e->name);
            auto it = a.children.find(e->id);
            if (it != a.children.end())
                for (const Entry* ch : it->second)
                    if (tiene(a, ch)) return true;
            return false;
        };
        // Recorridos: cada uno devuelve el tamaño de lo que ha listado.
        std::function<int64_t(Arbol&, const std::vector<const Entry*>&, const std::string&, int)> contenido =
            [&](Arbol& a, const std::vector<const Entry*>& nivel, const std::string& ruta, int level) -> int64_t {
            int64_t s = 0;
            for (const Entry* e : nivel) {
                if (e->is_dir) {
                    const int64_t nf0 = nfiles, nd0 = nfolders;
                    ++nfolders;
                    size_t r = add(tr("Carpeta: ") + txtf(e->name, txt), ruta, level, true, -1, tr("Carpeta"),
                                   format_date(e->mtime, txt.date_format));
                    auto it = a.children.find(e->id);
                    int64_t sub = it == a.children.end() ? 0 : contenido(a, it->second, ruta + "\\" + e->name, level + 1);
                    if (podar(r, nf0, nd0)) continue;
                    set_size(r, sub);
                    s += sub;
                } else {
                    if (filtrado && !opt.filter.matches(e->name)) continue;
                    ++nfiles;
                    total += e->size;
                    s += e->size;
                    add(txtf(e->name, txt), ruta, level, false, e->size, type_label(e->ext, false),
                        format_date(e->mtime, txt.date_format));
                }
            }
            return s;
        };
        auto unidad = [&](int64_t unit_id, const std::string& ruta, int level) -> int64_t {
            auto it = unit_by_id.find(unit_id);
            if (it == unit_by_id.end()) return 0;
            const Unit& u = *it->second;
            const int64_t nf0 = nfiles, nd0 = nfolders;
            size_t r = add(tr("Unidad: ") + txtf(u.name, txt), ruta, level, true, -1, tr("Unidad"),
                           u.cataloged_at.size() >= 10 ? u.cataloged_at.substr(8, 2) + "/" + u.cataloged_at.substr(5, 2) +
                                                             "/" + u.cataloged_at.substr(0, 4)
                                                       : "");
            Arbol& a = arbol(unit_id);
            int64_t s = contenido(a, a.roots, ruta.empty() ? u.name + ":" : ruta + " › " + u.name + ":", level + 1);
            if (podar(r, nf0, nd0)) return int64_t{0};
            set_size(r, s);
            return s;
        };
        std::function<int64_t(const Group&, const std::string&, int)> grupo = [&](const Group& g, const std::string& ruta,
                                                                                  int level) -> int64_t {
            const int64_t nf0 = nfiles, nd0 = nfolders;
            size_t r = add(tr("Grupo: ") + txtf(g.name, txt), ruta, level, true, -1, tr("Grupo"), "");
            const std::string dentro = ruta + " › " + g.name;
            int64_t s = 0;
            if (auto it = subgroups.find(g.id); it != subgroups.end())
                for (const Group* sg : it->second) s += grupo(*sg, dentro, level + 1);
            auto us = units_of_group[g.id];
            sort_units(us);
            for (int64_t u : us) s += unidad(u, dentro, level + 1);
            if (podar(r, nf0, nd0)) return int64_t{0};
            set_size(r, s);
            return s;
        };
        auto sin_grupo = [&](const std::string& ruta, int level) -> int64_t {
            std::vector<int64_t> us;
            for (auto& u : units)
                if (!grouped.count(u.id)) us.push_back(u.id);
            if (us.empty()) return 0;
            sort_units(us);
            const int64_t nf0 = nfiles, nd0 = nfolders;
            size_t r = add(tr("Grupo: Sin grupo"), ruta, level, true, -1, tr("Grupo"), "");
            int64_t s = 0;
            for (int64_t u : us) s += unidad(u, ruta + " › Sin grupo", level + 1);
            if (podar(r, nf0, nd0)) return int64_t{0};
            set_size(r, s);
            return s;
        };

        // Lo que ya va dentro de otra cosa marcada no se repite (marcar un grupo y una de sus
        // unidades, o el catálogo entero y sus grupos, lista cada cosa una sola vez).
        std::set<int64_t> sel_groups, sel_units, sel_entries;
        bool sel_catalog = false, sel_ungrouped = false;
        for (const SelectionItem* it : mine) {
            if (it->kind == "catalog") sel_catalog = true;
            else if (it->kind == "group") sel_groups.insert(it->id);
            else if (it->kind == "ungrouped") sel_ungrouped = true;
            else if (it->kind == "unit") sel_units.insert(it->id);
            else sel_entries.insert(it->id);
        }
        auto group_covered = [&](int64_t gid, bool self) {
            if (sel_catalog) return true;
            std::set<int64_t> visto;
            for (auto g = group_by_id.count(gid) ? group_by_id[gid] : nullptr; g && !visto.count(g->id);) {
                visto.insert(g->id);
                if ((self || g->id != gid) && sel_groups.count(g->id)) return true;
                g = g->parent_id && group_by_id.count(*g->parent_id) ? group_by_id[*g->parent_id] : nullptr;
            }
            return false;
        };
        auto unit_covered = [&](int64_t uid, bool self) {
            if (sel_catalog || (self && sel_units.count(uid))) return true;
            if (!grouped.count(uid)) return sel_ungrouped;
            for (auto& [gid, us] : units_of_group)
                if (std::find(us.begin(), us.end(), uid) != us.end() && group_covered(gid, true)) return true;
            return false;
        };
        auto entry_covered = [&](int64_t eid) {
            int64_t u = unit_of_entry(eid);
            if (!u || unit_covered(u, true)) return u != 0;
            Arbol& a = arbol(u);
            auto e = a.by_id.find(eid);
            while (e != a.by_id.end() && e->second->parent_id) {
                if (sel_entries.count(*e->second->parent_id)) return true;
                e = a.by_id.find(*e->second->parent_id);
            }
            return false;
        };

        const int64_t nf_cat = nfiles, nd_cat = nfolders;
        size_t r_cat = add(cat_label, "", 0, true, -1, tr("Catálogo"), "");
        int64_t s_cat = 0;
        bool hecho_catalogo = false, hecho_sin_grupo = false;
        std::set<int64_t> hechos;
        std::vector<int64_t> sueltas;
        for (const SelectionItem* it : mine) {
            const std::string& kind = it->kind;
            if (kind == "catalog") {
                if (hecho_catalogo) continue;
                hecho_catalogo = true;
            } else if (sel_catalog) {
                continue;
            } else if (kind == "group") {
                if (group_covered(it->id, false) || !hechos.insert(it->id * 8 + 1).second) continue;
            } else if (kind == "ungrouped") {
                if (hecho_sin_grupo) continue;
                hecho_sin_grupo = true;
            } else if (kind == "unit") {
                if (unit_covered(it->id, false) || !hechos.insert(it->id * 8 + 2).second) continue;
            } else {
                if (entry_covered(it->id) || !hechos.insert(it->id * 8 + 3).second) continue;
            }
            const std::string& k = it->kind;
            if (k == "catalog") {
                for (const Group* g : top_groups) s_cat += grupo(*g, cats[ci].name, 1);
                s_cat += sin_grupo(cats[ci].name, 1);
            } else if (k == "group") {
                if (group_by_id.count(it->id)) s_cat += grupo(*group_by_id[it->id], cats[ci].name, 1);
            } else if (k == "ungrouped") {
                s_cat += sin_grupo(cats[ci].name, 1);
            } else if (k == "unit") {
                s_cat += unidad(it->id, cats[ci].name, 1);
            } else if (k == "folder" || k == "file") {
                sueltas.push_back(it->id);
            }
        }

        // Carpetas y archivos marcados sueltos: cada uno sale debajo de su unidad y de todas sus
        // carpetas de origen (en negrita, una sola vez aunque haya varios en la misma carpeta),
        // para ver de dónde viene.
        {
            struct Suelta { int64_t unit; std::string orden; int64_t id; };
            std::vector<Suelta> lista;
            for (int64_t id : sueltas) {
                int64_t u = unit_of_entry(id);
                if (!u) continue;
                Arbol& a = arbol(u);
                if (!a.by_id.count(id)) continue;
                if (filtrado && !tiene(a, a.by_id[id])) continue;
                // Orden como en el Explorador: en cada nivel, primero las carpetas y luego los archivos.
                // (Las marcas de carpeta/archivo no son cifras, para no juntarse con un número del nombre.)
                std::string orden = std::string(a.by_id[id]->is_dir ? "\x02" : "\x03") + a.by_id[id]->name;
                for (auto p = a.by_id[id]->parent_id; p && a.by_id.count(*p); p = a.by_id[*p]->parent_id)
                    orden = "\x02" + a.by_id[*p]->name + std::string(1, '\x01') + orden;
                lista.push_back({u, orden, id});
            }
            std::stable_sort(lista.begin(), lista.end(), [&](const Suelta& x, const Suelta& y) {
                if (x.unit != y.unit) {
                    auto nx = unit_by_id.count(x.unit) ? unit_by_id[x.unit]->name : "";
                    auto ny = unit_by_id.count(y.unit) ? unit_by_id[y.unit]->name : "";
                    const int r = natural_compare(nx, ny);
                    return r != 0 ? r < 0 : x.unit < y.unit;
                }
                return natural_less(x.orden, y.orden);
            });
            int64_t unidad_abierta = 0;
            size_t r_unidad = 0;
            int64_t s_unidad = 0;
            std::string ruta_unidad;
            std::vector<int64_t> pila;                       // carpetas de origen abiertas
            std::vector<std::pair<size_t, int64_t>> filas;   // su fila y lo que suman
            auto cerrar_hasta = [&](size_t n) {
                while (pila.size() > n) {
                    set_size(filas.back().first, filas.back().second);
                    pila.pop_back();
                    filas.pop_back();
                }
            };
            auto cerrar_unidad = [&] {
                cerrar_hasta(0);
                if (unidad_abierta) set_size(r_unidad, s_unidad);
                s_cat += s_unidad;
                s_unidad = 0;
                unidad_abierta = 0;
            };
            for (const Suelta& x : lista) {
                Arbol& a = arbol(x.unit);
                if (x.unit != unidad_abierta) {
                    cerrar_unidad();
                    unidad_abierta = x.unit;
                    const Unit* u = unit_by_id.count(x.unit) ? unit_by_id[x.unit] : nullptr;
                    std::string nombre = u ? u->name : "";
                    r_unidad = add(tr("Unidad: ") + txtf(nombre, txt), cats[ci].name, 1, true, -1, tr("Unidad"), "");
                    ruta_unidad = nombre + ":";
                }
                // Carpetas desde la raíz de la unidad hasta la que contiene a esta.
                std::vector<const Entry*> cadena;
                for (auto p = a.by_id[x.id]->parent_id; p && a.by_id.count(*p); p = a.by_id[*p]->parent_id)
                    cadena.insert(cadena.begin(), a.by_id[*p]);
                size_t comun = 0;
                while (comun < pila.size() && comun < cadena.size() && pila[comun] == cadena[comun]->id) ++comun;
                cerrar_hasta(comun);
                std::string ruta = ruta_unidad;
                for (size_t i = 0; i < cadena.size(); ++i) {
                    if (i >= comun) {
                        ++nfolders;
                        size_t r = add(tr("Carpeta: ") + txtf(cadena[i]->name, txt), ruta, static_cast<int>(2 + i), true, -1,
                                       tr("Carpeta"), format_date(cadena[i]->mtime, txt.date_format));
                        pila.push_back(cadena[i]->id);
                        filas.push_back({r, 0});
                    }
                    ruta += "\\" + cadena[i]->name;
                }
                int64_t sz = contenido(a, {a.by_id[x.id]}, ruta, static_cast<int>(2 + cadena.size()));
                for (auto& f : filas) f.second += sz;
                s_unidad += sz;
            }
            cerrar_unidad();
        }
        if (!podar(r_cat, nf_cat, nd_cat)) set_size(r_cat, s_cat);
    }

    t.totals.assign(t.headers.size(), "");
    t.totals[0] = tr("Total: ") + group_thousands(nfolders, txt.numbers) + (nfolders == 1 ? tr(" carpeta, ") : tr(" carpetas, ")) +
                  group_thousands(nfiles, txt.numbers) + (nfiles == 1 ? tr(" archivo") : tr(" archivos"));
    t.totals[col_size] = human_size(total, txt.size_base, txt.numbers);
    t.notes.push_back(size_note(txt));
    return t;
}

ReportTable report_space(Catalog& cat, const TextOptions& txt, const std::set<int64_t>& only_units) {
    ReportTable t;
    t.title = tr("Espacio en las unidades");
    t.subtitle = trf("Generado el {0} por TotalTeca 2026", {today_label(txt)});
    t.headers = {tr("Unidad"), tr("Capacidad"), tr("Usado"), tr("Libre"), tr("% usado")};
    t.right_align = {false, true, true, true, true};
    int64_t tc = 0, tu = 0, tf = 0;
    for (auto& u : cat.units()) {
        if (!only_units.empty() && !only_units.count(u.id)) continue;
        t.rows.push_back({txtf(u.name, txt), u.capacity > 0 ? human_size(u.capacity, txt.size_base, txt.numbers) : "",
                          human_size(u.used, txt.size_base, txt.numbers),
                          u.capacity > 0 ? human_size(u.free_space, txt.size_base, txt.numbers) : "",
                          pct(u.used, u.capacity, txt.numbers)});
        tc += u.capacity;
        tu += u.used;
        tf += u.free_space;
    }
    t.totals = {tr("Total"), human_size(tc, txt.size_base, txt.numbers), human_size(tu, txt.size_base, txt.numbers),
                human_size(tf, txt.size_base, txt.numbers), pct(tu, tc, txt.numbers)};
    t.notes.push_back(size_note(txt));
    t.notes.push_back(tr("«Usado» es lo que ocupan los archivos en la unidad, no lo que ocupa el catálogo."));
    return t;
}

ReportTable report_duplicates(Catalog& cat, const DuplicateReport& rep, const DuplicatesReportOptions& opt,
                              const TextOptions& txt) {
    ReportTable t;
    t.title = tr("Informe de duplicados");
    t.subtitle = trf("Generado el {0} por TotalTeca 2026", {today_label(txt)}) +
                 (opt.scope.empty() ? tr(" · todo el catálogo") : " · " + opt.scope);
    if (opt.tree) {
        t.headers = {tr("Nombre"), tr("Tipo"), tr("Copias"), tr("Tamaño"), tr("Se liberaría"), tr("Unidad"), tr("Ruta"), tr("Fecha")};
        t.right_align = {false, false, true, true, true, false, false, false};
    } else {
        t.headers = {tr("Grupo"), tr("Nombre"), tr("Tipo"), tr("Copias"), tr("Tamaño"), tr("Se liberaría"), tr("Unidad"), tr("Ruta"), tr("Fecha")};
        t.right_align = {true, false, false, true, true, true, false, false, false};
    }
    std::map<int64_t, std::string> unit_name;
    for (auto& u : cat.units()) unit_name[u.id] = u.name;
    auto kind_label = [](DuplicateKind k) {
        switch (k) {
            case DuplicateKind::NameAndSize: return std::string(tr("Mismo nombre y tamaño"));
            case DuplicateKind::SizeOnly: return std::string(tr("Mismo tamaño"));
            default: return std::string(tr("Carpeta duplicada"));
        }
    };
    auto size = [&](int64_t b) { return human_size(b, txt.size_base, txt.numbers); };
    // Ruta dentro de la unidad: «Disco:\Música\01.flac» -> «\Música\01.flac».
    auto relative = [&](const DuplicateItem& it) {
        auto u = unit_name.find(it.unit_id);
        const std::string pre = (u == unit_name.end() ? std::string() : u->second) + ":";
        return it.path.compare(0, pre.size(), pre) == 0 ? it.path.substr(pre.size()) : it.path;
    };
    auto base_name = [](const std::string& path) {
        auto k = path.find_last_of('\\');
        return k == std::string::npos ? path : path.substr(k + 1);
    };
    size_t n = 0;
    for (auto& g : rep.groups) {
        ++n;
        const std::string copies = group_thousands(static_cast<int64_t>(g.items.size()), txt.numbers);
        std::string size_cell = size(g.size);
        if (g.kind == DuplicateKind::Folder)
            size_cell += " (" + group_thousands(g.files, txt.numbers) + (g.files == 1 ? tr(" archivo)") : tr(" archivos)"));
        if (opt.tree) {
            t.rows.push_back({txtf(g.name, txt), kind_label(g.kind), copies, size_cell, size(g.wasted), "", "", ""});
            t.row_levels.push_back(0);
            t.row_bold.push_back(true);
        }
        for (auto& it : g.items) {
            auto u = unit_name.find(it.unit_id);
            const std::string unit = u == unit_name.end() ? "" : txtf(u->second, txt);
            const std::string date = it.mtime ? format_date(it.mtime, txt.date_format) : "";
            const std::string rel = txtf(relative(it), txt);
            if (opt.tree) {
                t.rows.push_back({txtf(base_name(it.path), txt), "", "", size(it.size), "", unit, rel, date});
                t.row_levels.push_back(1);
                t.row_bold.push_back(false);
            } else {
                t.rows.push_back({std::to_string(n), txtf(base_name(it.path), txt), kind_label(g.kind), copies,
                                  size_cell, size(g.wasted), unit, rel, date});
            }
        }
    }
    t.totals.assign(t.headers.size(), "");
    const int64_t ng = static_cast<int64_t>(rep.groups.size());
    t.totals[0] = tr("Total: ") + group_thousands(ng, txt.numbers) + (ng == 1 ? tr(" grupo, ") : tr(" grupos, ")) +
                  group_thousands(rep.duplicate_items, txt.numbers) +
                  (rep.duplicate_items == 1 ? tr(" copia de más") : tr(" copias de más"));
    t.totals[opt.tree ? 4 : 5] = size(rep.total_wasted);
    t.notes.push_back(tr("«Se liberaría»: espacio que quedaría libre dejando una sola copia de cada grupo."));
    t.notes.push_back(tr("«Mismo tamaño»: archivos con distinto nombre e igual tamaño; compruébalos antes de borrar nada."));
    t.notes.push_back(tr("Este informe no borra nada: los discos y el catálogo quedan como estaban."));
    t.notes.push_back(size_note(txt));
    return t;
}

// --- Excel, Word y LibreOffice ---------------------------------------------

namespace {

// Escapa para XML y quita los caracteres de control que XML 1.0 no admite.
std::string xml_escape(const std::string& s) {
    std::string out;
    out.reserve(s.size());
    for (char c : s) {
        unsigned char u = static_cast<unsigned char>(c);
        switch (c) {
            case '&': out += "&amp;"; break;
            case '<': out += "&lt;"; break;
            case '>': out += "&gt;"; break;
            case '"': out += "&quot;"; break;
            default:
                if (u < 0x20 && c != '\t' && c != '\n' && c != '\r') break;
                out += c;
        }
    }
    return out;
}

// Texto de OpenDocument: los espacios seguidos, tabuladores y saltos de línea
// no se conservan solos dentro de text:p.
std::string odf_text(const std::string& s) {
    std::string out;
    size_t spaces = 0;      // espacios pendientes de escribir como <text:s/>
    bool prev_space = true;  // al principio del párrafo todo espacio se perdería
    auto flush = [&] {
        if (spaces > 0) out += spaces == 1 ? std::string("<text:s/>") : "<text:s text:c=\"" + std::to_string(spaces) + "\"/>";
        spaces = 0;
    };
    for (char c : s) {
        if (c == ' ') {
            // El primer espacio de una serie se escribe tal cual; los siguientes, como <text:s/>.
            if (prev_space) ++spaces;
            else out += ' ';
            prev_space = true;
            continue;
        }
        prev_space = false;
        flush();
        if (c == '\t') out += "<text:tab/>";
        else if (c == '\n') out += "<text:line-break/>";
        else if (c != '\r') out += xml_escape(std::string(1, c));
    }
    flush();
    return out;
}

const char* kXmlHead = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\n";

size_t column_count(const ReportTable& t) {
    size_t n = t.headers.size();
    for (auto& r : t.rows) n = std::max(n, r.size());
    return std::max(n, t.totals.size());
}

// Ancho de cada columna en caracteres (encabezados, filas y totales).
std::vector<size_t> column_chars(const ReportTable& t, size_t ncols) {
    std::vector<size_t> w(ncols, 4);
    auto measure = [&](const std::vector<std::string>& r) {
        for (size_t i = 0; i < r.size() && i < ncols; ++i) w[i] = std::max(w[i], display_width(r[i]));
    };
    measure(t.headers);
    for (auto& r : t.rows) measure(r);
    measure(t.totals);
    for (auto& x : w) x = std::min<size_t>(x, 60);
    return w;
}

bool is_right(const ReportTable& t, size_t i) { return i < t.right_align.size() && t.right_align[i]; }

// Todos los informes van en A4 vertical (decisión del usuario). Las tablas anchas llevan la letra un
// poco más pequeña y, si no caben, se estrechan primero las columnas con los textos más largos.
bool ancha(const std::vector<size_t>& w) {
    size_t total = 0;
    for (auto x : w) total += x;
    return w.size() > 6 || total > 90;
}

// Anchos (en caracteres) que caben en [cabe]: las columnas cortas (números, fechas) se quedan como están
// y las largas (nombres, carpetas) se recortan todas al mismo límite, el mayor que deja caber la tabla.
std::vector<double> anchos_a4(const std::vector<size_t>& w, double cabe) {
    // Cada columna, con el margen de la celda (unos 2 caracteres), para que lo corto no se parta.
    std::vector<double> r;
    for (auto x : w) r.push_back(static_cast<double>(x) + 2.5);
    double suma = 0;
    for (auto x : r) suma += x;
    if (suma <= cabe || r.empty()) return r;
    std::vector<double> orden = r;
    std::sort(orden.begin(), orden.end());
    double fijas = 0, limite = cabe / static_cast<double>(r.size());
    for (size_t i = 0; i < orden.size(); ++i) {
        const double quedan = static_cast<double>(orden.size() - i);
        const double l = (cabe - fijas) / quedan;
        if (orden[i] > l) {
            limite = l;
            break;
        }
        fijas += orden[i];
        limite = orden[i];
    }
    for (auto& x : r) x = std::min(x, limite);
    return r;
}

std::string cell_at(const std::vector<std::string>& r, size_t i) { return i < r.size() ? r[i] : std::string(); }

// --- XLSX (Excel) ---

std::string base64(const std::string& in) {
    static const char* t = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    std::string o;
    o.reserve((in.size() + 2) / 3 * 4);
    size_t i = 0;
    for (; i + 2 < in.size(); i += 3) {
        const unsigned v = (static_cast<unsigned char>(in[i]) << 16) | (static_cast<unsigned char>(in[i + 1]) << 8) |
                           static_cast<unsigned char>(in[i + 2]);
        o += t[v >> 18];
        o += t[(v >> 12) & 63];
        o += t[(v >> 6) & 63];
        o += t[v & 63];
    }
    if (i < in.size()) {
        unsigned v = static_cast<unsigned char>(in[i]) << 16;
        if (i + 1 < in.size()) v |= static_cast<unsigned char>(in[i + 1]) << 8;
        o += t[v >> 18];
        o += t[(v >> 12) & 63];
        o += i + 1 < in.size() ? t[(v >> 6) & 63] : '=';
        o += '=';
    }
    return o;
}

// Tamaño en que se muestra una imagen (dibujada al doble): la mitad de sus píxeles, sin pasar de
// [max_px] de ancho (a 96 puntos por pulgada).
std::pair<double, double> image_px(const ReportTable::Image& im, double max_px) {
    double w = im.width / 2.0, h = im.height / 2.0;
    if (w > max_px && w > 0) {
        h = h * max_px / w;
        w = max_px;
    }
    return {w, h};
}

std::string xlsx_col(size_t i) {
    std::string s;
    for (size_t n = i + 1; n > 0; n = (n - 1) / 26) s.insert(s.begin(), static_cast<char>('A' + (n - 1) % 26));
    return s;
}

std::string render_xlsx(const ReportTable& t) {
    const size_t ncols = column_count(t);
    const auto widths = column_chars(t, ncols);

    // Estilos (cellXfs): 0 normal, 1 negrita, 2 título, 3 derecha, 4 negrita a la derecha, 5 nota gris.
    std::string styles = std::string(kXmlHead) +
        "<styleSheet xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\">"
        "<fonts count=\"4\">"
        "<font><sz val=\"11\"/><name val=\"Calibri\"/><family val=\"2\"/></font>"
        "<font><b/><sz val=\"11\"/><name val=\"Calibri\"/><family val=\"2\"/></font>"
        "<font><b/><sz val=\"14\"/><name val=\"Calibri\"/><family val=\"2\"/></font>"
        "<font><i/><sz val=\"10\"/><color rgb=\"FF6B7280\"/><name val=\"Calibri\"/><family val=\"2\"/></font>"
        "</fonts>"
        "<fills count=\"2\"><fill><patternFill patternType=\"none\"/></fill><fill><patternFill patternType=\"gray125\"/></fill></fills>"
        "<borders count=\"1\"><border><left/><right/><top/><bottom/><diagonal/></border></borders>"
        "<cellStyleXfs count=\"1\"><xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\"/></cellStyleXfs>"
        "<cellXfs count=\"6\">"
        "<xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\" xfId=\"0\"/>"
        "<xf numFmtId=\"0\" fontId=\"1\" fillId=\"0\" borderId=\"0\" xfId=\"0\" applyFont=\"1\"/>"
        "<xf numFmtId=\"0\" fontId=\"2\" fillId=\"0\" borderId=\"0\" xfId=\"0\" applyFont=\"1\"/>"
        "<xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\" xfId=\"0\" applyAlignment=\"1\"><alignment horizontal=\"right\"/></xf>"
        "<xf numFmtId=\"0\" fontId=\"1\" fillId=\"0\" borderId=\"0\" xfId=\"0\" applyFont=\"1\" applyAlignment=\"1\"><alignment horizontal=\"right\"/></xf>"
        "<xf numFmtId=\"0\" fontId=\"3\" fillId=\"0\" borderId=\"0\" xfId=\"0\" applyFont=\"1\"/>"
        "</cellXfs>"
        "<cellStyles count=\"1\"><cellStyle name=\"Normal\" xfId=\"0\" builtinId=\"0\"/></cellStyles>"
        "</styleSheet>";

    std::string data;
    size_t row_no = 0;
    auto cell = [&](size_t col, const std::string& v, int style) {
        if (v.empty()) return;
        data += "<c r=\"" + xlsx_col(col) + std::to_string(row_no) + "\" s=\"" + std::to_string(style) +
                "\" t=\"inlineStr\"><is><t xml:space=\"preserve\">" + xml_escape(v) + "</t></is></c>";
    };
    auto single = [&](const std::string& v, int style) {
        ++row_no;
        data += "<row r=\"" + std::to_string(row_no) + "\">";
        cell(0, v, style);
        data += "</row>";
    };
    auto table_row = [&](const std::vector<std::string>& r, bool bold) {
        ++row_no;
        data += "<row r=\"" + std::to_string(row_no) + "\">";
        for (size_t i = 0; i < r.size(); ++i) cell(i, r[i], is_right(t, i) ? (bold ? 4 : 3) : (bold ? 1 : 0));
        data += "</row>";
    };

    single(t.title, 2);
    if (!t.subtitle.empty()) single(t.subtitle, 0);
    ++row_no;  // fila vacía
    table_row(t.headers, true);
    const size_t header_row = row_no;
    for (size_t k = 0; k < t.rows.size(); ++k) table_row(t.rows[k], t.bold_row(k));
    if (!t.totals.empty()) table_row(t.totals, true);
    if (!t.notes.empty()) ++row_no;
    for (auto& n : t.notes) single(n, 5);

    std::string sheet = std::string(kXmlHead) +
        "<worksheet xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\" "
        "xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\">";
    sheet += "<sheetPr><pageSetUpPr fitToPage=\"1\"/></sheetPr>";
    // Encabezados siempre visibles al desplazarse.
    sheet += "<sheetViews><sheetView workbookViewId=\"0\"><pane ySplit=\"" + std::to_string(header_row) +
             "\" topLeftCell=\"A" + std::to_string(header_row + 1) +
             "\" activePane=\"bottomLeft\" state=\"frozen\"/></sheetView></sheetViews>";
    if (ncols > 0) {
        sheet += "<cols>";
        for (size_t i = 0; i < ncols; ++i)
            sheet += "<col min=\"" + std::to_string(i + 1) + "\" max=\"" + std::to_string(i + 1) + "\" width=\"" +
                     std::to_string(widths[i] + 3) + "\" customWidth=\"1\"/>";
        sheet += "</cols>";
    }
    sheet += "<sheetData>" + data + "</sheetData>";
    sheet += "<pageMargins left=\"0.7\" right=\"0.7\" top=\"0.75\" bottom=\"0.75\" header=\"0.3\" footer=\"0.3\"/>";
    // Al imprimir: A4 vertical, ajustado al ancho de la hoja.
    sheet += "<pageSetup paperSize=\"9\" orientation=\"portrait\" fitToWidth=\"1\" fitToHeight=\"0\"/>";
    sheet += "</worksheet>";

    ZipWriter z;
    z.add("[Content_Types].xml", std::string(kXmlHead) +
        "<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\">"
        "<Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/>"
        "<Default Extension=\"xml\" ContentType=\"application/xml\"/>"
        "<Override PartName=\"/xl/workbook.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml\"/>"
        "<Override PartName=\"/xl/worksheets/sheet1.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/>"
        "<Override PartName=\"/xl/styles.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml\"/>"
        "</Types>");
    z.add("_rels/.rels", std::string(kXmlHead) +
        "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">"
        "<Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"xl/workbook.xml\"/>"
        "</Relationships>");
    z.add("xl/workbook.xml", std::string(kXmlHead) +
        "<workbook xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\" "
        "xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\">"
        "<sheets><sheet name=\"Informe\" sheetId=\"1\" r:id=\"rId1\"/></sheets></workbook>");
    z.add("xl/_rels/workbook.xml.rels", std::string(kXmlHead) +
        "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">"
        "<Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet1.xml\"/>"
        "<Relationship Id=\"rId2\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles\" Target=\"styles.xml\"/>"
        "</Relationships>");
    z.add("xl/worksheets/sheet1.xml", sheet);
    z.add("xl/styles.xml", styles);
    return z.finish();
}

// --- DOCX (Word) ---

std::string docx_run(const std::string& text, const std::string& rpr) {
    std::string r = "<w:r>";
    if (!rpr.empty()) r += "<w:rPr>" + rpr + "</w:rPr>";
    // Los saltos de línea y tabuladores son elementos propios en Word.
    std::string chunk;
    auto flush = [&] {
        if (!chunk.empty()) r += "<w:t xml:space=\"preserve\">" + xml_escape(chunk) + "</w:t>";
        chunk.clear();
    };
    for (char c : text) {
        if (c == '\n') { flush(); r += "<w:br/>"; }
        else if (c == '\t') { flush(); r += "<w:tab/>"; }
        else if (c != '\r') chunk += c;
    }
    flush();
    return r + "</w:r>";
}

std::string docx_para(const std::string& text, const std::string& rpr, const std::string& ppr = "") {
    std::string p = "<w:p>";
    if (!ppr.empty()) p += "<w:pPr>" + ppr + "</w:pPr>";
    if (!text.empty()) p += docx_run(text, rpr);
    return p + "</w:p>";
}

std::string render_docx(const ReportTable& t) {
    const size_t ncols = column_count(t);
    const auto widths = column_chars(t, ncols);
    const bool wide = ancha(widths);
    // A4 vertical con márgenes de 2 cm; medidas en veinteavos de punto. Caben unos 86 caracteres con
    // letra de 9 puntos y 96 con la de 8 (la de las tablas anchas), contando el margen de cada celda.
    const int text_w = 11906 - 2 * 1134;
    const auto aj = anchos_a4(widths, wide ? 96 : 86);
    double total_chars = 0;
    for (auto x : aj) total_chars += x;
    std::vector<int> tw(ncols);
    for (size_t i = 0; i < ncols; ++i)
        tw[i] = total_chars > 0 ? static_cast<int>(static_cast<double>(text_w) * aj[i] / total_chars) : text_w;

    std::string body;
    body += docx_para(t.title, "<w:b/><w:color w:val=\"0F766E\"/><w:sz w:val=\"32\"/><w:szCs w:val=\"32\"/>",
                      "<w:spacing w:after=\"60\"/>");
    if (!t.subtitle.empty())
        body += docx_para(t.subtitle, "<w:color w:val=\"6B7280\"/><w:sz w:val=\"20\"/><w:szCs w:val=\"20\"/>",
                          "<w:spacing w:after=\"240\"/>");

    if (ncols > 0) {
        body += "<w:tbl><w:tblPr><w:tblW w:w=\"0\" w:type=\"auto\"/><w:tblBorders>";
        for (const char* side : {"top", "left", "bottom", "right", "insideH", "insideV"})
            body += std::string("<w:") + side + " w:val=\"single\" w:sz=\"4\" w:space=\"0\" w:color=\"9CA3AF\"/>";
        body += "</w:tblBorders><w:tblLayout w:type=\"autofit\"/>"
                "<w:tblCellMar><w:left w:w=\"80\" w:type=\"dxa\"/><w:right w:w=\"80\" w:type=\"dxa\"/></w:tblCellMar>"
                "</w:tblPr><w:tblGrid>";
        for (size_t i = 0; i < ncols; ++i) body += "<w:gridCol w:w=\"" + std::to_string(tw[i]) + "\"/>";
        body += "</w:tblGrid>";

        // kind: 0 fila normal, 1 encabezado (repetido en cada página, fondo verde azulado), 2 totales.
        auto row = [&](const std::vector<std::string>& r, int kind) {
            body += "<w:tr>";
            if (kind == 1) body += "<w:trPr><w:tblHeader/></w:trPr>";
            for (size_t i = 0; i < ncols; ++i) {
                body += "<w:tc><w:tcPr><w:tcW w:w=\"" + std::to_string(tw[i]) + "\" w:type=\"dxa\"/>";
                if (kind == 1) body += "<w:shd w:val=\"clear\" w:color=\"auto\" w:fill=\"0F766E\"/>";
                if (kind == 2) body += "<w:shd w:val=\"clear\" w:color=\"auto\" w:fill=\"F1F5F9\"/>";
                if (static_cast<int>(i) == t.bar_column) body += "<w:noWrap/>";
                body += "</w:tcPr>";
                std::string rpr = kind ? "<w:b/>" : "";
                if (kind == 1) rpr += "<w:color w:val=\"FFFFFF\"/>";
                else if (static_cast<int>(i) == t.bar_column) rpr += "<w:color w:val=\"0F766E\"/>";
                rpr += wide ? "<w:sz w:val=\"16\"/><w:szCs w:val=\"16\"/>" : "<w:sz w:val=\"18\"/><w:szCs w:val=\"18\"/>";
                // Barras: letra pequeña y en una sola línea (los bloques son más anchos que las letras).
                if (kind != 1 && static_cast<int>(i) == t.bar_column)
                    rpr = "<w:color w:val=\"0F766E\"/><w:sz w:val=\"12\"/><w:szCs w:val=\"12\"/>";
                std::string ppr = "<w:spacing w:before=\"20\" w:after=\"20\"/>";
                if (is_right(t, i)) ppr += "<w:jc w:val=\"right\"/>";
                body += docx_para(cell_at(r, i), rpr, ppr);
                body += "</w:tc>";
            }
            body += "</w:tr>";
        };
        // Imagen en una fila con una sola celda que ocupa todo el ancho.
        int img_n = 0;
        auto image_row = [&](const ReportTable::Image& im) {
            ++img_n;
            const auto [w, h] = image_px(im, (text_w - 160) / 15.0);  // veinteavos de punto → píxeles
            const long cx = static_cast<long>(w * 9525), cy = static_cast<long>(h * 9525);
            const std::string id = std::to_string(img_n);
            body += "<w:tr><w:trPr><w:cantSplit/></w:trPr><w:tc><w:tcPr><w:tcW w:w=\"" + std::to_string(text_w) +
                    "\" w:type=\"dxa\"/><w:gridSpan w:val=\"" + std::to_string(ncols) + "\"/></w:tcPr>"
                    "<w:p><w:pPr><w:spacing w:before=\"60\" w:after=\"60\"/><w:jc w:val=\"center\"/></w:pPr><w:r><w:drawing>"
                    "<wp:inline distT=\"0\" distB=\"0\" distL=\"0\" distR=\"0\"><wp:extent cx=\"" + std::to_string(cx) +
                    "\" cy=\"" + std::to_string(cy) + "\"/><wp:docPr id=\"" + id + "\" name=\"Gráfico " + id + "\"/>"
                    "<a:graphic xmlns:a=\"http://schemas.openxmlformats.org/drawingml/2006/main\">"
                    "<a:graphicData uri=\"http://schemas.openxmlformats.org/drawingml/2006/picture\">"
                    "<pic:pic xmlns:pic=\"http://schemas.openxmlformats.org/drawingml/2006/picture\">"
                    "<pic:nvPicPr><pic:cNvPr id=\"" + id + "\" name=\"grafico" + id + ".png\"/><pic:cNvPicPr/></pic:nvPicPr>"
                    "<pic:blipFill><a:blip r:embed=\"rIdImg" + id + "\"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>"
                    "<pic:spPr><a:xfrm><a:off x=\"0\" y=\"0\"/><a:ext cx=\"" + std::to_string(cx) + "\" cy=\"" +
                    std::to_string(cy) + "\"/></a:xfrm><a:prstGeom prst=\"rect\"><a:avLst/></a:prstGeom></pic:spPr>"
                    "</pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p></w:tc></w:tr>";
        };
        row(t.headers, 1);
        for (size_t k = 0; k < t.rows.size(); ++k) {
            row(t.rows[k], t.bold_row(k) ? 3 : 0);
            for (auto& im : t.images)
                if (im.row == k) image_row(im);
        }
        if (!t.totals.empty()) row(t.totals, 2);
        body += "</w:tbl>";
    }

    if (!t.notes.empty()) body += docx_para("", "");
    for (auto& n : t.notes)
        body += docx_para(n, "<w:i/><w:color w:val=\"6B7280\"/><w:sz w:val=\"18\"/><w:szCs w:val=\"18\"/>");

    body += "<w:sectPr><w:pgSz w:w=\"11906\" w:h=\"16838\"/>";
    body += "<w:pgMar w:top=\"1134\" w:right=\"1134\" w:bottom=\"1134\" w:left=\"1134\" w:header=\"709\" "
            "w:footer=\"709\" w:gutter=\"0\"/></w:sectPr>";

    std::string document = std::string(kXmlHead) +
        "<w:document xmlns:w=\"http://schemas.openxmlformats.org/wordprocessingml/2006/main\" "
        "xmlns:wp=\"http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing\" "
        "xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\"><w:body>" +
        body + "</w:body></w:document>";

    ZipWriter z;
    z.add("[Content_Types].xml", std::string(kXmlHead) +
        "<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\">"
        "<Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/>"
        "<Default Extension=\"xml\" ContentType=\"application/xml\"/>"
        "<Default Extension=\"png\" ContentType=\"image/png\"/>"
        "<Override PartName=\"/word/document.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml\"/>"
        "</Types>");
    z.add("_rels/.rels", std::string(kXmlHead) +
        "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">"
        "<Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"word/document.xml\"/>"
        "</Relationships>");
    z.add("word/document.xml", document);
    if (!t.images.empty()) {
        std::string rels = std::string(kXmlHead) +
            "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">";
        for (size_t i = 0; i < t.images.size(); ++i) {
            const std::string id = std::to_string(i + 1);
            rels += "<Relationship Id=\"rIdImg" + id +
                    "\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/image\" "
                    "Target=\"media/grafico" + id + ".png\"/>";
            z.add("word/media/grafico" + id + ".png", t.images[i].png, false);
        }
        z.add("word/_rels/document.xml.rels", rels + "</Relationships>");
    }
    return z.finish();
}

// --- ODS y ODT (LibreOffice) ---

const char* kOdfNs =
    " xmlns:office=\"urn:oasis:names:tc:opendocument:xmlns:office:1.0\""
    " xmlns:style=\"urn:oasis:names:tc:opendocument:xmlns:style:1.0\""
    " xmlns:text=\"urn:oasis:names:tc:opendocument:xmlns:text:1.0\""
    " xmlns:table=\"urn:oasis:names:tc:opendocument:xmlns:table:1.0\""
    " xmlns:fo=\"urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0\""
    " xmlns:draw=\"urn:oasis:names:tc:opendocument:xmlns:drawing:1.0\""
    " xmlns:svg=\"urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0\""
    " xmlns:xlink=\"http://www.w3.org/1999/xlink\""
    " office:version=\"1.2\"";

std::string odf_package(const std::string& mimetype, const std::string& content, const std::string& styles,
                        const std::vector<ReportTable::Image>& pictures = {}) {
    ZipWriter z;
    z.add("mimetype", mimetype, false);  // primera entrada y sin comprimir, como pide OpenDocument
    std::string pics;
    for (size_t i = 0; i < pictures.size(); ++i)
        pics += "<manifest:file-entry manifest:full-path=\"Pictures/grafico" + std::to_string(i + 1) +
                ".png\" manifest:media-type=\"image/png\"/>";
    z.add("META-INF/manifest.xml", std::string(kXmlHead) +
        "<manifest:manifest xmlns:manifest=\"urn:oasis:names:tc:opendocument:xmlns:manifest:1.0\" manifest:version=\"1.2\">"
        "<manifest:file-entry manifest:full-path=\"/\" manifest:version=\"1.2\" manifest:media-type=\"" + mimetype + "\"/>"
        "<manifest:file-entry manifest:full-path=\"content.xml\" manifest:media-type=\"text/xml\"/>"
        "<manifest:file-entry manifest:full-path=\"styles.xml\" manifest:media-type=\"text/xml\"/>" + pics +
        "</manifest:manifest>");
    z.add("content.xml", content);
    z.add("styles.xml", styles);
    for (size_t i = 0; i < pictures.size(); ++i)
        z.add("Pictures/grafico" + std::to_string(i + 1) + ".png", pictures[i].png, false);
    return z.finish();
}

// Medida en centímetros con punto decimal, sea cual sea el idioma del sistema.
std::string cm(double v) {
    char buf[32];
    std::snprintf(buf, sizeof buf, "%.2f", v);
    std::string s = buf;
    for (auto& c : s)
        if (c == ',') c = '.';
    return s + "cm";
}

std::string render_ods(const ReportTable& t) {
    const size_t ncols = column_count(t);
    const auto widths = column_chars(t, ncols);

    std::string auto_styles = "<office:automatic-styles>";
    for (size_t i = 0; i < ncols; ++i)
        auto_styles += "<style:style style:name=\"co" + std::to_string(i + 1) +
                       "\" style:family=\"table-column\"><style:table-column-properties style:column-width=\"" +
                       cm(0.22 * static_cast<double>(widths[i] + 3)) + "\"/></style:style>";
    auto_styles +=
        "<style:style style:name=\"ceB\" style:family=\"table-cell\"><style:text-properties fo:font-weight=\"bold\"/></style:style>"
        "<style:style style:name=\"ceR\" style:family=\"table-cell\"><style:paragraph-properties fo:text-align=\"end\"/></style:style>"
        "<style:style style:name=\"ceBR\" style:family=\"table-cell\"><style:paragraph-properties fo:text-align=\"end\"/>"
        "<style:text-properties fo:font-weight=\"bold\"/></style:style>"
        "<style:style style:name=\"ceT\" style:family=\"table-cell\"><style:text-properties fo:font-size=\"14pt\" fo:font-weight=\"bold\"/></style:style>"
        "<style:style style:name=\"ceN\" style:family=\"table-cell\"><style:text-properties fo:font-style=\"italic\" fo:color=\"#6b7280\"/></style:style>"
        "</office:automatic-styles>";

    std::string rows;
    auto cell = [&](const std::string& v, const char* style) {
        if (v.empty()) { rows += "<table:table-cell/>"; return; }
        rows += "<table:table-cell";
        if (style) rows += std::string(" table:style-name=\"") + style + "\"";
        rows += " office:value-type=\"string\"><text:p>" + odf_text(v) + "</text:p></table:table-cell>";
    };
    auto single = [&](const std::string& v, const char* style) {
        rows += "<table:table-row>";
        cell(v, style);
        rows += "</table:table-row>";
    };
    auto empty_row = [&] { rows += "<table:table-row><table:table-cell/></table:table-row>"; };
    auto table_row = [&](const std::vector<std::string>& r, bool bold) {
        rows += "<table:table-row>";
        for (size_t i = 0; i < r.size(); ++i)
            cell(r[i], is_right(t, i) ? (bold ? "ceBR" : "ceR") : (bold ? "ceB" : nullptr));
        if (r.empty()) rows += "<table:table-cell/>";
        rows += "</table:table-row>";
    };
    single(t.title, "ceT");
    if (!t.subtitle.empty()) single(t.subtitle, nullptr);
    empty_row();
    table_row(t.headers, true);
    for (size_t k = 0; k < t.rows.size(); ++k) table_row(t.rows[k], t.bold_row(k));
    if (!t.totals.empty()) table_row(t.totals, true);
    if (!t.notes.empty()) empty_row();
    for (auto& n : t.notes) single(n, "ceN");

    std::string content = std::string(kXmlHead) + "<office:document-content" + kOdfNs + ">" + auto_styles +
                          "<office:body><office:spreadsheet><table:table table:name=\"Informe\">";
    for (size_t i = 0; i < ncols; ++i)
        content += "<table:table-column table:style-name=\"co" + std::to_string(i + 1) + "\"/>";
    if (ncols == 0) content += "<table:table-column/>";
    content += rows + "</table:table></office:spreadsheet></office:body></office:document-content>";

    std::string styles = std::string(kXmlHead) + "<office:document-styles" + kOdfNs + "><office:styles/></office:document-styles>";
    return odf_package("application/vnd.oasis.opendocument.spreadsheet", content, styles);
}

std::string render_odt(const ReportTable& t) {
    const size_t ncols = column_count(t);
    const auto widths = column_chars(t, ncols);
    const double text_w = 21.0 - 4.0;  // A4 vertical con márgenes de 2 cm
    const auto aj = anchos_a4(widths, ancha(widths) ? 96 : 86);

    std::string auto_styles = "<office:automatic-styles>";
    auto_styles += "<style:style style:name=\"Tabla\" style:family=\"table\"><style:table-properties style:width=\"" +
                   cm(text_w) + "\" table:align=\"margins\"/></style:style>";
    for (size_t i = 0; i < ncols; ++i)
        auto_styles += "<style:style style:name=\"Tabla.C" + std::to_string(i + 1) +
                       "\" style:family=\"table-column\"><style:table-column-properties style:rel-column-width=\"" +
                       std::to_string(static_cast<long>(aj[i] * 100)) + "*\"/></style:style>";
    auto_styles +=
        "<style:style style:name=\"Celda\" style:family=\"table-cell\"><style:table-cell-properties "
        "fo:padding=\"0.05cm\" fo:border=\"0.5pt solid #9ca3af\"/></style:style>"
        "<style:style style:name=\"CeldaEnc\" style:family=\"table-cell\"><style:table-cell-properties "
        "fo:background-color=\"#0f766e\" fo:padding=\"0.05cm\" fo:border=\"0.5pt solid #9ca3af\"/></style:style>"
        "<style:style style:name=\"CeldaTot\" style:family=\"table-cell\"><style:table-cell-properties "
        "fo:background-color=\"#f1f5f9\" fo:padding=\"0.05cm\" fo:border=\"0.5pt solid #9ca3af\"/></style:style>"
        "<style:style style:name=\"PTitulo\" style:family=\"paragraph\"><style:paragraph-properties fo:margin-bottom=\"0.1cm\"/>"
        "<style:text-properties fo:font-size=\"16pt\" fo:font-weight=\"bold\" fo:color=\"#0f766e\"/></style:style>"
        "<style:style style:name=\"PSub\" style:family=\"paragraph\"><style:paragraph-properties fo:margin-bottom=\"0.4cm\"/>"
        "<style:text-properties fo:font-size=\"10pt\" fo:color=\"#6b7280\"/></style:style>"
        "<style:style style:name=\"P\" style:family=\"paragraph\"><style:text-properties fo:font-size=\"9pt\"/></style:style>"
        "<style:style style:name=\"PR\" style:family=\"paragraph\"><style:paragraph-properties fo:text-align=\"end\"/>"
        "<style:text-properties fo:font-size=\"9pt\"/></style:style>"
        "<style:style style:name=\"PB\" style:family=\"paragraph\"><style:text-properties fo:font-size=\"9pt\" fo:font-weight=\"bold\"/></style:style>"
        "<style:style style:name=\"PBR\" style:family=\"paragraph\"><style:paragraph-properties fo:text-align=\"end\"/>"
        "<style:text-properties fo:font-size=\"9pt\" fo:font-weight=\"bold\"/></style:style>"
        "<style:style style:name=\"PEnc\" style:family=\"paragraph\"><style:text-properties fo:font-size=\"9pt\" fo:font-weight=\"bold\" fo:color=\"#ffffff\"/></style:style>"
        "<style:style style:name=\"PEncR\" style:family=\"paragraph\"><style:paragraph-properties fo:text-align=\"end\"/>"
        "<style:text-properties fo:font-size=\"9pt\" fo:font-weight=\"bold\" fo:color=\"#ffffff\"/></style:style>"
        "<style:style style:name=\"PNota\" style:family=\"paragraph\"><style:text-properties fo:font-size=\"9pt\" "
        "fo:font-style=\"italic\" fo:color=\"#6b7280\"/></style:style>"
        "<style:style style:name=\"PC\" style:family=\"paragraph\"><style:paragraph-properties fo:text-align=\"center\"/></style:style>"
        "<style:style style:name=\"PG\" style:family=\"paragraph\"><style:text-properties fo:font-size=\"6pt\" "
        "fo:color=\"#0f766e\"/></style:style>"
        "</office:automatic-styles>";

    std::string body = "<text:p text:style-name=\"PTitulo\">" + odf_text(t.title) + "</text:p>";
    if (!t.subtitle.empty()) body += "<text:p text:style-name=\"PSub\">" + odf_text(t.subtitle) + "</text:p>";
    if (ncols > 0) {
        body += "<table:table table:name=\"Informe\" table:style-name=\"Tabla\">";
        for (size_t i = 0; i < ncols; ++i)
            body += "<table:table-column table:style-name=\"Tabla.C" + std::to_string(i + 1) + "\"/>";
        // kind: 0 fila normal, 1 encabezado, 2 totales.
        auto row = [&](const std::vector<std::string>& r, int kind) {
            body += "<table:table-row>";
            for (size_t i = 0; i < ncols; ++i) {
                const bool rr = is_right(t, i);
                const char* cs = kind == 1 ? "CeldaEnc" : kind == 2 ? "CeldaTot" : "Celda";
                const char* ps = kind == 1 ? (rr ? "PEncR" : "PEnc")
                                 : kind >= 2 ? (rr ? "PBR" : "PB")  // 3: fila en negrita sin fondo
                                 : static_cast<int>(i) == t.bar_column ? "PG"
                                             : (rr ? "PR" : "P");
                body += std::string("<table:table-cell table:style-name=\"") + cs +
                        "\" office:value-type=\"string\"><text:p text:style-name=\"" + ps + "\">" +
                        odf_text(cell_at(r, i)) + "</text:p></table:table-cell>";
            }
            body += "</table:table-row>";
        };
        body += "<table:table-header-rows>";
        row(t.headers, 1);
        body += "</table:table-header-rows>";
        size_t img_n = 0;
        auto image_row = [&](const ReportTable::Image& im) {
            const size_t n = ++img_n;
            const auto [w, h] = image_px(im, (text_w - 0.4) / 2.54 * 96);  // cm → píxeles
            auto to_cm = [](double px) { return cm(px / 96 * 2.54); };
            body += "<table:table-row><table:table-cell table:style-name=\"Celda\" table:number-columns-spanned=\"" +
                    std::to_string(ncols) + "\" office:value-type=\"string\"><text:p text:style-name=\"PC\">"
                    "<draw:frame draw:name=\"Gráfico " + std::to_string(n) + "\" text:anchor-type=\"as-char\" svg:width=\"" +
                    to_cm(w) + "\" svg:height=\"" + to_cm(h) + "\"><draw:image xlink:href=\"Pictures/grafico" +
                    std::to_string(n) + ".png\" xlink:type=\"simple\" xlink:show=\"embed\" xlink:actuate=\"onLoad\"/>"
                    "</draw:frame></text:p></table:table-cell>";
            for (size_t i = 1; i < ncols; ++i) body += "<table:covered-table-cell/>";
            body += "</table:table-row>";
        };
        for (size_t k = 0; k < t.rows.size(); ++k) {
            row(t.rows[k], t.bold_row(k) ? 3 : 0);
            for (auto& im : t.images)
                if (im.row == k) image_row(im);
        }
        if (!t.totals.empty()) row(t.totals, 2);
        body += "</table:table>";
    }
    if (!t.notes.empty()) body += "<text:p/>";
    for (auto& n : t.notes) body += "<text:p text:style-name=\"PNota\">" + odf_text(n) + "</text:p>";

    std::string content = std::string(kXmlHead) + "<office:document-content" + kOdfNs + ">" + auto_styles +
                          "<office:body><office:text>" + body + "</office:text></office:body></office:document-content>";

    // Página A4 vertical con márgenes de 2 cm.
    std::string styles = std::string(kXmlHead) + "<office:document-styles" + kOdfNs + "><office:styles/>"
        "<office:automatic-styles><style:page-layout style:name=\"Pagina\"><style:page-layout-properties "
        "fo:page-width=\"" + cm(21.0) + "\" fo:page-height=\"" + cm(29.7) +
        "\" style:print-orientation=\"portrait\" fo:margin-top=\"2cm\" fo:margin-bottom=\"2cm\" fo:margin-left=\"2cm\" fo:margin-right=\"2cm\"/>"
        "</style:page-layout></office:automatic-styles>"
        "<office:master-styles><style:master-page style:name=\"Standard\" style:page-layout-name=\"Pagina\"/>"
        "</office:master-styles></office:document-styles>";
    return odf_package("application/vnd.oasis.opendocument.text", content, styles, t.images);
}

}  // namespace

// --- Exportación ------------------------------------------------------------

// Sangría de la primera columna según row_levels: espacios normales en texto y CSV
// (alinean en letra de ancho fijo) y espacios largos (U+2003) en el resto, que no se
// pierden al abrir el archivo en Excel, Word, LibreOffice o el navegador.
static ReportTable with_indent(const ReportTable& t, ReportFormat f) {
    ReportTable c = t;
    const bool plain = f == ReportFormat::Text || f == ReportFormat::Csv;
    const std::string step = plain ? "    " : "\u2003\u2003";
    for (size_t k = 0; k < c.rows.size() && k < c.row_levels.size(); ++k) {
        if (c.rows[k].empty() || c.row_levels[k] <= 0) continue;
        std::string pre;
        for (int i = 0; i < c.row_levels[k]; ++i) pre += step;
        c.rows[k][0] = pre + c.rows[k][0];
    }
    c.row_levels.clear();
    return c;
}

// Barra de [cells] caracteres de ancho como máximo, con bloques (y octavos para el final).
static std::string bar_text(double frac, int cells) {
    if (frac < 0) return "";
    static const char* partes[] = {"", "\u258F", "\u258E", "\u258D", "\u258C", "\u258B", "\u258A", "\u2589"};
    const int octavos = static_cast<int>(std::lround(std::min(frac, 1.0) * cells * 8));
    std::string o;
    for (int i = 0; i < octavos / 8; ++i) o += "\u2588";
    o += partes[octavos % 8];
    if (o.empty() && frac > 0) o = "\u258F";  // algo que no es cero se ve siempre
    return o;
}

// Columna de barras (ver ReportTable::row_bar). Excel, Calc y CSV solo llevan las cifras.
static ReportTable with_bars(const ReportTable& t, ReportFormat f) {
    ReportTable c = t;
    const bool imagenes = !c.images.empty() &&
        (f == ReportFormat::Docx || f == ReportFormat::Odt || f == ReportFormat::Rtf || f == ReportFormat::Html);
    if (f == ReportFormat::Xlsx || f == ReportFormat::Ods || f == ReportFormat::Csv || imagenes) {
        c.row_bar.clear();  // con los gráficos de verdad no hace falta la columna de barras
        return c;
    }
    c.bar_column = static_cast<int>(c.headers.size());
    c.headers.push_back(c.bar_header);
    c.right_align.resize(c.headers.size() - 1, false);
    c.right_align.push_back(false);
    for (size_t k = 0; k < c.rows.size(); ++k) {
        c.rows[k].resize(c.headers.size() - 1);
        // En texto, 20 caracteres; en Word, Writer y RTF, 12 (los bloques son más anchos que las letras).
        c.rows[k].push_back(k < c.row_bar.size() ? bar_text(c.row_bar[k], f == ReportFormat::Text ? 20 : 12) : "");
    }
    if (!c.totals.empty()) {
        c.totals.resize(c.headers.size() - 1);
        c.totals.push_back("");
    }
    return c;
}

std::string render_report(const ReportTable& t0, ReportFormat f) {
    if (!t0.row_levels.empty()) return render_report(with_indent(t0, f), f);
    if (!t0.row_bar.empty() && t0.bar_column < 0) return render_report(with_bars(t0, f), f);
    const ReportTable& t = t0;
    switch (f) {
        case ReportFormat::Xlsx: return render_xlsx(t);
        case ReportFormat::Docx: return render_docx(t);
        case ReportFormat::Ods: return render_ods(t);
        case ReportFormat::Odt: return render_odt(t);
        default: break;
    }
    std::string out;
    auto right = [&](size_t i) { return i < t.right_align.size() && t.right_align[i]; };
    switch (f) {
        case ReportFormat::Html: {
            out += "<!DOCTYPE html>\n<html lang=\"es\"><head><meta charset=\"utf-8\">\n<title>" + html_escape(t.title) +
                   "</title>\n<style>body{font-family:Segoe UI,Arial,sans-serif;margin:24px;color:#1f2937}"
                   "h1{font-size:20px;margin:0}p.sub{color:#6b7280;margin:4px 0 16px}"
                   "table{border-collapse:collapse;font-size:13px}th,td{padding:4px 10px;border-bottom:1px solid #e5e7eb}"
                   "th{background:#0F766E;color:#fff;text-align:left}td.r,th.r{text-align:right}"
                   "tr:nth-child(even) td{background:#f8fafc}tfoot td{font-weight:600;border-top:2px solid #0F766E}tr.b td{font-weight:600}"
                   "p.note{color:#6b7280;font-size:12px}td.g{min-width:210px}"
                   "div.g{height:12px;background:#0F766E;border-radius:2px}tr.i td{text-align:center;background:#fff;padding:8px}"
                   "</style></head><body>\n";
            out += "<h1>" + html_escape(t.title) + "</h1>\n<p class=\"sub\">" + html_escape(t.subtitle) + "</p>\n<table>\n<thead><tr>";
            for (size_t i = 0; i < t.headers.size(); ++i)
                out += std::string("<th") + (right(i) ? " class=\"r\"" : "") + ">" + html_escape(t.headers[i]) + "</th>";
            out += "</tr></thead>\n<tbody>\n";
            for (size_t k = 0; k < t.rows.size(); ++k) {
                auto& r = t.rows[k];
                out += t.bold_row(k) ? "<tr class=\"b\">" : "<tr>";
                for (size_t i = 0; i < r.size(); ++i) {
                    if (static_cast<int>(i) == t.bar_column) {
                        // Barra de verdad (hasta 200 píxeles) en vez de los bloques de texto.
                        const double fr = k < t.row_bar.size() ? t.row_bar[k] : -1;
                        out += "<td class=\"g\">";
                        if (fr >= 0) {
                            char w[32];
                            std::snprintf(w, sizeof w, "%.1f", std::max(fr > 0 ? 1.0 : 0.0, fr * 200));
                            out += std::string("<div class=\"g\" style=\"width:") + w + "px\"></div>";
                        }
                        out += "</td>";
                        continue;
                    }
                    out += std::string("<td") + (right(i) ? " class=\"r\"" : "") + ">" + html_escape(r[i]) + "</td>";
                }
                out += "</tr>\n";
                for (auto& im : t.images) {
                    if (im.row != k) continue;
                    const auto [w, h] = image_px(im, 900);
                    char sz[64];
                    std::snprintf(sz, sizeof sz, "width:%.0fpx;height:%.0fpx", w, h);
                    out += "<tr class=\"i\"><td colspan=\"" + std::to_string(t.headers.size()) +
                           "\"><img alt=\"Gráfico\" style=\"" + sz + ";max-width:100%;height:auto\" src=\"data:image/png;base64," +
                           base64(im.png) + "\"></td></tr>\n";
                }
            }
            out += "</tbody>\n";
            if (!t.totals.empty()) {
                out += "<tfoot><tr>";
                for (size_t i = 0; i < t.totals.size(); ++i)
                    out += std::string("<td") + (right(i) ? " class=\"r\"" : "") + ">" + html_escape(t.totals[i]) + "</td>";
                out += "</tr></tfoot>\n";
            }
            out += "</table>\n";
            for (auto& n : t.notes) out += "<p class=\"note\">" + html_escape(n) + "</p>\n";
            out += "</body></html>\n";
            break;
        }
        case ReportFormat::Csv: {
            out += "\xEF\xBB\xBF";  // BOM: Excel abre el CSV con las tildes bien
            auto line = [&](const std::vector<std::string>& r) {
                for (size_t i = 0; i < r.size(); ++i) out += (i ? ";" : "") + csv_field(r[i]);
                out += "\r\n";
            };
            line(t.headers);
            for (auto& r : t.rows) line(r);
            if (!t.totals.empty()) line(t.totals);
            break;
        }
        case ReportFormat::Text: {
            std::vector<size_t> w(t.headers.size(), 0);
            auto measure = [&](const std::vector<std::string>& r) {
                for (size_t i = 0; i < r.size() && i < w.size(); ++i) w[i] = std::max(w[i], display_width(r[i]));
            };
            measure(t.headers);
            for (auto& r : t.rows) measure(r);
            if (!t.totals.empty()) measure(t.totals);
            auto line = [&](const std::vector<std::string>& r) {
                std::string l;
                for (size_t i = 0; i < r.size() && i < w.size(); ++i) l += (i ? "  " : "") + pad(r[i], w[i], right(i));
                while (!l.empty() && l.back() == ' ') l.pop_back();
                out += l + "\r\n";
            };
            out += t.title + "\r\n" + t.subtitle + "\r\n\r\n";
            line(t.headers);
            size_t total_w = 0;
            for (auto x : w) total_w += x + 2;
            out += std::string(total_w > 2 ? total_w - 2 : 0, '-') + "\r\n";
            for (auto& r : t.rows) line(r);
            if (!t.totals.empty()) {
                out += std::string(total_w > 2 ? total_w - 2 : 0, '-') + "\r\n";
                line(t.totals);
            }
            for (auto& n : t.notes) out += "\r\n" + n;
            out += "\r\n";
            break;
        }
        case ReportFormat::Rtf: {
            // Ancho de cada columna según lo que lleva; si la tabla es ancha (como en Word), la hoja va en
            // horizontal, y si aun así no cabe, las columnas se estrechan para que quepa (A4, márgenes de 2 cm).
            const size_t ncols = column_count(t);
            const auto chars = column_chars(t, ncols);
            const bool wide = ancha(chars);
            const int util = 11906 - 2 * 1134;
            const auto aj = anchos_a4(chars, wide ? 96 : 86);
            double suma = 0;
            for (auto x : aj) suma += x;
            std::vector<int> tw(ncols);
            for (size_t i = 0; i < ncols; ++i) tw[i] = suma > 0 ? static_cast<int>(util * aj[i] / suma) : util;
            out += std::string("{\\rtf1\\ansi\\ansicpg1252\\deff0{\\fonttbl{\\f0\\fswiss Segoe UI;}}"
                               "{\\colortbl;\\red15\\green118\\blue110;}\\f0") +
                   (wide ? "\\fs16\n" : "\\fs18\n");
            out += "\\paperw11906\\paperh16838\\margl1134\\margr1134\\margt1134\\margb1134\n";
            out += "{\\b\\fs28 " + rtf_escape(t.title) + "}\\par\n" + rtf_escape(t.subtitle) + "\\par\\par\n";
            auto row = [&](const std::vector<std::string>& r, bool bold) {
                out += "\\trowd\\trgaph80";
                int x = 0;
                for (size_t i = 0; i < r.size(); ++i) {
                    x += i < tw.size() ? tw[i] : 1800;
                    out += "\\clbrdrb\\brdrs\\brdrw10\\cellx" + std::to_string(x);
                }
                out += "\n";
                for (size_t i = 0; i < r.size(); ++i)
                    out += std::string("\\pard\\intbl") + (right(i) ? "\\qr" : "") + (bold ? "{\\b " : "{") +
                           (static_cast<int>(i) == t.bar_column && &r != &t.headers ? "\\cf1\\fs12 " : "") + rtf_escape(r[i]) + "}\\cell ";
                out += "\\row\n";
            };
            static const char* hexd = "0123456789abcdef";
            auto image_row = [&](const ReportTable::Image& im) {
                const auto [w, h] = image_px(im, (util - 200) / 15.0);
                out += "\\trowd\\trgaph80\\cellx" + std::to_string(util) + "\n\\pard\\intbl\\qc{\\pict\\pngblip\\picw" +
                       std::to_string(im.width) + "\\pich" + std::to_string(im.height) + "\\picwgoal" +
                       std::to_string(static_cast<int>(w * 15)) + "\\pichgoal" + std::to_string(static_cast<int>(h * 15)) + "\n";
                for (size_t i = 0; i < im.png.size(); ++i) {
                    const auto c = static_cast<unsigned char>(im.png[i]);
                    out += hexd[c >> 4];
                    out += hexd[c & 15];
                    if (i % 64 == 63) out += "\n";
                }
                out += "}\\cell\\row\n";
            };
            row(t.headers, true);
            for (size_t k = 0; k < t.rows.size(); ++k) {
                row(t.rows[k], t.bold_row(k));
                for (auto& im : t.images)
                    if (im.row == k) image_row(im);
            }
            if (!t.totals.empty()) row(t.totals, true);
            out += "\\pard\\par\n";
            for (auto& n : t.notes) out += "{\\i " + rtf_escape(n) + "}\\par\n";
            out += "}\n";
            break;
        }
        default: break;  // formatos ZIP: ya resueltos arriba
    }
    return out;
}

void save_report(const ReportTable& t, ReportFormat f, const std::string& path) {
    std::ofstream o(ruta_utf8(path), std::ios::binary | std::ios::trunc);
    if (!o) throw std::runtime_error(tr("No se pudo crear el informe: ") + path);
    o << render_report(t, f);
}

}  // namespace totalteca
