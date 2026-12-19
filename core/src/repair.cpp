// TotalTeca 2026 – «Reparar nombres mal leídos»: ver repair.hpp.
#include "totalteca/repair.hpp"
#include "totalteca/idioma.hpp"

#include <sqlite3.h>

#include <set>
#include <stdexcept>

#include "totalteca/catalog.hpp"
#include "totalteca/text.hpp"

namespace totalteca {

namespace {

// Windows-1252, posiciones 0x80–0x9F (como en text.cpp, con las cinco libres como U+0081…).
const char32_t kAlto[32] = {0x20AC, 0x0081, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021,
                            0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0x008D, 0x017D, 0x008F,
                            0x0090, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
                            0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0x009D, 0x017E, 0x0178};

std::vector<char32_t> decodificar(const std::string& s) {
    std::vector<char32_t> out;
    size_t i = 0;
    while (i < s.size()) {
        unsigned char c = static_cast<unsigned char>(s[i]);
        char32_t cp;
        int n;
        if (c < 0x80) { cp = c; n = 1; }
        else if ((c >> 5) == 0x6) { cp = c & 0x1F; n = 2; }
        else if ((c >> 4) == 0xE) { cp = c & 0x0F; n = 3; }
        else if ((c >> 3) == 0x1E) { cp = c & 0x07; n = 4; }
        else { cp = 0xFFFD; n = 1; }
        if (i + n > s.size()) { cp = 0xFFFD; n = 1; }
        for (int k = 1; k < n && cp != 0xFFFD; ++k) {
            unsigned char cc = static_cast<unsigned char>(s[i + k]);
            if ((cc >> 6) != 0x2) { cp = 0xFFFD; n = 1; break; }
            cp = (cp << 6) | (cc & 0x3F);
        }
        out.push_back(cp);
        i += n;
    }
    return out;
}

void poner(std::string& out, char32_t cp) {
    if (cp < 0x80) {
        out += static_cast<char>(cp);
    } else if (cp < 0x800) {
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
}

// Byte de Windows-1252 de cada letra: 0..255; -1 = «�» (byte perdido); -2 = no es de Windows-1252.
int byte_de(char32_t cp) {
    if (cp < 0x80 || (cp >= 0xA0 && cp <= 0xFF)) return static_cast<int>(cp);
    if (cp == 0xFFFD) return -1;
    for (int k = 0; k < 32; ++k)
        if (kAlto[k] == cp) return 0x80 + k;
    return -2;
}

bool continuacion(int b) { return b == -1 || (b >= 0x80 && b <= 0xBF); }

// El byte perdido más probable tras [previos] (bytes ya conocidos de la misma letra).
int probable(const std::vector<int>& previos) {
    // «â€�» = comilla de cierre ” (E2 80 9D), muy frecuente; en lo demás, el primero de los perdidos
    // (0x81: «Ì�» = tilde aguda combinada, «Ã�» = Á).
    if (previos.size() == 2 && previos[0] == 0xE2 && previos[1] == 0x80) return 0x9D;
    return 0x81;
}

// Letra + tilde suelta → la letra con tilde (lo que más sale en nombres: vocales, ñ, ç).
char32_t juntar(char32_t base, char32_t marca) {
    struct T { char32_t base, marca, junta; };
    static const T tabla[] = {
        {'a', 0x300, 0xE0}, {'a', 0x301, 0xE1}, {'a', 0x302, 0xE2}, {'a', 0x303, 0xE3}, {'a', 0x308, 0xE4},
        {'e', 0x300, 0xE8}, {'e', 0x301, 0xE9}, {'e', 0x302, 0xEA}, {'e', 0x308, 0xEB},
        {'i', 0x300, 0xEC}, {'i', 0x301, 0xED}, {'i', 0x302, 0xEE}, {'i', 0x308, 0xEF},
        {'o', 0x300, 0xF2}, {'o', 0x301, 0xF3}, {'o', 0x302, 0xF4}, {'o', 0x303, 0xF5}, {'o', 0x308, 0xF6},
        {'u', 0x300, 0xF9}, {'u', 0x301, 0xFA}, {'u', 0x302, 0xFB}, {'u', 0x308, 0xFC},
        {'y', 0x301, 0xFD}, {'y', 0x308, 0xFF}, {'n', 0x303, 0xF1}, {'c', 0x327, 0xE7},
        {'A', 0x300, 0xC0}, {'A', 0x301, 0xC1}, {'A', 0x302, 0xC2}, {'A', 0x303, 0xC3}, {'A', 0x308, 0xC4},
        {'E', 0x300, 0xC8}, {'E', 0x301, 0xC9}, {'E', 0x302, 0xCA}, {'E', 0x308, 0xCB},
        {'I', 0x300, 0xCC}, {'I', 0x301, 0xCD}, {'I', 0x302, 0xCE}, {'I', 0x308, 0xCF},
        {'O', 0x300, 0xD2}, {'O', 0x301, 0xD3}, {'O', 0x302, 0xD4}, {'O', 0x303, 0xD5}, {'O', 0x308, 0xD6},
        {'U', 0x300, 0xD9}, {'U', 0x301, 0xDA}, {'U', 0x302, 0xDB}, {'U', 0x308, 0xDC},
        {'Y', 0x301, 0xDD}, {'N', 0x303, 0xD1}, {'C', 0x327, 0xC7},
    };
    for (const auto& t : tabla)
        if (t.base == base && t.marca == marca) return t.junta;
    return 0;
}

}  // namespace

namespace {

/// Una pasada: deshace una capa de UTF-8 leído como Windows-1252.
std::string repair_once(const std::string& text, bool* guessed) {
    if (guessed) *guessed = false;
    bool alguno = false;
    for (unsigned char c : text)
        if (c >= 0x80) alguno = true;
    if (!alguno) return {};
    const auto cps = decodificar(text);
    std::vector<int> bytes;
    bytes.reserve(cps.size());
    for (char32_t cp : cps) bytes.push_back(byte_de(cp));

    std::vector<char32_t> out;
    bool cambiado = false, adivinado = false;
    for (size_t i = 0; i < cps.size();) {
        const int b = bytes[i];
        int n = 0;
        char32_t cp = 0;
        if (b >= 0xC2 && b <= 0xDF) { n = 2; cp = static_cast<char32_t>(b & 0x1F); }
        else if (b >= 0xE0 && b <= 0xEF) { n = 3; cp = static_cast<char32_t>(b & 0x0F); }
        else if (b >= 0xF0 && b <= 0xF4) { n = 4; cp = static_cast<char32_t>(b & 0x07); }
        bool vale = n > 0 && i + static_cast<size_t>(n) <= cps.size();
        bool supuesto = false;
        std::vector<int> leidos{b};
        for (int k = 1; vale && k < n; ++k) {
            int c = bytes[i + static_cast<size_t>(k)];
            if (!continuacion(c)) { vale = false; break; }
            if (c == -1) {
                c = probable(leidos);
                supuesto = true;
            }
            leidos.push_back(c);
            cp = (cp << 6) | static_cast<char32_t>(c & 0x3F);
        }
        // Sin formas demasiado largas, mitades de pares (D800–DFFF) ni más allá de U+10FFFF.
        if (vale) {
            if ((n == 3 && cp < 0x800) || (n == 4 && (cp < 0x10000 || cp > 0x10FFFF)) ||
                (cp >= 0xD800 && cp <= 0xDFFF))
                vale = false;
        }
        if (vale) {
            out.push_back(cp);
            cambiado = true;
            adivinado = adivinado || supuesto;
            i += static_cast<size_t>(n);
        } else {
            out.push_back(cps[i]);
            ++i;
        }
    }
    if (!cambiado) return {};
    // Tildes sueltas («e» + U+0301): con su letra.
    std::vector<char32_t> junto;
    for (char32_t cp : out) {
        if (!junto.empty() && cp >= 0x300 && cp <= 0x36F) {
            if (char32_t j = juntar(junto.back(), cp)) {
                junto.back() = j;
                continue;
            }
        }
        junto.push_back(cp);
    }
    std::string r;
    for (char32_t cp : junto) poner(r, cp);
    if (r == text) return {};
    if (guessed) *guessed = adivinado;
    return r;
}

/// Queda la huella de otra capa mal leída: una secuencia que pasaría por UTF-8 y que en un nombre de verdad no
/// sale nunca: «Ã»/«Â» delante (tildes y eñes), tres o cuatro letras seguidas («â—\u0081» = «◁») o un carácter de
/// control invisible U+0080–U+009F («Ì\u0081» = tilde suelta de los nombres de Mac). Un «Ä»» de verdad no la tiene,
/// así que se queda como está (n267: 132 nombres salían en una segunda tanda).
bool queda_otra_capa(const std::string& text) {
    const auto cps = decodificar(text);
    for (size_t i = 0; i < cps.size(); ++i) {
        const int b = byte_de(cps[i]);
        size_t n = 0;
        if (b >= 0xC2 && b <= 0xDF) n = 2;
        else if (b >= 0xE0 && b <= 0xEF) n = 3;
        else if (b >= 0xF0 && b <= 0xF4) n = 4;
        if (n == 0 || i + n > cps.size()) continue;
        bool vale = true, control = false;
        for (size_t k = 1; k < n; ++k) {
            const int c = byte_de(cps[i + k]);
            if (!continuacion(c)) { vale = false; break; }
            if (c == -1 || (cps[i + k] >= 0x80 && cps[i + k] <= 0x9F)) control = true;
        }
        if (!vale) continue;
        if (n >= 3 || control || cps[i] == 0xC3 || cps[i] == 0xC2) return true;
    }
    return false;
}

}  // namespace

std::string repair_mojibake(const std::string& text, bool* guessed) {
    // Algunos nombres se leyeron mal dos o más veces («Ã\u0192Â©» → «Ã©» → «é»): se repite hasta que queda
    // limpio, para repararlo todo de una vez (n266: hacía falta repetir «Reparar» varias veces).
    if (guessed) *guessed = false;
    std::string actual = text;
    for (int vuelta = 0; vuelta < 4; ++vuelta) {
        if (vuelta > 0 && !queda_otra_capa(actual)) break;
        bool g = false;
        std::string r = repair_once(actual, &g);
        if (r.empty()) break;
        if (guessed && g) *guessed = true;
        actual = std::move(r);
    }
    return actual == text ? std::string() : actual;
}

namespace {

struct Consulta {
    sqlite3_stmt* st = nullptr;
    Consulta(sqlite3* db, const char* sql) {
        if (sqlite3_prepare_v2(db, sql, -1, &st, nullptr) != SQLITE_OK)
            throw std::runtime_error(sqlite3_errmsg(db));
    }
    ~Consulta() { sqlite3_finalize(st); }
    bool fila() { return sqlite3_step(st) == SQLITE_ROW; }
    int64_t i(int n) { return sqlite3_column_int64(st, n); }
    std::string t(int n) {
        auto* x = sqlite3_column_text(st, n);
        return x ? reinterpret_cast<const char*>(x) : "";
    }
};

}  // namespace

std::vector<NameRepair> find_name_repairs(Catalog& cat, size_t limit) {
    std::vector<NameRepair> out;
    sqlite3* db = cat.handle();
    auto mirar = [&](const char* kind, const char* what, int64_t id, const std::string& texto,
                     const std::string& where) {
        if (out.size() >= limit) return;
        bool g = false;
        std::string r = repair_mojibake(texto, &g);
        if (r.empty()) return;
        NameRepair n;
        n.kind = kind;
        n.id = id;
        n.what = what;
        n.where = where;
        n.original = texto;
        n.repaired = std::move(r);
        n.guessed = g;
        out.push_back(std::move(n));
    };
    {
        Consulta q(db, "SELECT id,name FROM groups ORDER BY name COLLATE TTNATURAL");
        while (q.fila()) mirar("grupo", "Grupo", q.i(0), q.t(1), "");
    }
    {
        Consulta q(db, "SELECT id,name,label FROM units ORDER BY name COLLATE TTNATURAL");
        while (q.fila()) {
            mirar("unidad", "Unidad", q.i(0), q.t(1), "");
            mirar("etiqueta", tr("Etiqueta del volumen"), q.i(0), q.t(2), q.t(1));
        }
    }
    // Primero se buscan (rápido) y luego se pone dónde está cada uno.
    const size_t desde = out.size();
    {
        Consulta q(db, "SELECT id,name,is_dir FROM entries");
        while (q.fila()) mirar("entrada", q.i(2) ? "Carpeta" : "Archivo", q.i(0), q.t(1), "");
    }
    {
        Consulta q(db, "SELECT a.id,a.alias,a.entry_id FROM aliases a");
        while (q.fila()) {
            const size_t antes = out.size();
            mirar("alias", tr("Nombre alternativo"), q.i(0), q.t(1), "");
            if (out.size() > antes) out.back().where = cat.path_of(q.i(2));
        }
    }
    for (size_t k = desde; k < out.size(); ++k) {
        if (out[k].kind != "entrada") continue;
        std::string ruta = cat.path_of(out[k].id);
        // La carpeta donde está (sin el propio nombre).
        auto barra = ruta.find_last_of('\\');
        if (barra != std::string::npos && barra > 0 && ruta[barra - 1] != ':') ruta.erase(barra);
        else if (barra != std::string::npos) ruta.erase(barra + 1);
        out[k].where = ruta;
    }
    return out;
}

int64_t apply_name_repairs(Catalog& cat, const std::vector<std::pair<std::string, int64_t>>& only) {
    auto todas = find_name_repairs(cat, static_cast<size_t>(-1));
    sqlite3* db = cat.handle();
    // Con miles de nombres marcados, buscar cada uno en la lista se notaba: se mira en un conjunto.
    std::set<std::pair<std::string, int64_t>> marcadas(only.begin(), only.end());
    auto elegida = [&](const NameRepair& r) { return marcadas.empty() || marcadas.count({r.kind, r.id}) > 0; };
    auto hacer = [&](const char* sql, const std::string& texto, int64_t id, const std::string& extra = {},
                     bool con_extra = false) {
        sqlite3_stmt* st = nullptr;
        if (sqlite3_prepare_v2(db, sql, -1, &st, nullptr) != SQLITE_OK) throw std::runtime_error(sqlite3_errmsg(db));
        int k = 1;
        sqlite3_bind_text(st, k++, texto.c_str(), -1, SQLITE_TRANSIENT);
        if (con_extra) sqlite3_bind_text(st, k++, extra.c_str(), -1, SQLITE_TRANSIENT);
        sqlite3_bind_int64(st, k, id);
        int rc = sqlite3_step(st);
        sqlite3_finalize(st);
        if (rc != SQLITE_DONE) throw std::runtime_error(sqlite3_errmsg(db));
    };
    auto sin_texto = [&](const char* sql, int64_t id) {
        sqlite3_stmt* st = nullptr;
        if (sqlite3_prepare_v2(db, sql, -1, &st, nullptr) != SQLITE_OK) throw std::runtime_error(sqlite3_errmsg(db));
        sqlite3_bind_int64(st, 1, id);
        int rc = sqlite3_step(st);
        sqlite3_finalize(st);
        if (rc != SQLITE_DONE) throw std::runtime_error(sqlite3_errmsg(db));
    };
    int64_t n = 0;
    const bool propia = sqlite3_get_autocommit(db) != 0;
    if (propia) cat.begin();
    try {
        for (const auto& r : todas) {
            if (!elegida(r)) continue;
            if (r.kind == "grupo") {
                hacer("UPDATE groups SET name=?, modified=strftime('%Y-%m-%dT%H:%M:%SZ','now') WHERE id=?", r.repaired,
                      r.id);
            } else if (r.kind == "unidad") {
                hacer("UPDATE units SET name=? WHERE id=?", r.repaired, r.id);
            } else if (r.kind == "etiqueta") {
                hacer("UPDATE units SET label=? WHERE id=?", r.repaired, r.id);
            } else if (r.kind == "entrada") {
                // Si la reparación deja un «\» o «/» (no debería), se deja como estaba.
                if (r.repaired.find_first_of("\\/") != std::string::npos) continue;
                sin_texto("INSERT INTO entries_fts(entries_fts,rowid,name) SELECT 'delete',id,name FROM entries "
                          "WHERE id=?",
                          r.id);
                hacer("UPDATE entries SET name=?, ext=CASE WHEN is_dir THEN '' WHEN ext='cda' THEN 'cda' ELSE ? END "
                      "WHERE id=?",
                      r.repaired, r.id, extension_of(r.repaired), true);
                sin_texto("INSERT INTO entries_fts(rowid,name) SELECT id,name FROM entries WHERE id=?", r.id);
            } else if (r.kind == "alias") {
                // (aliases_fts se pone al día solo, con los disparadores de la tabla.)
                // Si ya tiene ese nombre alternativo (bien escrito), sobra el estropeado.
                bool repetido = false;
                {
                    sqlite3_stmt* st = nullptr;
                    sqlite3_prepare_v2(db,
                                       "SELECT 1 FROM aliases a JOIN aliases b ON b.entry_id=a.entry_id AND b.id<>a.id "
                                       "WHERE a.id=? AND b.alias=?",
                                       -1, &st, nullptr);
                    sqlite3_bind_int64(st, 1, r.id);
                    sqlite3_bind_text(st, 2, r.repaired.c_str(), -1, SQLITE_TRANSIENT);
                    repetido = sqlite3_step(st) == SQLITE_ROW;
                    sqlite3_finalize(st);
                }
                if (repetido) sin_texto("DELETE FROM aliases WHERE id=?", r.id);
                else hacer("UPDATE aliases SET alias=? WHERE id=?", r.repaired, r.id);
            } else {
                continue;
            }
            ++n;
        }
        if (propia) cat.commit();
    } catch (...) {
        if (propia) cat.rollback();
        throw;
    }
    return n;
}

}  // namespace totalteca
