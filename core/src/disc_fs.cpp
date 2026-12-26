// TotalTeca 2026 – sistema de archivos de un disco leído sector a sector (ver disc_fs.hpp).
//
// ISO 9660: ECMA-119, Joliet (Microsoft) y Rock Ridge (SUSP/RRIP, solo el nombre NM).
// UDF: ECMA-167 y OSTA UDF 2.60 (mapas de partición física, de metadatos, «sparable» y virtual con VAT).
#include "totalteca/disc_fs.hpp"

#include <algorithm>
#include <cstring>
#include <ctime>
#include <list>
#include <set>

namespace totalteca {

namespace {

constexpr uint32_t kSector = 2048;

// ---------- lectura con caché (de 16 en 16 sectores: un lector USB es lento con muchas órdenes sueltas) ----------

class Cache {
public:
    explicit Cache(SectorSource& s) : src_(s) {}

    // Un sector (puntero válido hasta la siguiente llamada) o nullptr.
    const uint8_t* sector(int64_t lba) {
        if (lba < 0) return nullptr;
        const int64_t trozo = lba / kTrozo;
        auto it = trozos_.find(trozo);
        if (it == trozos_.end()) {
            std::vector<uint8_t> datos(kTrozo * kSector);
            const int64_t total = src_.sectors();
            uint32_t n = kTrozo;
            if (total > 0) {
                if (trozo * kTrozo >= total) return nullptr;
                n = static_cast<uint32_t>(std::min<int64_t>(kTrozo, total - trozo * kTrozo));
            }
            if (!src_.read(trozo * kTrozo, n, datos.data())) {
                // Puede que falle solo algún sector del trozo (final del disco o un sector dañado): de uno en uno.
                if (!src_.read(lba, 1, datos.data() + (lba % kTrozo) * kSector)) return nullptr;
                malos_.insert(trozo);
            }
            if (orden_.size() >= kMax) {
                trozos_.erase(orden_.back());
                orden_.pop_back();
            }
            orden_.push_front(trozo);
            it = trozos_.emplace(trozo, std::move(datos)).first;
        }
        if (malos_.count(trozo)) {
            // Trozo leído a medias: el sector pedido se lee aparte.
            uint8_t* p = it->second.data() + (lba % kTrozo) * kSector;
            if (!src_.read(lba, 1, p)) return nullptr;
        }
        return it->second.data() + (lba % kTrozo) * kSector;
    }

    // [n] bytes desde el sector [lba] (seguidos).
    bool bytes(int64_t lba, uint64_t n, std::vector<uint8_t>& out) {
        out.clear();
        if (n > (512u << 20)) return false;  // nada razonable ocupa tanto
        out.reserve(static_cast<size_t>(n));
        for (int64_t s = lba; out.size() < n; ++s) {
            const uint8_t* p = sector(s);
            if (!p) return false;
            const size_t k = static_cast<size_t>(std::min<uint64_t>(kSector, n - out.size()));
            out.insert(out.end(), p, p + k);
        }
        return true;
    }

    int64_t sectors() { return src_.sectors(); }

private:
    static constexpr int64_t kTrozo = 16;
    static constexpr size_t kMax = 256;  // 8 MB
    SectorSource& src_;
    std::map<int64_t, std::vector<uint8_t>> trozos_;
    std::list<int64_t> orden_;
    std::set<int64_t> malos_;
};

// ---------- utilidades ----------

uint16_t le16(const uint8_t* p) { return static_cast<uint16_t>(p[0] | (p[1] << 8)); }
uint32_t le32(const uint8_t* p) {
    return static_cast<uint32_t>(p[0]) | (static_cast<uint32_t>(p[1]) << 8) | (static_cast<uint32_t>(p[2]) << 16) |
           (static_cast<uint32_t>(p[3]) << 24);
}
uint64_t le64(const uint8_t* p) { return le32(p) | (static_cast<uint64_t>(le32(p + 4)) << 32); }

void utf8(std::string& out, uint32_t c) {
    if (c < 0x80) {
        out += static_cast<char>(c);
    } else if (c < 0x800) {
        out += static_cast<char>(0xC0 | (c >> 6));
        out += static_cast<char>(0x80 | (c & 0x3F));
    } else if (c < 0x10000) {
        out += static_cast<char>(0xE0 | (c >> 12));
        out += static_cast<char>(0x80 | ((c >> 6) & 0x3F));
        out += static_cast<char>(0x80 | (c & 0x3F));
    } else {
        out += static_cast<char>(0xF0 | (c >> 18));
        out += static_cast<char>(0x80 | ((c >> 12) & 0x3F));
        out += static_cast<char>(0x80 | ((c >> 6) & 0x3F));
        out += static_cast<char>(0x80 | (c & 0x3F));
    }
}

// UCS-2/UTF-16 big endian → UTF-8.
std::string utf16be(const uint8_t* p, size_t n) {
    std::string out;
    for (size_t i = 0; i + 1 < n; i += 2) {
        uint32_t c = (p[i] << 8) | p[i + 1];
        if (c >= 0xD800 && c < 0xDC00 && i + 3 < n) {
            const uint32_t d = (p[i + 2] << 8) | p[i + 3];
            if (d >= 0xDC00 && d < 0xE000) {
                c = 0x10000 + ((c - 0xD800) << 10) + (d - 0xDC00);
                i += 2;
            }
        }
        if (c == 0) break;
        utf8(out, c);
    }
    return out;
}

std::string latin1(const uint8_t* p, size_t n) {
    std::string out;
    for (size_t i = 0; i < n; ++i) {
        if (p[i] == 0) break;
        utf8(out, p[i]);
    }
    return out;
}

std::string trim(std::string s) {
    while (!s.empty() && (s.back() == ' ' || s.back() == '\0')) s.pop_back();
    size_t i = 0;
    while (i < s.size() && s[i] == ' ') ++i;
    return s.substr(i);
}

// Días desde 1970 de una fecha (calendario gregoriano).
int64_t dias(int64_t y, int64_t m, int64_t d) {
    y -= m <= 2;
    const int64_t era = (y >= 0 ? y : y - 399) / 400;
    const int64_t yoe = y - era * 400;
    const int64_t doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1;
    const int64_t doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    return era * 146097 + doe - 719468;
}

int64_t fecha(int y, int mo, int d, int h, int mi, int s, int offset_min) {
    if (y < 1970 || mo < 1 || mo > 12 || d < 1 || d > 31) return 0;
    return dias(y, mo, d) * 86400 + h * 3600 + mi * 60 + s - offset_min * 60LL;
}

// Rutas: carpetas antes que su contenido.
void ordenar(std::vector<ScannedEntry>& v) {
    std::stable_sort(v.begin(), v.end(), [](const ScannedEntry& a, const ScannedEntry& b) {
        return std::count(a.rel_path.begin(), a.rel_path.end(), '/') <
               std::count(b.rel_path.begin(), b.rel_path.end(), '/');
    });
}

// ---------- ISO 9660 ----------

struct Iso {
    Cache& c;
    bool joliet;
    DiscFiles& out;
    const std::function<bool(int64_t)>& progress;
    std::set<uint32_t> vistas;
    bool cancelado = false;
    int susp_skip = -1;  // bytes que se saltan en el área de sistema (SP de Rock Ridge); -1 = sin Rock Ridge

    // Nombre Rock Ridge (NM) del área de sistema de un registro, si lo hay.
    std::string rock_ridge(const uint8_t* su, int n) {
        std::string nombre;
        int i = std::max(susp_skip, 0);
        while (i + 4 <= n) {
            const int len = su[i + 2];
            if (len < 4 || i + len > n) break;
            if (su[i] == 'N' && su[i + 1] == 'M' && len >= 5) {
                const int flags = su[i + 4];
                if (!(flags & 0x06)) nombre.append(reinterpret_cast<const char*>(su + i + 5), len - 5);
            }
            if (su[i] == 'S' && su[i + 1] == 'T') break;
            i += len;
        }
        return nombre;
    }

    std::string nombre(const uint8_t* r) {
        const int ln = r[32];
        const uint8_t* n = r + 33;
        if (!joliet && susp_skip >= 0) {
            const int su = 33 + ln + ((ln % 2) == 0 ? 1 : 0);
            std::string rr = rock_ridge(r + su, r[0] - su);
            if (!rr.empty()) return rr;
        }
        std::string s = joliet ? utf16be(n, ln) : std::string(reinterpret_cast<const char*>(n), ln);
        const auto pc = s.find(';');
        if (pc != std::string::npos) s.erase(pc);
        if (!joliet && !s.empty() && s.back() == '.') s.pop_back();
        return s;
    }

    void directorio(uint32_t lba, uint32_t len, const std::string& ruta, int nivel) {
        if (cancelado || nivel > 64 || !vistas.insert(lba).second) return;
        std::vector<uint8_t> d;
        if (!c.bytes(lba, len, d)) {
            ++out.errors;
            return;
        }
        std::string anterior;  // archivo partido en varios trozos (bandera «multi-extent»)
        size_t i = 0;
        while (i < d.size()) {
            const uint8_t* r = d.data() + i;
            const int lr = r[0];
            if (lr == 0) {  // resto del sector vacío
                i = (i / kSector + 1) * kSector;
                continue;
            }
            if (lr < 34 || i + lr > d.size()) break;
            i += lr;
            const int ln = r[32];
            if (33 + ln > lr) continue;
            if (ln == 1 && (r[33] == 0 || r[33] == 1)) continue;  // «.» y «..»
            const uint32_t ext = le32(r + 2), tam = le32(r + 10);
            const int flags = r[25];
            const bool dir = flags & 0x02;
            const std::string n = nombre(r);
            if (n.empty()) continue;
            const std::string rel = ruta.empty() ? n : ruta + "/" + n;
            if (!dir && !anterior.empty() && anterior == rel && !out.entries.empty()) {
                out.entries.back().size += tam;  // siguiente trozo del mismo archivo
                if (!(flags & 0x80)) anterior.clear();
                continue;
            }
            anterior = (flags & 0x80) ? rel : std::string();
            ScannedEntry e;
            e.rel_path = rel;
            e.is_dir = dir;
            e.size = dir ? 0 : tam;
            const uint8_t* t = r + 18;
            e.mtime = fecha(1900 + t[0], t[1], t[2], t[3], t[4], t[5], static_cast<int8_t>(t[6]) * 15);
            e.attr = (dir ? 16 : 0) | ((flags & 0x01) ? 2 : 0);
            out.entries.push_back(e);
            if (progress && out.entries.size() % 100 == 0 && !progress(static_cast<int64_t>(out.entries.size()))) {
                cancelado = true;
                return;
            }
            if (dir) directorio(ext, tam, rel, nivel + 1);
        }
    }
};

// Número de serie de Windows para ISO 9660: suma por columnas de los 2048 bytes del descriptor (como Wine).
std::string serie_iso(const uint8_t* d) {
    uint8_t s[4] = {0, 0, 0, 0};
    for (int i = 0; i < 2048; i += 4)
        for (int k = 0; k < 4; ++k) s[k] = static_cast<uint8_t>(s[k] + d[i + k]);
    char buf[16];
    std::snprintf(buf, sizeof buf, "%02X%02X%02X%02X", s[0], s[1], s[2], s[3]);
    return buf;
}

bool leer_iso(Cache& c, int64_t session, DiscFiles& out, const std::function<bool(int64_t)>& progress) {
    std::vector<uint8_t> pvd, svd;
    for (int64_t s = session + 16; s < session + 16 + 64; ++s) {
        const uint8_t* d = c.sector(s);
        if (!d || std::memcmp(d + 1, "CD001", 5) != 0) break;
        if (d[0] == 1 && pvd.empty()) pvd.assign(d, d + kSector);
        if (d[0] == 2 && svd.empty() && d[88] == '%' && d[89] == '/' && (d[90] == '@' || d[90] == 'C' || d[90] == 'E'))
            svd.assign(d, d + kSector);
        if (d[0] == 255) break;
    }
    if (pvd.empty()) return false;
    const bool joliet = !svd.empty();
    const std::vector<uint8_t>& vd = joliet ? svd : pvd;
    out.filesystem = "CDFS";
    out.label = trim(joliet ? utf16be(vd.data() + 40, 32) : latin1(vd.data() + 40, 32));
    out.serial = serie_iso(vd.data());
    out.capacity = int64_t{le32(pvd.data() + 80)} * kSector;  // tamaño del volumen, como lo da Windows
    const uint8_t* raiz = vd.data() + 156;
    Iso iso{c, joliet, out, progress, {}};
    if (!joliet) {
        // Rock Ridge: el registro «.» de la raíz lleva «SP» (y quizá «ER»/«RR») en su área de sistema.
        std::vector<uint8_t> d;
        if (c.bytes(le32(raiz + 2), 2048, d) && d[0] >= 34) {
            const int ln = d[32];
            const int su = 33 + ln + ((ln % 2) == 0 ? 1 : 0);
            if (su + 7 <= d[0] && d[su] == 'S' && d[su + 1] == 'P' && d[su + 4] == 0xBE && d[su + 5] == 0xEF)
                iso.susp_skip = d[su + 6];
        }
    }
    iso.directorio(le32(raiz + 2), le32(raiz + 10), "", 0);
    if (iso.cancelado) return false;
    out.ok = true;
    return true;
}

// ---------- UDF ----------

struct LbAddr {
    uint32_t lbn = 0;
    uint16_t part = 0;
};

struct Extent {
    uint32_t len = 0;  // bytes (sin los dos bits del tipo)
    int tipo = 0;      // 0 grabado, 1 reservado sin grabar, 2 sin reservar, 3 sigue en otro sitio
    LbAddr pos;
};

struct Udf {
    Cache& c;
    DiscFiles& out;
    const std::function<bool(int64_t)>& progress;
    uint32_t bs = 2048;
    std::map<uint16_t, uint32_t> particiones;  // número de partición → primer sector
    int64_t fin_particion = 0;                 // sector siguiente al final de la última partición
    struct Mapa {
        int tipo = 1;  // 1 física, 2 metadatos, 3 virtual (VAT)
        uint16_t particion = 0;
        uint32_t meta_icb = 0, meta_espejo = 0;
        std::vector<Extent> meta;  // trozos del archivo de metadatos
        std::vector<uint32_t> vat;
    };
    std::vector<Mapa> mapas;
    std::set<int64_t> vistas;
    bool cancelado = false;

    // Sector físico de un bloque lógico de una partición (o -1).
    int64_t fisico(LbAddr a, int nivel = 0) {
        if (a.part >= mapas.size() || nivel > 2) return -1;
        Mapa& m = mapas[a.part];
        auto it = particiones.find(m.particion);
        if (it == particiones.end()) return -1;
        if (m.tipo == 3) {
            if (a.lbn >= m.vat.size() || m.vat[a.lbn] == 0xFFFFFFFF) return -1;
            return it->second + m.vat[a.lbn];
        }
        if (m.tipo == 2) {
            uint64_t off = static_cast<uint64_t>(a.lbn) * bs;
            for (auto& e : m.meta) {
                if (off < e.len) return it->second + e.pos.lbn + off / bs;
                off -= e.len;
            }
            return -1;
        }
        return it->second + a.lbn;
    }

    // Etiqueta de descriptor válida (identificador y suma de control) en el bloque leído.
    static bool etiqueta(const uint8_t* d, int id) {
        if (le16(d) != id) return false;
        uint8_t s = 0;
        for (int i = 0; i < 16; ++i)
            if (i != 4) s = static_cast<uint8_t>(s + d[i]);
        return s == d[4];
    }

    // Archivo (File Entry o Extended File Entry): su tamaño, fecha, si es carpeta, y dónde están sus datos.
    struct Entrada {
        bool ok = false;
        int tipo = 0;  // tipo de archivo del ICB (4 = carpeta, 5 = archivo, 248 = VAT)
        uint64_t tam = 0;
        int64_t mtime = 0;
        std::vector<Extent> trozos;
        std::vector<uint8_t> dentro;  // datos dentro de la propia entrada
    };

    static int64_t fecha_udf(const uint8_t* t) {
        const int tz = le16(t) & 0x0FFF;
        int off = (tz & 0x800) ? static_cast<int>(tz) - 0x1000 : static_cast<int>(tz);
        if (off == -2047) off = 0;
        return fecha(static_cast<int16_t>(le16(t + 2)), t[4], t[5], t[6], t[7], t[8], off);
    }

    void leer_ads(const uint8_t* p, uint32_t n, int tipo_ad, uint16_t part, std::vector<Extent>& v, int nivel) {
        const uint32_t paso = tipo_ad == 0 ? 8 : 16;
        for (uint32_t i = 0; i + paso <= n; i += paso) {
            Extent e;
            const uint32_t l = le32(p + i);
            e.len = l & 0x3FFFFFFF;
            e.tipo = static_cast<int>(l >> 30);
            if (e.len == 0) break;
            e.pos.lbn = le32(p + i + 4);
            e.pos.part = tipo_ad == 0 ? part : le16(p + i + 8);
            if (e.tipo == 3) {
                // Los descriptores siguen en un Allocation Extent Descriptor (etiqueta 258).
                if (nivel > 32) return;
                const int64_t s = fisico(e.pos);
                const uint8_t* d = s >= 0 ? c.sector(s) : nullptr;
                if (!d || !etiqueta(d, 258)) return;
                std::vector<uint8_t> copia(d, d + bs);
                const uint32_t l_ad = std::min<uint32_t>(le32(copia.data() + 20), bs - 24);
                leer_ads(copia.data() + 24, l_ad, tipo_ad, e.pos.part, v, nivel + 1);
                return;
            }
            v.push_back(e);
        }
    }

    Entrada entrada(LbAddr a) {
        Entrada r;
        const int64_t s = fisico(a);
        const uint8_t* p = s >= 0 ? c.sector(s) : nullptr;
        if (!p) return r;
        std::vector<uint8_t> d(p, p + bs);
        const bool fe = etiqueta(d.data(), 261), efe = etiqueta(d.data(), 266);
        if (!fe && !efe) return r;
        r.tipo = d[27];
        const int tipo_ad = le16(d.data() + 34) & 7;
        r.tam = le64(d.data() + 56);
        r.mtime = fecha_udf(d.data() + (fe ? 84 : 92));
        const uint32_t base = fe ? 176 : 216;
        const uint32_t l_ea = le32(d.data() + (fe ? 168 : 208)), l_ad = le32(d.data() + (fe ? 172 : 212));
        if (base + l_ea + l_ad > bs) return r;
        const uint8_t* ads = d.data() + base + l_ea;
        if (tipo_ad == 3) r.dentro.assign(ads, ads + l_ad);
        else if (tipo_ad <= 1) leer_ads(ads, l_ad, tipo_ad, a.part, r.trozos, 0);
        else return r;
        r.ok = true;
        return r;
    }

    // Contenido de un archivo (para carpetas y la VAT).
    bool datos(const Entrada& e, std::vector<uint8_t>& out_datos) {
        if (!e.dentro.empty() || e.trozos.empty()) {
            out_datos = e.dentro;
            if (out_datos.size() > e.tam) out_datos.resize(static_cast<size_t>(e.tam));
            return true;
        }
        if (e.tam > (64u << 20)) return false;
        out_datos.clear();
        for (auto& t : e.trozos) {
            if (out_datos.size() >= e.tam) break;
            const uint64_t n = std::min<uint64_t>(t.len, e.tam - out_datos.size());
            if (t.tipo != 0) {
                out_datos.insert(out_datos.end(), static_cast<size_t>(n), 0);
                continue;
            }
            for (uint64_t k = 0; k < (n + bs - 1) / bs; ++k) {
                LbAddr b = t.pos;
                b.lbn += static_cast<uint32_t>(k);
                const int64_t s = fisico(b);
                const uint8_t* p = s >= 0 ? c.sector(s) : nullptr;
                if (!p) return false;
                const size_t m = static_cast<size_t>(std::min<uint64_t>(bs, n - k * bs));
                out_datos.insert(out_datos.end(), p, p + m);
            }
        }
        return true;
    }

    static std::string dstring(const uint8_t* p, size_t n) {
        if (n == 0) return {};
        if (p[0] == 8 || p[0] == 254) return latin1(p + 1, n - 1);
        if (p[0] == 16 || p[0] == 255) return utf16be(p + 1, n - 1);
        return {};
    }

    void directorio(LbAddr icb, const std::string& ruta, int nivel) {
        if (cancelado || nivel > 64) return;
        const int64_t clave = (static_cast<int64_t>(icb.part) << 32) | icb.lbn;
        if (!vistas.insert(clave).second) return;
        Entrada e = entrada(icb);
        std::vector<uint8_t> d;
        if (!e.ok || !datos(e, d)) {
            ++out.errors;
            return;
        }
        size_t i = 0;
        while (i + 38 <= d.size()) {
            const uint8_t* f = d.data() + i;
            if (le16(f) != 257) break;
            const int car = f[18], l_fi = f[19];
            const uint32_t l_iu = le16(f + 36);
            const size_t total = (38 + l_iu + l_fi + 3) & ~static_cast<size_t>(3);
            if (i + 38 + l_iu + l_fi > d.size()) break;
            LbAddr a{le32(f + 24), le16(f + 28)};
            const std::string n = dstring(f + 38 + l_iu, l_fi);
            i += total;
            if ((car & 0x08) || (car & 0x04) || n.empty()) continue;  // carpeta de arriba o borrado
            const bool dir = car & 0x02;
            const std::string rel = ruta.empty() ? n : ruta + "/" + n;
            Entrada h = entrada(a);
            ScannedEntry se;
            se.rel_path = rel;
            se.is_dir = dir;
            se.size = (!dir && h.ok) ? static_cast<int64_t>(h.tam) : 0;
            se.mtime = h.ok ? h.mtime : 0;
            se.attr = (dir ? 16 : 0) | ((car & 0x01) ? 2 : 0);
            out.entries.push_back(se);
            if (!h.ok && !dir) ++out.errors;
            if (progress && out.entries.size() % 100 == 0 && !progress(static_cast<int64_t>(out.entries.size()))) {
                cancelado = true;
                return;
            }
            if (dir) directorio(a, rel, nivel + 1);
        }
    }

    // Tabla VAT de un disco grabado por partes (CD-R/DVD-R «como un pendrive»): está en el último bloque grabado.
    bool cargar_vat(Mapa& m) {
        auto it = particiones.find(m.particion);
        const int64_t total = c.sectors();
        if (it == particiones.end() || total <= 0) return false;
        for (int64_t s = total - 1; s >= std::max<int64_t>(it->second, total - 300); --s) {
            const uint8_t* p = c.sector(s);
            if (!p || !(etiqueta(p, 261) || etiqueta(p, 266))) continue;
            const int tipo = p[27];
            if (tipo != 248 && tipo != 0) continue;
            // Se lee como una entrada física de esa partición.
            Mapa guardado = m;
            m.tipo = 1;
            Entrada e = entrada(LbAddr{static_cast<uint32_t>(s - it->second), static_cast<uint16_t>(&m - mapas.data())});
            std::vector<uint8_t> d;
            const bool bien = e.ok && datos(e, d);
            m = guardado;
            if (!bien) continue;
            size_t ini = 0, fin = d.size();
            if (tipo == 248) {  // VAT de UDF 2.00: cabecera con su largo
                if (d.size() < 2) continue;
                ini = le16(d.data());
            } else {  // VAT de UDF 1.50: termina con «*UDF Virtual Alloc Tbl» y el bloque anterior de la VAT
                if (d.size() < 36 || std::memcmp(d.data() + d.size() - 36 + 1, "*UDF Virtual Alloc Tbl", 22) != 0)
                    continue;
                fin = d.size() - 36;
            }
            m.vat.clear();
            for (size_t k = ini; k + 4 <= fin; k += 4) m.vat.push_back(le32(d.data() + k));
            return !m.vat.empty();
        }
        return false;
    }

    bool leer(int64_t session) {
        // Ancla en el sector 256 (o en los últimos).
        const uint8_t* a = nullptr;
        std::vector<int64_t> anclas = {session + 256};
        if (c.sectors() > 0) anclas.insert(anclas.end(), {c.sectors() - 1, c.sectors() - 257, 512});
        std::vector<uint8_t> ancla;
        for (int64_t s : anclas) {
            a = c.sector(s);
            if (a && etiqueta(a, 2)) {
                ancla.assign(a, a + kSector);
                break;
            }
        }
        if (ancla.empty()) return false;
        uint32_t vds_len = le32(ancla.data() + 16), vds = le32(ancla.data() + 20);
        std::vector<uint8_t> lvd;
        std::string etiqueta_pvd;
        for (int vueltas = 0; vueltas < 4; ++vueltas) {
            bool siguiente = false;
            for (uint32_t k = 0; k < std::min<uint32_t>(vds_len / kSector, 256); ++k) {
                const uint8_t* d = c.sector(vds + k);
                if (!d) break;
                const int id = le16(d);
                if (!etiqueta(d, id)) continue;
                if (id == 8) break;
                if (id == 5) {
                    particiones[le16(d + 22)] = le32(d + 188);
                    fin_particion = std::max<int64_t>(fin_particion, int64_t{le32(d + 188)} + le32(d + 192));
                }
                if (id == 6 && lvd.empty()) lvd.assign(d, d + kSector);
                if (id == 1 && etiqueta_pvd.empty()) etiqueta_pvd = dstring(d + 24, std::min<int>(d[24 + 31], 31));
                if (id == 3) {  // la secuencia sigue en otro sitio
                    vds_len = le32(d + 20);
                    vds = le32(d + 24);
                    siguiente = true;
                    break;
                }
            }
            if (!siguiente) break;
        }
        if (lvd.empty() || particiones.empty()) return false;
        bs = le32(lvd.data() + 212);
        if (bs != kSector) return false;  // los discos ópticos siempre usan 2048
        {
            const uint8_t* li = lvd.data() + 84;
            out.label = trim(dstring(li, std::min<int>(li[127], 127)));
            if (out.label.empty()) out.label = trim(etiqueta_pvd);
        }
        const uint32_t n_mapas = le32(lvd.data() + 268);
        const uint32_t l_mapas = le32(lvd.data() + 264);
        uint32_t off = 440;
        for (uint32_t k = 0; k < n_mapas && off + 2 <= 440 + l_mapas && off + 2 <= kSector; ++k) {
            const uint8_t* m = lvd.data() + off;
            const int tipo = m[0], len = m[1];
            if (len == 0 || off + len > kSector) break;
            Mapa mp;
            if (tipo == 1) {
                mp.particion = le16(m + 4);
            } else if (tipo == 2) {
                const std::string ident(reinterpret_cast<const char*>(m + 5), 23);
                mp.particion = le16(m + 38);
                if (ident.rfind("*UDF Metadata Partition", 0) == 0) {
                    mp.tipo = 2;
                    mp.meta_icb = le32(m + 40);
                    mp.meta_espejo = le32(m + 44);
                } else if (ident.rfind("*UDF Virtual Partition", 0) == 0) {
                    mp.tipo = 3;
                }  // «sparable»: se lee como física (solo cambia los paquetes dañados)
            }
            mapas.push_back(mp);
            off += len;
        }
        // Mapas que dependen de su partición física: metadatos y VAT.
        for (size_t k = 0; k < mapas.size(); ++k) {
            Mapa& m = mapas[k];
            if (m.tipo == 2) {
                for (uint32_t donde : {m.meta_icb, m.meta_espejo}) {
                    m.tipo = 1;
                    Entrada e = entrada(LbAddr{donde, static_cast<uint16_t>(k)});
                    m.tipo = 2;
                    if (e.ok && !e.trozos.empty()) {
                        m.meta = e.trozos;
                        break;
                    }
                }
                if (m.meta.empty()) return false;
            } else if (m.tipo == 3 && !cargar_vat(m)) {
                return false;
            }
        }
        // Descriptor del conjunto de archivos (FSD) → carpeta raíz.
        const uint8_t* cont = lvd.data() + 248;
        LbAddr fsd{le32(cont + 4), le16(cont + 8)};
        int64_t s = fisico(fsd);
        const uint8_t* f = s >= 0 ? c.sector(s) : nullptr;
        if (!f || !etiqueta(f, 256)) return false;
        LbAddr raiz{le32(f + 400 + 4), le16(f + 400 + 8)};
        // Número de serie de Windows: suma por columnas de los bytes del FSD, en orden inverso al de ISO 9660
        // (comprobado con el «winserialnum» de udfinfo de udftools).
        {
            uint8_t sm[4] = {0, 0, 0, 0};
            for (uint32_t i = 0; i < kSector; i += 4)
                for (int k = 0; k < 4; ++k) sm[k] = static_cast<uint8_t>(sm[k] + f[i + k]);
            char buf[16];
            std::snprintf(buf, sizeof buf, "%02X%02X%02X%02X", sm[3], sm[2], sm[1], sm[0]);
            out.serial = buf;
        }
        out.filesystem = "UDF";
        out.capacity = fin_particion * kSector;
        directorio(raiz, "", 0);
        if (cancelado) return false;
        out.ok = true;
        return true;
    }
};

bool tiene_udf(Cache& c, int64_t session) {
    for (int64_t s = session + 16; s < session + 16 + 32; ++s) {
        const uint8_t* d = c.sector(s);
        if (!d) return false;
        if (std::memcmp(d + 1, "NSR02", 5) == 0 || std::memcmp(d + 1, "NSR03", 5) == 0) return true;
        if (d[0] == 0 && d[1] == 0 && d[2] == 0) return false;  // fin de la secuencia
    }
    return false;
}

}  // namespace

bool MemorySectorSource::read(int64_t lba, uint32_t count, uint8_t* out) {
    const uint64_t ini = static_cast<uint64_t>(lba) * 2048, n = static_cast<uint64_t>(count) * 2048;
    if (lba < 0 || ini + n > data_.size()) return false;
    std::memcpy(out, data_.data() + ini, static_cast<size_t>(n));
    return true;
}

FileSectorSource::FileSectorSource(const std::string& path) {
    f_ = std::fopen(path.c_str(), "rb");
    if (!f_) return;
    std::fseek(f_, 0, SEEK_END);
    sectors_ = static_cast<int64_t>(std::ftell(f_)) / 2048;
}

FileSectorSource::~FileSectorSource() {
    if (f_) std::fclose(f_);
}

bool FileSectorSource::read(int64_t lba, uint32_t count, uint8_t* out) {
    if (!f_ || lba < 0 || lba + count > sectors_) return false;
    if (std::fseek(f_, static_cast<long>(lba * 2048), SEEK_SET) != 0) return false;
    return std::fread(out, 2048, count, f_) == count;
}

DiscFiles read_disc_files(SectorSource& src, int64_t session, const std::function<bool(int64_t)>& progress) {
    Cache c(src);
    if (tiene_udf(c, session)) {
        DiscFiles u;
        Udf udf{c, u, progress};
        if (udf.leer(session)) {
            ordenar(u.entries);
            // Windows da como capacidad de un disco UDF el final de su partición (el último sector, con el ancla
            // de UDF, queda fuera: un DVD-Vídeo da así un sector menos que el lector y que el puente ISO 9660,
            // comprobado con «Los chicos del coro» el 27/12/2026). Sin partición, el tamaño del puente ISO.
            const uint8_t* d = c.sector(session + 16);
            if (u.capacity <= 0 && d && d[0] == 1 && std::memcmp(d + 1, "CD001", 5) == 0 && le32(d + 80) > 0)
                u.capacity = int64_t{le32(d + 80)} * kSector;
            return u;
        }
        if (udf.cancelado) return u;
    }
    DiscFiles out;
    if (leer_iso(c, session, out, progress)) ordenar(out.entries);
    return out;
}

}  // namespace totalteca
