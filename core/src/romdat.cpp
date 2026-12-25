// TotalTeca 2026 – listados de ROMs (archivos DAT) y verificación de ROMs.
#include "totalteca/romdat.hpp"
#include "totalteca/idioma.hpp"

#include <algorithm>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <functional>
#include <sstream>
#include <stdexcept>
#include <unordered_map>

#include "totalteca/text.hpp"

namespace fs = std::filesystem;

namespace totalteca {

namespace {

fs::path from_utf8(const std::string& s) {
#if defined(__cpp_char8_t)
    return fs::path(std::u8string(s.begin(), s.end()));
#else
    return fs::u8path(s);
#endif
}

inline bool is_space(char c) { return c == ' ' || c == '\t' || c == '\r' || c == '\n'; }

std::string trim(const std::string& s) {
    size_t a = 0, b = s.size();
    while (a < b && is_space(s[a])) ++a;
    while (b > a && is_space(s[b - 1])) --b;
    return s.substr(a, b - a);
}

std::string lower(std::string s) {
    for (auto& c : s)
        if (c >= 'A' && c <= 'Z') c = static_cast<char>(c - 'A' + 'a');
    return s;
}

void append_utf8(std::string& out, uint32_t cp) {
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

int64_t parse_size(const std::string& v) {
    std::string t = trim(v);
    if (t.empty()) return -1;
    char* end = nullptr;
    long long n = (t.size() > 2 && t[0] == '0' && (t[1] == 'x' || t[1] == 'X')) ? std::strtoll(t.c_str() + 2, &end, 16)
                                                                              : std::strtoll(t.c_str(), &end, 10);
    if (end == t.c_str() || n < 0) return -1;
    return static_cast<int64_t>(n);
}

// Nombre de archivo sin carpetas (admite '/' y '\').
std::string base_name(const std::string& p) {
    auto pos = p.find_last_of("/\\");
    return pos == std::string::npos ? p : p.substr(pos + 1);
}

std::string read_whole_file(const std::string& path) {
    std::ifstream in(from_utf8(path), std::ios::binary);
    if (!in) throw std::runtime_error("No se puede abrir el archivo: " + path);
    std::ostringstream ss;
    ss << in.rdbuf();
    return ss.str();
}

// Quita la marca BOM de UTF-8 y devuelve la posición del primer carácter útil.
size_t skip_bom_and_space(const std::string& s) {
    size_t i = (s.size() >= 3 && static_cast<unsigned char>(s[0]) == 0xEF &&
                static_cast<unsigned char>(s[1]) == 0xBB && static_cast<unsigned char>(s[2]) == 0xBF)
                   ? 3
                   : 0;
    while (i < s.size() && is_space(s[i])) ++i;
    return i;
}

// ---------------------------------------------------------------------------
// Lector XML (Logiqx)
// ---------------------------------------------------------------------------

struct Attr {
    std::string name, value;
};

class LogiqxReader {
public:
    explicit LogiqxReader(const std::string& s) : s_(s) {}

    DatFile run() {
        dat_.format = "logiqx";
        size_t i = skip_bom_and_space(s_);
        const size_t n = s_.size();
        while (i < n) {
            size_t lt = s_.find('<', i);
            if (lt == std::string::npos) lt = n;
            if (capturing_ && lt > i) text_.append(s_, i, lt - i);
            if (lt >= n) break;
            i = lt;
            if (s_.compare(i, 4, "<!--") == 0) {
                i = skip_past(i + 4, "-->");
            } else if (s_.compare(i, 9, "<![CDATA[") == 0) {
                size_t e = s_.find("]]>", i + 9);
                if (e == std::string::npos) fail("CDATA sin cerrar");
                if (capturing_) {
                    cdata_.push_back({text_.size(), e - (i + 9)});
                    text_.append(s_, i + 9, e - (i + 9));
                }
                i = e + 3;
            } else if (s_.compare(i, 2, "<!") == 0) {
                i = skip_doctype(i + 2);
            } else if (s_.compare(i, 2, "<?") == 0) {
                i = skip_past(i + 2, "?>");
            } else if (s_.compare(i, 2, "</") == 0) {
                size_t gt = s_.find('>', i + 2);
                if (gt == std::string::npos) fail("etiqueta de cierre sin '>'");
                end_element(trim(s_.substr(i + 2, gt - i - 2)));
                i = gt + 1;
            } else {
                i = start_tag(i + 1);
            }
        }
        if (!seen_root_) throw std::runtime_error("El archivo no es un DAT Logiqx (falta <datafile>).");
        return std::move(dat_);
    }

private:
    [[noreturn]] void fail(const char* what) {
        throw std::runtime_error(std::string("DAT XML no válido: ") + what + ".");
    }

    size_t skip_past(size_t from, const char* end) {
        size_t e = s_.find(end, from);
        if (e == std::string::npos) fail("comentario o instrucción sin cerrar");
        return e + std::strlen(end);
    }

    // <!DOCTYPE … [ … ]> con posibles corchetes y comillas.
    size_t skip_doctype(size_t i) {
        int depth = 0;
        char quote = 0;
        for (; i < s_.size(); ++i) {
            char c = s_[i];
            if (quote) {
                if (c == quote) quote = 0;
            } else if (c == '"' || c == '\'') {
                quote = c;
            } else if (c == '[') {
                ++depth;
            } else if (c == ']') {
                --depth;
            } else if (c == '>' && depth <= 0) {
                return i + 1;
            }
        }
        fail("DOCTYPE sin cerrar");
    }

    static bool name_char(char c) { return !is_space(c) && c != '/' && c != '>' && c != '='; }

    size_t start_tag(size_t i) {
        const size_t n = s_.size();
        size_t a = i;
        while (i < n && name_char(s_[i])) ++i;
        std::string name = s_.substr(a, i - a);
        if (name.empty()) fail("etiqueta sin nombre");
        attrs_.clear();
        bool self_close = false;
        for (;;) {
            while (i < n && is_space(s_[i])) ++i;
            if (i >= n) fail("etiqueta sin cerrar");
            if (s_[i] == '>') {
                ++i;
                break;
            }
            if (s_[i] == '/') {
                if (i + 1 < n && s_[i + 1] == '>') {
                    self_close = true;
                    i += 2;
                    break;
                }
                fail("'/' inesperado");
            }
            size_t an = i;
            while (i < n && name_char(s_[i])) ++i;
            Attr at;
            at.name = s_.substr(an, i - an);
            while (i < n && is_space(s_[i])) ++i;
            if (i < n && s_[i] == '=') {
                ++i;
                while (i < n && is_space(s_[i])) ++i;
                if (i >= n) fail("atributo sin valor");
                char q = s_[i];
                if (q == '"' || q == '\'') {
                    size_t e = s_.find(q, i + 1);
                    if (e == std::string::npos) fail("atributo sin cerrar");
                    at.value = xml_unescape(s_.substr(i + 1, e - i - 1));
                    i = e + 1;
                } else {  // valor sin comillas (XML mal formado, pero se tolera)
                    size_t v = i;
                    while (i < n && !is_space(s_[i]) && s_[i] != '>' && s_[i] != '/') ++i;
                    at.value = xml_unescape(s_.substr(v, i - v));
                }
            } else if (at.name.empty()) {
                ++i;  // carácter extraño: se salta
                continue;
            }
            attrs_.push_back(std::move(at));
        }
        start_element(name);
        if (self_close) end_element(name);
        return i;
    }

    const std::string* attr(const char* name) const {
        for (auto& a : attrs_)
            if (a.name == name) return &a.value;
        return nullptr;
    }

    static bool is_game_tag(const std::string& n) { return n == "game" || n == "machine" || n == "software"; }

    void start_element(const std::string& name) {
        const std::string parent = stack_.empty() ? std::string() : stack_.back();
        stack_.push_back(name);
        if (name == "datafile") {
            seen_root_ = true;
        } else if (name == "header" && parent == "datafile") {
            in_header_ = true;
        } else if (is_game_tag(name) && parent == "datafile") {
            in_game_ = true;
            game_ = DatGame{};
            if (auto v = attr("name")) game_.name = *v;
            if (auto v = attr("cloneof")) game_.cloneof = *v;
        } else if (name == "rom" && in_game_ && is_game_tag(parent)) {
            DatRom r;
            if (auto v = attr("name")) r.name = *v;
            if (auto v = attr("size")) r.size = parse_size(*v);
            if (auto v = attr("crc")) r.crc = normalize_hash(*v, 8);
            if (auto v = attr("md5")) r.md5 = normalize_hash(*v);
            if (auto v = attr("sha1")) r.sha1 = normalize_hash(*v);
            if (auto v = attr("status")) r.status = *v;
            game_.roms.push_back(std::move(r));
        } else if ((in_header_ && parent == "header") || (in_game_ && is_game_tag(parent))) {
            capturing_ = true;
            capture_depth_ = stack_.size();
            text_.clear();
            cdata_.clear();
        }
    }

    void end_element(const std::string& name) {
        if (capturing_ && stack_.size() == capture_depth_ && stack_.back() == name) {
            std::string v = trim(decode_text());
            if (in_game_) {
                if (name == "description") game_.description = v;
            } else if (in_header_) {
                if (name == "name") dat_.name = v;
                else if (name == "description") dat_.description = v;
                else if (name == "version") dat_.version = v;
                else if (name == "author") dat_.author = v;
                else if (name == "homepage") dat_.homepage = v;
            }
            capturing_ = false;
        }
        if (name == "header") in_header_ = false;
        if (is_game_tag(name) && in_game_ && stack_.size() == 2) {
            dat_.games.push_back(std::move(game_));
            in_game_ = false;
        }
        // Tolerante: se cierra la etiqueta abierta más cercana con ese nombre.
        for (size_t k = stack_.size(); k-- > 0;) {
            if (stack_[k] == name) {
                stack_.resize(k);
                break;
            }
        }
    }

    // El texto normal se decodifica; los tramos CDATA se copian tal cual.
    std::string decode_text() {
        if (cdata_.empty()) return xml_unescape(text_);
        std::string out;
        size_t pos = 0;
        for (auto& [off, len] : cdata_) {
            out += xml_unescape(text_.substr(pos, off - pos));
            out.append(text_, off, len);
            pos = off + len;
        }
        out += xml_unescape(text_.substr(pos));
        return out;
    }

    const std::string& s_;
    DatFile dat_;
    DatGame game_;
    std::vector<std::string> stack_;
    std::vector<Attr> attrs_;
    std::string text_;
    std::vector<std::pair<size_t, size_t>> cdata_;
    bool seen_root_ = false, in_header_ = false, in_game_ = false, capturing_ = false;
    size_t capture_depth_ = 0;
};

// Si la declaración XML dice ISO-8859-1 o Windows-1252, convierte a UTF-8.
std::string xml_to_utf8(const std::string& s) {
    size_t i = skip_bom_and_space(s);
    if (s.compare(i, 5, "<?xml") != 0) return std::string();
    size_t e = s.find("?>", i);
    if (e == std::string::npos) return std::string();
    std::string decl = lower(s.substr(i, e - i));
    if (decl.find("iso-8859-1") != std::string::npos || decl.find("latin1") != std::string::npos ||
        decl.find("windows-1252") != std::string::npos)
        return cp1252_to_utf8(s);
    return std::string();
}

// ---------------------------------------------------------------------------
// Lector ClrMamePro
// ---------------------------------------------------------------------------

struct CmpNode {
    std::string key;
    std::string value;
    std::vector<CmpNode> children;
    bool block = false;
};

class CmpReader {
public:
    explicit CmpReader(const std::string& s) : s_(s), i_(skip_bom_and_space(s)) {}

    std::vector<CmpNode> parse_all() {
        auto top = parse_block(false);
        return top;
    }

private:
    enum class Tok { End, Open, Close, Word };

    Tok next(std::string& word) {
        const size_t n = s_.size();
        while (i_ < n && is_space(s_[i_])) ++i_;
        if (i_ >= n) return Tok::End;
        char c = s_[i_];
        if (c == '(') {
            ++i_;
            return Tok::Open;
        }
        if (c == ')') {
            ++i_;
            return Tok::Close;
        }
        if (c == '"') {
            size_t e = s_.find('"', i_ + 1);
            if (e == std::string::npos) throw std::runtime_error("DAT ClrMamePro no válido: comillas sin cerrar.");
            word = s_.substr(i_ + 1, e - i_ - 1);
            i_ = e + 1;
            return Tok::Word;
        }
        size_t a = i_;
        while (i_ < n && !is_space(s_[i_]) && s_[i_] != '(' && s_[i_] != ')') ++i_;
        word = s_.substr(a, i_ - a);
        return Tok::Word;
    }

    std::vector<CmpNode> parse_block(bool nested) {
        std::vector<CmpNode> out;
        std::string w;
        for (;;) {
            Tok t = next(w);
            if (t == Tok::End) {
                if (nested) throw std::runtime_error("DAT ClrMamePro no válido: falta ')'.");
                return out;
            }
            if (t == Tok::Close) {
                if (!nested) throw std::runtime_error("DAT ClrMamePro no válido: ')' de más.");
                return out;
            }
            if (t == Tok::Open) throw std::runtime_error("DAT ClrMamePro no válido: '(' sin nombre.");
            CmpNode node;
            node.key = lower(w);
            size_t save = i_;
            std::string v;
            Tok t2 = next(v);
            if (t2 == Tok::Open) {
                node.block = true;
                node.children = parse_block(true);
            } else if (t2 == Tok::Word) {
                node.value = v;
            } else {
                i_ = save;  // clave sin valor al final del bloque
            }
            out.push_back(std::move(node));
        }
    }

    const std::string& s_;
    size_t i_;
};

const CmpNode* find_child(const CmpNode& n, const char* key) {
    for (auto& c : n.children)
        if (c.key == key) return &c;
    return nullptr;
}

std::string child_value(const CmpNode& n, const char* key) {
    auto c = find_child(n, key);
    return c ? c->value : std::string();
}

// ---------------------------------------------------------------------------
// ZIP
// ---------------------------------------------------------------------------

inline uint16_t rd16(const unsigned char* p) { return static_cast<uint16_t>(p[0] | (p[1] << 8)); }
inline uint32_t rd32(const unsigned char* p) {
    return uint32_t(p[0]) | (uint32_t(p[1]) << 8) | (uint32_t(p[2]) << 16) | (uint32_t(p[3]) << 24);
}
inline uint64_t rd64(const unsigned char* p) { return uint64_t(rd32(p)) | (uint64_t(rd32(p + 4)) << 32); }

using ReadAt = std::function<std::string(uint64_t offset, size_t len)>;

[[noreturn]] void zip_fail(const char* what) { throw std::runtime_error(std::string("ZIP no válido: ") + what + "."); }

std::vector<ZipMember> parse_zip(uint64_t total, const ReadAt& read_at) {
    if (total < 22) zip_fail("demasiado pequeño");
    // El final del directorio central está en los últimos 22 + 65535 bytes.
    size_t tail_len = static_cast<size_t>(std::min<uint64_t>(total, 22 + 65535));
    uint64_t tail_off = total - tail_len;
    std::string tail = read_at(tail_off, tail_len);
    if (tail.size() != tail_len) zip_fail("no se pudo leer el final");
    auto t = reinterpret_cast<const unsigned char*>(tail.data());
    size_t eocd = std::string::npos;
    for (size_t k = tail_len - 22 + 1; k-- > 0;) {
        if (rd32(t + k) == 0x06054b50u) {
            eocd = k;
            break;
        }
    }
    if (eocd == std::string::npos) zip_fail("no se encuentra el directorio central");
    uint64_t count = rd16(t + eocd + 10);
    uint64_t cd_size = rd32(t + eocd + 12);
    uint64_t cd_off = rd32(t + eocd + 16);

    // ZIP64: localizador justo antes del final normal.
    if ((count == 0xFFFF || cd_size == 0xFFFFFFFFu || cd_off == 0xFFFFFFFFu) && eocd >= 20 &&
        rd32(t + eocd - 20) == 0x07064b50u) {
        uint64_t z64_off = rd64(t + eocd - 20 + 8);
        std::string z = read_at(z64_off, 56);
        auto zp = reinterpret_cast<const unsigned char*>(z.data());
        if (z.size() != 56 || rd32(zp) != 0x06064b50u) zip_fail("ZIP64 dañado");
        count = rd64(zp + 32);
        cd_size = rd64(zp + 40);
        cd_off = rd64(zp + 48);
    }
    if (cd_off > total || cd_size > total - cd_off) zip_fail("directorio central fuera del archivo");

    std::string cd = read_at(cd_off, static_cast<size_t>(cd_size));
    if (cd.size() != cd_size) zip_fail("no se pudo leer el directorio central");
    auto c = reinterpret_cast<const unsigned char*>(cd.data());
    std::vector<ZipMember> out;
    size_t p = 0;
    for (uint64_t k = 0; k < count; ++k) {
        if (p + 46 > cd.size() || rd32(c + p) != 0x02014b50u) zip_fail("entrada del directorio central dañada");
        ZipMember m;
        m.method = rd16(c + p + 10);
        m.crc32 = rd32(c + p + 16);
        uint64_t csize = rd32(c + p + 20);
        uint64_t usize = rd32(c + p + 24);
        size_t nlen = rd16(c + p + 28), elen = rd16(c + p + 30), clen = rd16(c + p + 32);
        if (p + 46 + nlen + elen + clen > cd.size()) zip_fail("entrada del directorio central cortada");
        m.name.assign(cd, p + 46, nlen);
        // Campo extra ZIP64 (id 0x0001): tamaños de 64 bits si los normales valen 0xFFFFFFFF.
        size_t e = p + 46 + nlen, eend = e + elen;
        while (e + 4 <= eend) {
            uint16_t id = rd16(c + e), len = rd16(c + e + 2);
            if (e + 4 + len > eend) break;
            if (id == 0x0001) {
                size_t q = e + 4, qend = q + len;
                if (usize == 0xFFFFFFFFu && q + 8 <= qend) usize = rd64(c + q), q += 8;
                if (csize == 0xFFFFFFFFu && q + 8 <= qend) csize = rd64(c + q), q += 8;
            }
            e += 4 + len;
        }
        m.size = static_cast<int64_t>(usize);
        m.compressed_size = static_cast<int64_t>(csize);
        m.is_dir = !m.name.empty() && (m.name.back() == '/' || m.name.back() == '\\');
        out.push_back(std::move(m));
        p += 46 + nlen + elen + clen;
    }
    return out;
}

}  // namespace

// ---------------------------------------------------------------------------
// API pública
// ---------------------------------------------------------------------------

std::string xml_unescape(const std::string& s) {
    if (s.find('&') == std::string::npos) return s;
    std::string out;
    out.reserve(s.size());
    for (size_t i = 0; i < s.size(); ++i) {
        if (s[i] != '&') {
            out += s[i];
            continue;
        }
        size_t semi = s.find(';', i + 1);
        if (semi == std::string::npos || semi - i > 12) {
            out += '&';
            continue;
        }
        std::string ent = s.substr(i + 1, semi - i - 1);
        bool ok = true;
        if (ent == "amp") out += '&';
        else if (ent == "lt") out += '<';
        else if (ent == "gt") out += '>';
        else if (ent == "quot") out += '"';
        else if (ent == "apos") out += '\'';
        else if (ent.size() > 1 && ent[0] == '#') {
            bool hex = ent[1] == 'x' || ent[1] == 'X';
            const char* digits = ent.c_str() + (hex ? 2 : 1);
            char* end = nullptr;
            unsigned long cp = std::strtoul(digits, &end, hex ? 16 : 10);
            if (end == digits || *end != '\0' || cp == 0 || cp > 0x10FFFF || (cp >= 0xD800 && cp <= 0xDFFF))
                ok = false;
            else
                append_utf8(out, static_cast<uint32_t>(cp));
        } else {
            ok = false;
        }
        if (ok) i = semi;
        else out += '&';  // entidad desconocida: se deja tal cual
    }
    return out;
}

DatFile parse_logiqx_xml(const std::string& content) {
    std::string converted = xml_to_utf8(content);
    if (!converted.empty()) return LogiqxReader(converted).run();
    return LogiqxReader(content).run();
}

DatFile parse_clrmamepro(const std::string& content) {
    DatFile dat;
    dat.format = "clrmamepro";
    auto top = CmpReader(content).parse_all();
    bool any = false;
    for (auto& node : top) {
        if (!node.block) continue;
        if (node.key == "clrmamepro") {
            any = true;
            dat.name = child_value(node, "name");
            dat.description = child_value(node, "description");
            dat.version = child_value(node, "version");
            dat.author = child_value(node, "author");
            dat.homepage = child_value(node, "homepage");
        } else if (node.key == "game" || node.key == "machine" || node.key == "resource") {
            any = true;
            DatGame g;
            g.name = child_value(node, "name");
            g.description = child_value(node, "description");
            g.cloneof = child_value(node, "cloneof");
            for (auto& c : node.children) {
                if (c.key != "rom" || !c.block) continue;
                DatRom r;
                r.name = child_value(c, "name");
                r.size = parse_size(child_value(c, "size"));
                r.crc = normalize_hash(child_value(c, "crc"), 8);
                r.md5 = normalize_hash(child_value(c, "md5"));
                r.sha1 = normalize_hash(child_value(c, "sha1"));
                r.status = child_value(c, "status");
                if (r.status.empty()) r.status = child_value(c, "flags");
                g.roms.push_back(std::move(r));
            }
            dat.games.push_back(std::move(g));
        }
    }
    if (!any) throw std::runtime_error("El archivo no es un DAT de ClrMamePro.");
    return dat;
}

DatFile parse_dat(const std::string& content) {
    size_t i = skip_bom_and_space(content);
    if (i < content.size() && content[i] == '<') return parse_logiqx_xml(content);
    return parse_clrmamepro(content);
}

DatFile load_dat(const std::string& path) { return parse_dat(read_whole_file(path)); }

std::vector<ZipMember> zip_members_from_memory(const std::string& data) {
    return parse_zip(data.size(), [&](uint64_t off, size_t len) {
        if (off >= data.size()) return std::string();
        return data.substr(static_cast<size_t>(off), len);
    });
}

std::vector<ZipMember> zip_members(const std::string& path) {
    std::ifstream in(from_utf8(path), std::ios::binary);
    if (!in) throw std::runtime_error("No se puede abrir el archivo: " + path);
    in.seekg(0, std::ios::end);
    auto end = in.tellg();
    if (end < 0) throw std::runtime_error("No se puede leer el archivo: " + path);
    uint64_t total = static_cast<uint64_t>(end);
    return parse_zip(total, [&](uint64_t off, size_t len) {
        std::string buf(len, '\0');
        in.clear();
        in.seekg(static_cast<std::streamoff>(off));
        in.read(&buf[0], static_cast<std::streamsize>(len));
        buf.resize(static_cast<size_t>(std::max<std::streamsize>(in.gcount(), 0)));
        return buf;
    });
}

std::optional<RomCandidate> make_rom_candidate(const std::string& path, bool use_zip_header,
                                               const HashProgress& progress) {
    RomCandidate c;
    c.path = path;
    const auto ext = extension_of(base_name(path));
    if (use_zip_header && (ext == "zip" || ext == "7z")) {
        std::vector<ZipMember> files;
        try {
            for (auto& m : ext == "zip" ? zip_members(path) : sevenzip_members(path))
                if (!m.is_dir) files.push_back(m);
        } catch (const std::runtime_error&) {
            files.clear();  // archivo dañado: se calcula la huella del archivo entero
        }
        if (files.size() == 1) {
            c.size = files[0].size;
            c.crc32 = crc32_hex(files[0].crc32);
            c.inner_name = files[0].name;
            c.from_zip_header = true;
            return c;
        }
    }
    auto h = hash_file(path, progress);
    if (!h) return std::nullopt;
    c.size = h->size;
    c.crc32 = h->crc32;
    c.md5 = h->md5;
    c.sha1 = h->sha1;
    return c;
}

RomVerifyReport verify_roms(const DatFile& dat, const std::vector<RomCandidate>& files) {
    struct Ref {
        size_t g, r;
    };
    // by_crc_nosize: ROM cuyo tamaño no consta en el DAT (solo se puede buscar por CRC32).
    std::unordered_map<std::string, std::vector<Ref>> by_sha1, by_md5, by_crc_size, by_crc, by_crc_nosize;
    for (size_t g = 0; g < dat.games.size(); ++g) {
        const auto& roms = dat.games[g].roms;
        for (size_t r = 0; r < roms.size(); ++r) {
            const auto& rom = roms[r];
            if (!rom.sha1.empty()) by_sha1[rom.sha1].push_back({g, r});
            if (!rom.md5.empty()) by_md5[rom.md5].push_back({g, r});
            if (!rom.crc.empty()) {
                by_crc_size[rom.crc + ":" + std::to_string(rom.size)].push_back({g, r});
                by_crc[rom.crc].push_back({g, r});
                if (rom.size < 0) by_crc_nosize[rom.crc].push_back({g, r});
            }
        }
    }
    std::vector<std::vector<bool>> found(dat.games.size());
    for (size_t g = 0; g < dat.games.size(); ++g) found[g].assign(dat.games[g].roms.size(), false);

    RomVerifyReport rep;
    for (const auto& f : files) {
        RomMatch m;
        m.path = f.path;
        const auto ext = extension_of(base_name(f.path));
        const bool is_zip = f.from_zip_header || ext == "zip" || ext == "7z";
        const std::vector<Ref>* refs = nullptr;
        auto look = [&](std::unordered_map<std::string, std::vector<Ref>>& map, const std::string& key,
                        const char* how) {
            if (refs || key.empty()) return;
            auto it = map.find(key);
            if (it != map.end()) {
                refs = &it->second;
                m.matched_by = how;
            }
        };
        look(by_sha1, normalize_hash(f.sha1), "sha1");
        look(by_md5, normalize_hash(f.md5), "md5");
        std::string crc = normalize_hash(f.crc32, 8);
        if (!crc.empty()) {
            if (f.size >= 0) {
                look(by_crc_size, crc + ":" + std::to_string(f.size), "crc32");
                look(by_crc_nosize, crc, "crc32");
            } else {
                look(by_crc, crc, "crc32");
            }
        }
        if (!refs) {
            m.status = RomStatus::Unknown;
            ++rep.unknown;
            rep.files.push_back(std::move(m));
            continue;
        }
        // Nombre esperado: para un .zip o .7z, el del juego (con la misma extensión); si no, el de la ROM.
        const std::string current = base_name(f.path);
        const std::string ext_archivo = ext == "7z" ? ".7z" : ".zip";
        auto expected = [&](const Ref& r) {
            return is_zip ? dat.games[r.g].name + ext_archivo : base_name(dat.games[r.g].roms[r.r].name);
        };
        auto inner_ok = [&](const Ref& r) {
            return !is_zip || f.inner_name.empty() ||
                   base_name(f.inner_name) == base_name(dat.games[r.g].roms[r.r].name);
        };
        // Si la misma huella está en varios juegos, se prefiere el que coincide de nombre.
        const Ref* best = &refs->front();
        for (auto& r : *refs)
            if (expected(r) == current && inner_ok(r)) {
                best = &r;
                break;
            }
        // Las ROM idénticas de otros juegos también quedan encontradas.
        for (auto& r : *refs) found[r.g][r.r] = true;
        m.game = dat.games[best->g].name;
        m.rom = dat.games[best->g].roms[best->r].name;
        if (expected(*best) == current && inner_ok(*best)) {
            m.status = RomStatus::Correct;
            ++rep.correct;
        } else {
            m.status = RomStatus::WrongName;
            m.proposed_name = expected(*best);
            ++rep.wrong_name;
        }
        rep.files.push_back(std::move(m));
    }

    for (size_t g = 0; g < dat.games.size(); ++g) {
        size_t needed = 0, have = 0;
        const auto& roms = dat.games[g].roms;
        for (size_t r = 0; r < roms.size(); ++r) {
            const auto& rom = roms[r];
            if (lower(rom.status) == "nodump" || (rom.sha1.empty() && rom.md5.empty() && rom.crc.empty())) continue;
            ++needed;
            if (found[g][r]) ++have;
        }
        if (needed == 0) continue;
        if (have == 0) rep.missing_games.push_back(dat.games[g].name);
        else if (have < needed) rep.incomplete_games.push_back(dat.games[g].name);
    }
    return rep;
}

}  // namespace totalteca
