// TotalTeca 2026 – informes.
#include "totalteca/report.hpp"

#include <algorithm>
#include <cctype>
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
    return s + " %";
}

std::string size_note(const TextOptions& txt) {
    return txt.size_base == SizeBase::Decimal
               ? "Tamaños en unidades decimales, como las indica el fabricante (1 GB = 1.000.000.000 bytes)."
               : "Tamaños en unidades binarias, como las muestra Windows (1 GB = 1.073.741.824 bytes).";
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
    if (is_dir) return "Carpeta";
    std::string up;
    for (char c : ext) up += static_cast<char>(c >= 'a' && c <= 'z' ? c - 32 : c);
    switch (category_of(ext)) {
        case FileCategory::Music: return "Audio " + up;
        case FileCategory::Image: return "Imagen " + up;
        case FileCategory::Video: return "Vídeo " + up;
        case FileCategory::Archive: return "Comprimido " + up;
        case FileCategory::Document: return "Documento " + up;
        case FileCategory::Text: return "Texto " + up;
        case FileCategory::Source: return "Código " + up;
        case FileCategory::Executable: return "Aplicación " + up;
        default: return up.empty() ? "Archivo" : "Archivo " + up;
    }
}

// --- Informes ---------------------------------------------------------------

ReportTable report_units(Catalog& cat, const UnitsReportOptions& opt, const TextOptions& txt) {
    ReportTable t;
    t.title = "Informe por unidades";
    t.subtitle = "Generado el " + today_label(txt) + " por TotalTeca 2026";
    t.headers = {"Grupo", "Unidad", "Código", "Ubicación", "Sistema", "Capacidad", "Usado", "Libre", "% usado",
                 "Carpetas", "Archivos", "Catalogada"};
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
    int64_t tc = 0, tu = 0, tf = 0, tfo = 0, tfi = 0;
    int n = 0;
    std::string last_group;
    for (auto& u : cat.units()) {
        if (opt.group_id && !allowed.count(u.id)) continue;
        int64_t folders = counts.count(u.id) ? counts[u.id].first : 0;
        int64_t files = counts.count(u.id) ? counts[u.id].second : 0;
        std::string g = unit_group.count(u.id) ? unit_group[u.id] : "";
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
                          human_size(u.capacity, txt.size_base, txt.numbers),
                          human_size(u.used, txt.size_base, txt.numbers),
                          human_size(u.free_space, txt.size_base, txt.numbers), pct(u.used, u.capacity, txt.numbers),
                          group_thousands(folders, txt.numbers), group_thousands(files, txt.numbers),
                          format_date(when, txt.date_format)});
        tc += u.capacity;
        tu += u.used;
        tf += u.free_space;
        tfo += folders;
        tfi += files;
        ++n;
    }
    t.totals = {"Total", std::to_string(n) + (n == 1 ? " unidad" : " unidades"), "", "", "",
                human_size(tc, txt.size_base, txt.numbers), human_size(tu, txt.size_base, txt.numbers),
                human_size(tf, txt.size_base, txt.numbers), pct(tu, tc, txt.numbers),
                group_thousands(tfo, txt.numbers), group_thousands(tfi, txt.numbers), ""};
    t.notes.push_back(size_note(txt));
    return t;
}

ReportTable report_listing(Catalog& cat, const ListingOptions& opt, const TextOptions& txt) {
    ReportTable t;
    auto u = cat.unit(opt.unit_id);
    if (!u) throw std::runtime_error("La unidad no existe en el catálogo.");
    t.title = "Lista de archivos";
    t.subtitle = "Generado el " + today_label(txt) + " por TotalTeca 2026";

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
            std::string la = a->name, lb = b->name;
            for (auto& c : la) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
            for (auto& c : lb) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
            return la < lb;
        });
    };
    std::set<int64_t> only(opt.only_ids.begin(), opt.only_ids.end());

    std::string base_label = u->name + ":\\";
    if (opt.folder_id && by_id.count(*opt.folder_id)) base_label = cat.path_of(*opt.folder_id);
    t.subtitle += " · " + base_label + (opt.recursive ? " (con subcarpetas)" : "");

    t.headers.push_back("Nombre");
    t.right_align.push_back(false);
    if (opt.col_path) { t.headers.push_back("Carpeta"); t.right_align.push_back(false); }
    if (opt.col_size) { t.headers.push_back("Tamaño"); t.right_align.push_back(true); }
    if (opt.col_type) { t.headers.push_back("Tipo"); t.right_align.push_back(false); }
    if (opt.col_date) { t.headers.push_back("Fecha"); t.right_align.push_back(false); }

    int64_t total = 0, nfiles = 0, nfolders = 0;
    std::function<void(std::vector<const Entry*>, const std::string&)> walk =
        [&](std::vector<const Entry*> level, const std::string& folder) {
            sort_level(level);
            for (const Entry* e : level) {
                bool include = only.empty() || only.count(e->id);
                if (include) {
                    std::string name = txtf(e->name, txt);
                    if (e->is_dir && opt.folders_uppercase) name = apply_case(name, CaseMode::Upper);
                    std::vector<std::string> row{name};
                    if (opt.col_path) row.push_back(txtf(folder, txt));
                    if (opt.col_size) row.push_back(human_size(e->size, txt.size_base, txt.numbers));
                    if (opt.col_type) row.push_back(type_label(e->ext, e->is_dir));
                    if (opt.col_date) row.push_back(format_date(e->mtime, txt.date_format));
                    t.rows.push_back(std::move(row));
                    if (e->is_dir) ++nfolders;
                    else { ++nfiles; total += e->size; }
                }
                if (opt.recursive && e->is_dir && children.count(e->id))
                    walk(children[e->id], folder.empty() ? e->name : folder + "\\" + e->name);
            }
        };
    if (opt.folder_id) walk(children[*opt.folder_id], "");
    else walk(roots, "");

    t.totals.assign(t.headers.size(), "");
    t.totals[0] = "Total: " + group_thousands(nfolders, txt.numbers) + " carpetas, " +
                  group_thousands(nfiles, txt.numbers) + " archivos";
    if (opt.col_size) {
        size_t idx = 1 + (opt.col_path ? 1 : 0);
        t.totals[idx] = human_size(total, txt.size_base, txt.numbers);
    }
    t.notes.push_back(size_note(txt));
    return t;
}

ReportTable report_space(Catalog& cat, const TextOptions& txt) {
    ReportTable t;
    t.title = "Espacio en las unidades";
    t.subtitle = "Generado el " + today_label(txt) + " por TotalTeca 2026";
    t.headers = {"Unidad", "Capacidad", "Usado", "Libre", "% usado"};
    t.right_align = {false, true, true, true, true};
    int64_t tc = 0, tu = 0, tf = 0;
    for (auto& u : cat.units()) {
        t.rows.push_back({txtf(u.name, txt), human_size(u.capacity, txt.size_base, txt.numbers),
                          human_size(u.used, txt.size_base, txt.numbers),
                          human_size(u.free_space, txt.size_base, txt.numbers), pct(u.used, u.capacity, txt.numbers)});
        tc += u.capacity;
        tu += u.used;
        tf += u.free_space;
    }
    t.totals = {"Total", human_size(tc, txt.size_base, txt.numbers), human_size(tu, txt.size_base, txt.numbers),
                human_size(tf, txt.size_base, txt.numbers), pct(tu, tc, txt.numbers)};
    t.notes.push_back(size_note(txt));
    t.notes.push_back("«Usado» es lo que ocupan los archivos en la unidad, no lo que ocupa el catálogo.");
    return t;
}

// --- Exportación ------------------------------------------------------------

std::string render_report(const ReportTable& t, ReportFormat f) {
    std::string out;
    auto right = [&](size_t i) { return i < t.right_align.size() && t.right_align[i]; };
    switch (f) {
        case ReportFormat::Html: {
            out += "<!DOCTYPE html>\n<html lang=\"es\"><head><meta charset=\"utf-8\">\n<title>" + html_escape(t.title) +
                   "</title>\n<style>body{font-family:Segoe UI,Arial,sans-serif;margin:24px;color:#1f2937}"
                   "h1{font-size:20px;margin:0}p.sub{color:#6b7280;margin:4px 0 16px}"
                   "table{border-collapse:collapse;font-size:13px}th,td{padding:4px 10px;border-bottom:1px solid #e5e7eb}"
                   "th{background:#0F766E;color:#fff;text-align:left}td.r,th.r{text-align:right}"
                   "tr:nth-child(even) td{background:#f8fafc}tfoot td{font-weight:600;border-top:2px solid #0F766E}"
                   "p.note{color:#6b7280;font-size:12px}</style></head><body>\n";
            out += "<h1>" + html_escape(t.title) + "</h1>\n<p class=\"sub\">" + html_escape(t.subtitle) + "</p>\n<table>\n<thead><tr>";
            for (size_t i = 0; i < t.headers.size(); ++i)
                out += std::string("<th") + (right(i) ? " class=\"r\"" : "") + ">" + html_escape(t.headers[i]) + "</th>";
            out += "</tr></thead>\n<tbody>\n";
            for (auto& r : t.rows) {
                out += "<tr>";
                for (size_t i = 0; i < r.size(); ++i)
                    out += std::string("<td") + (right(i) ? " class=\"r\"" : "") + ">" + html_escape(r[i]) + "</td>";
                out += "</tr>\n";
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
            out += "{\\rtf1\\ansi\\ansicpg1252\\deff0{\\fonttbl{\\f0\\fswiss Segoe UI;}}\\f0\\fs20\n";
            out += "{\\b\\fs28 " + rtf_escape(t.title) + "}\\par\n" + rtf_escape(t.subtitle) + "\\par\\par\n";
            auto row = [&](const std::vector<std::string>& r, bool bold) {
                out += "\\trowd\\trgaph80";
                int x = 0;
                for (size_t i = 0; i < r.size(); ++i) {
                    x += 1800;
                    out += "\\clbrdrb\\brdrs\\brdrw10\\cellx" + std::to_string(x);
                }
                out += "\n";
                for (size_t i = 0; i < r.size(); ++i)
                    out += std::string("\\pard\\intbl") + (right(i) ? "\\qr" : "") + (bold ? "{\\b " : "{") +
                           rtf_escape(r[i]) + "}\\cell ";
                out += "\\row\n";
            };
            row(t.headers, true);
            for (auto& r : t.rows) row(r, false);
            if (!t.totals.empty()) row(t.totals, true);
            out += "\\pard\\par\n";
            for (auto& n : t.notes) out += "{\\i " + rtf_escape(n) + "}\\par\n";
            out += "}\n";
            break;
        }
    }
    return out;
}

void save_report(const ReportTable& t, ReportFormat f, const std::string& path) {
    std::ofstream o(path, std::ios::binary | std::ios::trunc);
    if (!o) throw std::runtime_error("No se pudo crear el informe: " + path);
    o << render_report(t, f);
}

}  // namespace totalteca
