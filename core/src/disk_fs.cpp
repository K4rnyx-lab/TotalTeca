// TotalTeca 2026 – particiones (MBR/GPT) y sistemas de archivos NTFS y exFAT leídos byte a byte (ver disk_fs.hpp).
#include "totalteca/disk_fs.hpp"

#include <algorithm>
#include <cstring>
#include <list>
#include <map>
#include <memory>
#include <unordered_map>

namespace totalteca {

namespace {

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

// UTF-16 little endian ([n] caracteres) → UTF-8.
std::string utf16le(const uint8_t* p, size_t n) {
    std::string out;
    for (size_t i = 0; i < n; ++i) {
        uint32_t c = le16(p + 2 * i);
        if (c >= 0xD800 && c < 0xDC00 && i + 1 < n) {
            const uint32_t d = le16(p + 2 * i + 2);
            if (d >= 0xDC00 && d < 0xE000) {
                c = 0x10000 + ((c - 0xD800) << 10) + (d - 0xDC00);
                ++i;
            }
        }
        if (c == 0) break;
        utf8(out, c);
    }
    return out;
}

int bits(uint8_t b) {
    int n = 0;
    for (; b; b &= static_cast<uint8_t>(b - 1)) ++n;
    return n;
}

std::string hex8(uint32_t v) {
    char b[9];
    std::snprintf(b, sizeof b, "%08X", v);
    return b;
}

int64_t dias(int64_t y, int64_t m, int64_t d) {
    y -= m <= 2;
    const int64_t era = (y >= 0 ? y : y - 399) / 400;
    const int64_t yoe = y - era * 400;
    const int64_t doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1;
    const int64_t doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    return era * 146097 + doe - 719468;
}

// Lecturas en trozos de 64 KB con caché (un disco USB lento, y NTFS/exFAT leen poco cada vez).
class Cache {
public:
    explicit Cache(ByteSource& s) : s_(s) {}
    bool read(int64_t off, size_t len, uint8_t* out) {
        if (off < 0) return false;
        // Lecturas grandes: directas.
        if (len >= kTrozo * 4) return s_.read(off, len, out);
        while (len > 0) {
            const int64_t t = off / kTrozo;
            const auto* d = trozo(t);
            if (!d) return false;
            const size_t dentro = static_cast<size_t>(off - t * kTrozo);
            const size_t k = std::min(len, d->size() - std::min(d->size(), dentro));
            if (k == 0) return false;
            std::memcpy(out, d->data() + dentro, k);
            out += k;
            off += static_cast<int64_t>(k);
            len -= k;
        }
        return true;
    }

private:
    static constexpr int64_t kTrozo = 65536;
    const std::vector<uint8_t>* trozo(int64_t t) {
        auto it = mapa_.find(t);
        if (it != mapa_.end()) {
            orden_.splice(orden_.begin(), orden_, it->second);
            return &it->second->second;
        }
        const int64_t total = s_.size();
        int64_t largo = kTrozo;
        if (total > 0) largo = std::min<int64_t>(kTrozo, total - t * kTrozo);
        if (largo <= 0) return nullptr;
        std::vector<uint8_t> d(static_cast<size_t>(largo));
        if (!s_.read(t * kTrozo, d.size(), d.data())) return nullptr;
        orden_.emplace_front(t, std::move(d));
        mapa_[t] = orden_.begin();
        if (orden_.size() > 256) {
            mapa_.erase(orden_.back().first);
            orden_.pop_back();
        }
        return &orden_.front().second;
    }
    ByteSource& s_;
    std::list<std::pair<int64_t, std::vector<uint8_t>>> orden_;
    std::unordered_map<int64_t, decltype(orden_)::iterator> mapa_;
};

std::string tipo_de_arranque(const uint8_t* b) {
    if (std::memcmp(b + 3, "NTFS    ", 8) == 0) return "NTFS";
    if (std::memcmp(b + 3, "EXFAT   ", 8) == 0) return "exFAT";
    if (le16(b + 510) == 0xAA55) {
        if (std::memcmp(b + 0x52, "FAT32", 5) == 0) return "FAT32";
        if (std::memcmp(b + 0x36, "FAT", 3) == 0) return "FAT";
    }
    return {};
}

// ---------- NTFS ----------

struct Run {
    int64_t vcn, lcn, clusters;  // lcn < 0 = hueco (archivo disperso)
};

std::vector<Run> runlist(const uint8_t* p, const uint8_t* fin, int64_t vcn) {
    std::vector<Run> runs;
    int64_t lcn = 0;
    while (p < fin && *p) {
        const int nl = *p & 0x0F, no = *p >> 4;
        ++p;
        if (nl == 0 || nl > 8 || no > 8 || p + nl + no > fin) break;
        int64_t largo = 0;
        for (int i = nl - 1; i >= 0; --i) largo = (largo << 8) | p[i];
        p += nl;
        int64_t desp = 0;
        if (no) {
            for (int i = no - 1; i >= 0; --i) desp = (desp << 8) | p[i];
            if (p[no - 1] & 0x80) desp -= static_cast<int64_t>(1) << (8 * no);  // con signo
            p += no;
            lcn += desp;
            runs.push_back({vcn, lcn, largo});
        } else {
            runs.push_back({vcn, -1, largo});
        }
        vcn += largo;
    }
    return runs;
}

struct Nodo {
    uint64_t padre = 0;  // referencia completa (número de registro y secuencia)
    std::string nombre;
    int espacio = -1;    // espacio de nombres del nombre guardado (2 = solo DOS, el peor)
    bool dir = false, usado = false;
    uint16_t secuencia = 0;
    int64_t tam = 0, mtime = 0;
    int32_t attr = 0;
};

struct Ntfs {
    Cache& c;
    int64_t base;
    DiscFiles& out;
    const std::function<bool(int64_t)>& progress;
    uint32_t bps = 512, cluster = 4096, registro = 1024;
    int64_t total_clusters = 0;
    std::vector<Run> mft;
    int64_t mft_bytes = 0;

    bool leer_runs(const std::vector<Run>& runs, int64_t desde, size_t len, uint8_t* dst) {
        // [desde] = byte dentro de los datos del atributo.
        while (len > 0) {
            const int64_t vcn = desde / cluster;
            const Run* r = nullptr;
            for (auto& x : runs)
                if (vcn >= x.vcn && vcn < x.vcn + x.clusters) r = &x;
            if (!r) return false;
            const int64_t dentro = desde - r->vcn * cluster;
            const size_t k = static_cast<size_t>(std::min<int64_t>(static_cast<int64_t>(len), r->clusters * cluster - dentro));
            if (r->lcn < 0) {
                std::memset(dst, 0, k);
            } else if (!c.read(base + r->lcn * cluster + dentro, k, dst)) {
                return false;
            }
            dst += k;
            desde += static_cast<int64_t>(k);
            len -= k;
        }
        return true;
    }

    bool arreglar(uint8_t* r) {
        if (std::memcmp(r, "FILE", 4) != 0) return false;
        const uint16_t off = le16(r + 4), n = le16(r + 6);
        if (n < 1 || off + 2 * n > registro) return false;
        for (uint16_t i = 1; i < n; ++i) {
            const uint32_t pos = i * 512u - 2;
            if (pos + 2 > registro) return false;
            if (le16(r + pos) != le16(r + off)) return false;  // registro a medio escribir
            r[pos] = r[off + 2 * i];
            r[pos + 1] = r[off + 2 * i + 1];
        }
        return true;
    }

    // Recorre los atributos de un registro ya arreglado.
    template <class F>
    void atributos(const uint8_t* r, F&& f) {
        uint32_t p = le16(r + 0x14);
        const uint32_t usado = std::min<uint32_t>(le32(r + 0x18), registro);
        while (p + 16 <= usado) {
            const uint32_t tipo = le32(r + p);
            if (tipo == 0xFFFFFFFF) break;
            const uint32_t largo = le32(r + p + 4);
            if (largo < 16 || p + largo > usado) break;
            f(tipo, r + p, largo);
            p += largo;
        }
    }

    static int64_t de_filetime(uint64_t ft) {
        if (ft == 0) return 0;
        return static_cast<int64_t>(ft / 10000000ULL) - 11644473600LL;
    }

    // Datos completos de un atributo sin nombre del registro [r] (residente o no).
    bool datos(const uint8_t* r, uint32_t tipo, std::vector<uint8_t>& v, int64_t maximo) {
        bool hecho = false;
        atributos(r, [&](uint32_t t, const uint8_t* a, uint32_t largo) {
            if (hecho || t != tipo || a[9] != 0) return;
            if (!a[8]) {
                const uint32_t n = le32(a + 0x10), o = le16(a + 0x14);
                if (o + n > largo) return;
                v.assign(a + o, a + o + n);
                hecho = true;
            } else {
                const int64_t real = static_cast<int64_t>(le64(a + 0x30));
                if (real < 0 || real > maximo) return;
                const auto runs = runlist(a + le16(a + 0x20), a + largo, static_cast<int64_t>(le64(a + 0x10)));
                v.resize(static_cast<size_t>(real));
                hecho = leer_runs(runs, 0, v.size(), v.data());
            }
        });
        return hecho;
    }

    bool registro_n(int64_t n, std::vector<uint8_t>& r) {
        r.resize(registro);
        return leer_runs(mft, n * registro, registro, r.data()) && arreglar(r.data());
    }

    bool abrir() {
        uint8_t b[512];
        if (!c.read(base, 512, b) || tipo_de_arranque(b) != "NTFS") return false;
        bps = le16(b + 0x0B);
        if (bps < 256 || bps > 4096 || (bps & (bps - 1))) return false;
        const uint8_t spc = b[0x0D];
        cluster = bps * (spc <= 0x80 ? spc : (1u << (256 - spc)));
        if (cluster == 0 || cluster > (2u << 20)) return false;
        const int8_t cpr = static_cast<int8_t>(b[0x40]);
        registro = cpr > 0 ? cpr * cluster : (1u << -cpr);
        if (registro < 512 || registro > 65536) return false;
        total_clusters = static_cast<int64_t>(le64(b + 0x28)) * bps / cluster;
        out.capacity = static_cast<int64_t>(le64(b + 0x28)) * bps;
        out.serial = hex8(static_cast<uint32_t>(le64(b + 0x48)));  // Windows enseña los 32 bits de abajo
        out.filesystem = "NTFS";
        const int64_t mft_lcn = static_cast<int64_t>(le64(b + 0x30));
        // Registro 0 ($MFT): dónde está el resto de la tabla.
        std::vector<uint8_t> r0(registro);
        if (!c.read(base + mft_lcn * cluster, registro, r0.data()) || !arreglar(r0.data())) return false;
        atributos(r0.data(), [&](uint32_t t, const uint8_t* a, uint32_t largo) {
            if (t != 0x80 || a[9] != 0 || !a[8]) return;
            auto runs = runlist(a + le16(a + 0x20), a + largo, static_cast<int64_t>(le64(a + 0x10)));
            if (le64(a + 0x10) == 0) mft_bytes = static_cast<int64_t>(le64(a + 0x30));
            mft.insert(mft.end(), runs.begin(), runs.end());
        });
        if (mft.empty() || mft_bytes <= 0) return false;
        // $MFT muy troceada: el resto de sus trozos está en registros de extensión ($ATTRIBUTE_LIST).
        std::vector<uint8_t> lista;
        if (datos(r0.data(), 0x20, lista, 1 << 20)) {
            for (size_t p = 0; p + 26 <= lista.size();) {
                const uint16_t largo = le16(lista.data() + p + 4);
                if (largo < 26) break;
                if (le32(lista.data() + p) == 0x80 && lista[p + 6] == 0 && le64(lista.data() + p + 8) != 0) {
                    const int64_t n = static_cast<int64_t>(le64(lista.data() + p + 0x10) & 0xFFFFFFFFFFFFULL);
                    std::vector<uint8_t> rx;
                    if (n != 0 && registro_n(n, rx)) {
                        atributos(rx.data(), [&](uint32_t t, const uint8_t* a, uint32_t l) {
                            if (t != 0x80 || a[9] != 0 || !a[8]) return;
                            auto runs = runlist(a + le16(a + 0x20), a + l, static_cast<int64_t>(le64(a + 0x10)));
                            mft.insert(mft.end(), runs.begin(), runs.end());
                        });
                    }
                }
                p += largo;
            }
        }
        return true;
    }

    void etiqueta_y_libre() {
        std::vector<uint8_t> r, v;
        if (registro_n(3, r) && datos(r.data(), 0x60, v, 512)) out.label = utf16le(v.data(), v.size() / 2);
        // $Bitmap (registro 6): un bit por cluster ocupado.
        if (registro_n(6, r) && datos(r.data(), 0x80, v, (total_clusters / 8) + 4096)) {
            int64_t ocupados = 0;
            const int64_t bytes = std::min<int64_t>(static_cast<int64_t>(v.size()), total_clusters / 8);
            for (int64_t i = 0; i < bytes; ++i) ocupados += bits(v[static_cast<size_t>(i)]);
            for (int64_t k = bytes * 8; k < total_clusters && bytes < static_cast<int64_t>(v.size()); ++k)
                ocupados += (v[static_cast<size_t>(k / 8)] >> (k % 8)) & 1;
            out.free_space = (total_clusters - ocupados) * cluster;
        }
    }

    bool archivos() {
        const int64_t n = mft_bytes / registro;
        std::vector<Nodo> nodos(static_cast<size_t>(n));
        const int64_t por_vez = std::max<int64_t>(1, (1 << 20) / registro);
        std::vector<uint8_t> buf(static_cast<size_t>(por_vez * registro));
        int64_t leidos = 0;
        for (int64_t i = 0; i < n; i += por_vez) {
            const int64_t k = std::min(por_vez, n - i);
            if (!leer_runs(mft, i * registro, static_cast<size_t>(k * registro), buf.data())) {
                // Un trozo ilegible: se sigue registro a registro.
                for (int64_t j = 0; j < k; ++j)
                    if (!leer_runs(mft, (i + j) * registro, registro, buf.data() + j * registro))
                        std::memset(buf.data() + j * registro, 0, registro), ++out.errors;
            }
            for (int64_t j = 0; j < k; ++j) {
                uint8_t* r = buf.data() + j * registro;
                if (!arreglar(r)) continue;
                const uint16_t flags = le16(r + 0x16);
                if (!(flags & 1)) continue;
                const uint64_t base_ref = le64(r + 0x20) & 0xFFFFFFFFFFFFULL;
                const bool extension = base_ref != 0;
                const int64_t id = extension ? static_cast<int64_t>(base_ref) : i + j;
                if (id < 0 || id >= n) continue;
                Nodo& nd = nodos[static_cast<size_t>(id)];
                if (!extension) {
                    nd.usado = true;
                    nd.dir = (flags & 2) != 0;
                    nd.secuencia = le16(r + 0x10);
                }
                atributos(r, [&](uint32_t t, const uint8_t* a, uint32_t largo) {
                    if (t == 0x10 && !a[8]) {
                        const uint8_t* v = a + le16(a + 0x14);
                        if (le32(a + 0x10) >= 0x24 && le16(a + 0x14) + 0x24u <= largo) {
                            nd.mtime = de_filetime(le64(v + 8));
                            nd.attr = static_cast<int32_t>(le32(v + 0x20) & 0x27);
                        }
                    } else if (t == 0x30 && !a[8]) {
                        const uint8_t* v = a + le16(a + 0x14);
                        if (le16(a + 0x14) + 0x42u > largo) return;
                        const uint8_t nlargo = v[0x40], espacio = v[0x41];
                        if (le16(a + 0x14) + 0x42u + nlargo * 2u > largo) return;
                        const int calidad = espacio == 2 ? 0 : 1;  // mejor el nombre largo que el de DOS
                        if (nd.espacio >= 0 && (nd.espacio == 2 ? 0 : 1) >= calidad) return;
                        nd.padre = le64(v);
                        nd.nombre = utf16le(v + 0x42, nlargo);
                        nd.espacio = espacio;
                        if (!nd.mtime) nd.mtime = de_filetime(le64(v + 0x10));
                    } else if (t == 0x80 && a[9] == 0) {
                        if (!a[8]) nd.tam = le32(a + 0x10);
                        else if (le64(a + 0x10) == 0) nd.tam = static_cast<int64_t>(le64(a + 0x30));
                    }
                });
            }
            leidos += k;
            if (progress && !progress(leidos / 4)) return false;
        }
        // Rutas desde la raíz (registro 5). Los registros 0-15 son internos de NTFS ($MFT, $Extend…).
        std::vector<int32_t> estado(static_cast<size_t>(n), 0);  // 0 sin mirar, 1 dentro de la raíz, -1 fuera
        std::vector<std::string> ruta(static_cast<size_t>(n));
        if (n > 5) estado[5] = 1;
        std::vector<int64_t> pila;
        for (int64_t i = 16; i < n; ++i) {
            if (!nodos[static_cast<size_t>(i)].usado || estado[static_cast<size_t>(i)]) continue;
            pila.clear();
            int64_t x = i;
            int32_t final = -1;
            while (true) {
                if (x < 0 || x >= n) break;
                if (estado[static_cast<size_t>(x)]) {
                    final = estado[static_cast<size_t>(x)];
                    break;
                }
                const Nodo& nd = nodos[static_cast<size_t>(x)];
                if (!nd.usado || nd.espacio < 0 || x < 16 || pila.size() > 4096) break;
                pila.push_back(x);
                const int64_t p = static_cast<int64_t>(nd.padre & 0xFFFFFFFFFFFFULL);
                const uint16_t sec = static_cast<uint16_t>(nd.padre >> 48);
                if (p < 0 || p >= n || !nodos[static_cast<size_t>(p)].dir ||
                    (sec && nodos[static_cast<size_t>(p)].secuencia != sec))
                    break;
                x = p;
            }
            for (auto it = pila.rbegin(); it != pila.rend(); ++it) {
                if (final == 1) {
                    const Nodo& nd = nodos[static_cast<size_t>(*it)];
                    const int64_t p = static_cast<int64_t>(nd.padre & 0xFFFFFFFFFFFFULL);
                    ruta[static_cast<size_t>(*it)] = p == 5 ? nd.nombre : ruta[static_cast<size_t>(p)] + "/" + nd.nombre;
                    estado[static_cast<size_t>(*it)] = 1;
                } else {
                    estado[static_cast<size_t>(*it)] = -1;
                }
            }
        }
        for (int64_t i = 16; i < n; ++i) {
            if (estado[static_cast<size_t>(i)] != 1) continue;
            const Nodo& nd = nodos[static_cast<size_t>(i)];
            ScannedEntry e;
            e.rel_path = ruta[static_cast<size_t>(i)];
            e.is_dir = nd.dir;
            e.size = nd.dir ? 0 : nd.tam;
            e.mtime = nd.mtime;
            e.attr = (nd.dir ? 16 : 0) | (nd.attr & 0x07) | (nd.attr & 0x20);
            out.entries.push_back(std::move(e));
        }
        return true;
    }
};

// ---------- exFAT ----------

struct ExFat {
    Cache& c;
    int64_t base;
    DiscFiles& out;
    const std::function<bool(int64_t)>& progress;
    uint32_t bps = 512, cluster = 4096;
    int64_t fat = 0, heap = 0, clusters = 0;
    uint32_t raiz = 0;
    int64_t leidos = 0;
    bool cancelado = false;

    int64_t pos(uint32_t cl) const { return base + heap + static_cast<int64_t>(cl - 2) * cluster; }

    bool cadena(uint32_t primero, bool contiguo, int64_t largo, std::vector<uint32_t>& v) {
        v.clear();
        if (primero < 2) return largo == 0;
        if (contiguo) {
            const int64_t n = (largo + cluster - 1) / cluster;
            if (primero + n - 2 > clusters) return false;
            for (int64_t i = 0; i < n; ++i) v.push_back(static_cast<uint32_t>(primero + i));
            return true;
        }
        uint32_t cl = primero;
        while (cl >= 2 && cl < clusters + 2) {
            v.push_back(cl);
            if (v.size() > static_cast<size_t>(clusters)) return false;  // vuelta sin fin
            uint8_t b[4];
            if (!c.read(base + fat + static_cast<int64_t>(cl) * 4, 4, b)) return false;
            cl = le32(b);
        }
        return cl >= 0xFFFFFFF8u;
    }

    bool leer_cadena(const std::vector<uint32_t>& v, int64_t largo, std::vector<uint8_t>& d) {
        d.resize(static_cast<size_t>(largo));
        int64_t hecho = 0;
        // Clusters seguidos en una sola lectura.
        for (size_t i = 0; i < v.size() && hecho < largo;) {
            size_t j = i + 1;
            while (j < v.size() && v[j] == v[j - 1] + 1) ++j;
            const int64_t k = std::min<int64_t>(static_cast<int64_t>(j - i) * cluster, largo - hecho);
            if (!c.read(pos(v[i]), static_cast<size_t>(k), d.data() + hecho)) return false;
            hecho += k;
            i = j;
        }
        return hecho == largo;
    }

    static int64_t fecha(uint32_t t, uint8_t ms10, uint8_t utc) {
        const int y = 1980 + static_cast<int>(t >> 25), mo = (t >> 21) & 15, d = (t >> 16) & 31;
        const int h = (t >> 11) & 31, mi = (t >> 5) & 63, s = (t & 31) * 2 + ms10 / 100;
        if (mo < 1 || mo > 12 || d < 1) return 0;
        int64_t r = dias(y, mo, d) * 86400 + h * 3600 + mi * 60 + s;
        if (utc & 0x80) r -= static_cast<int64_t>(static_cast<int8_t>(utc << 1) >> 1) * 15 * 60;  // 7 bits con signo
        return r;
    }

    bool abrir() {
        uint8_t b[512];
        if (!c.read(base, 512, b) || tipo_de_arranque(b) != "exFAT") return false;
        if (b[0x6C] < 9 || b[0x6C] > 12 || b[0x6C] + b[0x6D] > 25) return false;
        bps = 1u << b[0x6C];
        cluster = bps << b[0x6D];
        fat = static_cast<int64_t>(le32(b + 0x50)) * bps;
        heap = static_cast<int64_t>(le32(b + 0x58)) * bps;
        clusters = le32(b + 0x5C);
        raiz = le32(b + 0x60);
        out.capacity = static_cast<int64_t>(le64(b + 0x48)) * bps;
        out.serial = hex8(le32(b + 0x64));
        out.filesystem = "exFAT";
        return true;
    }

    // Lee una carpeta; con [rel] vacío es la raíz (allí están la etiqueta y el mapa de bits).
    bool carpeta(uint32_t primero, bool contiguo, int64_t largo, const std::string& rel, bool con_archivos, int nivel) {
        std::vector<uint32_t> v;
        if (rel.empty()) {
            if (!cadena(primero, false, 0, v)) return false;
            largo = static_cast<int64_t>(v.size()) * cluster;
        } else if (!cadena(primero, contiguo, largo, v)) {
            return false;
        }
        std::vector<uint8_t> d;
        if (!leer_cadena(v, largo, d)) return false;
        struct Hijo {
            std::string nombre;
            bool dir, contiguo;
            uint32_t primero;
            int64_t largo, mtime;
            int32_t attr;
        };
        std::vector<Hijo> hijos;
        for (size_t p = 0; p + 32 <= d.size(); p += 32) {
            const uint8_t* e = d.data() + p;
            const uint8_t tipo = e[0];
            if (tipo == 0) break;
            if (rel.empty() && tipo == 0x83) {
                out.label = utf16le(e + 2, std::min<uint8_t>(e[1], 11));
            } else if (rel.empty() && tipo == 0x81 && !(e[1] & 1)) {
                std::vector<uint32_t> bv;
                std::vector<uint8_t> mapa;
                const int64_t bl = static_cast<int64_t>(le64(e + 24));
                // Algunos formateadores no apuntan el mapa de bits en la FAT: entonces va seguido.
                const bool en_fat = cadena(le32(e + 20), false, bl, bv) &&
                                    static_cast<int64_t>(bv.size()) * cluster >= bl;
                if (bl > 0 && bl <= clusters / 8 + 1 && (en_fat || cadena(le32(e + 20), true, bl, bv)) &&
                    leer_cadena(bv, bl, mapa)) {
                    int64_t ocupados = 0;
                    for (int64_t k = 0; k < clusters; ++k) ocupados += (mapa[static_cast<size_t>(k / 8)] >> (k % 8)) & 1;
                    out.free_space = (clusters - ocupados) * cluster;
                }
            } else if (tipo == 0x85 && con_archivos) {
                const int sec = e[1];
                if (sec < 2 || p + 32 * (sec + 1) > d.size()) continue;
                const uint8_t* s = e + 32;
                if (s[0] != 0xC0) continue;
                Hijo h;
                h.attr = le16(e + 4);
                h.dir = (h.attr & 0x10) != 0;
                h.mtime = fecha(le32(e + 12), e[21], e[23]);
                h.contiguo = (s[1] & 2) != 0;
                h.primero = le32(s + 20);
                h.largo = static_cast<int64_t>(le64(s + 24));
                const int nlargo = s[3];
                std::vector<uint8_t> nom;
                for (int k = 2; k <= sec && static_cast<int>(nom.size()) < nlargo * 2; ++k) {
                    const uint8_t* f = e + 32 * k;
                    if (f[0] != 0xC1) break;
                    nom.insert(nom.end(), f + 2, f + 32);
                }
                nom.resize(std::min(nom.size(), static_cast<size_t>(nlargo * 2)));
                h.nombre = utf16le(nom.data(), nom.size() / 2);
                if (!h.nombre.empty()) hijos.push_back(std::move(h));
                p += 32 * static_cast<size_t>(sec);
            }
        }
        for (auto& h : hijos) {
            ScannedEntry se;
            se.rel_path = rel.empty() ? h.nombre : rel + "/" + h.nombre;
            se.is_dir = h.dir;
            se.size = h.dir ? 0 : h.largo;
            se.mtime = h.mtime;
            se.attr = (h.attr & 0x27) | (h.dir ? 16 : 0);
            out.entries.push_back(se);
            if (progress && (++leidos % 100 == 0) && !progress(leidos)) {
                cancelado = true;
                return false;
            }
            if (h.dir && nivel < 64 && !carpeta(h.primero, h.contiguo, h.largo, se.rel_path, true, nivel + 1)) {
                if (cancelado) return false;
                ++out.errors;
            }
        }
        return true;
    }
};

void ordenar(std::vector<ScannedEntry>& v) {
    std::stable_sort(v.begin(), v.end(), [](const ScannedEntry& a, const ScannedEntry& b) {
        return std::count(a.rel_path.begin(), a.rel_path.end(), '/') <
               std::count(b.rel_path.begin(), b.rel_path.end(), '/');
    });
}

}  // namespace

FileByteSource::FileByteSource(const std::string& path) {
    f_ = std::fopen(path.c_str(), "rb");
    if (f_ && std::fseek(f_, 0, SEEK_END) == 0) size_ = static_cast<int64_t>(std::ftell(f_));
}
FileByteSource::~FileByteSource() {
    if (f_) std::fclose(f_);
}
bool FileByteSource::read(int64_t offset, size_t len, uint8_t* out) {
    if (!f_ || offset < 0 || offset + static_cast<int64_t>(len) > size_) return false;
    return std::fseek(f_, static_cast<long>(offset), SEEK_SET) == 0 && std::fread(out, 1, len, f_) == len;
}

std::vector<DiskPartition> disk_partitions(ByteSource& src) {
    std::vector<DiskPartition> v;
    const uint32_t bs = std::max<uint32_t>(512, src.block_size());
    const int64_t total = src.size();
    std::vector<uint8_t> b(bs);
    if (!src.read(0, bs, b.data())) return v;
    auto anadir = [&](int64_t off, int64_t largo) {
        if (off <= 0 && !v.empty()) return;
        if (largo <= 0 || (total > 0 && off >= total)) return;
        DiskPartition p;
        p.number = static_cast<int>(v.size()) + 1;
        p.offset = off;
        p.length = total > 0 ? std::min(largo, total - off) : largo;
        uint8_t a[512];
        if (src.read(off, 512, a)) p.filesystem = tipo_de_arranque(a);
        v.push_back(p);
    };
    const std::string propio = tipo_de_arranque(b.data());
    if (propio == "NTFS" || propio == "exFAT") {  // sin tabla de particiones
        anadir(0, total);
        return v;
    }
    if (le16(b.data() + 510) != 0xAA55) return v;
    bool gpt = false;
    for (int i = 0; i < 4; ++i)
        if (b[446 + 16 * i + 4] == 0xEE) gpt = true;
    if (gpt) {
        std::vector<uint8_t> h(bs);
        if (!src.read(bs, bs, h.data()) || std::memcmp(h.data(), "EFI PART", 8) != 0) return v;
        const int64_t lba = static_cast<int64_t>(le64(h.data() + 72));
        const uint32_t n = std::min<uint32_t>(le32(h.data() + 80), 256), tam = le32(h.data() + 84);
        if (tam < 128 || tam > 4096) return v;
        std::vector<uint8_t> t(static_cast<size_t>(n) * tam);
        if (!src.read(lba * bs, t.size(), t.data())) return v;
        for (uint32_t i = 0; i < n; ++i) {
            const uint8_t* e = t.data() + static_cast<size_t>(i) * tam;
            bool vacia = true;
            for (int k = 0; k < 16; ++k) vacia = vacia && e[k] == 0;
            if (vacia) continue;
            const int64_t primero = static_cast<int64_t>(le64(e + 32)), ultimo = static_cast<int64_t>(le64(e + 40));
            if (ultimo >= primero) anadir(primero * bs, (ultimo - primero + 1) * bs);
        }
        return v;
    }
    for (int i = 0; i < 4; ++i) {
        const uint8_t* e = b.data() + 446 + 16 * i;
        const uint8_t tipo = e[4];
        const int64_t inicio = le32(e + 8), n = le32(e + 12);
        if (tipo == 0 || n == 0) continue;
        if (tipo == 0x05 || tipo == 0x0F || tipo == 0x85) {  // extendida: cadena de EBR
            int64_t ebr = inicio;
            for (int vueltas = 0; vueltas < 128 && ebr > 0; ++vueltas) {
                std::vector<uint8_t> x(bs);
                if (!src.read(ebr * bs, bs, x.data()) || le16(x.data() + 510) != 0xAA55) break;
                const uint8_t* l = x.data() + 446;
                if (l[4] && le32(l + 12)) anadir((ebr + le32(l + 8)) * bs, static_cast<int64_t>(le32(l + 12)) * bs);
                const uint8_t* sig = x.data() + 462;
                ebr = (sig[4] && le32(sig + 8)) ? inicio + le32(sig + 8) : 0;
            }
            continue;
        }
        anadir(inicio * bs, n * bs);
    }
    return v;
}

DiscFiles read_volume(ByteSource& src, int64_t offset, bool with_files, const std::function<bool(int64_t)>& progress) {
    DiscFiles out;
    Cache c(src);
    Ntfs nt{c, offset, out, progress};
    if (nt.abrir()) {
        nt.etiqueta_y_libre();
        out.ok = !with_files || nt.archivos();
        if (out.ok) ordenar(out.entries);
        return out;
    }
    out = DiscFiles{};
    ExFat ex{c, offset, out, progress};
    if (ex.abrir()) {
        out.ok = ex.carpeta(ex.raiz, false, 0, "", with_files, 0);
        if (out.ok) ordenar(out.entries);
    }
    return out;
}

}  // namespace totalteca
