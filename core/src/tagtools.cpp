// TotalTeca 2026 – herramientas de etiquetado y renombrado (fase 2).
#include "totalteca/tagtools.hpp"

#include <algorithm>
#include <cstdint>
#include <cstring>
#include <exception>
#include <memory>
#include <regex>
#include <set>
#include <utility>

namespace totalteca {

namespace {

// --- UTF-8 ------------------------------------------------------------------

std::u32string decode(const std::string& s) {
    std::u32string out;
    out.reserve(s.size());
    for (size_t i = 0; i < s.size();) {
        unsigned char c = static_cast<unsigned char>(s[i]);
        char32_t cp;
        size_t n;
        if (c < 0x80) { cp = c; n = 1; }
        else if ((c >> 5) == 6 && i + 1 < s.size()) { cp = ((c & 0x1Fu) << 6) | (s[i + 1] & 0x3Fu); n = 2; }
        else if ((c >> 4) == 14 && i + 2 < s.size()) { cp = ((c & 0x0Fu) << 12) | ((s[i + 1] & 0x3Fu) << 6) | (s[i + 2] & 0x3Fu); n = 3; }
        else if ((c >> 3) == 30 && i + 3 < s.size()) { cp = ((c & 0x07u) << 18) | ((s[i + 1] & 0x3Fu) << 12) | ((s[i + 2] & 0x3Fu) << 6) | (s[i + 3] & 0x3Fu); n = 4; }
        else { cp = 0xFFFD; n = 1; }
        out += cp;
        i += n;
    }
    return out;
}

std::string encode(const std::u32string& s) {
    std::string out;
    out.reserve(s.size());
    for (char32_t cp : s) {
        if (cp < 0x80) out += static_cast<char>(cp);
        else if (cp < 0x800) { out += static_cast<char>(0xC0 | (cp >> 6)); out += static_cast<char>(0x80 | (cp & 0x3F)); }
        else if (cp < 0x10000) { out += static_cast<char>(0xE0 | (cp >> 12)); out += static_cast<char>(0x80 | ((cp >> 6) & 0x3F)); out += static_cast<char>(0x80 | (cp & 0x3F)); }
        else { out += static_cast<char>(0xF0 | (cp >> 18)); out += static_cast<char>(0x80 | ((cp >> 12) & 0x3F)); out += static_cast<char>(0x80 | ((cp >> 6) & 0x3F)); out += static_cast<char>(0x80 | (cp & 0x3F)); }
    }
    return out;
}

// Mayúsculas/minúsculas para ASCII, Latin-1 y Latin Extendido-A (castellano,
// catalán, gallego, portugués, francés, alemán, polaco, checo...).
char32_t lower(char32_t c) {
    if (c >= 'A' && c <= 'Z') return c + 32;
    if (c >= 0xC0 && c <= 0xDE && c != 0xD7) return c + 32;
    if (c == 0x178) return 0xFF;  // Ÿ
    if ((c >= 0x100 && c <= 0x137 && c != 0x130) || (c >= 0x14A && c <= 0x177)) return (c % 2 == 0) ? c + 1 : c;
    if ((c >= 0x139 && c <= 0x148) || (c >= 0x179 && c <= 0x17E)) return (c % 2 == 1) ? c + 1 : c;
    return c;
}
char32_t upper(char32_t c) {
    if (c >= 'a' && c <= 'z') return c - 32;
    if (c >= 0xE0 && c <= 0xFE && c != 0xF7) return c - 32;
    if (c == 0xFF) return 0x178;
    if ((c >= 0x100 && c <= 0x137 && c != 0x131) || (c >= 0x14A && c <= 0x177)) return (c % 2 == 1) ? c - 1 : c;
    if ((c >= 0x139 && c <= 0x148) || (c >= 0x179 && c <= 0x17E)) return (c % 2 == 0) ? c - 1 : c;
    return c;
}
bool is_letter(char32_t c) {
    return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= 0xC0 && c <= 0x24F && c != 0xD7 && c != 0xF7);
}
bool is_digit(char32_t c) { return c >= '0' && c <= '9'; }
bool is_lower_letter(char32_t c) { return is_letter(c) && upper(c) != c; }
bool is_apostrophe(char32_t c) { return c == '\'' || c == 0x2019; }

std::u32string lower_u32(std::u32string s) {
    for (auto& c : s) c = lower(c);
    return s;
}
std::string lower_utf8(const std::string& s) { return encode(lower_u32(decode(s))); }

bool is_space(char c) { return c == ' ' || c == '\t' || c == '\r' || c == '\n'; }

std::string trim(const std::string& s) {
    size_t a = 0, b = s.size();
    while (a < b && is_space(s[a])) ++a;
    while (b > a && is_space(s[b - 1])) --b;
    return s.substr(a, b - a);
}

std::string rtrim(const std::string& s) {
    size_t b = s.size();
    while (b > 0 && is_space(s[b - 1])) --b;
    return s.substr(0, b);
}

bool all_digits(const std::string& s) {
    if (s.empty()) return false;
    for (char c : s)
        if (c < '0' || c > '9') return false;
    return true;
}

// "3/12" → "3"; " 07 " → "07"; "A1" → "A1" (no numérico: se deja igual).
std::string numeric_part(const std::string& v) {
    std::string t = trim(v);
    size_t n = 0;
    while (n < t.size() && t[n] >= '0' && t[n] <= '9') ++n;
    return n == 0 ? t : t.substr(0, n);
}

std::string strip_zeros(const std::string& digits) {
    size_t i = 0;
    while (i + 1 < digits.size() && digits[i] == '0') ++i;
    return digits.substr(i);
}

std::string pad_number(const std::string& v, int width) {
    if (width <= 0 || !all_digits(v) || static_cast<int>(v.size()) >= width) return v;
    return std::string(static_cast<size_t>(width) - v.size(), '0') + v;
}

std::vector<std::string> split_path(const std::string& path) {
    std::vector<std::string> out;
    std::string cur;
    for (char c : path) {
        if (c == '/' || c == '\\') {
            out.push_back(cur);
            cur.clear();
        } else {
            cur += c;
        }
    }
    out.push_back(cur);
    return out;
}

bool is_forbidden(char32_t c) {
    return c < 0x20 || c == 0x7F || c == '\\' || c == '/' || c == ':' || c == '*' || c == '?' ||
           c == '"' || c == '<' || c == '>' || c == '|';
}

std::string valid_replacement(const std::string& r) {
    for (char32_t c : decode(r))
        if (is_forbidden(c)) return "_";
    return r;
}

std::string replace_forbidden(const std::string& text, const std::string& repl) {
    std::string out;
    for (char32_t c : decode(text)) {
        if (is_forbidden(c)) out += repl;
        else out += encode(std::u32string(1, c));
    }
    return out;
}

// Comparación de rutas como Windows (sin distinguir mayúsculas).
std::string path_key(const std::string& p) {
    std::string k = lower_utf8(p);
    std::replace(k.begin(), k.end(), '\\', '/');
    return k;
}

std::vector<std::string> non_empty(const std::vector<std::string>& v) {
    std::vector<std::string> out;
    for (const auto& s : v)
        if (!s.empty()) out.push_back(s);
    return out;
}

// --- Plantillas -------------------------------------------------------------

struct PTok {
    bool field = false;
    std::string text;  // texto fijo o nombre canónico del campo ("ignorar" = %*%)
    int width = 0;     // %pista:00% → 2
};
using PComps = std::vector<std::vector<PTok>>;

bool parse_pattern(const std::string& pat, PComps& comps, std::string& err) {
    comps.clear();
    if (trim(pat).empty()) {
        err = "La plantilla está vacía.";
        return false;
    }
    comps.emplace_back();
    auto add_literal = [&](const std::string& s) {
        auto& c = comps.back();
        if (!c.empty() && !c.back().field) c.back().text += s;
        else {
            PTok t;
            t.text = s;
            c.push_back(t);
        }
    };
    for (size_t i = 0; i < pat.size(); ++i) {
        char c = pat[i];
        if (c == '/' || c == '\\') {
            comps.emplace_back();
        } else if (c == '%') {
            size_t j = pat.find('%', i + 1);
            if (j == std::string::npos) {
                err = "Falta el «%» de cierre en la plantilla (posición " + std::to_string(i + 1) + ").";
                return false;
            }
            if (j == i + 1) {  // «%%» = un «%» literal
                add_literal("%");
                i = j;
                continue;
            }
            std::string inner = pat.substr(i + 1, j - i - 1);
            std::string name = inner, spec;
            size_t colon = inner.find(':');
            if (colon != std::string::npos) {
                name = inner.substr(0, colon);
                spec = inner.substr(colon + 1);
            }
            name = trim(name);
            if (name.empty()) {
                err = "Hay un campo sin nombre en la plantilla: «%" + inner + "%».";
                return false;
            }
            PTok t;
            t.field = true;
            t.text = name == "*" ? "ignorar" : canonical_field(name);
            if (colon != std::string::npos) {
                if (spec.empty() || spec.find_first_not_of('0') != std::string::npos) {
                    err = "Formato desconocido «:" + spec + "» en «%" + inner +
                          "%»: usa ceros para indicar las cifras, por ejemplo %pista:00%.";
                    return false;
                }
                t.width = static_cast<int>(spec.size());
            }
            comps.back().push_back(t);
            i = j;
        } else {
            add_literal(std::string(1, c));
        }
    }
    for (const auto& c : comps) {
        if (c.empty()) {
            err = "La plantilla tiene una carpeta vacía («//», o «/» al principio o al final).";
            return false;
        }
    }
    return true;
}

// Valor de un campo para el nombre de archivo (sin limpiar todavía).
std::string field_value(const TagSet& tags, const PTok& t, const NameOptions& opt) {
    auto it = tags.find(t.text);
    if (it == tags.end()) return "";
    std::string out;
    bool first = true;
    for (const auto& raw : it->second) {
        std::string v = trim(raw);
        if (is_numeric_field(t.text)) v = numeric_part(v);
        v = pad_number(v, t.width);
        if (v.empty()) continue;
        if (!first) out += opt.multi_separator;
        out += v;
        first = false;
    }
    return out;
}

const char kOpeners[] = "([{";
const char kClosers[] = ")]}";

// Une los trozos de una carpeta o nombre, quitando el texto fijo que sobra
// alrededor de los campos vacíos.
std::string assemble_component(std::vector<PTok>& toks, const std::vector<bool>& is_empty_field) {
    std::vector<bool> removed(toks.size(), false);
    auto prev_alive = [&](size_t i) -> long {
        for (long j = static_cast<long>(i) - 1; j >= 0; --j)
            if (!removed[static_cast<size_t>(j)]) return j;
        return -1;
    };
    auto next_alive = [&](size_t i) -> long {
        for (size_t j = i + 1; j < toks.size(); ++j)
            if (!removed[j]) return static_cast<long>(j);
        return -1;
    };
    for (size_t i = 0; i < toks.size(); ++i) {
        if (!toks[i].field || !is_empty_field[i]) continue;
        removed[i] = true;
        long p = prev_alive(i), n = next_alive(i);
        bool p_lit = p >= 0 && !toks[static_cast<size_t>(p)].field;
        bool n_lit = n >= 0 && !toks[static_cast<size_t>(n)].field;
        // "%album% (%anio%)" sin año → "Álbum": se quita la pareja de paréntesis.
        if (p_lit && n_lit) {
            std::string& pt = toks[static_cast<size_t>(p)].text;
            std::string& nt = toks[static_cast<size_t>(n)].text;
            const char* o = pt.empty() ? nullptr : std::strchr(kOpeners, pt.back());
            if (o && *o && !nt.empty() && nt.front() == kClosers[o - kOpeners]) {
                pt = rtrim(pt.substr(0, pt.size() - 1));
                nt.erase(0, 1);
                if (pt.empty()) removed[static_cast<size_t>(p)] = true;
                if (nt.empty()) removed[static_cast<size_t>(n)] = true;
                continue;
            }
        }
        bool has_before = false;
        if (p_lit) {
            for (long j = p - 1; j >= 0; --j)
                if (!removed[static_cast<size_t>(j)] && !toks[static_cast<size_t>(j)].text.empty()) has_before = true;
        }
        if (p_lit && has_before) removed[static_cast<size_t>(p)] = true;
        else if (n_lit) removed[static_cast<size_t>(n)] = true;
        else if (p_lit) removed[static_cast<size_t>(p)] = true;
    }
    std::string out;
    for (size_t i = 0; i < toks.size(); ++i)
        if (!removed[i]) out += toks[i].text;
    return out;
}

}  // namespace

// --- Etiquetas --------------------------------------------------------------

const std::vector<std::string>& canonical_fields() {
    static const std::vector<std::string> kFields = {
        campo::artista, campo::titulo, campo::album, campo::artista_album,
        campo::pista, campo::total_pistas, campo::disco, campo::total_discos,
        campo::anio, campo::genero, campo::comentario, campo::compositor};
    return kFields;
}

std::string canonical_field(const std::string& name) {
    std::string s = lower_utf8(strip_marks(trim(name), AccentMode::NoMarks, EnyeAs::N));
    for (auto& c : s)
        if (c == ' ' || c == '-') c = '_';
    static const std::map<std::string, std::string> kAlias = {
        {"ano", "anio"}, {"year", "anio"}, {"date", "anio"}, {"fecha", "anio"},
        {"artist", "artista"}, {"interprete", "artista"},
        {"title", "titulo"},
        {"albumartist", "artista_album"}, {"album_artist", "artista_album"},
        {"artistaalbum", "artista_album"}, {"artista_del_album", "artista_album"},
        {"track", "pista"}, {"tracknumber", "pista"}, {"track_number", "pista"}, {"n", "pista"},
        {"numero", "pista"},
        {"tracktotal", "total_pistas"}, {"totaltracks", "total_pistas"}, {"total_tracks", "total_pistas"},
        {"disc", "disco"}, {"discnumber", "disco"}, {"disc_number", "disco"},
        {"disctotal", "total_discos"}, {"totaldiscs", "total_discos"}, {"total_discs", "total_discos"},
        {"genre", "genero"}, {"comment", "comentario"}, {"composer", "compositor"},
        {"*", "ignorar"}};
    auto it = kAlias.find(s);
    return it == kAlias.end() ? s : it->second;
}

bool is_numeric_field(const std::string& field) {
    return field == campo::pista || field == campo::total_pistas || field == campo::disco ||
           field == campo::total_discos || field == campo::anio;
}

std::string tag_join(const TagSet& tags, const std::string& field, const std::string& sep) {
    auto it = tags.find(field);
    if (it == tags.end()) return "";
    std::string out;
    for (const auto& v : it->second) {
        if (v.empty()) continue;
        if (!out.empty()) out += sep;
        out += v;
    }
    return out;
}

std::string tag_first(const TagSet& tags, const std::string& field) {
    auto it = tags.find(field);
    if (it == tags.end()) return "";
    for (const auto& v : it->second)
        if (!v.empty()) return v;
    return "";
}

void tag_put(TagSet& tags, const std::string& field, const std::string& value) {
    if (value.empty()) tags.erase(field);
    else tags[field] = {value};
}

// --- 1. Nombre de archivo desde etiquetas -----------------------------------

std::string sanitize_component(const std::string& text, const NameOptions& opt) {
    std::string repl = valid_replacement(opt.replacement);
    std::u32string s = decode(replace_forbidden(text, repl));
    auto clean_ends = [](std::u32string& u) {
        size_t a = 0;
        while (a < u.size() && (u[a] == ' ' || u[a] == 0xA0)) ++a;
        u.erase(0, a);
        while (!u.empty() && (u.back() == ' ' || u.back() == '.' || u.back() == 0xA0)) u.pop_back();
    };
    clean_ends(s);
    if (opt.max_component_chars > 0 && s.size() > opt.max_component_chars) {
        s.resize(opt.max_component_chars);
        clean_ends(s);
    }
    // Nombres reservados de Windows, también con extensión («NUL.txt»).
    size_t dot = s.find('.');
    std::u32string stem = s.substr(0, dot);
    while (!stem.empty() && stem.back() == ' ') stem.pop_back();
    std::string up;
    for (char32_t c : stem) up += c < 0x80 ? static_cast<char>(upper(c)) : '?';
    static const std::set<std::string> kReserved = {
        "CON", "PRN", "AUX", "NUL", "COM1", "COM2", "COM3", "COM4", "COM5", "COM6", "COM7", "COM8",
        "COM9", "LPT1", "LPT2", "LPT3", "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9"};
    if (kReserved.count(up)) s.insert(stem.size(), U"_");
    return encode(s);
}

std::pair<std::string, std::string> split_extension(const std::string& name) {
    size_t slash = name.find_last_of("/\\");
    size_t start = slash == std::string::npos ? 0 : slash + 1;
    size_t dot = name.rfind('.');
    if (dot == std::string::npos || dot <= start) return {name, ""};
    std::string ext = name.substr(dot + 1);
    if (ext.empty() || ext.size() > 5) return {name, ""};
    bool letter = false;
    for (char c : ext) {
        bool alpha = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z');
        if (!alpha && !(c >= '0' && c <= '9')) return {name, ""};
        letter = letter || alpha;
    }
    if (!letter) return {name, ""};
    return {name.substr(0, dot), ext};
}

NameResult name_from_tags(const TagSet& tags, const std::string& pattern, const NameOptions& opt) {
    NameResult r;
    PComps comps;
    if (!parse_pattern(pattern, comps, r.error)) return r;
    for (char32_t c : decode(opt.replacement)) {
        if (is_forbidden(c)) {
            r.error = "El carácter de sustitución «" + opt.replacement +
                      "» no puede contener \\ / : * ? \" < > | ni caracteres de control.";
            return r;
        }
    }
    std::vector<std::string> parts;
    std::vector<std::string> missing;
    for (size_t ci = 0; ci < comps.size(); ++ci) {
        auto toks = comps[ci];
        std::vector<bool> empty_field(toks.size(), false);
        bool any_field_value = false, any_field = false;
        for (size_t i = 0; i < toks.size(); ++i) {
            auto& t = toks[i];
            if (!t.field) {
                t.text = replace_forbidden(t.text, opt.replacement);
                continue;
            }
            any_field = true;
            if (t.text == "ignorar") {
                r.error = "%ignorar% solo sirve para leer etiquetas desde el nombre, no para crear nombres.";
                return r;
            }
            std::string v = field_value(tags, t, opt);
            if (v.empty()) {
                missing.push_back("%" + t.text + "%");
                if (opt.empty_mode == EmptyField::Placeholder && !opt.empty_text.empty()) v = opt.empty_text;
            }
            v = apply_case(strip_marks(v, opt.accents, opt.enye), opt.case_mode);
            v = replace_forbidden(v, opt.replacement);
            if (v.empty()) empty_field[i] = true;
            else any_field_value = true;
            t.text = v;
        }
        std::string part;
        // Una carpeta cuyos campos están todos vacíos se omite entera.
        if (!any_field || any_field_value) part = sanitize_component(assemble_component(toks, empty_field), opt);
        bool last = ci + 1 == comps.size();
        if (part.empty()) {
            if (last) {
                std::string list;
                for (const auto& m : missing) list += (list.empty() ? "" : ", ") + m;
                r.error = "El nombre de archivo queda vacío" +
                          (list.empty() ? std::string(".") : ": faltan las etiquetas " + list + ".");
                return r;
            }
            continue;
        }
        parts.push_back(part);
    }
    for (size_t i = 0; i < parts.size(); ++i) r.name += (i ? "/" : "") + parts[i];
    r.ok = true;
    return r;
}

// --- 2. Etiquetas desde el nombre de archivo --------------------------------

namespace {

struct MTok {
    enum Kind { Literal, Text, Number, Year, Ignore } kind = Literal;
    std::u32string lit;  // texto fijo (ya en minúsculas si no se distinguen)
    std::string field;
};

struct Matcher {
    const std::vector<MTok>& toks;
    const std::u32string& s;    // nombre (en minúsculas si no se distinguen)
    std::vector<size_t> start, end;  // trozo capturado por cada token
    std::vector<char> failed;   // estados (token, posición) ya descartados
    size_t best_pos = 0, best_tok = 0;

    Matcher(const std::vector<MTok>& t, const std::u32string& str)
        : toks(t), s(str), start(t.size()), end(t.size()), failed((t.size() + 1) * (str.size() + 1), 0) {}

    void note(size_t ti, size_t pos) {
        if (pos > best_pos || (pos == best_pos && ti > best_tok)) {
            best_pos = pos;
            best_tok = ti;
        }
    }

    bool run(size_t ti, size_t pos) {
        char& f = failed[ti * (s.size() + 1) + pos];
        if (f) return false;
        bool ok = step(ti, pos);
        if (!ok) f = 1;
        return ok;
    }

    bool step(size_t ti, size_t pos) {
        if (ti == toks.size()) {
            if (pos == s.size()) return true;
            note(ti, pos);
            return false;
        }
        const MTok& t = toks[ti];
        start[ti] = pos;
        switch (t.kind) {
            case MTok::Literal:
                if (s.compare(pos, t.lit.size(), t.lit) != 0 || pos + t.lit.size() > s.size()) {
                    note(ti, pos);
                    return false;
                }
                end[ti] = pos + t.lit.size();
                return run(ti + 1, end[ti]);
            case MTok::Number: {  // todas las cifras posibles primero
                size_t n = pos;
                while (n < s.size() && is_digit(s[n])) ++n;
                if (n == pos) { note(ti, pos); return false; }
                for (size_t e = n; e > pos; --e) {
                    end[ti] = e;
                    if (run(ti + 1, e)) return true;
                }
                return false;
            }
            case MTok::Year:
                for (size_t k = 0; k < 4; ++k) {
                    if (pos + k >= s.size() || !is_digit(s[pos + k])) { note(ti, pos); return false; }
                }
                end[ti] = pos + 4;
                return run(ti + 1, pos + 4);
            case MTok::Text:
            case MTok::Ignore:  // lo más corto posible, sin cruzar carpetas
                if (pos >= s.size() || s[pos] == '/') { note(ti, pos); return false; }
                for (size_t e = pos + 1; e <= s.size(); ++e) {
                    if (s[e - 1] == '/') break;
                    end[ti] = e;
                    if (run(ti + 1, e)) return true;
                }
                return false;
        }
        return false;
    }
};

std::string describe(const MTok* t) {
    if (!t) return "el final del nombre";
    switch (t->kind) {
        case MTok::Literal:
            return t->lit == U"/" ? "una carpeta más («/»)" : "«" + encode(t->lit) + "»";
        case MTok::Number: return "un número para %" + t->field + "%";
        case MTok::Year: return "un año de cuatro cifras para %anio%";
        case MTok::Ignore: return "algún texto para %ignorar%";
        case MTok::Text: return "algún texto para %" + t->field + "%";
    }
    return "";
}

}  // namespace

ParseResult tags_from_name(const std::string& path, const std::string& pattern, const ParseOptions& opt) {
    ParseResult r;
    PComps comps;
    if (!parse_pattern(pattern, comps, r.error)) return r;

    auto parts = split_path(path);
    if (opt.has_extension) parts.back() = split_extension(parts.back()).first;
    if (parts.back().empty()) {
        r.error = "La ruta «" + path + "» no tiene nombre de archivo.";
        return r;
    }
    if (parts.size() < comps.size()) {
        r.error = "La plantilla usa " + std::to_string(comps.size()) + " niveles (carpetas y nombre), pero la ruta «" +
                  path + "» solo tiene " + std::to_string(parts.size()) + ".";
        return r;
    }
    std::string text;
    for (size_t i = parts.size() - comps.size(); i < parts.size(); ++i)
        text += (text.empty() ? "" : "/") + parts[i];
    if (opt.underscores_to_spaces) std::replace(text.begin(), text.end(), '_', ' ');

    std::vector<MTok> toks;
    for (size_t ci = 0; ci < comps.size(); ++ci) {
        if (ci > 0) {
            MTok sep;
            sep.lit = U"/";
            toks.push_back(sep);
        }
        for (const auto& p : comps[ci]) {
            MTok t;
            if (!p.field) {
                std::string lit = p.text;
                if (opt.underscores_to_spaces) std::replace(lit.begin(), lit.end(), '_', ' ');
                t.lit = opt.ignore_case ? lower_u32(decode(lit)) : decode(lit);
                if (!toks.empty() && toks.back().kind == MTok::Literal) {
                    toks.back().lit += t.lit;
                    continue;
                }
            } else {
                t.field = p.text;
                t.kind = p.text == "ignorar" ? MTok::Ignore
                         : p.text == campo::anio ? MTok::Year
                         : is_numeric_field(p.text) ? MTok::Number
                         : MTok::Text;
            }
            toks.push_back(t);
        }
    }

    std::u32string original = decode(text);
    std::u32string s = opt.ignore_case ? lower_u32(original) : original;
    Matcher m(toks, s);
    if (!m.run(0, 0)) {
        std::u32string before = original.substr(0, m.best_pos);
        if (before.size() > 30) before = U"…" + before.substr(before.size() - 30);
        std::string where = m.best_pos == 0 ? "al principio"
                            : m.best_pos == s.size() ? "al final, tras «" + encode(before) + "»"
                            : "en la posición " + std::to_string(m.best_pos + 1) + ", tras «" + encode(before) + "»";
        const MTok* exp = m.best_tok < toks.size() ? &toks[m.best_tok] : nullptr;
        r.error = "«" + text + "» no encaja con la plantilla «" + pattern + "»: se esperaba " + describe(exp) +
                  " " + where + ".";
        return r;
    }
    for (size_t i = 0; i < toks.size(); ++i) {
        const MTok& t = toks[i];
        if (t.kind == MTok::Literal || t.kind == MTok::Ignore) continue;
        std::string v = collapse_spaces(encode(original.substr(m.start[i], m.end[i] - m.start[i])));
        if (t.kind == MTok::Number && !opt.keep_leading_zeros) v = strip_zeros(v);
        if (v.empty()) continue;
        auto& vals = r.tags[t.field];
        if (std::find(vals.begin(), vals.end(), v) == vals.end()) vals.push_back(v);
    }
    r.ok = true;
    return r;
}

// --- 3. Reglas de limpieza --------------------------------------------------

std::string title_case(const std::string& text, const TitleCaseOptions& opt) {
    std::u32string s = decode(text);
    // Palabras = tramos sin espacios.
    std::vector<std::pair<size_t, size_t>> words;
    for (size_t i = 0; i < s.size();) {
        while (i < s.size() && s[i] == ' ') ++i;
        size_t a = i;
        while (i < s.size() && s[i] != ' ') ++i;
        if (i > a) words.emplace_back(a, i);
    }
    bool shouting = true;  // sin ninguna minúscula: «LA BAMBA» se trata entera
    for (char32_t c : s)
        if (is_lower_letter(c)) shouting = false;

    static const std::set<std::u32string> kEs = {U"de", U"del", U"la", U"las", U"el", U"los", U"y",
                                                 U"o", U"en", U"a", U"con", U"por", U"para"};
    static const std::set<std::u32string> kEn = {U"a", U"an", U"the", U"and", U"or", U"of",
                                                 U"in", U"on", U"at", U"to", U"for", U"by"};
    static const std::set<std::u32string> kAlways = {U"feat.", U"vs.", U"ft."};
    std::set<std::u32string> extra;
    for (const auto& w : opt.extra_lower_words) extra.insert(lower_u32(decode(w)));
    const auto& small = opt.lang == TitleLang::Spanish ? kEs : kEn;

    auto is_open = [](char32_t c) { return c == '(' || c == '[' || c == '{' || c == '"' || c == 0xBF || c == 0xA1 || c == 0xAB || c == 0x201C; };
    auto is_close = [](char32_t c) { return c == ')' || c == ']' || c == '}' || c == '"' || c == ':' || c == 0xBB || c == 0x201D; };
    auto is_dash = [&](size_t w) {
        std::u32string t = s.substr(words[w].first, words[w].second - words[w].first);
        return t == U"-" || t == U"–" || t == U"—" || t == U"/" || t == U"|";
    };

    for (size_t w = 0; w < words.size(); ++w) {
        size_t a = words[w].first, b = words[w].second;
        // Núcleo de la palabra para compararla (sin signos alrededor; el punto final se conserva).
        size_t ca = a, cb = b;
        while (ca < cb && !is_letter(s[ca]) && !is_digit(s[ca])) ++ca;
        while (cb > ca && !is_letter(s[cb - 1]) && !is_digit(s[cb - 1]) && s[cb - 1] != '.') --cb;
        std::u32string core = lower_u32(s.substr(ca, cb - ca));
        std::u32string core_nodot = core;
        while (!core_nodot.empty() && core_nodot.back() == '.') core_nodot.pop_back();

        // Empieza parte nueva al principio, tras « - » o ':' y al abrir paréntesis o
        // comillas; tras cerrar un paréntesis no («(Live) in Rome» sigue igual).
        bool seg_start = w == 0 || is_open(s[a]) || is_dash(w - 1) || s[words[w - 1].second - 1] == ':';
        bool seg_end = w + 1 == words.size() || is_close(s[b - 1]) || is_dash(w + 1) || is_open(s[words[w + 1].first]);

        size_t letters = 0;
        bool has_lower = false;
        for (size_t i = a; i < b; ++i) {
            if (is_letter(s[i])) ++letters;
            if (is_lower_letter(s[i])) has_lower = true;
        }
        if (opt.keep_acronyms && !shouting && letters >= 2 && !has_lower) continue;  // «BBC», «AC/DC», «III»

        bool always = kAlways.count(core) > 0;
        bool small_word = small.count(core_nodot) > 0 && core == core_nodot;
        bool make_lower = (always && w > 0) || extra.count(core) || extra.count(core_nodot) ||
                          (small_word && !seg_start && !(opt.lang == TitleLang::English && seg_end));
        bool start = true;
        for (size_t i = a; i < b; ++i) {
            char32_t c = s[i];
            s[i] = (!make_lower && start) ? upper(c) : lower(c);
            start = !is_letter(c) && !is_digit(c) && !is_apostrophe(c);
        }
    }
    return encode(s);
}

namespace {

// Texto en minúsculas ASCII y sin tildes, para reconocer basura.
std::string fold_ascii(const std::string& s) {
    std::string t = strip_marks(s, AccentMode::NoMarks, EnyeAs::N);
    for (auto& c : t)
        if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32);
    return collapse_spaces(t);
}

bool is_junk_group(const std::string& content) {
    static const std::regex kJunk(
        "(.*\\bkbps\\b.*|.*\\d\\s*kbps.*|\\d+\\s*k(bit|bits)?(/s)?|"
        "mp3|flac|aac|ogg|m4a|wav|wma|hd|hq|4k|8k|1080p|720p|480p|full hd|"
        "(official|oficial)( music| lyrics?| hd)? (video|audio|videoclip|visualizer)|"
        "(video|audio|videoclip)( musical)? (oficial|official)|"
        "(official )?lyrics? video|video (lyrics?|con letra)|(con )?letra|lyrics?|"
        "videoclip|official|oficial|audio|video|visualizer|free download|descarga gratis|"
        "(https?://|www\\.).*|.*\\.(com|net|org|info|biz|ru))",
        std::regex::ECMAScript | std::regex::optimize);
    return content.empty() || std::regex_match(content, kJunk);
}

}  // namespace

std::string remove_junk(const std::string& text) {
    static const std::regex kUrl("(https?://|www\\.)[^\\s\\)\\]\\}]+", std::regex::ECMAScript | std::regex::icase);
    static const std::regex kDomain("(^|[\\s\\(\\[\\{])[A-Za-z0-9-]+\\.(com|net|org|info|biz|ru)(?=$|[\\s\\)\\]\\}])",
                                    std::regex::ECMAScript | std::regex::icase);
    std::string s = std::regex_replace(text, kUrl, "");
    s = std::regex_replace(s, kDomain, "$1");

    // Paréntesis, corchetes y llaves con basura (o vacíos tras quitar direcciones).
    std::string out;
    for (size_t i = 0; i < s.size();) {
        const char* o = std::strchr(kOpeners, s[i]);
        if (s[i] != '\0' && o) {
            size_t close = s.find(kClosers[o - kOpeners], i + 1);
            if (close != std::string::npos && is_junk_group(fold_ascii(s.substr(i + 1, close - i - 1)))) {
                out = rtrim(out);
                i = close + 1;
                if (!out.empty() && i < s.size() && s[i] != ' ') out += ' ';
                continue;
            }
        }
        out += s[i++];
    }
    if (out == text) return text;
    // Separadores colgando tras quitar algo («Canción - www.algo.com» → «Canción»).
    static const std::regex kEnds("^[\\s\\-|]+|[\\s\\-|]+$");
    return collapse_spaces(std::regex_replace(out, kEnds, ""));
}

std::string unify_featuring(const std::string& text) {
    // Solo tras un espacio o un paréntesis, para no tocar «Feat of Clay» al principio.
    static const std::regex kFeat("([\\s\\(\\[\\{])(featuring|feat|ft)\\.?(?=\\s)",
                                  std::regex::ECMAScript | std::regex::icase);
    return std::regex_replace(text, kFeat, "$1feat.");
}

std::string collapse_spaces(const std::string& text) {
    std::string out;
    bool pending = false;
    for (size_t i = 0; i < text.size(); ++i) {
        char c = text[i];
        bool sp = is_space(c);
        if (!sp && static_cast<unsigned char>(c) == 0xC2 && i + 1 < text.size() &&
            static_cast<unsigned char>(text[i + 1]) == 0xA0) {  // espacio duro (U+00A0)
            sp = true;
            ++i;
        }
        if (sp) {
            pending = !out.empty();
            continue;
        }
        if (pending) out += ' ';
        pending = false;
        out += c;
    }
    return out;
}

std::string clean_text(const std::string& text, const CleanupRules& rules) {
    std::string s = text;
    if (rules.underscores_to_spaces) std::replace(s.begin(), s.end(), '_', ' ');
    if (rules.remove_junk) s = remove_junk(s);
    if (rules.unify_featuring) s = unify_featuring(s);
    if (rules.trim_spaces) s = collapse_spaces(s);
    if (rules.title_case) s = title_case(s, *rules.title_case);
    return s;
}

TagSet clean_tags(const TagSet& tags, const CleanupRules& rules) {
    std::set<std::string> only;
    for (const auto& f : rules.fields) only.insert(canonical_field(f));
    TagSet out;
    for (const auto& kv : tags) {
        bool apply = only.empty() ? !is_numeric_field(kv.first) : only.count(kv.first) > 0;
        if (!apply) {
            out.insert(kv);
            continue;
        }
        std::vector<std::string> vals;
        for (const auto& v : kv.second) {
            std::string c = clean_text(v, rules);
            if (!c.empty()) vals.push_back(c);
        }
        if (!vals.empty()) out[kv.first] = vals;
    }
    return out;
}

// --- 4. Numeración automática -----------------------------------------------

void number_tracks(std::vector<TagSet>& items, const NumberingOptions& opt) {
    int start = std::max(0, opt.start);
    auto disc_of = [&](const TagSet& t) { return opt.restart_per_disc ? numeric_part(tag_first(t, campo::disco)) : std::string(); };
    std::map<std::string, int> totals, counters;
    for (const auto& t : items) ++totals[disc_of(t)];
    int discs = 0;
    for (const auto& kv : totals)
        if (!kv.first.empty()) ++discs;
    for (auto& t : items) {
        std::string d = disc_of(t);
        auto it = counters.find(d);
        int n = it == counters.end() ? start : it->second;
        counters[d] = n + 1;
        tag_put(t, campo::pista, pad_number(std::to_string(n), opt.zero_pad));
        if (opt.write_total) tag_put(t, campo::total_pistas, std::to_string(totals[d]));
        if (opt.restart_per_disc && opt.write_total_discs && discs > 0)
            tag_put(t, campo::total_discos, std::to_string(discs));
    }
}

// --- 5. Buscar y reemplazar -------------------------------------------------

namespace {

std::string regex_error_text(std::regex_constants::error_type code) {
    using namespace std::regex_constants;
    if (code == error_collate) return "nombre de intercalación no válido";
    if (code == error_ctype) return "clase de caracteres no válida (por ejemplo «[[:letra:]]»)";
    if (code == error_escape) return "secuencia de escape no válida (revisa las barras invertidas «\\»)";
    if (code == error_backref) return "referencia a un grupo que no existe (\\1, \\2...)";
    if (code == error_brack) return "falta cerrar un corchete «]»";
    if (code == error_paren) return "hay un paréntesis sin abrir o sin cerrar";
    if (code == error_brace) return "hay una llave «{ }» sin cerrar";
    if (code == error_badbrace) return "repetición «{n,m}» no válida";
    if (code == error_range) return "rango de caracteres no válido (por ejemplo «[z-a]»)";
    if (code == error_space) return "no hay memoria suficiente";
    if (code == error_badrepeat) return "«*», «+», «?» o «{» sin nada delante que repetir";
    if (code == error_complexity) return "la búsqueda es demasiado compleja";
    if (code == error_stack) return "la búsqueda es demasiado compleja (falta memoria)";
    return "error desconocido";
}

struct Replacer {
    ReplaceOptions opt;
    std::regex re;
    std::u32string find_folded;
    std::string error;

    explicit Replacer(const ReplaceOptions& o) : opt(o) {
        if (opt.find.empty()) {
            error = "Escribe el texto que quieres buscar.";
            return;
        }
        if (opt.regex) {
            error = check_regex(opt.find, opt.case_sensitive);
            if (error.empty()) {
                auto flags = std::regex::ECMAScript;
                if (!opt.case_sensitive) flags |= std::regex::icase;
                re = std::regex(opt.find, flags);
            }
        } else if (!opt.case_sensitive) {
            find_folded = lower_u32(decode(opt.find));
        }
    }

    // Devuelve false (y rellena error) si la búsqueda falla al ejecutarse.
    bool apply(const std::string& in, std::string& out, int& count) {
        if (opt.regex) {
            try {
                int n = 0;
                for (std::sregex_iterator it(in.begin(), in.end(), re), e; it != e; ++it) ++n;
                out = n ? std::regex_replace(in, re, opt.replace) : in;
                count += n;
            } catch (const std::regex_error& e) {
                error = "Error al buscar con la expresión regular: " + regex_error_text(e.code()) + ".";
                return false;
            } catch (const std::exception&) {
                error = "Error al buscar con la expresión regular: la búsqueda es demasiado compleja.";
                return false;
            }
            return true;
        }
        if (opt.case_sensitive) {
            out.clear();
            size_t pos = 0;
            for (size_t f; (f = in.find(opt.find, pos)) != std::string::npos; pos = f + opt.find.size()) {
                out += in.substr(pos, f - pos) + opt.replace;
                ++count;
            }
            out += in.substr(pos);
            return true;
        }
        // Sin distinguir mayúsculas, también en letras con tilde («ÁLBUM» = «álbum»).
        std::u32string src = decode(in), folded = lower_u32(src), res;
        std::u32string rep = decode(opt.replace);
        size_t pos = 0;
        for (size_t f; (f = folded.find(find_folded, pos)) != std::u32string::npos; pos = f + find_folded.size()) {
            res += src.substr(pos, f - pos) + rep;
            ++count;
        }
        res += src.substr(pos);
        out = encode(res);
        return true;
    }
};

}  // namespace

std::string check_regex(const std::string& pattern, bool case_sensitive) {
    if (pattern.empty()) return "La expresión regular está vacía.";
    try {
        auto flags = std::regex::ECMAScript;
        if (!case_sensitive) flags |= std::regex::icase;
        std::regex re(pattern, flags);
    } catch (const std::regex_error& e) {
        return "La expresión regular «" + pattern + "» no es válida: " + regex_error_text(e.code()) + ".";
    }
    return "";
}

ReplaceResult replace_in_text(const std::string& text, const ReplaceOptions& opt, std::string& out) {
    ReplaceResult r;
    Replacer rep(opt);
    out = text;
    if (!rep.error.empty()) {
        r.error = rep.error;
        return r;
    }
    if (!rep.apply(text, out, r.count)) {
        r.error = rep.error;
        out = text;
        return r;
    }
    r.ok = true;
    return r;
}

ReplaceResult find_replace(const TagSet& tags, const ReplaceOptions& opt) {
    ReplaceResult r;
    Replacer rep(opt);
    if (!rep.error.empty()) {
        r.error = rep.error;
        return r;
    }
    std::set<std::string> only;
    for (const auto& f : opt.fields) only.insert(canonical_field(f));
    for (const auto& kv : tags) {
        if (!only.empty() && !only.count(kv.first)) {
            r.tags.insert(kv);
            continue;
        }
        std::vector<std::string> vals;
        for (const auto& v : kv.second) {
            std::string o;
            if (!rep.apply(v, o, r.count)) {
                r.error = rep.error;
                r.tags.clear();
                r.count = 0;
                return r;
            }
            if (!o.empty()) vals.push_back(o);
        }
        if (!vals.empty()) r.tags[kv.first] = vals;
    }
    r.ok = true;
    return r;
}

// --- 6. Vista previa y deshacer ---------------------------------------------

namespace {

std::vector<FieldChange> diff_tags(const TagSet& before, const TagSet& after) {
    std::set<std::string> keys;
    for (const auto& kv : before) keys.insert(kv.first);
    for (const auto& kv : after) keys.insert(kv.first);
    std::vector<FieldChange> out;
    for (const auto& k : keys) {
        auto b = before.find(k), a = after.find(k);
        std::vector<std::string> bv = b == before.end() ? std::vector<std::string>{} : non_empty(b->second);
        std::vector<std::string> av = a == after.end() ? std::vector<std::string>{} : non_empty(a->second);
        if (bv != av) out.push_back({k, bv, av});
    }
    return out;
}

char separator_of(const std::string& path) {
    return path.find('\\') != std::string::npos && path.find('/') == std::string::npos ? '\\' : '/';
}

std::string parent_of(const std::string& path) {
    size_t p = path.find_last_of("/\\");
    return p == std::string::npos ? "" : path.substr(0, p);
}

std::string file_of(const std::string& path) {
    size_t p = path.find_last_of("/\\");
    return p == std::string::npos ? path : path.substr(p + 1);
}

std::string join_path(const std::string& dir, std::string rel, char sep) {
    if (sep == '\\') std::replace(rel.begin(), rel.end(), '/', '\\');
    if (dir.empty()) return rel;
    if (dir.back() == '/' || dir.back() == '\\') return dir + rel;
    return dir + sep + rel;
}

std::string current_values(const TagSet& t, const std::string& f, std::vector<std::string>& out) {
    auto it = t.find(f);
    out = it == t.end() ? std::vector<std::string>{} : non_empty(it->second);
    std::string s;
    for (const auto& v : out) s += (s.empty() ? "" : "; ") + v;
    return s;
}

}  // namespace

Preview preview(const std::vector<BatchItem>& items, const Operation& op) {
    using Kind = Operation::Kind;
    Preview pv;
    switch (op.kind) {
        case Kind::RenameFromTags: pv.batch.description = "Renombrar desde etiquetas («" + op.pattern + "»)"; break;
        case Kind::TagsFromName: pv.batch.description = "Etiquetas desde el nombre («" + op.pattern + "»)"; break;
        case Kind::Cleanup: pv.batch.description = "Limpiar etiquetas"; break;
        case Kind::Numbering: pv.batch.description = "Numerar pistas"; break;
        case Kind::Replace:
            pv.batch.description = "Reemplazar «" + op.replace.find + "» por «" + op.replace.replace + "»" +
                                   (op.replace_in_file_name ? " en el nombre" : "");
            break;
        case Kind::SetField: pv.batch.description = "Cambiar «" + canonical_field(op.field) + "»"; break;
    }

    // Comprobaciones de la operación entera antes de tocar ningún elemento.
    PComps comps;
    if ((op.kind == Kind::RenameFromTags || op.kind == Kind::TagsFromName) &&
        !parse_pattern(op.pattern, comps, pv.error))
        return pv;
    std::unique_ptr<Replacer> rep;
    if (op.kind == Kind::Replace) {
        rep.reset(new Replacer(op.replace));
        if (!rep->error.empty()) {
            pv.error = rep->error;
            return pv;
        }
    }
    if (op.kind == Kind::SetField && trim(op.field).empty()) {
        pv.error = "Indica qué campo quieres cambiar.";
        return pv;
    }

    std::vector<std::string> new_paths(items.size());
    std::vector<TagSet> new_tags(items.size());
    std::vector<bool> skip(items.size(), false);
    for (size_t i = 0; i < items.size(); ++i) {
        new_paths[i] = items[i].path;
        new_tags[i] = items[i].tags;
    }
    auto problem = [&](size_t i, const std::string& msg) {
        pv.problems.push_back({i, items[i].path, msg});
        skip[i] = true;
    };

    switch (op.kind) {
        case Kind::RenameFromTags:
            for (size_t i = 0; i < items.size(); ++i) {
                NameResult nr = name_from_tags(items[i].tags, op.pattern, op.name);
                if (!nr.ok) {
                    problem(i, nr.error);
                    continue;
                }
                const std::string& p = items[i].path;
                std::string ext = split_extension(file_of(p)).second;
                std::string dir = op.base_folder.empty() ? parent_of(p) : op.base_folder;
                new_paths[i] = join_path(dir, nr.name, separator_of(dir.empty() ? p : dir)) +
                               (ext.empty() ? "" : "." + ext);
            }
            break;
        case Kind::TagsFromName:
            for (size_t i = 0; i < items.size(); ++i) {
                ParseResult pr = tags_from_name(items[i].path, op.pattern, op.parse);
                if (!pr.ok) {
                    problem(i, pr.error);
                    continue;
                }
                for (const auto& kv : pr.tags) new_tags[i][kv.first] = kv.second;
            }
            break;
        case Kind::Cleanup:
            for (size_t i = 0; i < items.size(); ++i) new_tags[i] = clean_tags(items[i].tags, op.cleanup);
            break;
        case Kind::Numbering:
            number_tracks(new_tags, op.numbering);
            break;
        case Kind::Replace:
            for (size_t i = 0; i < items.size(); ++i) {
                if (op.replace_in_file_name) {
                    const std::string& p = items[i].path;
                    auto se = split_extension(file_of(p));
                    std::string out;
                    int count = 0;
                    if (!rep->apply(se.first, out, count)) {
                        pv.error = rep->error;
                        return pv;
                    }
                    if (!count) continue;
                    std::string name = sanitize_component(out, op.name);
                    if (name.empty()) {
                        problem(i, "El nombre de archivo quedaría vacío.");
                        continue;
                    }
                    std::string dir = parent_of(p);
                    new_paths[i] = join_path(dir, name, separator_of(p)) + (se.second.empty() ? "" : "." + se.second);
                } else {
                    ReplaceResult rr = find_replace(items[i].tags, op.replace);
                    if (!rr.ok) {
                        pv.error = rr.error;
                        return pv;
                    }
                    new_tags[i] = rr.tags;
                }
            }
            break;
        case Kind::SetField: {
            std::string f = canonical_field(op.field);
            auto vals = non_empty(op.values);
            for (auto& t : new_tags) {
                if (vals.empty()) t.erase(f);
                else t[f] = vals;
            }
            break;
        }
    }

    // Destinos repetidos o que pisan otro archivo del lote (como Windows, sin
    // distinguir mayúsculas). Se queda el primero; los demás no se renombran.
    std::map<std::string, size_t> taken;
    for (size_t i = 0; i < items.size(); ++i)
        if (skip[i] || new_paths[i] == items[i].path) taken.emplace(path_key(items[i].path), i);
    for (size_t i = 0; i < items.size(); ++i) {
        if (skip[i] || new_paths[i] == items[i].path) continue;
        std::string key = path_key(new_paths[i]);
        auto it = taken.find(key);
        if (it != taken.end() && it->second != i) {
            problem(i, "El nuevo nombre «" + new_paths[i] + "» coincide con el de «" + items[it->second].path + "».");
            new_paths[i] = items[i].path;
            continue;
        }
        taken.emplace(key, i);
    }

    for (size_t i = 0; i < items.size(); ++i) {
        if (skip[i]) continue;
        ItemChange ch;
        ch.index = i;
        ch.path_before = items[i].path;
        ch.path_after = new_paths[i];
        ch.fields = diff_tags(items[i].tags, new_tags[i]);
        if (ch.changes()) pv.batch.items.push_back(std::move(ch));
    }
    pv.ok = true;
    return pv;
}

ChangeBatch invert(const ChangeBatch& batch) {
    ChangeBatch inv;
    inv.description = "Deshacer: " + batch.description;
    for (const auto& ch : batch.items) {
        ItemChange r = ch;
        std::swap(r.path_before, r.path_after);
        for (auto& f : r.fields) std::swap(f.before, f.after);
        inv.items.push_back(std::move(r));
    }
    return inv;
}

bool apply_changes(std::vector<BatchItem>& items, const ChangeBatch& batch, std::string* error) {
    auto fail = [&](const std::string& msg) {
        if (error) *error = msg;
        return false;
    };
    for (const auto& ch : batch.items) {
        std::string who = "El elemento n.º " + std::to_string(ch.index + 1);
        if (ch.index >= items.size()) return fail(who + " ya no está en la lista.");
        const BatchItem& it = items[ch.index];
        if (it.path != ch.path_before)
            return fail(who + " ha cambiado: se esperaba «" + ch.path_before + "» y es «" + it.path + "».");
        for (const auto& f : ch.fields) {
            std::vector<std::string> cur;
            std::string shown = current_values(it.tags, f.field, cur);
            if (cur != f.before)
                return fail(who + " («" + it.path + "») ha cambiado: el campo «" + f.field + "» vale «" + shown + "».");
        }
    }
    for (const auto& ch : batch.items) {
        BatchItem& it = items[ch.index];
        it.path = ch.path_after;
        for (const auto& f : ch.fields) {
            if (f.after.empty()) it.tags.erase(f.field);
            else it.tags[f.field] = f.after;
        }
    }
    if (error) error->clear();
    return true;
}

void UndoStack::push(ChangeBatch batch) {
    undo_.push_back(std::move(batch));
    if (max_levels_ > 0 && undo_.size() > max_levels_) undo_.erase(undo_.begin());
    redo_.clear();
}

std::string UndoStack::undo_description() const { return undo_.empty() ? "" : undo_.back().description; }
std::string UndoStack::redo_description() const { return redo_.empty() ? "" : redo_.back().description; }

void UndoStack::clear() {
    undo_.clear();
    redo_.clear();
}

std::optional<ChangeBatch> UndoStack::undo(std::vector<BatchItem>& items, std::string* error) {
    if (undo_.empty()) {
        if (error) *error = "No hay nada que deshacer.";
        return std::nullopt;
    }
    ChangeBatch inv = invert(undo_.back());
    if (!apply_changes(items, inv, error)) return std::nullopt;
    redo_.push_back(std::move(undo_.back()));
    undo_.pop_back();
    return inv;
}

std::optional<ChangeBatch> UndoStack::redo(std::vector<BatchItem>& items, std::string* error) {
    if (redo_.empty()) {
        if (error) *error = "No hay nada que rehacer.";
        return std::nullopt;
    }
    ChangeBatch b = redo_.back();
    if (!apply_changes(items, b, error)) return std::nullopt;
    undo_.push_back(std::move(redo_.back()));
    redo_.pop_back();
    return b;
}

}  // namespace totalteca
