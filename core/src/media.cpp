// TotalTeca 2026 – propiedades y etiquetas de audio y vídeo (solo cabeceras).
#include "totalteca/media.hpp"

#include <algorithm>
#include <cstring>
#include <fstream>
#include <vector>

namespace totalteca {
namespace fs = std::filesystem;

namespace {

using Bytes = std::vector<unsigned char>;

// --- lectura -------------------------------------------------------------------

struct Archivo {
    std::ifstream f;
    int64_t size = 0;
    Archivo(const fs::path& p, int64_t s) : f(p, std::ios::binary), size(s) {}
    bool ok() const { return static_cast<bool>(f); }
    Bytes leer(int64_t pos, int64_t n) {
        Bytes b;
        if (pos < 0 || pos >= size || n <= 0) return b;
        n = std::min<int64_t>(n, size - pos);
        b.resize(static_cast<size_t>(n));
        f.clear();
        f.seekg(pos);
        f.read(reinterpret_cast<char*>(b.data()), n);
        b.resize(static_cast<size_t>(f.gcount()));
        return b;
    }
};

uint32_t be16(const unsigned char* p) { return (uint32_t(p[0]) << 8) | p[1]; }
uint32_t be24(const unsigned char* p) { return (uint32_t(p[0]) << 16) | (uint32_t(p[1]) << 8) | p[2]; }
uint32_t be32(const unsigned char* p) { return (uint32_t(p[0]) << 24) | (uint32_t(p[1]) << 16) | (uint32_t(p[2]) << 8) | p[3]; }
uint64_t be64(const unsigned char* p) { return (uint64_t(be32(p)) << 32) | be32(p + 4); }
uint32_t le16(const unsigned char* p) { return uint32_t(p[0]) | (uint32_t(p[1]) << 8); }
uint32_t le32(const unsigned char* p) { return le16(p) | (le16(p + 2) << 16); }
uint64_t le64(const unsigned char* p) { return uint64_t(le32(p)) | (uint64_t(le32(p + 4)) << 32); }
bool tiene(const Bytes& b, size_t pos, const char* s) {
    size_t n = std::strlen(s);
    return pos + n <= b.size() && std::memcmp(b.data() + pos, s, n) == 0;
}

// --- texto ---------------------------------------------------------------------

void utf8_de(uint32_t c, std::string& out) {
    if (c < 0x80) out += char(c);
    else if (c < 0x800) out += char(0xC0 | (c >> 6)), out += char(0x80 | (c & 0x3F));
    else if (c < 0x10000) out += char(0xE0 | (c >> 12)), out += char(0x80 | ((c >> 6) & 0x3F)), out += char(0x80 | (c & 0x3F));
    else
        out += char(0xF0 | (c >> 18)), out += char(0x80 | ((c >> 12) & 0x3F)), out += char(0x80 | ((c >> 6) & 0x3F)),
            out += char(0x80 | (c & 0x3F));
}

std::string latin1(const unsigned char* p, size_t n) {
    std::string out;
    for (size_t i = 0; i < n && p[i]; ++i) utf8_de(p[i], out);
    return out;
}

// Texto de 8 bits: si ya es UTF-8 válido se deja; si no, se toma como Latin-1/Windows-1252.
bool es_utf8(const unsigned char* p, size_t n) {
    for (size_t i = 0; i < n && p[i];) {
        unsigned char c = p[i];
        int extra = c < 0x80 ? 0 : (c & 0xE0) == 0xC0 ? 1 : (c & 0xF0) == 0xE0 ? 2 : (c & 0xF8) == 0xF0 ? 3 : -1;
        if (extra < 0 || (extra && i + extra >= n)) return false;
        for (int k = 1; k <= extra; ++k)
            if ((p[i + k] & 0xC0) != 0x80) return false;
        i += extra + 1;
    }
    return true;
}

std::string texto8(const unsigned char* p, size_t n) {
    size_t l = 0;
    while (l < n && p[l]) ++l;
    if (es_utf8(p, l)) return std::string(reinterpret_cast<const char*>(p), l);
    return latin1(p, l);
}

std::string utf16(const unsigned char* p, size_t n, bool be) {
    std::string out;
    for (size_t i = 0; i + 1 < n; i += 2) {
        uint32_t c = be ? be16(p + i) : le16(p + i);
        if (c == 0) break;
        if (c >= 0xD800 && c < 0xDC00 && i + 3 < n) {
            uint32_t d = be ? be16(p + i + 2) : le16(p + i + 2);
            c = 0x10000 + ((c - 0xD800) << 10) + (d - 0xDC00);
            i += 2;
        }
        utf8_de(c, out);
    }
    return out;
}

std::string limpio(std::string s) {
    for (auto& c : s)
        if (c == '\n' || c == '\r' || c == '\t' || c == '\0') c = ' ';
    while (!s.empty() && s.back() == ' ') s.pop_back();
    size_t i = 0;
    while (i < s.size() && s[i] == ' ') ++i;
    return s.substr(i);
}

void poner(std::string& campo, const std::string& v) {
    if (campo.empty()) campo = limpio(v);
}

// Géneros numéricos de ID3v1 (los más habituales).
const char* const kGeneros[] = {
    "Blues", "Classic Rock", "Country", "Dance", "Disco", "Funk", "Grunge", "Hip-Hop", "Jazz", "Metal",
    "New Age", "Oldies", "Other", "Pop", "R&B", "Rap", "Reggae", "Rock", "Techno", "Industrial",
    "Alternative", "Ska", "Death Metal", "Pranks", "Soundtrack", "Euro-Techno", "Ambient", "Trip-Hop", "Vocal",
    "Jazz+Funk", "Fusion", "Trance", "Classical", "Instrumental", "Acid", "House", "Game", "Sound Clip", "Gospel",
    "Noise", "AlternRock", "Bass", "Soul", "Punk", "Space", "Meditative", "Instrumental Pop", "Instrumental Rock",
    "Ethnic", "Gothic", "Darkwave", "Techno-Industrial", "Electronic", "Pop-Folk", "Eurodance", "Dream",
    "Southern Rock", "Comedy", "Cult", "Gangsta", "Top 40", "Christian Rap", "Pop/Funk", "Jungle",
    "Native American", "Cabaret", "New Wave", "Psychadelic", "Rave", "Showtunes", "Trailer", "Lo-Fi", "Tribal",
    "Acid Punk", "Acid Jazz", "Polka", "Retro", "Musical", "Rock & Roll", "Hard Rock"};

std::string genero(std::string g) {
    // "(17)", "17" o "(17)Rock" → nombre.
    if (!g.empty() && g[0] == '(') {
        auto c = g.find(')');
        if (c != std::string::npos) {
            std::string resto = g.substr(c + 1), num = g.substr(1, c - 1);
            if (!resto.empty()) return resto;
            g = num;
        }
    }
    if (!g.empty() && std::all_of(g.begin(), g.end(), [](char c) { return c >= '0' && c <= '9'; }) && g.size() < 4) {
        int n = std::stoi(g);
        if (n >= 0 && n < int(sizeof(kGeneros) / sizeof(kGeneros[0]))) return kGeneros[n];
    }
    return g;
}

// Comentario «CLAVE=valor» de Vorbis/FLAC/Opus.
void comentario_vorbis(const std::string& c, MediaInfo& m) {
    auto eq = c.find('=');
    if (eq == std::string::npos) return;
    std::string k = c.substr(0, eq), v = c.substr(eq + 1);
    for (auto& ch : k) ch = char(std::toupper(static_cast<unsigned char>(ch)));
    if (k == "TITLE") poner(m.title, v);
    else if (k == "ARTIST" || (k == "ALBUMARTIST" && m.artist.empty())) poner(m.artist, v);
    else if (k == "ALBUM") poner(m.album, v);
    else if (k == "DATE" || k == "YEAR") poner(m.year, v.substr(0, 4));
    else if (k == "GENRE") poner(m.genre, v);
}

void bloque_vorbis(const unsigned char* p, size_t n, MediaInfo& m) {
    if (n < 8) return;
    size_t vendor = le32(p);
    size_t i = 4 + vendor;
    if (i + 4 > n) return;
    uint32_t cuantos = le32(p + i);
    i += 4;
    for (uint32_t k = 0; k < cuantos && i + 4 <= n; ++k) {
        size_t l = le32(p + i);
        i += 4;
        if (i + l > n) break;
        comentario_vorbis(std::string(reinterpret_cast<const char*>(p + i), l), m);
        i += l;
    }
}

// --- ID3 ------------------------------------------------------------------------

std::string texto_id3(const unsigned char* p, size_t n) {
    if (n == 0) return "";
    int enc = p[0];
    ++p, --n;
    switch (enc) {
    case 1:  // UTF-16 con BOM
        if (n >= 2 && p[0] == 0xFE && p[1] == 0xFF) return utf16(p + 2, n - 2, true);
        if (n >= 2 && p[0] == 0xFF && p[1] == 0xFE) return utf16(p + 2, n - 2, false);
        return utf16(p, n, false);
    case 2: return utf16(p, n, true);
    case 3: {
        size_t l = 0;
        while (l < n && p[l]) ++l;
        return std::string(reinterpret_cast<const char*>(p), l);
    }
    default: return texto8(p, n);
    }
}

uint32_t syncsafe(const unsigned char* p) {
    return (uint32_t(p[0] & 0x7F) << 21) | (uint32_t(p[1] & 0x7F) << 14) | (uint32_t(p[2] & 0x7F) << 7) | (p[3] & 0x7F);
}

// Devuelve el tamaño total de la etiqueta ID3v2 al principio (0 si no hay). Con [etiquetas], lee los
// textos (título, artista…) marco a marco, saltando los grandes (carátulas, letras): solo se lee lo justo.
int64_t id3v2(Archivo& a, MediaInfo& m, bool etiquetas = true) {
    auto h = a.leer(0, 10);
    if (!tiene(h, 0, "ID3") || h.size() < 10) return 0;
    int ver = h[3];
    int64_t total = 10 + syncsafe(h.data() + 6) + ((h[5] & 0x10) ? 10 : 0);
    if (!etiquetas) return total;
    const int64_t fin = std::min<int64_t>(10 + syncsafe(h.data() + 6), a.size);
    // Lo primero de la etiqueta va de una vez (los textos suelen estar ahí); lo que caiga más allá, por partes.
    const int64_t ini = 10;
    auto t = a.leer(ini, std::min<int64_t>(fin - ini, 64 * 1024));
    auto trozo = [&](int64_t pos, int64_t n) -> Bytes {
        if (pos >= ini && pos + n <= ini + int64_t(t.size()))
            return Bytes(t.begin() + (pos - ini), t.begin() + (pos - ini + n));
        return a.leer(pos, n);
    };
    int64_t pos = ini;
    if (ver >= 3 && (h[5] & 0x40)) {
        auto e = trozo(pos, 4);
        if (e.size() < 4) return total;
        pos += ver == 4 ? syncsafe(e.data()) : be32(e.data()) + 4;
    }
    const int64_t cab = ver == 2 ? 6 : 10;
    for (int vueltas = 0; pos + cab <= fin && vueltas < 500; ++vueltas) {
        auto c = trozo(pos, cab);
        if (int64_t(c.size()) < cab || c[0] == 0) break;
        std::string id(reinterpret_cast<const char*>(c.data()), ver == 2 ? 3 : 4);
        int64_t l = ver == 2 ? be24(c.data() + 3) : ver == 4 ? syncsafe(c.data() + 4) : be32(c.data() + 4);
        pos += cab;
        if (l <= 0 || pos + l > fin) break;
        const bool texto = id == "TIT2" || id == "TT2" || id == "TPE1" || id == "TP1" || id == "TPE2" || id == "TP2" ||
                           id == "TALB" || id == "TAL" || id == "TYER" || id == "TYE" || id == "TDRC" ||
                           id == "TCON" || id == "TCO";
        if (texto && l <= 16 * 1024) {
            auto d = trozo(pos, l);
            if (int64_t(d.size()) == l) {
                const unsigned char* p = d.data();
                const size_t n = size_t(l);
                if (id == "TIT2" || id == "TT2") poner(m.title, texto_id3(p, n));
                else if (id == "TPE1" || id == "TP1") poner(m.artist, texto_id3(p, n));
                else if (id == "TPE2" || id == "TP2") {
                    if (m.artist.empty()) poner(m.artist, texto_id3(p, n));
                } else if (id == "TALB" || id == "TAL") poner(m.album, texto_id3(p, n));
                else if (id == "TYER" || id == "TYE" || id == "TDRC") poner(m.year, texto_id3(p, n).substr(0, 4));
                else poner(m.genre, genero(texto_id3(p, n)));
            }
        }
        pos += l;
    }
    return total;
}

void id3v1(Archivo& a, MediaInfo& m) {
    if (a.size < 128) return;
    auto t = a.leer(a.size - 128, 128);
    if (!tiene(t, 0, "TAG")) return;
    poner(m.title, texto8(t.data() + 3, 30));
    poner(m.artist, texto8(t.data() + 33, 30));
    poner(m.album, texto8(t.data() + 63, 30));
    poner(m.year, texto8(t.data() + 93, 4));
    if (t[127] < sizeof(kGeneros) / sizeof(kGeneros[0])) poner(m.genre, kGeneros[t[127]]);
}

// --- MP3 ------------------------------------------------------------------------

struct Trama {
    int version = 0;  // 1, 2 o 25 (MPEG 2.5)
    int capa = 0;
    int kbps = 0, hz = 0, canales = 0, muestras = 0, largo = 0, lado = 0;
};

bool trama(const unsigned char* p, Trama& t) {
    if (p[0] != 0xFF || (p[1] & 0xE0) != 0xE0) return false;
    int v = (p[1] >> 3) & 3, c = (p[1] >> 1) & 3, br = p[2] >> 4, sr = (p[2] >> 2) & 3;
    if (v == 1 || c == 0 || br == 0 || br == 15 || sr == 3) return false;
    static const int k1[3][15] = {{0, 32, 64, 96, 128, 160, 192, 224, 256, 288, 320, 352, 384, 416, 448},
                                  {0, 32, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 384},
                                  {0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320}};
    static const int k2[2][15] = {{0, 32, 48, 56, 64, 80, 96, 112, 128, 144, 160, 176, 192, 224, 256},
                                  {0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160}};
    static const int hz[3] = {44100, 48000, 32000};
    t.version = v == 3 ? 1 : v == 2 ? 2 : 25;
    t.capa = 4 - c;
    t.kbps = t.version == 1 ? k1[t.capa - 1][br] : k2[t.capa == 1 ? 0 : 1][br];
    t.hz = hz[sr] / (t.version == 1 ? 1 : t.version == 2 ? 2 : 4);
    bool mono = (p[3] >> 6) == 3;
    t.canales = mono ? 1 : 2;
    t.muestras = t.capa == 1 ? 384 : (t.capa == 3 && t.version != 1) ? 576 : 1152;
    int pad = (p[2] >> 1) & 1;
    t.largo = t.capa == 1 ? (12 * t.kbps * 1000 / t.hz + pad) * 4 : t.muestras / 8 * t.kbps * 1000 / t.hz + pad;
    t.lado = t.version == 1 ? (mono ? 17 : 32) : (mono ? 9 : 17);
    return t.largo > 0;
}

void mp3(Archivo& a, MediaInfo& m, bool etiquetas) {
    int64_t ini = id3v2(a, m, etiquetas);
    auto b = a.leer(ini, 64 * 1024);
    Trama t;
    size_t i = 0;
    for (; i + 4 <= b.size(); ++i) {
        Trama x, y;
        if (!trama(b.data() + i, x)) continue;
        // Se confirma con la trama siguiente (evita falsos comienzos).
        size_t j = i + x.largo;
        if (j + 4 <= b.size() && !trama(b.data() + j, y)) continue;
        t = x;
        break;
    }
    if (!t.hz) {
        if (etiquetas) id3v1(a, m);
        return;
    }
    m.audio_codec = t.capa == 3 ? "MP3" : t.capa == 2 ? "MP2" : "MP1";
    m.sample_rate = t.hz;
    m.channels = t.canales;
    int64_t audio = a.size - ini - int64_t(i);
    // VBR: cabecera Xing/Info o VBRI con el número de tramas.
    uint32_t tramas = 0;
    size_t x = i + 4 + t.lado;
    if ((tiene(b, x, "Xing") || tiene(b, x, "Info")) && x + 12 <= b.size() && (be32(b.data() + x + 4) & 1))
        tramas = be32(b.data() + x + 8);
    else if (tiene(b, i + 36, "VBRI") && i + 36 + 18 <= b.size())
        tramas = be32(b.data() + i + 36 + 14);
    if (tramas) {
        m.duration_ms = int64_t(tramas) * t.muestras * 1000 / t.hz;
        if (m.duration_ms > 0) m.bitrate_kbps = int(audio * 8 / m.duration_ms);
    } else {
        m.bitrate_kbps = t.kbps;
        m.duration_ms = audio * 8 / t.kbps;
    }
    if (etiquetas) id3v1(a, m);
}

// --- FLAC, WAV, OGG ---------------------------------------------------------------

void flac(Archivo& a, MediaInfo& m, bool etiquetas) {
    int64_t pos = id3v2(a, m, etiquetas);
    auto sello = a.leer(pos, 4);
    if (!tiene(sello, 0, "fLaC")) return;
    m.audio_codec = "FLAC";
    pos += 4;
    // Bloque a bloque: la información del flujo y, con etiquetas, los comentarios; las imágenes se saltan.
    for (int vueltas = 0; pos + 4 <= a.size && vueltas < 200; ++vueltas) {
        auto c = a.leer(pos, 4);
        if (c.size() < 4) break;
        bool ultimo = c[0] & 0x80;
        int tipo = c[0] & 0x7F;
        int64_t l = be24(c.data() + 1);
        pos += 4;
        if (pos + l > a.size) break;
        if (tipo == 0 && l >= 18) {
            auto b = a.leer(pos, l);
            if (b.size() >= 18) {
                const unsigned char* p = b.data();
                m.sample_rate = int((be24(p + 10) >> 4) & 0xFFFFF);
                m.channels = ((p[12] >> 1) & 7) + 1;
                uint64_t muestras = (uint64_t(p[13] & 0x0F) << 32) | be32(p + 14);
                if (m.sample_rate) m.duration_ms = int64_t(muestras * 1000 / m.sample_rate);
            }
            if (!etiquetas) break;
        } else if (tipo == 4 && etiquetas && l <= 1024 * 1024) {
            auto b = a.leer(pos, l);
            bloque_vorbis(b.data(), b.size(), m);
        }
        pos += l;
        if (ultimo) break;
    }
}

void info_riff(const unsigned char* p, size_t n, MediaInfo& m) {
    // LIST INFO: subtrozos INAM, IART, IPRD, ICRD, IGNR.
    for (size_t i = 0; i + 8 <= n;) {
        std::string id(reinterpret_cast<const char*>(p + i), 4);
        size_t l = le32(p + i + 4);
        if (i + 8 + l > n) break;
        std::string v = texto8(p + i + 8, l);
        if (id == "INAM") poner(m.title, v);
        else if (id == "IART") poner(m.artist, v);
        else if (id == "IPRD") poner(m.album, v);
        else if (id == "ICRD") poner(m.year, v.substr(0, 4));
        else if (id == "IGNR") poner(m.genre, v);
        i += 8 + l + (l & 1);
    }
}

std::string formato_wav(uint32_t tag) {
    switch (tag) {
    case 1: case 0xFFFE: return "PCM";
    case 3: return "PCM (coma flotante)";
    case 0x55: return "MP3";
    case 0xFF: case 0x1610: return "AAC";
    case 0x2000: return "AC-3";
    case 0x2001: return "DTS";
    case 0x160: case 0x161: case 0x162: return "WMA";
    case 2: return "ADPCM";
    default: return "";
    }
}

void wav(Archivo& a, MediaInfo& m, bool etiquetas) {
    auto h = a.leer(0, 12);
    if (!tiene(h, 0, "RIFF") || !tiene(h, 8, "WAVE")) return;
    uint32_t bytes_s = 0;
    // Trozo a trozo, saltando los datos de sonido.
    int64_t pos = 12;
    for (int vueltas = 0; pos + 8 <= a.size && vueltas < 1000; ++vueltas) {
        auto c = a.leer(pos, 8);
        if (c.size() < 8) break;
        std::string id(reinterpret_cast<const char*>(c.data()), 4);
        int64_t l = le32(c.data() + 4);
        if (id == "fmt " && l >= 16) {
            auto b = a.leer(pos + 8, 16);
            if (b.size() >= 16) {
                const unsigned char* p = b.data();
                m.audio_codec = formato_wav(le16(p));
                m.channels = int(le16(p + 2));
                m.sample_rate = int(le32(p + 4));
                bytes_s = le32(p + 8);
            }
        } else if (id == "data") {
            if (bytes_s) m.duration_ms = int64_t(uint64_t(l) * 1000 / bytes_s);
            if (!etiquetas) break;
        } else if (id == "LIST" && etiquetas && l >= 4 && l <= 256 * 1024) {
            auto b = a.leer(pos + 8, l);
            if (tiene(b, 0, "INFO")) info_riff(b.data() + 4, b.size() - 4, m);
        }
        pos += 8 + l + (l & 1);
    }
}

// Paquetes del primer flujo de un OGG (para las cabeceras).
std::vector<Bytes> paquetes_ogg(const Bytes& b, uint32_t& serie, size_t maximo) {
    std::vector<Bytes> out;
    Bytes actual;
    bool primero = true;
    for (size_t i = 0; i + 27 <= b.size() && out.size() < maximo;) {
        if (!tiene(b, i, "OggS")) break;
        uint32_t s = le32(b.data() + i + 14);
        int nseg = b[i + 26];
        if (i + 27 + nseg > b.size()) break;
        size_t datos = i + 27 + nseg;
        if (primero) serie = s, primero = false;
        size_t pos = datos;
        for (int k = 0; k < nseg; ++k) {
            int l = b[i + 27 + k];
            if (s == serie && pos + l <= b.size()) actual.insert(actual.end(), b.begin() + pos, b.begin() + pos + l);
            pos += l;
            if (l < 255 && s == serie) {
                out.push_back(std::move(actual));
                actual.clear();
            }
        }
        i = pos;
    }
    return out;
}

void ogg(Archivo& a, MediaInfo& m, bool etiquetas) {
    // Sin etiquetas basta la primera página (cabecera del flujo).
    auto b = a.leer(0, etiquetas ? 256 * 1024 : 16 * 1024);
    uint32_t serie = 0;
    auto ps = paquetes_ogg(b, serie, etiquetas ? 3 : 1);
    if (ps.empty()) return;
    const Bytes& id = ps[0];
    bool opus = false;
    uint32_t preskip = 0;
    if (tiene(id, 0, "\x01vorbis") && id.size() >= 30) {
        m.audio_codec = "Vorbis";
        m.channels = id[11];
        m.sample_rate = int(le32(id.data() + 12));
    } else if (tiene(id, 0, "OpusHead") && id.size() >= 19) {
        m.audio_codec = "Opus";
        opus = true;
        m.channels = id[9];
        preskip = le16(id.data() + 10);
        m.sample_rate = int(le32(id.data() + 12));
    } else if (tiene(id, 0, "\x7f" "FLAC") && id.size() >= 51) {
        m.audio_codec = "FLAC";
        m.sample_rate = int((be24(id.data() + 27) >> 4) & 0xFFFFF);
        m.channels = ((id[29] >> 1) & 7) + 1;
    } else if (tiene(id, 0, "\x80theora")) {
        m.video_codec = "Theora";
        if (id.size() >= 20) m.width = int(be24(id.data() + 14)), m.height = int(be24(id.data() + 17));
    } else {
        return;
    }
    if (ps.size() > 1) {
        const Bytes& c = ps[1];
        if (tiene(c, 0, "\x03vorbis")) bloque_vorbis(c.data() + 7, c.size() - 7, m);
        else if (tiene(c, 0, "OpusTags")) bloque_vorbis(c.data() + 8, c.size() - 8, m);
    }
    // Duración: posición de la última página del flujo.
    auto fin = a.leer(std::max<int64_t>(0, a.size - 64 * 1024), 64 * 1024);
    for (size_t i = fin.size() >= 27 ? fin.size() - 27 : 0; i-- > 0;) {
        if (tiene(fin, i, "OggS") && le32(fin.data() + i + 14) == serie) {
            uint64_t g = le64(fin.data() + i + 6);
            int hz = opus ? 48000 : m.sample_rate;
            if (hz > 0 && g != ~uint64_t(0)) m.duration_ms = int64_t((g - (opus ? preskip : 0)) * 1000 / hz);
            break;
        }
    }
}

// --- MP4 / MOV ----------------------------------------------------------------------

std::string codigo_mp4(const std::string& c) {
    if (c == "avc1" || c == "avc3") return "H.264";
    if (c == "hvc1" || c == "hev1") return "H.265/HEVC";
    if (c == "av01") return "AV1";
    if (c == "vp09") return "VP9";
    if (c == "vp08") return "VP8";
    if (c == "mp4v") return "MPEG-4";
    if (c == "mp4a") return "AAC";
    if (c == "ac-3") return "AC-3";
    if (c == "ec-3") return "E-AC-3";
    if (c == "alac") return "ALAC";
    if (c == "Opus") return "Opus";
    if (c == "fLaC") return "FLAC";
    if (c == ".mp3") return "MP3";
    if (c == "apcn" || c == "apch" || c == "apcs" || c == "apco" || c == "ap4h") return "ProRes";
    if (c == "jpeg" || c == "mjpa") return "Motion JPEG";
    if (c == "s263" || c == "h263") return "H.263";
    if (c == "samr") return "AMR";
    if (c == "lpcm" || c == "sowt" || c == "twos" || c == "in24") return "PCM";
    return c;
}

struct Pista {
    std::string tipo, codigo;
    int ancho = 0, alto = 0, canales = 0, hz = 0;
};

void cajas(const unsigned char* p, size_t n, MediaInfo& m, Pista* pista, int64_t& escala, int64_t& duracion);

void caja(const std::string& t, const unsigned char* p, size_t n, MediaInfo& m, Pista* pista, int64_t& escala,
          int64_t& duracion) {
    if (t == "moov" || t == "mdia" || t == "minf" || t == "stbl" || t == "udta" || t == "ilst") {
        cajas(p, n, m, pista, escala, duracion);
    } else if (t == "trak") {
        Pista nueva;
        int64_t e = 0, d = 0;
        cajas(p, n, m, &nueva, e, d);
        if (nueva.tipo == "vide" && m.video_codec.empty()) {
            m.video_codec = codigo_mp4(nueva.codigo);
            m.width = nueva.ancho, m.height = nueva.alto;
        } else if (nueva.tipo == "soun" && m.audio_codec.empty()) {
            m.audio_codec = codigo_mp4(nueva.codigo);
            m.channels = nueva.canales, m.sample_rate = nueva.hz;
        }
    } else if (t == "meta") {
        // En MP4 es una caja completa (4 bytes de versión); en QuickTime, no.
        size_t salto = n >= 8 && be32(p) == 0 && !(p[4] >= 'a' && p[4] <= 'z') ? 4 : (n >= 4 && be32(p) == 0 ? 4 : 0);
        cajas(p + salto, n - salto, m, pista, escala, duracion);
    } else if (t == "mvhd" && n >= 20) {
        if (p[0] == 1 && n >= 32) escala = be32(p + 20), duracion = int64_t(be64(p + 24));
        else escala = be32(p + 12), duracion = be32(p + 16);
    } else if (t == "hdlr" && pista && n >= 12) {
        pista->tipo.assign(reinterpret_cast<const char*>(p + 8), 4);
    } else if (t == "stsd" && pista && n >= 16) {
        const unsigned char* e = p + 8;  // primera entrada
        size_t l = be32(e);
        if (l < 8 || 8 + l > n) l = n - 8;
        pista->codigo.assign(reinterpret_cast<const char*>(e + 4), 4);
        const unsigned char* d = e + 8;
        if (pista->tipo == "vide" && l >= 8 + 28) {
            pista->ancho = int(be16(d + 24)), pista->alto = int(be16(d + 26));
        } else if (pista->tipo == "soun" && l >= 8 + 28) {
            pista->canales = int(be16(d + 16));
            pista->hz = int(be16(d + 24));
        }
    } else if (t.size() == 4 && (static_cast<unsigned char>(t[0]) == 0xA9 || t == "gnre" || t == "aART")) {
        // Etiquetas de iTunes: caja «data» con el valor.
        if (n < 16 || std::memcmp(p + 4, "data", 4) != 0) return;
        size_t l = std::min<size_t>(be32(p), n);
        if (l < 16) return;
        std::string v(reinterpret_cast<const char*>(p + 16), l - 16);
        std::string k = t.substr(1);
        if (t == "gnre") {
            if (v.size() >= 2) {
                unsigned g = be16(reinterpret_cast<const unsigned char*>(v.data()));
                if (g >= 1 && g <= sizeof(kGeneros) / sizeof(kGeneros[0])) poner(m.genre, kGeneros[g - 1]);
            }
        } else if (t == "aART") {
            if (m.artist.empty()) poner(m.artist, v);
        } else if (k == "nam") poner(m.title, v);
        else if (k == "ART") poner(m.artist, v);
        else if (k == "alb") poner(m.album, v);
        else if (k == "day") poner(m.year, v.substr(0, 4));
        else if (k == "gen") poner(m.genre, v);
    }
}

void cajas(const unsigned char* p, size_t n, MediaInfo& m, Pista* pista, int64_t& escala, int64_t& duracion) {
    for (size_t i = 0; i + 8 <= n;) {
        uint64_t l = be32(p + i);
        std::string t(reinterpret_cast<const char*>(p + i + 4), 4);
        size_t cab = 8;
        if (l == 1 && i + 16 <= n) l = be64(p + i + 8), cab = 16;
        else if (l == 0) l = n - i;
        if (l < cab || i + l > n) break;
        caja(t, p + i + cab, size_t(l - cab), m, pista, escala, duracion);
        i += size_t(l);
    }
}

// Recorre las cajas de [ini, fin) del archivo sin leerlas enteras: solo baja a las que llevan lo que hace
// falta y lee las pequeñas (mvhd, hdlr, stsd y, con etiquetas, las de iTunes salvo la carátula «covr»).
// Las tablas de muestras (stts, stsz, stco…), que en un vídeo largo ocupan muchos MB, se saltan.
void mp4_rango(Archivo& a, int64_t ini, int64_t fin, MediaInfo& m, Pista* pista, int64_t& escala, int64_t& duracion,
               bool etiquetas, int nivel) {
    if (nivel > 12) return;
    for (int64_t pos = ini; pos + 8 <= fin;) {
        auto h = a.leer(pos, 16);
        if (h.size() < 8) break;
        uint64_t l = be32(h.data());
        std::string t(reinterpret_cast<const char*>(h.data() + 4), 4);
        int64_t cab = 8;
        if (l == 1 && h.size() >= 16) l = be64(h.data() + 8), cab = 16;
        else if (l == 0) l = uint64_t(fin - pos);
        if (l < uint64_t(cab) || pos + int64_t(l) > fin) break;
        const int64_t d = pos + cab, n = int64_t(l) - cab;
        const bool de_etiquetas = t == "udta" || t == "meta" || t == "ilst";
        if (t == "moov" || t == "mdia" || t == "minf" || t == "stbl" || (de_etiquetas && etiquetas)) {
            int64_t salto = 0;
            if (t == "meta") {
                // En MP4 es una caja completa (4 bytes de versión); en QuickTime, no.
                auto v = a.leer(d, 8);
                salto = v.size() >= 8 && be32(v.data()) == 0 && !(v[4] >= 'a' && v[4] <= 'z')
                            ? 4
                            : (v.size() >= 4 && be32(v.data()) == 0 ? 4 : 0);
            }
            mp4_rango(a, d + salto, d + n, m, pista, escala, duracion, etiquetas, nivel + 1);
        } else if (t == "trak") {
            Pista nueva;
            int64_t e = 0, du = 0;
            mp4_rango(a, d, d + n, m, &nueva, e, du, etiquetas, nivel + 1);
            if (nueva.tipo == "vide" && m.video_codec.empty()) {
                m.video_codec = codigo_mp4(nueva.codigo);
                m.width = nueva.ancho, m.height = nueva.alto;
            } else if (nueva.tipo == "soun" && m.audio_codec.empty()) {
                m.audio_codec = codigo_mp4(nueva.codigo);
                m.channels = nueva.canales, m.sample_rate = nueva.hz;
            }
        } else if (t == "mvhd" || t == "hdlr" || t == "stsd" ||
                   (etiquetas && pista == nullptr && t != "covr" && n <= 64 * 1024 &&
                    (static_cast<unsigned char>(t[0]) == 0xA9 || t == "gnre" || t == "aART"))) {
            // stsd: basta el principio de la primera entrada.
            auto b = a.leer(d, t == "stsd" ? std::min<int64_t>(n, 4096) : std::min<int64_t>(n, 64 * 1024));
            caja(t, b.data(), b.size(), m, pista, escala, duracion);
        }
        pos += int64_t(l);
    }
}

void mp4(Archivo& a, MediaInfo& m, bool etiquetas) {
    // Se buscan las cajas de primer nivel saltando «mdat» (puede estar al principio o al final).
    for (int64_t pos = 0; pos + 8 <= a.size;) {
        auto h = a.leer(pos, 16);
        if (h.size() < 8) break;
        uint64_t l = be32(h.data());
        std::string t(reinterpret_cast<const char*>(h.data() + 4), 4);
        int64_t cab = 8;
        if (l == 1 && h.size() >= 16) l = be64(h.data() + 8), cab = 16;
        else if (l == 0) l = uint64_t(a.size - pos);
        if (l < uint64_t(cab)) break;
        if (t == "moov") {
            int64_t escala = 0, duracion = 0;
            mp4_rango(a, pos + cab, std::min<int64_t>(pos + int64_t(l), a.size), m, nullptr, escala, duracion, etiquetas,
                      0);
            if (escala > 0) m.duration_ms = duracion * 1000 / escala;
            return;
        }
        pos += int64_t(l);
    }
}

// --- Matroska / WebM -------------------------------------------------------------

struct Ebml {
    const unsigned char* p;
    size_t n, i = 0;
    // Identificador (con su marca) y tamaño; false si no quedan datos.
    bool siguiente(uint32_t& id, uint64_t& l, bool& desconocido) {
        if (i >= n) return false;
        int lid = 1;
        while (lid <= 4 && !(p[i] & (0x80 >> (lid - 1)))) ++lid;
        if (lid > 4 || i + lid > n) return false;
        id = 0;
        for (int k = 0; k < lid; ++k) id = (id << 8) | p[i + k];
        i += lid;
        if (i >= n) return false;
        int ll = 1;
        while (ll <= 8 && !(p[i] & (0x80 >> (ll - 1)))) ++ll;
        if (ll > 8 || i + ll > n) return false;
        l = p[i] & (0xFF >> ll);
        bool unos = l == uint64_t(0xFF >> ll);
        for (int k = 1; k < ll; ++k) l = (l << 8) | p[i + k], unos = unos && p[i + k] == 0xFF;
        desconocido = unos;
        i += ll;
        if (desconocido || i + l > n) l = n - i;
        return true;
    }
};

uint64_t ebml_uint(const unsigned char* p, size_t n) {
    uint64_t v = 0;
    for (size_t k = 0; k < n && k < 8; ++k) v = (v << 8) | p[k];
    return v;
}
double ebml_float(const unsigned char* p, size_t n) {
    if (n == 4) {
        uint32_t u = be32(p);
        float f;
        std::memcpy(&f, &u, 4);
        return f;
    }
    if (n == 8) {
        uint64_t u = be64(p);
        double d;
        std::memcpy(&d, &u, 8);
        return d;
    }
    return 0;
}

std::string codigo_mkv(const std::string& c) {
    if (c.rfind("V_MPEG4/ISO/AVC", 0) == 0) return "H.264";
    if (c.rfind("V_MPEGH/ISO/HEVC", 0) == 0) return "H.265/HEVC";
    if (c.rfind("V_MPEG4/ISO/", 0) == 0 || c == "V_MS/VFW/FOURCC") return "MPEG-4";
    if (c == "V_MPEG2") return "MPEG-2";
    if (c == "V_MPEG1") return "MPEG-1";
    if (c == "V_VP8") return "VP8";
    if (c == "V_VP9") return "VP9";
    if (c == "V_AV1") return "AV1";
    if (c == "V_THEORA") return "Theora";
    if (c.rfind("A_AAC", 0) == 0) return "AAC";
    if (c == "A_AC3") return "AC-3";
    if (c == "A_EAC3") return "E-AC-3";
    if (c.rfind("A_DTS", 0) == 0) return "DTS";
    if (c == "A_MPEG/L3") return "MP3";
    if (c == "A_MPEG/L2") return "MP2";
    if (c == "A_FLAC") return "FLAC";
    if (c == "A_OPUS") return "Opus";
    if (c == "A_VORBIS") return "Vorbis";
    if (c == "A_TRUEHD") return "TrueHD";
    if (c.rfind("A_PCM", 0) == 0) return "PCM";
    if (c.size() > 2 && c[1] == '_') return c.substr(2);
    return c;
}

void mkv_pista(const unsigned char* p, size_t n, MediaInfo& m) {
    Ebml e{p, n};
    uint32_t id;
    uint64_t l;
    bool des;
    int tipo = 0;
    std::string codigo;
    int ancho = 0, alto = 0, canales = 0, hz = 0;
    while (e.siguiente(id, l, des)) {
        const unsigned char* d = p + e.i;
        if (id == 0x83) tipo = int(ebml_uint(d, l));
        else if (id == 0x86) codigo.assign(reinterpret_cast<const char*>(d), l);
        else if (id == 0xE0 || id == 0xE1) {
            Ebml s{d, size_t(l)};
            uint32_t sid;
            uint64_t sl;
            bool sd;
            while (s.siguiente(sid, sl, sd)) {
                const unsigned char* q = d + s.i;
                if (sid == 0xB0) ancho = int(ebml_uint(q, sl));
                else if (sid == 0xBA) alto = int(ebml_uint(q, sl));
                else if (sid == 0x9F) canales = int(ebml_uint(q, sl));
                else if (sid == 0xB5) hz = int(ebml_float(q, sl));
                s.i += sl;
            }
        }
        e.i += l;
    }
    if (tipo == 1 && m.video_codec.empty()) m.video_codec = codigo_mkv(codigo), m.width = ancho, m.height = alto;
    else if (tipo == 2 && m.audio_codec.empty()) m.audio_codec = codigo_mkv(codigo), m.channels = canales, m.sample_rate = hz;
}

void mkv_bytes(const Bytes& b, MediaInfo& m);

void mkv(Archivo& a, MediaInfo& m) {
    // Lo normal es que la cabecera quepa en 256 KB; si no aparecen las pistas, se lee más (hasta 2 MB).
    mkv_bytes(a.leer(0, 256 * 1024), m);
    if (m.video_codec.empty() && m.audio_codec.empty() && a.size > 256 * 1024) {
        m = MediaInfo{};
        mkv_bytes(a.leer(0, 2 << 20), m);
    }
}

void mkv_bytes(const Bytes& b, MediaInfo& m) {
    Ebml top{b.data(), b.size()};
    uint32_t id;
    uint64_t l;
    bool des;
    while (top.siguiente(id, l, des)) {
        if (id != 0x18538067) {  // Segment
            top.i += l;
            continue;
        }
        Ebml seg{b.data() + top.i, size_t(l)};
        const unsigned char* base = b.data() + top.i;
        uint64_t escala = 1000000;
        double dur = 0;
        while (seg.siguiente(id, l, des)) {
            const unsigned char* d = base + seg.i;
            if (id == 0x1F43B675) break;  // Cluster: ya empiezan los datos
            if (id == 0x1549A966) {        // Info
                Ebml s{d, size_t(l)};
                uint32_t sid;
                uint64_t sl;
                bool sd;
                while (s.siguiente(sid, sl, sd)) {
                    const unsigned char* q = d + s.i;
                    if (sid == 0x2AD7B1) escala = ebml_uint(q, sl);
                    else if (sid == 0x4489) dur = ebml_float(q, sl);
                    else if (sid == 0x7BA9) poner(m.title, std::string(reinterpret_cast<const char*>(q), sl));
                    s.i += sl;
                }
            } else if (id == 0x1654AE6B) {  // Tracks
                Ebml s{d, size_t(l)};
                uint32_t sid;
                uint64_t sl;
                bool sd;
                while (s.siguiente(sid, sl, sd)) {
                    if (sid == 0xAE) mkv_pista(d + s.i, size_t(sl), m);
                    s.i += sl;
                }
            }
            seg.i += l;
        }
        if (dur > 0) m.duration_ms = int64_t(dur * double(escala) / 1e6);
        return;
    }
}

// --- AVI ------------------------------------------------------------------------

std::string codigo_avi(std::string c) {
    for (auto& ch : c) ch = char(std::toupper(static_cast<unsigned char>(ch)));
    if (c == "H264" || c == "X264" || c == "AVC1" || c == "DAVC") return "H.264";
    if (c == "HEVC" || c == "H265" || c == "X265" || c == "HVC1") return "H.265/HEVC";
    if (c == "XVID") return "Xvid (MPEG-4)";
    if (c == "DIVX" || c == "DX50" || c == "DIV3" || c == "DIV4") return "DivX (MPEG-4)";
    if (c == "FMP4" || c == "MP4V") return "MPEG-4";
    if (c == "MJPG") return "Motion JPEG";
    if (c == "MPG2" || c == "MPEG") return "MPEG-2";
    if (c == "WMV3" || c == "WMV2" || c == "WMV1") return "WMV";
    if (c == "DVSD" || c == "DV25") return "DV";
    while (!c.empty() && (c.back() == ' ' || c.back() == '\0')) c.pop_back();
    return c;
}

void avi_lista(const unsigned char* p, size_t n, MediaInfo& m, std::string& tipo, int64_t& dur) {
    for (size_t i = 0; i + 8 <= n;) {
        std::string id(reinterpret_cast<const char*>(p + i), 4);
        size_t l = le32(p + i + 4);
        if (i + 8 + l > n) l = n - i - 8;
        const unsigned char* d = p + i + 8;
        if (id == "LIST" && l >= 4) {
            std::string sub(reinterpret_cast<const char*>(d), 4);
            if (sub == "movi") break;
            if (sub == "INFO") info_riff(d + 4, l - 4, m);
            else avi_lista(d + 4, l - 4, m, tipo, dur);
        } else if (id == "avih" && l >= 40) {
            if (!m.width) m.width = int(le32(d + 32)), m.height = int(le32(d + 36));
            if (!dur) dur = int64_t(le32(d)) * le32(d + 16) / 1000;
        } else if (id == "strh" && l >= 36) {
            tipo.assign(reinterpret_cast<const char*>(d), 4);
            if (tipo == "vids") {
                uint32_t escala = le32(d + 20), tasa = le32(d + 24), largo = le32(d + 32);
                if (tasa) dur = int64_t(largo) * escala * 1000 / tasa;
                if (m.video_codec.empty())
                    m.video_codec = codigo_avi(std::string(reinterpret_cast<const char*>(d + 4), 4));
            }
        } else if (id == "strf") {
            if (tipo == "vids" && l >= 20) {
                std::string c(reinterpret_cast<const char*>(d + 16), 4);
                if (c[0] > ' ') m.video_codec = codigo_avi(c);
            } else if (tipo == "auds" && l >= 16 && m.audio_codec.empty()) {
                m.audio_codec = formato_wav(le16(d));
                m.channels = int(le16(d + 2));
                m.sample_rate = int(le32(d + 4));
            }
        }
        i += 8 + l + (l & 1);
    }
}

void avi(Archivo& a, MediaInfo& m) {
    // La cabecera (hdrl) suele caber en 64 KB; si no se encuentra el códec, se lee más (hasta 256 KB).
    for (int64_t n : {int64_t(64 * 1024), int64_t(256 * 1024)}) {
        auto b = a.leer(0, n);
        if (!tiene(b, 0, "RIFF") || !tiene(b, 8, "AVI ")) return;
        std::string tipo;
        int64_t dur = 0;
        m = MediaInfo{};
        avi_lista(b.data() + 12, b.size() - 12, m, tipo, dur);
        m.duration_ms = dur;
        if (!m.video_codec.empty() || a.size <= n) return;
    }
}

// --- ASF (WMA/WMV): solo duración ---------------------------------------------------

void asf(Archivo& a, MediaInfo& m) {
    static const unsigned char cab[16] = {0x30, 0x26, 0xB2, 0x75, 0x8E, 0x66, 0xCF, 0x11,
                                          0xA6, 0xD9, 0x00, 0xAA, 0x00, 0x62, 0xCE, 0x6C};
    static const unsigned char props[16] = {0xA1, 0xDC, 0xAB, 0x8C, 0x47, 0xA9, 0xCF, 0x11,
                                            0x8E, 0xE4, 0x00, 0xC0, 0x0C, 0x20, 0x53, 0x65};
    auto b = a.leer(0, 128 * 1024);
    if (b.size() < 30 || std::memcmp(b.data(), cab, 16) != 0) return;
    for (size_t i = 30; i + 24 <= b.size();) {
        uint64_t l = le64(b.data() + i + 16);
        if (l < 24 || i + l > b.size()) break;
        if (std::memcmp(b.data() + i, props, 16) == 0 && l >= 24 + 80) {
            const unsigned char* d = b.data() + i + 24;
            uint64_t play = le64(d + 40);   // en unidades de 100 ns
            uint64_t preroll = le64(d + 56); // en ms
            int64_t ms = int64_t(play / 10000) - int64_t(preroll);
            if (ms > 0) m.duration_ms = ms;
        }
        i += size_t(l);
    }
}

}  // namespace

bool is_media_ext(const std::string& e) {
    static const char* const ext[] = {"mp3", "mp2", "flac", "wav", "ogg", "oga", "opus", "ogv", "m4a", "m4b", "m4v",
                                      "mp4", "mov", "3gp", "3g2", "aac", "alac", "mkv", "mka", "webm", "avi", "divx",
                                      "wma", "wmv", "asf", "f4v"};
    for (auto x : ext)
        if (e == x) return true;
    return false;
}

MediaInfo read_media(const fs::path& file, const std::string& e, int64_t size, int level) {
    MediaInfo m;
    if (level <= 0) return m;
    const bool etiquetas = level >= 2;
    try {
        Archivo a(file, size);
        if (!a.ok() || size < 16) return m;
        if (e == "mp3" || e == "mp2") mp3(a, m, etiquetas);
        else if (e == "flac") flac(a, m, etiquetas);
        else if (e == "wav") wav(a, m, etiquetas);
        else if (e == "ogg" || e == "oga" || e == "opus" || e == "ogv") ogg(a, m, etiquetas);
        else if (e == "mkv" || e == "mka" || e == "webm") mkv(a, m);
        else if (e == "avi" || e == "divx") avi(a, m);
        else if (e == "wma" || e == "wmv" || e == "asf") asf(a, m);
        else if (e == "aac") {
            // AAC suelto (ADTS): solo frecuencia y canales.
            auto b = a.leer(id3v2(a, m, etiquetas), 16);
            if (b.size() >= 7 && b[0] == 0xFF && (b[1] & 0xF6) == 0xF0) {
                static const int hz[] = {96000, 88200, 64000, 48000, 44100, 32000, 24000, 22050, 16000, 12000, 11025, 8000, 7350};
                int k = (b[2] >> 2) & 0xF;
                m.audio_codec = "AAC";
                if (k < 13) m.sample_rate = hz[k];
                m.channels = ((b[2] & 1) << 2) | (b[3] >> 6);
            }
        } else mp4(a, m, etiquetas);
        if (!etiquetas) m.title.clear(), m.artist.clear(), m.album.clear(), m.year.clear(), m.genre.clear();
        if (m.duration_ms < 0) m.duration_ms = 0;
        if (!m.bitrate_kbps && m.duration_ms > 0) m.bitrate_kbps = int(size * 8 / m.duration_ms);
        if (m.width < 0 || m.width > 100000) m.width = m.height = 0;
    } catch (...) {
        return MediaInfo{};
    }
    return m;
}

std::string media_to_string(const MediaInfo& m) {
    std::string out;
    auto add = [&](const char* k, const std::string& v) {
        if (v.empty()) return;
        out += k;
        out += '=';
        out += limpio(v);
        out += '\n';
    };
    auto num = [&](const char* k, int64_t v) {
        if (v > 0) add(k, std::to_string(v));
    };
    num("w", m.width);
    num("h", m.height);
    add("v", m.video_codec);
    add("a", m.audio_codec);
    num("ch", m.channels);
    num("hz", m.sample_rate);
    num("br", m.bitrate_kbps);
    add("ti", m.title);
    add("ar", m.artist);
    add("al", m.album);
    add("y", m.year);
    add("g", m.genre);
    if (!out.empty()) out.pop_back();
    return out;
}

MediaInfo media_from_string(const std::string& s) {
    MediaInfo m;
    size_t i = 0;
    while (i < s.size()) {
        size_t f = s.find('\n', i);
        if (f == std::string::npos) f = s.size();
        std::string linea = s.substr(i, f - i);
        i = f + 1;
        auto eq = linea.find('=');
        if (eq == std::string::npos) continue;
        std::string k = linea.substr(0, eq), v = linea.substr(eq + 1);
        auto n = [&] { return std::atoi(v.c_str()); };
        if (k == "w") m.width = n();
        else if (k == "h") m.height = n();
        else if (k == "v") m.video_codec = v;
        else if (k == "a") m.audio_codec = v;
        else if (k == "ch") m.channels = n();
        else if (k == "hz") m.sample_rate = n();
        else if (k == "br") m.bitrate_kbps = n();
        else if (k == "ti") m.title = v;
        else if (k == "ar") m.artist = v;
        else if (k == "al") m.album = v;
        else if (k == "y") m.year = v;
        else if (k == "g") m.genre = v;
    }
    return m;
}

}  // namespace totalteca
