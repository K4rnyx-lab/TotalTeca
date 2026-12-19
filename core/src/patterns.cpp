// TotalTeca 2026 – filtro de archivos por nombre o extensión, como en Windows.
#include "totalteca/patterns.hpp"
#include "totalteca/idioma.hpp"

#include <sqlite3.h>

#include <cstdint>

#include "totalteca/analysis.hpp"
#include "totalteca/text.hpp"

namespace totalteca {

namespace {

bool has_wild(const std::string& s) { return s.find_first_of("*?") != std::string::npos; }

std::vector<uint32_t> cps(const std::string& s) {
    std::vector<uint32_t> out;
    for (size_t i = 0; i < s.size();) {
        unsigned char c = static_cast<unsigned char>(s[i]);
        int n = c < 0x80 ? 1 : (c >> 5) == 6 ? 2 : (c >> 4) == 14 ? 3 : (c >> 3) == 30 ? 4 : 1;
        uint32_t v = n == 1 ? c : n == 2 ? (c & 0x1F) : n == 3 ? (c & 0x0F) : (c & 0x07);
        for (int k = 1; k < n && i + k < s.size(); ++k) v = (v << 6) | (static_cast<unsigned char>(s[i + k]) & 0x3F);
        out.push_back(v);
        i += n;
    }
    return out;
}

std::string sql_quote(const std::string& s) {
    std::string q = "'";
    for (char c : s) {
        q += c;
        if (c == '\'') q += '\'';
    }
    return q + "'";
}

// Para GLOB de SQLite: «[» abre una clase; se escribe como [[].
std::string glob_escape(const std::string& s) {
    std::string out;
    for (char c : s) {
        if (c == '[') out += "[[]";
        else out += c;
    }
    return out;
}

// Normaliza un patrón escrito por el usuario. «*.*» = todo; sin comodín ni punto = extensión.
std::string normalize(std::string p, bool from_field) {
    if (p == "*.*") return "*";
    if (from_field && !has_wild(p)) {
        if (p.find('.') == std::string::npos) p = "*." + p;
        else if (p[0] == '.') p = "*" + p;
    }
    return fold_name(p);
}

void add(NameFilter& f, std::string tok, bool from_field) {
    bool neg = false;
    if (tok.size() > 1 && tok[0] == '-') {
        neg = true;
        tok.erase(0, 1);
    }
    if (tok.empty()) return;
    std::string p = normalize(tok, from_field);
    auto& v = neg ? f.exclude : f.include;
    for (auto& x : v)
        if (x == p) return;
    v.push_back(p);
}

// Condición de un patrón (ya plegado).
std::string one(const std::string& p, const std::string& name_col, const std::string& ext_col) {
    if (p == "*") return "1";
    if (p.rfind("*.", 0) == 0) {
        const std::string rest = p.substr(2);
        if (rest.find_first_of(".[*") == std::string::npos) {
            if (rest.find('?') == std::string::npos) return "lower(" + ext_col + ")=" + sql_quote(rest);
            return "lower(" + ext_col + ") GLOB " + sql_quote(rest);
        }
    }
    return "tt_fold(" + name_col + ") GLOB " + sql_quote(glob_escape(p));
}

std::string any_of(const std::vector<std::string>& pats, const std::string& name_col, const std::string& ext_col,
                   const std::vector<std::string>& exts = {}) {
    std::string s;
    if (!exts.empty()) {
        s = "lower(" + ext_col + ") IN (";
        for (size_t i = 0; i < exts.size(); ++i) s += (i ? "," : "") + sql_quote(exts[i]);
        s += ")";
    }
    for (auto& p : pats) s += (s.empty() ? "" : " OR ") + one(p, name_col, ext_col);
    return "(" + s + ")";
}

}  // namespace

bool glob_match(const std::string& pattern, const std::string& text) {
    const auto p = cps(pattern), t = cps(text);
    size_t i = 0, j = 0, star = SIZE_MAX, mark = 0;
    while (j < t.size()) {
        if (i < p.size() && (p[i] == '?' || p[i] == t[j])) {
            ++i;
            ++j;
        } else if (i < p.size() && p[i] == '*') {
            star = i++;
            mark = j;
        } else if (star != SIZE_MAX) {
            i = star + 1;
            j = ++mark;
        } else {
            return false;
        }
    }
    while (i < p.size() && p[i] == '*') ++i;
    return i == p.size();
}

bool NameFilter::matches(const std::string& name) const {
    if (empty()) return true;
    const std::string n = fold_name(name);
    // «*.» = sin extensión (como en Windows), igual que en SQL (ext vacía).
    auto cumple = [&](const std::string& p) { return p == "*." ? extension_of(name).empty() : glob_match(p, n); };
    if (!include.empty()) {
        bool any = false;
        for (auto& p : include)
            if (cumple(p)) {
                any = true;
                break;
            }
        if (!any) return false;
    }
    for (auto& p : exclude)
        if (cumple(p)) return false;
    return true;
}

std::string NameFilter::sql(const std::string& name_col, const std::string& ext_col, const std::string& dir_col,
                            bool keep_folders, const std::vector<std::string>& also_exts) const {
    std::string s;
    if (!include.empty() || !also_exts.empty()) {
        const std::string c = any_of(include, name_col, ext_col, also_exts);
        s += keep_folders ? " AND (" + dir_col + "=1 OR " + c + ")" : " AND " + dir_col + "=0 AND " + c;
    }
    if (!exclude.empty()) s += " AND (" + dir_col + "=1 OR NOT " + any_of(exclude, name_col, ext_col) + ")";
    return s;
}

std::string NameFilter::describe() const {
    std::string s;
    for (auto& p : include) s += (s.empty() ? "" : ", ") + p;
    if (!exclude.empty()) {
        s += s.empty() ? tr("Excepto ") : tr("; excepto ");
        for (size_t i = 0; i < exclude.size(); ++i) s += (i ? ", " : "") + exclude[i];
    }
    return s;
}

NameFilter parse_name_filter(const std::string& text) {
    NameFilter f;
    std::string tok;
    bool quoted = false;
    for (size_t i = 0; i <= text.size(); ++i) {
        const char c = i < text.size() ? text[i] : ' ';
        if (c == '"') {
            quoted = !quoted;
            continue;
        }
        if (!quoted && (c == ',' || c == ';' || c == ' ' || c == '\t' || c == '\n' || c == '\r')) {
            add(f, tok, true);
            tok.clear();
        } else {
            tok += c;
        }
    }
    return f;
}

std::string take_name_patterns(const std::string& query, NameFilter& f) {
    std::string rest;
    size_t i = 0;
    while (i < query.size()) {
        if (query[i] == ' ' || query[i] == '\t') {
            ++i;
            continue;
        }
        size_t start = i;
        // Un token: hasta el siguiente espacio fuera de comillas.
        bool quoted = false;
        while (i < query.size() && (quoted || (query[i] != ' ' && query[i] != '\t'))) {
            if (query[i] == '"') quoted = !quoted;
            ++i;
        }
        std::string tok = query.substr(start, i - start);
        std::string bare = tok[0] == '-' ? tok.substr(1) : tok;
        const bool pattern = bare.find('"') == std::string::npos && has_wild(bare) && bare.find('.') != std::string::npos;
        if (pattern) add(f, tok, false);
        else rest += (rest.empty() ? "" : " ") + tok;
    }
    return rest;
}

void register_fold_function(void* db) {
    sqlite3_create_function(
        static_cast<sqlite3*>(db), "tt_fold", 1, SQLITE_UTF8 | SQLITE_DETERMINISTIC, nullptr,
        [](sqlite3_context* ctx, int, sqlite3_value** argv) {
            const unsigned char* t = sqlite3_value_text(argv[0]);
            if (!t) {
                sqlite3_result_null(ctx);
                return;
            }
            std::string r = fold_name(reinterpret_cast<const char*>(t));
            sqlite3_result_text(ctx, r.c_str(), static_cast<int>(r.size()), SQLITE_TRANSIENT);
        },
        nullptr, nullptr);
}

}  // namespace totalteca
