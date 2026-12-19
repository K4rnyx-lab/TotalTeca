// TotalTeca 2026 – exportar e importar préstamos y ubicaciones (ver loans_io.hpp).
#include "totalteca/loans_io.hpp"
#include "totalteca/idioma.hpp"

#include <sqlite3.h>
#include <zlib.h>

#include <algorithm>
#include <cctype>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <ctime>
#include <filesystem>
#include <fstream>
#include <iterator>
#include <map>
#include <optional>
#include <stdexcept>

#include "totalteca/collection.hpp"
#include "totalteca/report.hpp"
#include "totalteca/text.hpp"

namespace fs = std::filesystem;

namespace totalteca {

std::vector<std::string> loan_columns() {
    return {tr("Tipo"),    tr("Unidad"),      tr("Número de serie"), tr("Ubicación"),   tr("Persona"),
            tr("Contacto"), tr("Prestado el"), tr("Devolver el"),     tr("Devuelto el"), tr("Notas")};
}

namespace {

enum Col { cTipo, cUnidad, cSerie, cUbicacion, cPersona, cContacto, cPrestado, cDevolver, cDevuelto, cNotas, cN };

fs::path u8(const std::string& s) {
#if defined(__cpp_char8_t)
    return fs::path(std::u8string(s.begin(), s.end()));
#else
    return fs::u8path(s);
#endif
}

std::string read_all(const std::string& path) {
    std::ifstream f(u8(path), std::ios::binary);
    if (!f) throw std::runtime_error(trf("No se puede abrir «{0}».", {path}));
    return std::string(std::istreambuf_iterator<char>(f), {});
}

std::string trim(const std::string& s) {
    auto a = s.find_first_not_of(" \t\r\n");
    if (a == std::string::npos) return "";
    auto b = s.find_last_not_of(" \t\r\n");
    return s.substr(a, b - a + 1);
}

// Minúsculas y sin tildes (solo lo necesario para comparar títulos y nombres).
std::string fold(const std::string& in) {
    static const std::pair<const char*, char> kMap[] = {
        {"\xC3\xA1", 'a'}, {"\xC3\xA9", 'e'}, {"\xC3\xAD", 'i'}, {"\xC3\xB3", 'o'}, {"\xC3\xBA", 'u'},
        {"\xC3\xBC", 'u'}, {"\xC3\xB1", 'n'}, {"\xC3\x81", 'a'}, {"\xC3\x89", 'e'}, {"\xC3\x8D", 'i'},
        {"\xC3\x93", 'o'}, {"\xC3\x9A", 'u'}, {"\xC3\x9C", 'u'}, {"\xC3\x91", 'n'}};
    std::string out;
    std::string s = trim(in);
    for (size_t i = 0; i < s.size();) {
        bool hit = false;
        for (auto& [k, v] : kMap) {
            if (s.compare(i, 2, k) == 0) {
                out += v;
                i += 2;
                hit = true;
                break;
            }
        }
        if (hit) continue;
        unsigned char c = static_cast<unsigned char>(s[i++]);
        out += (c < 0x80) ? static_cast<char>(std::tolower(c)) : static_cast<char>(c);
    }
    return out;
}

// ---- Fechas -------------------------------------------------------------------

bool valid_ymd(int y, int m, int d) {
    static const int kDays[] = {31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31};
    if (y < 1900 || y > 9999 || m < 1 || m > 12 || d < 1) return false;
    bool leap = (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;
    return d <= kDays[m - 1] + (m == 2 && leap ? 1 : 0);
}

std::string ymd(int y, int m, int d) {
    char b[16];
    std::snprintf(b, sizeof b, "%04d-%02d-%02d", y, m, d);
    return b;
}

// Acepta "aaaa-mm-dd", "dd/mm/aaaa" ("mm/dd/aaaa" con el programa en inglés; también con «-» o «.» y día o mes de una cifra) y el
// número de serie de fecha de Excel. Devuelve "aaaa-mm-dd", "" si está vacío o nullopt si no vale.
std::optional<std::string> parse_any_date(const std::string& raw) {
    std::string s = trim(raw);
    if (s.empty()) return std::string();
    int a = 0, b = 0, c = 0;
    char x = 0, z = 0;
    if (std::sscanf(s.c_str(), "%4d-%2d-%2d", &a, &b, &c) == 3 && s.size() >= 10 && s[4] == '-') {
        if (valid_ymd(a, b, c)) return ymd(a, b, c);
        return std::nullopt;
    }
    if (std::sscanf(s.c_str(), "%d%c%d%c%d", &a, &x, &b, &z, &c) == 5 && x == z && (x == '/' || x == '-' || x == '.')) {
        if (c < 100) c += 2000;
        if (in_english()) std::swap(a, b);
        if (valid_ymd(c, b, a)) return ymd(c, b, a);
        return std::nullopt;
    }
    // Número de serie de Excel (días desde el 30/12/1899).
    char* end = nullptr;
    double v = std::strtod(s.c_str(), &end);
    if (end && *end == 0 && v >= 1 && v < 2958466) {
        int64_t z2 = static_cast<int64_t>(std::floor(v)) - 25569 + 719468;  // días desde 1970 → civil
        const int64_t era = (z2 >= 0 ? z2 : z2 - 146096) / 146097;
        const unsigned doe = static_cast<unsigned>(z2 - era * 146097);
        const unsigned yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
        int64_t y = static_cast<int64_t>(yoe) + era * 400;
        const unsigned doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
        const unsigned mp = (5 * doy + 2) / 153;
        unsigned d = doy - (153 * mp + 2) / 5 + 1;
        unsigned m = mp < 10 ? mp + 3 : mp - 9;
        y += m <= 2;
        if (valid_ymd(static_cast<int>(y), static_cast<int>(m), static_cast<int>(d)))
            return ymd(static_cast<int>(y), static_cast<int>(m), static_cast<int>(d));
    }
    return std::nullopt;
}

// "2026-12-07..." → "07/12/2026" ("12/07/2026" en inglés; si no es una fecha, tal cual).
std::string dmy(const std::string& iso) {
    if (iso.size() < 10 || iso[4] != '-' || iso[7] != '-') return iso;
    if (in_english()) return iso.substr(5, 2) + "/" + iso.substr(8, 2) + "/" + iso.substr(0, 4);
    return iso.substr(8, 2) + "/" + iso.substr(5, 2) + "/" + iso.substr(0, 4);
}

// ---- ZIP (solo lectura, para .xlsx) -------------------------------------------

uint32_t le32(const std::string& s, size_t o) {
    if (o + 4 > s.size()) throw std::runtime_error(tr("El archivo de Excel está dañado."));
    return static_cast<unsigned char>(s[o]) | static_cast<unsigned char>(s[o + 1]) << 8 |
           static_cast<unsigned char>(s[o + 2]) << 16 | static_cast<uint32_t>(static_cast<unsigned char>(s[o + 3])) << 24;
}
uint16_t le16(const std::string& s, size_t o) {
    if (o + 2 > s.size()) throw std::runtime_error(tr("El archivo de Excel está dañado."));
    return static_cast<uint16_t>(static_cast<unsigned char>(s[o]) | static_cast<unsigned char>(s[o + 1]) << 8);
}

std::map<std::string, std::string> unzip(const std::string& z) {
    if (z.size() < 22) throw std::runtime_error(tr("El archivo de Excel está dañado."));
    size_t eocd = std::string::npos;
    for (size_t i = z.size() - 22 + 1; i-- > 0 && z.size() - i < 70000;) {
        if (le32(z, i) == 0x06054b50) {
            eocd = i;
            break;
        }
    }
    if (eocd == std::string::npos) throw std::runtime_error(tr("El archivo de Excel está dañado."));
    const uint16_t count = le16(z, eocd + 10);
    size_t p = le32(z, eocd + 16);
    std::map<std::string, std::string> out;
    for (uint16_t k = 0; k < count; ++k) {
        if (le32(z, p) != 0x02014b50) throw std::runtime_error(tr("El archivo de Excel está dañado."));
        const uint16_t method = le16(z, p + 10);
        const uint32_t csize = le32(z, p + 20), usize = le32(z, p + 24);
        const uint16_t nlen = le16(z, p + 28), elen = le16(z, p + 30), clen = le16(z, p + 32);
        const uint32_t local = le32(z, p + 42);
        std::string name = z.substr(p + 46, nlen);
        p += 46 + nlen + elen + clen;
        if (le32(z, local) != 0x04034b50) throw std::runtime_error(tr("El archivo de Excel está dañado."));
        const size_t data = local + 30 + le16(z, local + 26) + le16(z, local + 28);
        if (data + csize > z.size()) throw std::runtime_error(tr("El archivo de Excel está dañado."));
        if (method == 0) {
            out[name] = z.substr(data, csize);
        } else if (method == 8) {
            std::string res(usize, '\0');
            z_stream zs{};
            if (inflateInit2(&zs, -MAX_WBITS) != Z_OK) throw std::runtime_error("zlib");
            zs.next_in = reinterpret_cast<Bytef*>(const_cast<char*>(z.data() + data));
            zs.avail_in = csize;
            zs.next_out = reinterpret_cast<Bytef*>(res.data());
            zs.avail_out = usize;
            int r = inflate(&zs, Z_FINISH);
            inflateEnd(&zs);
            if (r != Z_STREAM_END) throw std::runtime_error(tr("El archivo de Excel está dañado."));
            out[name] = res;
        }
    }
    return out;
}

// ---- XML mínimo -----------------------------------------------------------------

std::string xml_unescape(const std::string& s) {
    std::string out;
    for (size_t i = 0; i < s.size(); ++i) {
        if (s[i] != '&') {
            out += s[i];
            continue;
        }
        auto semi = s.find(';', i);
        if (semi == std::string::npos) {
            out += s[i];
            continue;
        }
        std::string ent = s.substr(i + 1, semi - i - 1);
        uint32_t cp = 0;
        if (ent == "amp") out += '&';
        else if (ent == "lt") out += '<';
        else if (ent == "gt") out += '>';
        else if (ent == "quot") out += '"';
        else if (ent == "apos") out += '\'';
        else if (!ent.empty() && ent[0] == '#') {
            cp = static_cast<uint32_t>(ent.size() > 1 && (ent[1] == 'x' || ent[1] == 'X') ? std::strtoul(ent.c_str() + 2, nullptr, 16)
                                                                                            : std::strtoul(ent.c_str() + 1, nullptr, 10));
            if (cp < 0x80) out += static_cast<char>(cp);
            else if (cp < 0x800) {
                out += static_cast<char>(0xC0 | (cp >> 6));
                out += static_cast<char>(0x80 | (cp & 0x3F));
            } else if (cp < 0x10000) {
                out += static_cast<char>(0xE0 | (cp >> 12));
                out += static_cast<char>(0x80 | ((cp >> 6) & 0x3F));
                out += static_cast<char>(0x80 | (cp & 0x3F));
            } else {
                out += static_cast<char>(0xF0 | (cp >> 18));
                out += static_cast<char>(0x80 | ((cp >> 12) & 0x3F));
                out += static_cast<char>(0x80 | ((cp >> 6) & 0x3F));
                out += static_cast<char>(0x80 | (cp & 0x3F));
            }
        } else {
            out += s.substr(i, semi - i + 1);
        }
        i = semi;
    }
    return out;
}

// Busca la etiqueta <tag (seguida de espacio, «>» o «/») desde from.
size_t find_tag(const std::string& x, const std::string& tag, size_t from) {
    const std::string open = "<" + tag;
    for (size_t p = x.find(open, from); p != std::string::npos; p = x.find(open, p + 1)) {
        char n = p + open.size() < x.size() ? x[p + open.size()] : '>';
        if (n == ' ' || n == '>' || n == '/' || n == '\t' || n == '\r' || n == '\n') return p;
    }
    return std::string::npos;
}

// Valor de un atributo dentro de la etiqueta de apertura (nombre exacto o terminado en ":nombre").
std::string attr(const std::string& tag, const std::string& name) {
    for (size_t p = 0; (p = tag.find(name + "=", p)) != std::string::npos; ++p) {
        char before = p > 0 ? tag[p - 1] : ' ';
        if (before != ' ' && before != ':' && before != '\t' && before != '\n' && before != '\r') continue;
        size_t q = p + name.size() + 1;
        if (q >= tag.size()) break;
        char quote = tag[q];
        if (quote != '"' && quote != '\'') continue;
        size_t e = tag.find(quote, q + 1);
        if (e == std::string::npos) break;
        return xml_unescape(tag.substr(q + 1, e - q - 1));
    }
    return "";
}

// Texto de todas las <t> de un trozo (cadenas con formato: varios <r><t>…</t></r>), sin <rPh>.
std::string text_runs(const std::string& x) {
    std::string out;
    size_t p = 0;
    while ((p = find_tag(x, "t", p)) != std::string::npos) {
        size_t gt = x.find('>', p);
        if (gt == std::string::npos) break;
        if (x[gt - 1] == '/') {
            p = gt;
            continue;
        }
        size_t end = x.find("</t>", gt);
        if (end == std::string::npos) break;
        // Lo de dentro de <rPh> (lectura fonética) no se cuenta.
        size_t ph = x.rfind("<rPh", p), phe = ph == std::string::npos ? 0 : x.find("</rPh>", ph);
        if (ph == std::string::npos || phe < p) out += xml_unescape(x.substr(gt + 1, end - gt - 1));
        p = end + 4;
    }
    return out;
}

std::vector<std::vector<std::string>> read_xlsx(const std::string& bytes) {
    auto files = unzip(bytes);
    // Primera hoja según el libro; si no se encuentra, la habitual.
    std::string sheet_path = "xl/worksheets/sheet1.xml";
    auto wb = files.find("xl/workbook.xml");
    auto rels = files.find("xl/_rels/workbook.xml.rels");
    if (wb != files.end() && rels != files.end()) {
        size_t s = find_tag(wb->second, "sheet", 0);
        if (s != std::string::npos) {
            std::string tag = wb->second.substr(s, wb->second.find('>', s) - s);
            std::string rid = attr(tag, "id");
            for (size_t r = 0; (r = find_tag(rels->second, "Relationship", r)) != std::string::npos; ++r) {
                std::string rt = rels->second.substr(r, rels->second.find('>', r) - r);
                if (attr(rt, "Id") != rid) continue;
                std::string target = attr(rt, "Target");
                if (!target.empty() && target[0] == '/') sheet_path = target.substr(1);
                else if (!target.empty()) sheet_path = "xl/" + target;
                break;
            }
        }
    }
    auto sh = files.find(sheet_path);
    if (sh == files.end()) throw std::runtime_error(tr("El archivo de Excel no tiene ninguna hoja."));
    std::vector<std::string> shared;
    auto ss = files.find("xl/sharedStrings.xml");
    if (ss != files.end()) {
        const std::string& x = ss->second;
        for (size_t p = 0; (p = find_tag(x, "si", p)) != std::string::npos;) {
            size_t end = x.find("</si>", p);
            if (end == std::string::npos) end = x.size();
            shared.push_back(text_runs(x.substr(p, end - p)));
            p = end;
        }
    }
    const std::string& x = sh->second;
    std::vector<std::vector<std::string>> rows;
    size_t row_no = 0;
    for (size_t p = 0; (p = find_tag(x, "row", p)) != std::string::npos;) {
        size_t gt = x.find('>', p);
        if (gt == std::string::npos) break;
        std::string rtag = x.substr(p, gt - p);
        size_t r = std::strtoul(attr(rtag, "r").c_str(), nullptr, 10);
        row_no = r > 0 ? r : row_no + 1;
        if (rows.size() < row_no) rows.resize(row_no);
        auto& row = rows[row_no - 1];
        if (x[gt - 1] == '/') {
            p = gt;
            continue;
        }
        size_t end = x.find("</row>", gt);
        if (end == std::string::npos) end = x.size();
        size_t col = 0;
        for (size_t c = gt; (c = find_tag(x, "c", c)) != std::string::npos && c < end;) {
            size_t cgt = x.find('>', c);
            std::string ctag = x.substr(c, cgt - c);
            std::string ref = attr(ctag, "r");
            if (!ref.empty()) {
                size_t n = 0;
                for (char ch : ref) {
                    if (ch >= 'A' && ch <= 'Z') n = n * 26 + static_cast<size_t>(ch - 'A' + 1);
                    else break;
                }
                if (n > 0) col = n - 1;
            }
            std::string value;
            size_t next = cgt + 1;
            if (x[cgt - 1] != '/') {
                size_t cend = x.find("</c>", cgt);
                if (cend == std::string::npos) cend = end;
                std::string inner = x.substr(cgt + 1, cend - cgt - 1);
                std::string t = attr(ctag, "t");
                if (t == "inlineStr") {
                    value = text_runs(inner);
                } else {
                    size_t v = find_tag(inner, "v", 0);
                    if (v != std::string::npos) {
                        size_t vgt = inner.find('>', v), vend = inner.find("</v>", vgt);
                        if (vgt != std::string::npos && vend != std::string::npos)
                            value = xml_unescape(inner.substr(vgt + 1, vend - vgt - 1));
                    }
                    if (t == "s") {
                        size_t i = std::strtoul(value.c_str(), nullptr, 10);
                        value = i < shared.size() ? shared[i] : "";
                    } else if (t == "b") {
                        value = value == "1" ? "VERDADERO" : "FALSO";
                    }
                }
                next = cend + 4;
            }
            if (row.size() <= col) row.resize(col + 1);
            row[col] = value;
            ++col;
            c = next;
        }
        p = end;
    }
    return rows;
}

// ---- CSV ----------------------------------------------------------------------

bool valid_utf8(const std::string& s) {
    for (size_t i = 0; i < s.size();) {
        unsigned char c = static_cast<unsigned char>(s[i]);
        size_t n = c < 0x80 ? 0 : (c & 0xE0) == 0xC0 ? 1 : (c & 0xF0) == 0xE0 ? 2 : (c & 0xF8) == 0xF0 ? 3 : 99;
        if (n == 99 || i + n >= s.size()) return false;
        for (size_t k = 1; k <= n; ++k)
            if ((static_cast<unsigned char>(s[i + k]) & 0xC0) != 0x80) return false;
        i += n + 1;
    }
    return true;
}

std::vector<std::vector<std::string>> read_csv(std::string s) {
    if (s.compare(0, 3, "\xEF\xBB\xBF") == 0) s.erase(0, 3);
    if (!valid_utf8(s)) s = cp1252_to_utf8(s);  // Excel guarda los CSV en Windows-1252
    // Separador: el que más se repite fuera de comillas en las primeras líneas.
    char sep = ';';
    {
        size_t n[3] = {0, 0, 0};
        const char cand[3] = {';', ',', '\t'};
        bool q = false;
        int lines = 0;
        for (size_t i = 0; i < s.size() && lines < 5; ++i) {
            char c = s[i];
            if (c == '"') q = !q;
            else if (!q && c == '\n') ++lines;
            else if (!q)
                for (int k = 0; k < 3; ++k)
                    if (c == cand[k]) ++n[k];
        }
        int best = 0;
        for (int k = 1; k < 3; ++k)
            if (n[k] > n[best]) best = k;
        sep = cand[best];
    }
    std::vector<std::vector<std::string>> rows(1);
    std::string field;
    bool q = false, quoted = false;
    for (size_t i = 0; i < s.size(); ++i) {
        char c = s[i];
        if (q) {
            if (c == '"' && i + 1 < s.size() && s[i + 1] == '"') {
                field += '"';
                ++i;
            } else if (c == '"') {
                q = false;
            } else {
                field += c;
            }
        } else if (c == '"' && (field.empty() || !quoted)) {
            q = quoted = true;
        } else if (c == sep) {
            rows.back().push_back(field);
            field.clear();
            quoted = false;
        } else if (c == '\n' || c == '\r') {
            if (c == '\r' && i + 1 < s.size() && s[i + 1] == '\n') ++i;
            rows.back().push_back(field);
            field.clear();
            quoted = false;
            rows.emplace_back();
        } else {
            field += c;
        }
    }
    if (!field.empty() || !rows.back().empty()) rows.back().push_back(field);
    if (rows.back().empty()) rows.pop_back();
    return rows;
}

// ---- Base de datos ------------------------------------------------------------

struct Q {
    sqlite3_stmt* s = nullptr;
    Q(sqlite3* db, const char* sql) {
        if (sqlite3_prepare_v2(db, sql, -1, &s, nullptr) != SQLITE_OK)
            throw std::runtime_error(std::string(tr("Error de la base de datos: ")) + sqlite3_errmsg(db));
    }
    ~Q() { sqlite3_finalize(s); }
    Q& t(int i, const std::string& v) {
        sqlite3_bind_text(s, i, v.c_str(), static_cast<int>(v.size()), SQLITE_TRANSIENT);
        return *this;
    }
    Q& n(int i, int64_t v) {
        sqlite3_bind_int64(s, i, v);
        return *this;
    }
    Q& null(int i) {
        sqlite3_bind_null(s, i);
        return *this;
    }
    bool step() {
        int r = sqlite3_step(s);
        if (r == SQLITE_ROW) return true;
        if (r == SQLITE_DONE) return false;
        throw std::runtime_error(std::string(tr("Error de la base de datos: ")) + sqlite3_errmsg(sqlite3_db_handle(s)));
    }
    std::string text(int i) {
        auto p = sqlite3_column_text(s, i);
        return p ? reinterpret_cast<const char*>(p) : "";
    }
    int64_t i64(int i) { return sqlite3_column_int64(s, i); }
    bool is_null(int i) { return sqlite3_column_type(s, i) == SQLITE_NULL; }
};

void exec(sqlite3* db, const char* sql) {
    char* err = nullptr;
    if (sqlite3_exec(db, sql, nullptr, nullptr, &err) != SQLITE_OK) {
        std::string m = err ? err : "error";
        sqlite3_free(err);
        throw std::runtime_error(tr("Error de la base de datos: ") + m);
    }
}

}  // namespace

// ================================================================ Exportar

void export_loans(Catalog& cat, const std::string& format, const std::string& path) {
    ReportTable t;
    t.title = tr("Préstamos y ubicaciones");
    t.subtitle = trf("Generado el {0} por TotalTeca 2026", {format_date(std::time(nullptr), TextOptions{}.date_format)});
    t.headers = loan_columns();
    t.right_align.assign(t.headers.size(), false);
    auto row = [&] { return std::vector<std::string>(cN); };
    for (auto& l : locations(cat)) {
        auto r = row();
        r[cTipo] = tr("Ubicación");
        r[cUbicacion] = l.name;
        r[cNotas] = l.description;
        t.rows.push_back(r);
    }
    for (auto& b : borrowers(cat)) {
        auto r = row();
        r[cTipo] = "Persona";
        r[cPersona] = b.name;
        r[cContacto] = b.contact;
        r[cNotas] = b.notes;
        t.rows.push_back(r);
    }
    std::map<int64_t, Unit> units;
    for (auto& u : cat.units()) units[u.id] = u;
    std::vector<Unit> placed;
    for (auto& [id, u] : units)
        if (u.location_id || !u.location.empty()) placed.push_back(u);
    std::sort(placed.begin(), placed.end(), [](const Unit& a, const Unit& b) { return natural_less(fold(a.name), fold(b.name)); });
    for (auto& u : placed) {
        auto r = row();
        r[cTipo] = tr("Unidad");
        r[cUnidad] = u.name;
        r[cSerie] = u.serial;
        r[cUbicacion] = u.location;
        t.rows.push_back(r);
    }
    std::map<int64_t, std::string> contact;
    for (auto& b : borrowers(cat)) contact[b.id] = b.contact;
    auto loans = all_loans(cat);
    std::reverse(loans.begin(), loans.end());  // del más antiguo al más reciente
    for (auto& l : loans) {
        auto r = row();
        r[cTipo] = tr("Préstamo");
        r[cUnidad] = l.unit_name;
        r[cSerie] = units.count(l.unit_id) ? units[l.unit_id].serial : "";
        r[cPersona] = l.borrower_name;
        r[cPrestado] = dmy(l.lent_at.substr(0, 10));
        r[cDevolver] = dmy(l.due_at.substr(0, 10));
        r[cDevuelto] = l.returned_at ? dmy(l.returned_at->substr(0, 10)) : "";
        r[cNotas] = l.notes;
        t.rows.push_back(r);
    }
    t.notes.push_back(tr("Tipo: Ubicación, Persona, Unidad (su ubicación) o Préstamo. Fechas en dd/mm/aaaa. "
                         "Se puede editar y volver a importar en TotalTeca."));
    const std::string f = format;
    ReportFormat rf;
    if (f == "xlsx") rf = ReportFormat::Xlsx;
    else if (f == "csv") rf = ReportFormat::Csv;
    else throw std::runtime_error(trf("Formato no admitido: {0} (usa xlsx o csv).", {f}));
    std::string bytes = render_report(t, rf);
    std::ofstream o(u8(path), std::ios::binary | std::ios::trunc);
    if (!o) throw std::runtime_error(trf("No se pudo crear «{0}».", {path}));
    o << bytes;
    if (!o) throw std::runtime_error(trf("No se pudo escribir «{0}».", {path}));
}

// ================================================================ Leer hojas

std::vector<std::vector<std::string>> read_sheet(const std::string& path) {
    std::string bytes = read_all(path);
    if (bytes.compare(0, 4, "PK\x03\x04") == 0) return read_xlsx(bytes);
    return read_csv(bytes);
}

// ================================================================ Importar

ImportResult import_loans(Catalog& cat, const std::vector<std::vector<std::string>>& rows, bool apply) {
    sqlite3* db = cat.handle();
    // Títulos: la primera fila que tenga «Tipo» y «Unidad», «Ubicación» o «Persona».
    static const std::vector<std::pair<std::string, int>> kAliases = {
        {"tipo", cTipo},
        {"unidad", cUnidad},
        {"nombre de la unidad", cUnidad},
        {"numero de serie", cSerie},
        {"n.o de serie", cSerie},
        {"serie", cSerie},
        {"ubicacion", cUbicacion},
        {"persona", cPersona},
        {"prestado a", cPersona},
        {"contacto", cContacto},
        {"prestado el", cPrestado},
        {"fecha de prestamo", cPrestado},
        {"devolver el", cDevolver},
        {"fecha de devolucion", cDevolver},
        {"devuelto el", cDevuelto},
        {"notas", cNotas},
        {"descripcion", cNotas},
        // Títulos del archivo exportado con el programa en inglés.
        {"type", cTipo},
        {"drive", cUnidad},
        {"unit", cUnidad},
        {"serial number", cSerie},
        {"serial", cSerie},
        {"location", cUbicacion},
        {"person", cPersona},
        {"lent to", cPersona},
        {"contact", cContacto},
        {"lent on", cPrestado},
        {"return on", cDevolver},
        {"due on", cDevolver},
        {"returned on", cDevuelto},
        {"notes", cNotas},
        {"description", cNotas},
    };
    int header = -1;
    int map[cN];
    for (size_t i = 0; i < rows.size() && header < 0; ++i) {
        std::fill(std::begin(map), std::end(map), -1);
        int found = 0;
        for (size_t k = 0; k < rows[i].size(); ++k) {
            std::string h = fold(rows[i][k]);
            for (auto& [a, c] : kAliases)
                if (h == a && map[c] < 0) {
                    map[c] = static_cast<int>(k);
                    ++found;
                }
        }
        if (found >= 2 && (map[cTipo] >= 0 || map[cUnidad] >= 0 || map[cPersona] >= 0)) header = static_cast<int>(i);
    }
    if (header < 0)
        throw std::runtime_error(
            tr("No encuentro la fila de títulos (Tipo, Unidad, Ubicación, Persona…). "
               "Usa un archivo exportado desde «Préstamos y ubicaciones»."));

    ImportResult res;
    auto note = [&](const std::string& kind, const std::string& action, const std::string& name,
                    const std::string& detail, int row) {
        res.actions.push_back({kind, action, name, detail, row});
        if (action == "add") ++res.add;
        else if (action == "update") ++res.update;
        else if (action == "same") ++res.same;
        else ++res.skip;
    };

    // Lo que hay ahora (y lo que se va añadiendo en esta importación: id < 0 hasta aplicarla).
    struct Loc {
        int64_t id;
        std::string name, description;
    };
    struct Per {
        int64_t id;
        std::string name, contact, notes;
    };
    std::map<std::string, Loc> locs;  // por nombre plegado
    for (auto& l : locations(cat)) locs.emplace(fold(l.name), Loc{l.id, l.name, l.description});
    std::map<std::string, Per> pers;
    for (auto& b : borrowers(cat)) pers.emplace(fold(b.name), Per{b.id, b.name, b.contact, b.notes});
    auto units = cat.units();
    int64_t next_fake = -1;

    if (apply) exec(db, "SAVEPOINT tt_importar_prestamos");
    try {
        auto ensure_location = [&](const std::string& name, const std::string& desc, bool explicit_row, int row) -> int64_t {
            auto it = locs.find(fold(name));
            if (it == locs.end()) {
                int64_t id = next_fake--;
                if (apply) id = add_location(cat, Location{0, name, desc});
                locs.emplace(fold(name), Loc{id, name, desc});
                note("location", "add", name,
                     explicit_row ? (desc.empty() ? tr("Ubicación nueva") : tr("Ubicación nueva: ") + desc)
                                  : tr("Ubicación nueva (la usa una unidad del archivo)"),
                     row);
                return id;
            }
            if (explicit_row) {
                if (!desc.empty() && desc != it->second.description) {
                    note("location", "update", name, trf("Descripción: «{0}» → «{1}»", {it->second.description, desc}), row);
                    it->second.description = desc;
                    if (apply) update_location(cat, Location{it->second.id, it->second.name, desc});
                } else {
                    note("location", "same", name, tr("Ya está igual"), row);
                }
            }
            return it->second.id;
        };
        auto ensure_person = [&](const std::string& name, const std::string& contact, const std::string& notes,
                                 bool explicit_row, int row) -> int64_t {
            auto it = pers.find(fold(name));
            if (it == pers.end()) {
                int64_t id = next_fake--;
                if (apply) id = add_borrower(cat, Borrower{0, name, contact, notes});
                pers.emplace(fold(name), Per{id, name, contact, notes});
                note("borrower", "add", name,
                     explicit_row ? (contact.empty() ? tr("Persona nueva") : tr("Persona nueva: ") + contact)
                                  : tr("Persona nueva (sale en un préstamo del archivo)"),
                     row);
                return id;
            }
            if (explicit_row) {
                Per& p = it->second;
                std::string detail;
                if (!contact.empty() && contact != p.contact) detail += trf("Contacto: «{0}» → «{1}»", {p.contact, contact});
                if (!notes.empty() && notes != p.notes)
                    detail += (detail.empty() ? "" : "; ") + trf("Notas: «{0}» → «{1}»", {p.notes, notes});
                if (detail.empty()) {
                    note("borrower", "same", name, tr("Ya está igual"), row);
                } else {
                    if (!contact.empty()) p.contact = contact;
                    if (!notes.empty()) p.notes = notes;
                    note("borrower", "update", name, detail, row);
                    if (apply) update_borrower(cat, Borrower{p.id, p.name, p.contact, p.notes});
                }
            }
            return it->second.id;
        };
        // Unidad por nombre; si hay varias con ese nombre, el número de serie decide. (Solo por número
        // de serie no: las carpetas de un mismo disco catalogadas aparte lo comparten.)
        auto find_unit = [&](const std::string& name, const std::string& serial, std::string& why) -> Unit* {
            std::vector<Unit*> by_name;
            for (auto& u : units)
                if (fold(u.name) == fold(name)) by_name.push_back(&u);
            if (!serial.empty()) {
                std::vector<Unit*> both;
                for (auto* u : by_name)
                    if (fold(u->serial) == fold(serial)) both.push_back(u);
                if (both.size() == 1) return both.front();
            }
            if (by_name.size() == 1) return by_name.front();
            why = by_name.empty() ? tr("No hay ninguna unidad con ese nombre en el catálogo")
                                  : tr("Hay varias unidades con ese nombre; pon su número de serie");
            return nullptr;
        };

        // Préstamos activos por unidad (para no prestar dos veces la misma).
        std::map<int64_t, std::string> lent_to;
        for (auto& l : active_loans(cat)) lent_to[l.unit_id] = l.borrower_name;

        // Primero ubicaciones y personas, luego unidades y préstamos (sea cual sea el orden del archivo).
        for (int pass = 0; pass < 2; ++pass) {
            for (size_t i = static_cast<size_t>(header) + 1; i < rows.size(); ++i) {
                const auto& r = rows[i];
                auto get = [&](int c) { return map[c] >= 0 && static_cast<size_t>(map[c]) < r.size() ? trim(r[map[c]]) : std::string(); };
                const int row = static_cast<int>(i) + 1;
                std::string tipo = fold(get(cTipo));
                if (tipo == "location") tipo = "ubicacion";
                else if (tipo == "person") tipo = "persona";
                else if (tipo == "drive" || tipo == "unit") tipo = "unidad";
                else if (tipo == "loan") tipo = "prestamo";
                const std::string unidad = get(cUnidad), serie = get(cSerie), ubic = get(cUbicacion),
                                  persona = get(cPersona), contacto = get(cContacto), prestado = get(cPrestado),
                                  devolver = get(cDevolver), devuelto = get(cDevuelto), notas = get(cNotas);
                if (tipo.empty()) {  // sin columna «Tipo»: se deduce
                    if (!unidad.empty() && !persona.empty()) tipo = "prestamo";
                    else if (!unidad.empty() && !ubic.empty()) tipo = "unidad";
                    else if (!persona.empty()) tipo = "persona";
                    else if (!ubic.empty()) tipo = "ubicacion";
                    else continue;  // fila vacía
                }
                if (pass == 0) {
                    if (tipo == "ubicacion") {
                        if (ubic.empty()) note("location", "skip", "", tr("Fila sin nombre de ubicación"), row);
                        else ensure_location(ubic, notas, true, row);
                    } else if (tipo == "persona") {
                        if (persona.empty()) note("borrower", "skip", "", tr("Fila sin nombre de persona"), row);
                        else ensure_person(persona, contacto, notas, true, row);
                    } else if (tipo != "unidad" && tipo != "prestamo" &&
                               (unidad + serie + ubic + persona + contacto + prestado + devolver + devuelto + notas).empty()) {
                        // Solo la primera columna (p. ej. la nota del final de la hoja): se ignora.
                    } else if (tipo != "unidad" && tipo != "prestamo") {
                        note("", "skip", get(cTipo), tr("Tipo desconocido (usa Ubicación, Persona, Unidad o Préstamo)"), row);
                    }
                    continue;
                }
                if (tipo == "unidad") {
                    std::string why;
                    Unit* u = unidad.empty() ? nullptr : find_unit(unidad, serie, why);
                    if (!u) {
                        note("unit", "skip", unidad, unidad.empty() ? tr("Fila sin nombre de unidad") : why, row);
                        continue;
                    }
                    if (fold(u->location) == fold(ubic) && (ubic.empty() || u->location_id)) {
                        note("unit", "same", u->name, ubic.empty() ? tr("Sin ubicación") : trf("Ya está en «{0}»", {u->location}), row);
                        continue;
                    }
                    std::optional<int64_t> loc;
                    if (!ubic.empty()) loc = ensure_location(ubic, "", false, 0);
                    note("unit", "update", u->name,
                         ubic.empty()                          ? trf("Quitar la ubicación «{0}»", {u->location})
                         : u->location.empty()                 ? trf("Ubicación: «{0}»", {ubic})
                         : fold(u->location) == fold(ubic)     ? trf("Asociar a la ubicación «{0}»", {ubic})
                                                               : trf("Ubicación: «{0}» → «{1}»", {u->location, ubic}),
                         row);
                    if (apply) set_unit_location(cat, u->id, loc);
                    u->location = ubic;
                    u->location_id = loc;
                } else if (tipo == "prestamo") {
                    std::string why;
                    Unit* u = unidad.empty() ? nullptr : find_unit(unidad, serie, why);
                    const std::string name = unidad + (persona.empty() ? "" : " → " + persona);
                    if (!u) {
                        note("loan", "skip", name, unidad.empty() ? tr("Fila sin nombre de unidad") : why, row);
                        continue;
                    }
                    if (persona.empty()) {
                        note("loan", "skip", name, tr("Falta la persona"), row);
                        continue;
                    }
                    auto lent = parse_any_date(prestado), due = parse_any_date(devolver), ret = parse_any_date(devuelto);
                    if (!lent || lent->empty() || !due || !ret) {
                        note("loan", "skip", name,
                             !lent || lent->empty() ? tr("Falta la fecha del préstamo o no es válida")
                                                    : tr("Fecha no válida (usa dd/mm/aaaa)"),
                             row);
                        continue;
                    }
                    std::string due_s = due->empty() ? add_days(*lent, 30) : *due;
                    if (due_s < *lent || (!ret->empty() && *ret < *lent)) {
                        note("loan", "skip", name, tr("Las fechas no cuadran (devolución antes del préstamo)"), row);
                        continue;
                    }
                    // ¿Ya está ese préstamo (misma unidad, persona y fecha)?
                    Q q(db, "SELECT l.id,l.due_at,l.returned_at,l.notes,b.name FROM loans l "
                            "JOIN borrowers b ON b.id=l.borrower_id WHERE l.unit_id=?1 AND substr(l.lent_at,1,10)=?2");
                    q.n(1, u->id).t(2, *lent);
                    std::optional<int64_t> found;
                    std::string f_due, f_notes;
                    bool f_returned = false;
                    while (q.step()) {
                        if (fold(q.text(4)) != fold(persona)) continue;
                        found = q.i64(0);
                        f_due = q.text(1).substr(0, 10);
                        f_returned = !q.is_null(2);
                        f_notes = q.text(3);
                        break;
                    }
                    const std::string who = u->name + " → " + persona;
                    if (found) {
                        std::string detail;
                        bool ret_now = !ret->empty() && !f_returned;
                        if (ret_now) detail = trf("Devuelto el {0}", {dmy(*ret)});
                        bool due_changed = !due->empty() && *due != f_due;
                        bool notes_changed = !notas.empty() && notas != f_notes;
                        if (due_changed) detail += (detail.empty() ? "" : "; ") + trf("Devolver el {0}", {dmy(*due)});
                        if (notes_changed) detail += (detail.empty() ? "" : "; ") + std::string(tr("Notas nuevas"));
                        if (detail.empty()) {
                            note("loan", "same", who, tr("Ya está igual"), row);
                            continue;
                        }
                        note("loan", "update", who, detail, row);
                        if (ret_now) lent_to.erase(u->id);
                        if (apply) {
                            if (due_changed || notes_changed)
                                update_loan(cat, *found, due_changed ? *due : f_due, notes_changed ? notas : f_notes);
                            if (ret_now) return_loan(cat, *found, *ret);
                        }
                        continue;
                    }
                    if (ret->empty() && lent_to.count(u->id)) {
                        note("loan", "skip", who, trf("La unidad ya está prestada a {0}", {lent_to[u->id]}), row);
                        continue;
                    }
                    int64_t pid = ensure_person(persona, "", "", false, 0);
                    note("loan", "add", who,
                         ret->empty() ? trf("Prestado el {0}, devolver el {1}", {dmy(*lent), dmy(due_s)})
                                      : trf("Prestado el {0}, devuelto el {1}", {dmy(*lent), dmy(*ret)}),
                         row);
                    if (ret->empty()) lent_to[u->id] = persona;
                    if (apply) {
                        Q ins(db, "INSERT INTO loans(unit_id,borrower_id,lent_at,due_at,returned_at,notes) VALUES(?,?,?,?,?,?)");
                        ins.n(1, u->id).n(2, pid).t(3, *lent).t(4, due_s);
                        if (ret->empty()) ins.null(5);
                        else ins.t(5, *ret);
                        ins.t(6, notas);
                        ins.step();
                    }
                }
            }
        }
        if (apply) exec(db, "RELEASE tt_importar_prestamos");
    } catch (...) {
        if (apply) sqlite3_exec(db, "ROLLBACK TO tt_importar_prestamos; RELEASE tt_importar_prestamos", nullptr, nullptr, nullptr);
        throw;
    }
    return res;
}

}  // namespace totalteca
