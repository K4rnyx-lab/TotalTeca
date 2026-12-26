// TotalTeca 2026 – lectores de CD/DVD/Blu-ray por USB (ver usb_drive.hpp).
//
// Bulk-Only Transport: «Universal Serial Bus Mass Storage Class Bulk-Only Transport», rev. 1.0.
// Órdenes: SPC (INQUIRY, TEST UNIT READY, REQUEST SENSE) y MMC (READ TOC, GET CONFIGURATION, READ DISC INFORMATION,
// READ CAPACITY, READ(10), PREVENT ALLOW MEDIUM REMOVAL, START STOP UNIT).
#include "totalteca/usb_drive.hpp"

#include <algorithm>
#include <cstring>
#include <chrono>
#include <map>
#include <thread>
#include <mutex>

#include "totalteca/disc_fs.hpp"
#include "totalteca/disk_fs.hpp"
#include "totalteca/idioma.hpp"
#include "totalteca/scanner.hpp"

#if defined(__linux__)
#include <errno.h>
#include <linux/usbdevice_fs.h>
#include <sys/ioctl.h>
#endif

namespace totalteca {

namespace {

void be32(uint8_t* p, uint32_t v) {
    p[0] = static_cast<uint8_t>(v >> 24);
    p[1] = static_cast<uint8_t>(v >> 16);
    p[2] = static_cast<uint8_t>(v >> 8);
    p[3] = static_cast<uint8_t>(v);
}
uint32_t rd32(const uint8_t* p) {
    return (static_cast<uint32_t>(p[0]) << 24) | (static_cast<uint32_t>(p[1]) << 16) |
           (static_cast<uint32_t>(p[2]) << 8) | p[3];
}

class BulkOnly : public ScsiTransport {
public:
    BulkOnly(UsbBulk b, uint8_t lun) : b_(std::move(b)), lun_(lun) {}

    int command(const uint8_t* cdb, int cdb_len, uint8_t* data, uint32_t len, bool in, int timeout_ms,
                uint8_t sense[3]) override {
        const int r = una(cdb, cdb_len, data, len, in, timeout_ms);
        if (r != 1) return r;
        // Ha fallado: el motivo con REQUEST SENSE.
        uint8_t rs[6] = {0x03, 0, 0, 0, 18, 0}, s[18] = {};
        if (sense) sense[0] = sense[1] = sense[2] = 0;
        if (una(rs, 6, s, sizeof s, true, 5000) == 0 && sense) {
            sense[0] = s[2] & 0x0F;
            sense[1] = s[12];
            sense[2] = s[13];
        }
        return 1;
    }

private:
    int una(const uint8_t* cdb, int cdb_len, uint8_t* data, uint32_t len, bool in, int timeout_ms) {
        uint8_t cbw[31] = {};
        const uint32_t tag = ++tag_;
        cbw[0] = 'U', cbw[1] = 'S', cbw[2] = 'B', cbw[3] = 'C';
        std::memcpy(cbw + 4, &tag, 4);  // los dos extremos son little endian
        cbw[8] = static_cast<uint8_t>(len), cbw[9] = static_cast<uint8_t>(len >> 8);
        cbw[10] = static_cast<uint8_t>(len >> 16), cbw[11] = static_cast<uint8_t>(len >> 24);
        cbw[12] = in ? 0x80 : 0x00;
        cbw[13] = lun_;
        cbw[14] = static_cast<uint8_t>(cdb_len);
        std::memcpy(cbw + 15, cdb, static_cast<size_t>(std::min(cdb_len, 16)));
        bool stall = false;
        if (b_.out(cbw, 31, 5000, &stall) != 31) {
            b_.reset();
            return -1;
        }
        // Datos, por trozos.
        uint32_t hecho = 0;
        while (hecho < len) {
            const uint32_t pide = std::min(b_.max_chunk, len - hecho);
            stall = false;
            const int n = in ? b_.in(data + hecho, pide, timeout_ms, &stall) : b_.out(data + hecho, pide, timeout_ms, &stall);
            if (n < 0) {
                if (!stall) {
                    b_.reset();
                    return -1;
                }
                b_.clear_halt(in);
                break;
            }
            hecho += static_cast<uint32_t>(n);
            if (static_cast<uint32_t>(n) < pide) break;  // paquete corto: no hay más
        }
        // Estado (CSW).
        uint8_t csw[13] = {};
        int n = -1;
        for (int intento = 0; intento < 2; ++intento) {
            stall = false;
            n = b_.in(csw, 13, timeout_ms, &stall);
            if (n >= 0 || !stall) break;
            b_.clear_halt(true);
        }
        uint32_t tag_csw = 0;
        std::memcpy(&tag_csw, csw + 4, 4);
        if (n != 13 || std::memcmp(csw, "USBS", 4) != 0 || tag_csw != tag || csw[12] == 2) {
            b_.reset();
            return -1;
        }
        return csw[12] == 0 ? 0 : 1;
    }

    UsbBulk b_;
    uint8_t lun_;
    uint32_t tag_ = 0;
};

// Sectores de 2048 bytes con READ(10).
class ScsiSectores : public SectorSource {
public:
    ScsiSectores(ScsiTransport& t, int64_t n) : t_(t), n_(n) {}
    bool read(int64_t lba, uint32_t count, uint8_t* out) override {
        while (count > 0) {
            const uint32_t k = std::min<uint32_t>(count, 32);
            uint8_t cdb[10] = {0x28, 0};
            be32(cdb + 2, static_cast<uint32_t>(lba));
            cdb[7] = static_cast<uint8_t>(k >> 8);
            cdb[8] = static_cast<uint8_t>(k);
            uint8_t sense[3];
            int r = -1;
            for (int intento = 0; intento < 3 && r != 0; ++intento) {
                r = t_.command(cdb, 10, out, k * 2048, true, 20000, sense);
                if (r == -1 || (r == 1 && sense[0] == 3)) break;  // USB caído o sector ilegible: no se insiste
            }
            if (r != 0) return false;
            out += k * 2048;
            lba += k;
            count -= k;
        }
        return true;
    }
    int64_t sectors() override { return n_; }

private:
    ScsiTransport& t_;
    int64_t n_;
};

// Bytes de un disco (bloques de 512 o 4096) con READ(10), o READ(16) más allá de 2 TB.
class ScsiBytes : public ByteSource {
public:
    ScsiBytes(ScsiTransport& t, int64_t bloques, uint32_t tam) : t_(t), n_(bloques), bs_(tam) {}
    bool read(int64_t off, size_t len, uint8_t* out) override {
        if (off < 0 || len == 0) return len == 0;
        const int64_t primero = off / bs_, ultimo = (off + static_cast<int64_t>(len) - 1) / bs_;
        if (ultimo >= n_) return false;
        // Alineado y en trozos de 64 KB como mucho.
        const uint32_t por_vez = std::max<uint32_t>(1, 65536 / bs_);
        std::vector<uint8_t> buf;
        for (int64_t b = primero; b <= ultimo;) {
            const uint32_t k = static_cast<uint32_t>(std::min<int64_t>(por_vez, ultimo - b + 1));
            buf.resize(static_cast<size_t>(k) * bs_);
            if (!leer(b, k, buf.data())) return false;
            const int64_t ini = b * bs_;
            const int64_t desde = std::max(off, ini), hasta = std::min(off + static_cast<int64_t>(len), ini + k * static_cast<int64_t>(bs_));
            std::memcpy(out + (desde - off), buf.data() + (desde - ini), static_cast<size_t>(hasta - desde));
            b += k;
        }
        return true;
    }
    int64_t size() override { return n_ * bs_; }
    uint32_t block_size() override { return bs_; }

private:
    bool leer(int64_t lba, uint32_t k, uint8_t* out) {
        uint8_t cdb[16] = {};
        int largo = 10;
        if (lba + k > 0xFFFFFFFFLL) {
            largo = 16;
            cdb[0] = 0x88;
            for (int i = 0; i < 8; ++i) cdb[2 + i] = static_cast<uint8_t>(lba >> (56 - 8 * i));
            be32(cdb + 10, k);
        } else {
            cdb[0] = 0x28;
            be32(cdb + 2, static_cast<uint32_t>(lba));
            cdb[7] = static_cast<uint8_t>(k >> 8);
            cdb[8] = static_cast<uint8_t>(k);
        }
        uint8_t sense[3];
        int r = -1;
        for (int intento = 0; intento < 3 && r != 0; ++intento) {
            r = t_.command(cdb, largo, out, k * bs_, true, 20000, sense);
            if (r == -1 || (r == 1 && sense[0] == 3)) break;
        }
        return r == 0;
    }
    ScsiTransport& t_;
    int64_t n_;
    uint32_t bs_;
};

struct Disco {
    std::string root, vendor, product;
    std::unique_ptr<ScsiTransport> t;
    std::unique_ptr<ScsiBytes> bytes;
    std::mutex m;
    std::vector<std::string> volumenes;
};

struct Lector {
    std::string root, vendor, product;
    std::unique_ptr<ScsiTransport> t;
    std::mutex m;
    bool leido = false;
    OpticalDrive estado;
};

std::mutex g_mutex;
std::map<std::string, std::shared_ptr<Lector>> g_lectores;
std::map<std::string, std::shared_ptr<Disco>> g_discos;

// Espera a que el disco esté listo (los pendrives y discos giratorios tardan un poco al conectarlos).
bool listo(ScsiTransport& t) {
    for (int i = 0; i < 6; ++i) {
        uint8_t cdb[6] = {0x00, 0, 0, 0, 0, 0}, sense[3] = {};
        const int r = t.command(cdb, 6, nullptr, 0, false, 5000, sense);
        if (r == 0) return true;
        if (r == -1 || (r == 1 && sense[0] != 2 && sense[0] != 6)) return r == 1;  // otro aviso: se intenta leer igual
    }
    return true;
}

// Bloques y tamaño del bloque (READ CAPACITY 10, o 16 si el disco pasa de 2 TB).
bool capacidad_disco(ScsiTransport& t, int64_t& bloques, uint32_t& tam) {
    uint8_t cdb[10] = {0x25, 0}, buf[8] = {}, sense[3];
    if (t.command(cdb, 10, buf, sizeof buf, true, 10000, sense) != 0) return false;
    bloques = static_cast<int64_t>(rd32(buf)) + 1;
    tam = rd32(buf + 4);
    if (rd32(buf) == 0xFFFFFFFF) {
        uint8_t c16[16] = {0x9E, 0x10}, b16[32] = {};
        c16[13] = 32;
        if (t.command(c16, 16, b16, sizeof b16, true, 10000, sense) != 0) return false;
        bloques = static_cast<int64_t>((static_cast<uint64_t>(rd32(b16)) << 32) | rd32(b16 + 4)) + 1;
        tam = rd32(b16 + 8);
    }
    return bloques > 0 && (tam == 512 || tam == 1024 || tam == 2048 || tam == 4096);
}

std::string limpio(const uint8_t* p, size_t n) {
    std::string s(reinterpret_cast<const char*>(p), n);
    for (auto& c : s)
        if (static_cast<unsigned char>(c) < 32 || static_cast<unsigned char>(c) > 126) c = ' ';
    while (!s.empty() && s.back() == ' ') s.pop_back();
    while (!s.empty() && s.front() == ' ') s.erase(s.begin());
    return s;
}

void sin_disco(Lector& l) {
    l.leido = false;
    l.estado = OpticalDrive{};
    l.estado.root = l.root;
    remove_virtual_disc(l.root);
    set_virtual_toc(l.root, {});
}

std::vector<TocEntry> leer_toc(ScsiTransport& t) {
    std::vector<TocEntry> toc;
    uint8_t cdb[10] = {0x43, 0, 0, 0, 0, 0, 1, 0x03, 0x24, 0};  // formato 0 desde la pista 1, en LBA
    uint8_t buf[804] = {}, sense[3];
    if (t.command(cdb, 10, buf, sizeof buf, true, 20000, sense) != 0) return toc;
    const int largo = (buf[0] << 8) | buf[1];
    for (int i = 4; i + 8 <= std::min<int>(largo + 2, sizeof buf); i += 8) {
        TocEntry e;
        e.data = (buf[i + 1] & 0x04) != 0;
        e.track = buf[i + 2];
        e.lba = static_cast<int32_t>(rd32(buf + i + 4));
        toc.push_back(e);
    }
    return toc;
}

// Primer sector de la última sesión (READ TOC formato 1).
int64_t ultima_sesion(ScsiTransport& t) {
    uint8_t cdb[10] = {0x43, 0, 1, 0, 0, 0, 0, 0, 12, 0}, buf[12] = {}, sense[3];
    if (t.command(cdb, 10, buf, sizeof buf, true, 20000, sense) != 0) return 0;
    return static_cast<int32_t>(rd32(buf + 8));
}

int perfil(ScsiTransport& t) {
    uint8_t cdb[10] = {0x46, 0x02, 0, 0, 0, 0, 0, 0, 8, 0}, buf[8] = {}, sense[3];
    if (t.command(cdb, 10, buf, sizeof buf, true, 10000, sense) != 0) return 0;
    return (buf[6] << 8) | buf[7];
}

// Estado del disco (READ DISC INFORMATION): 0 en blanco, 1 abierto, 2 cerrado, 3 otro; -1 si no se sabe.
int estado_disco(ScsiTransport& t) {
    uint8_t cdb[10] = {0x51, 0, 0, 0, 0, 0, 0, 0, 34, 0}, buf[34] = {}, sense[3];
    if (t.command(cdb, 10, buf, sizeof buf, true, 10000, sense) != 0) return -1;
    return buf[2] & 3;
}

int64_t capacidad(ScsiTransport& t) {
    uint8_t cdb[10] = {0x25, 0}, buf[8] = {}, sense[3];
    if (t.command(cdb, 10, buf, sizeof buf, true, 10000, sense) != 0) return 0;
    return static_cast<int64_t>(rd32(buf)) + 1;
}

void leer_disco(Lector& l) {
    ScsiTransport& t = *l.t;
    OpticalDrive d;
    d.root = l.root;
    d.media = true;
    d.profile = perfil(t);
    const int estado = estado_disco(t);
    if (estado == 0) {
        d.blank = true;
        l.estado = d;
        l.leido = true;
        remove_virtual_disc(l.root);
        set_virtual_toc(l.root, {});
        return;
    }
    const std::vector<TocEntry> toc = leer_toc(t);
    for (auto& e : toc)
        if (e.track != 0xAA && e.data) d.data_tracks = true;
    for (auto& a : audio_tracks_from_toc(toc)) {
        ++d.audio_tracks;
        d.audio_ms += a.duration_ms();
    }
    const bool dvd_o_bd = d.profile >= 0x10;
    VolumeInfo v;
    v.external = true;
    DiscFiles f;
    const int64_t sectores = capacidad(t);
    if (d.data_tracks || dvd_o_bd || toc.empty()) {
        ScsiSectores s(t, sectores);
        f = read_disc_files(s, dvd_o_bd ? 0 : ultima_sesion(t));
    }
    if (d.audio_tracks > 0) {
        v.media_type = d.data_tracks ? 6 : 5;
        v.label = f.ok && !f.label.empty() ? f.label : "Audio CD";
        v.filesystem = f.ok ? f.filesystem : "CDFS";
        v.serial = d.data_tracks && f.ok ? f.serial : windows_audio_serial(toc);
        for (auto& a : audio_tracks_from_toc(toc)) v.capacity += a.bytes();
    } else {
        v.media_type = dvd_o_bd || sectores * 2048 > 900000000LL ? 2 : 1;
        v.label = f.label;
        v.filesystem = f.filesystem;
        v.serial = f.serial;
        // El tamaño del volumen que dice su sistema de archivos (como Windows); el lector cuenta a veces un sector más.
        v.capacity = f.ok && f.capacity > 0 && f.capacity <= sectores * 2048 ? f.capacity : sectores * 2048;
    }
    d.label = v.label;
    d.readable = f.ok || d.audio_tracks > 0;
    if (!f.ok && d.audio_tracks == 0 && estado != 1 && estado != 2) d.blank = toc.empty();
    set_virtual_toc(l.root, toc);
    // Primer sector de la pista de datos: las consolas (Saturn, Mega-CD, Dreamcast, 3DO, GameCube, Wii) lo marcan.
    std::string arranque;
    if (d.data_tracks || dvd_o_bd) {
        int64_t primero = 0;
        for (auto& e : toc)
            if (e.track != 0xAA && e.data) {
                primero = e.lba;
                break;
            }
        std::vector<uint8_t> sec(2048);
        uint8_t cdb[10] = {0x28, 0};
        cdb[2] = static_cast<uint8_t>(primero >> 24), cdb[3] = static_cast<uint8_t>(primero >> 16);
        cdb[4] = static_cast<uint8_t>(primero >> 8), cdb[5] = static_cast<uint8_t>(primero), cdb[8] = 1;
        uint8_t sense[3];
        if (t.command(cdb, 10, sec.data(), 2048, true, 20000, sense) == 0)
            arranque.assign(reinterpret_cast<const char*>(sec.data()), sec.size());
    }
    if (f.ok || d.audio_tracks > 0) set_virtual_disc(l.root, v, f.entries, arranque);
    else remove_virtual_disc(l.root);
    l.estado = d;
    l.leido = true;
}

// Mira el lector y, si hay un disco nuevo, lo lee. Si el disco aún está arrancando (NOT READY, 04/01 «se está
// poniendo listo»), espera un poco y, si sigue igual, lo deja como «preparando» para leerlo en la próxima vuelta.
void mirar(Lector& l) {
    uint8_t tur[6] = {0}, sense[3] = {};
    int arrancando = 0;
    for (int intento = 0; intento < 8; ++intento) {
        const int r = l.t->command(tur, 6, nullptr, 0, false, 10000, sense);
        if (r == 0) {
            if (!l.leido) leer_disco(l);
            return;
        }
        if (r == -1) {  // el USB no responde
            sin_disco(l);
            return;
        }
        if (sense[0] == 6) {  // aviso de la unidad: disco cambiado o lector reiniciado
            l.leido = false;
            continue;
        }
        if (sense[0] == 2 && sense[1] == 0x04 && ++arrancando < 4) {  // girando: se vuelve a mirar en 1 s
            std::this_thread::sleep_for(std::chrono::seconds(1));
            continue;
        }
        break;
    }
    sin_disco(l);
    if (sense[0] == 2 && sense[1] == 0x04) {  // sigue arrancando: hay disco, aún sin leer
        l.estado.media = true;
        l.estado.preparing = true;
    }
}

class ImagenScsi : public ScsiTransport {
public:
    ImagenScsi(const std::string& ruta, std::vector<TocEntry> audio, bool disco = false)
        : audio_(std::move(audio)), disco_(disco) {
        if (disco) bytes_ = std::make_unique<FileByteSource>(ruta);
        else if (!ruta.empty()) img_ = std::make_unique<FileSectorSource>(ruta);
    }
    int command(const uint8_t* cdb, int, uint8_t* data, uint32_t len, bool, int, uint8_t sense[3]) override {
        auto falla = [&](int k, int asc) {
            if (sense) sense[0] = static_cast<uint8_t>(k), sense[1] = static_cast<uint8_t>(asc), sense[2] = 0;
            return 1;
        };
        if (data && len) std::memset(data, 0, len);
        if (disco_) {
            const int64_t bloques = bytes_ && bytes_->ok() ? bytes_->size() / 512 : 0;
            switch (cdb[0]) {
                case 0x12:
                    data[0] = 0, data[1] = 0x80;  // disco, extraíble
                    std::memcpy(data + 8, "TOTALTEC", 8);
                    std::memcpy(data + 16, "PENDRIVE PRUEBA ", 16);
                    return 0;
                case 0x00: return 0;
                case 0x25: be32(data, static_cast<uint32_t>(bloques - 1)); be32(data + 4, 512); return 0;
                case 0x28: {
                    const int64_t lba = rd32(cdb + 2);
                    const uint32_t k = (cdb[7] << 8) | cdb[8];
                    ++lecturas_;
                    return bytes_->read(lba * 512, k * 512u, data) ? 0 : falla(3, 0x11);
                }
                default: return falla(5, 0x20);
            }
        }
        const int64_t n = img_ ? img_->sectors() : 0;
        switch (cdb[0]) {
            case 0x12:
                data[0] = 5;
                std::memcpy(data + 8, "TOTALTEC", 8);
                std::memcpy(data + 16, "IMAGEN DE PRUEBA", 16);
                return 0;
            case 0x00: return fuera_ ? falla(2, 0x3A) : 0;
            case 0x1E: return 0;
            case 0x1B: fuera_ = true; return 0;
            case 0x46: data[7] = static_cast<uint8_t>(audio_.empty() && n * 2048 > 900000000LL ? 0x10 : 0x08); return 0;
            case 0x51: data[2] = 2; return 0;
            case 0x25: be32(data, static_cast<uint32_t>(std::max<int64_t>(n, 1) - 1)); be32(data + 4, 2048); return 0;
            case 0x43: {
                if ((cdb[2] & 0x0F) == 1) {
                    data[1] = 10, data[2] = data[3] = 1;
                    return 0;
                }
                std::vector<TocEntry> toc = audio_;
                if (toc.empty()) toc = {{1, true, 0}, {0xAA, true, n}};
                const uint32_t largo = static_cast<uint32_t>(2 + toc.size() * 8);
                data[0] = static_cast<uint8_t>(largo >> 8), data[1] = static_cast<uint8_t>(largo);
                data[2] = 1, data[3] = static_cast<uint8_t>(toc.size() - 1);
                for (size_t i = 0; i < toc.size() && 4 + (i + 1) * 8 <= len; ++i) {
                    uint8_t* d = data + 4 + i * 8;
                    d[1] = static_cast<uint8_t>(0x10 | (toc[i].data ? 4 : 0));
                    d[2] = static_cast<uint8_t>(toc[i].track);
                    be32(d + 4, static_cast<uint32_t>(toc[i].lba));
                }
                return 0;
            }
            case 0x28: {
                if (!img_) return falla(5, 0x21);
                const int64_t lba = rd32(cdb + 2);
                const uint32_t k = (cdb[7] << 8) | cdb[8];
                return img_->read(lba, k, data) ? 0 : falla(3, 0x11);
            }
            default: return falla(5, 0x20);
        }
    }

private:
    std::unique_ptr<FileSectorSource> img_;
    std::unique_ptr<FileByteSource> bytes_;
    std::vector<TocEntry> audio_;
    bool fuera_ = false;
    bool disco_ = false;
    int lecturas_ = 0;
};

}  // namespace

std::unique_ptr<ScsiTransport> image_scsi_transport(const std::string& iso_path, const std::vector<TocEntry>& audio_toc) {
    return std::make_unique<ImagenScsi>(iso_path, audio_toc);
}

std::unique_ptr<ScsiTransport> image_disk_transport(const std::string& image_path) {
    return std::make_unique<ImagenScsi>(image_path, std::vector<TocEntry>{}, true);
}

std::unique_ptr<ScsiTransport> bulk_only_transport(UsbBulk bulk, uint8_t lun) {
    return std::make_unique<BulkOnly>(std::move(bulk), lun);
}

#if defined(__linux__)
UsbBulk usbdevfs_bulk(int fd, int ep_in, int ep_out, int interface_number) {
    UsbBulk b;
    auto bulk = [fd](unsigned ep, uint8_t* buf, uint32_t len, int timeout_ms, bool* stall) {
        usbdevfs_bulktransfer x{};
        x.ep = ep;
        x.len = len;
        x.timeout = static_cast<unsigned>(timeout_ms);
        x.data = buf;
        const int n = ioctl(fd, USBDEVFS_BULK, &x);
        if (n < 0 && stall) *stall = errno == EPIPE;
        return n;
    };
    b.in = [=](uint8_t* buf, uint32_t len, int t, bool* s) { return bulk(static_cast<unsigned>(ep_in), buf, len, t, s); };
    b.out = [=](uint8_t* buf, uint32_t len, int t, bool* s) {
        return bulk(static_cast<unsigned>(ep_out), buf, len, t, s);
    };
    b.clear_halt = [=](bool in) {
        unsigned ep = static_cast<unsigned>(in ? ep_in : ep_out);
        ioctl(fd, USBDEVFS_CLEAR_HALT, &ep);
    };
    b.reset = [=]() {
        usbdevfs_ctrltransfer c{};
        c.bRequestType = 0x21;
        c.bRequest = 0xFF;
        c.wIndex = static_cast<uint16_t>(interface_number);
        c.timeout = 5000;
        ioctl(fd, USBDEVFS_CONTROL, &c);
        unsigned a = static_cast<unsigned>(ep_in), z = static_cast<unsigned>(ep_out);
        ioctl(fd, USBDEVFS_CLEAR_HALT, &a);
        ioctl(fd, USBDEVFS_CLEAR_HALT, &z);
    };
    return b;
}
#endif

UsbDriveInfo attach_usb_drive(const std::string& root, std::unique_ptr<ScsiTransport> t) {
    UsbDriveInfo info;
    info.root = root;
    if (!t) return info;
    uint8_t cdb[6] = {0x12, 0, 0, 0, 36, 0}, buf[36] = {}, sense[3];
    int r = -1;
    for (int intento = 0; intento < 2 && r != 0; ++intento) r = t->command(cdb, 6, buf, sizeof buf, true, 5000, sense);
    if (r != 0) return info;
    info.vendor = limpio(buf + 8, 8);
    info.product = limpio(buf + 16, 16);
    info.optical = (buf[0] & 0x1F) == 5;
    if ((buf[0] & 0x1F) == 0) {
        info.disk = true;
        auto d = std::make_shared<Disco>();
        d->root = root;
        d->vendor = info.vendor;
        d->product = info.product;
        const bool extraible = (buf[1] & 0x80) != 0;
        int64_t bloques = 0;
        uint32_t tam = 0;
        if (!listo(*t) || !capacidad_disco(*t, bloques, tam)) return info;
        d->t = std::move(t);
        d->bytes = std::make_unique<ScsiBytes>(*d->t, bloques, tam);
        std::weak_ptr<Disco> debil = d;
        for (auto& p : disk_partitions(*d->bytes)) {
            if (p.filesystem != "NTFS" && p.filesystem != "exFAT") continue;
            const DiscFiles v = read_volume(*d->bytes, p.offset, false);
            if (!v.ok) continue;
            const std::string r = d->volumenes.empty() ? root : root + "-" + std::to_string(d->volumenes.size() + 1);
            VolumeInfo vi;
            vi.label = v.label;
            vi.serial = v.serial;
            vi.filesystem = v.filesystem;
            vi.capacity = v.capacity;
            vi.free_space = v.free_space;
            vi.media_type = extraible ? 3 : 4;
            vi.external = true;
            const int64_t inicio = p.offset;
            set_virtual_disc_lazy(r, vi, [debil, inicio](std::vector<ScannedEntry>& out,
                                                         const std::function<bool(int64_t)>& progreso) {
                auto disco = debil.lock();
                if (!disco) return false;
                std::lock_guard<std::mutex> lock(disco->m);
                DiscFiles f = read_volume(*disco->bytes, inicio, true, progreso);
                if (!f.ok) return false;
                out = std::move(f.entries);
                return true;
            });
            d->volumenes.push_back(r);
        }
        info.volumes = d->volumenes;
        if (d->volumenes.empty()) return info;
        std::lock_guard<std::mutex> lock(g_mutex);
        g_discos[root] = std::move(d);
        return info;
    }
    if (!info.optical) return info;
    auto l = std::make_shared<Lector>();
    l->root = root;
    l->vendor = info.vendor;
    l->product = info.product;
    l->t = std::move(t);
    l->estado.root = root;
    std::lock_guard<std::mutex> lock(g_mutex);
    g_lectores[root] = std::move(l);
    return info;
}

std::vector<std::string> usb_disk_volumes() {
    std::vector<std::string> v;
    std::lock_guard<std::mutex> lock(g_mutex);
    for (auto& [r, d] : g_discos) v.insert(v.end(), d->volumenes.begin(), d->volumenes.end());
    return v;
}

namespace {
// Disco USB al que pertenece la raíz de uno de sus volúmenes.
std::shared_ptr<Disco> disco_de(const std::string& raiz) {
    std::lock_guard<std::mutex> lock(g_mutex);
    for (auto& [r, d] : g_discos)
        for (auto& v : d->volumenes)
            if (v == raiz || r == raiz) return d;
    return nullptr;
}
}  // namespace

void detach_usb_drive(const std::string& root) {
    std::shared_ptr<Lector> l;
    if (auto d = disco_de(root)) {
        {
            std::lock_guard<std::mutex> lock(g_mutex);
            g_discos.erase(d->root);
        }
        for (auto& v : d->volumenes) remove_virtual_disc(v);
        std::lock_guard<std::mutex> lock(d->m);  // espera a que acabe una lectura en curso
        return;
    }
    {
        std::lock_guard<std::mutex> lock(g_mutex);
        auto it = g_lectores.find(root);
        if (it == g_lectores.end()) return;
        l = it->second;
        g_lectores.erase(it);
    }
    std::lock_guard<std::mutex> lock(l->m);
    sin_disco(*l);
}

std::vector<OpticalDrive> usb_optical_drives() {
    std::vector<std::shared_ptr<Lector>> todos;
    {
        std::lock_guard<std::mutex> lock(g_mutex);
        for (auto& [r, l] : g_lectores) todos.push_back(l);
    }
    std::vector<OpticalDrive> out;
    for (auto& l : todos) {
        std::lock_guard<std::mutex> lock(l->m);
        mirar(*l);
        out.push_back(l->estado);
        out.back().name = l->vendor + (l->product.empty() ? "" : (l->vendor.empty() ? "" : " ") + l->product);
    }
    return out;
}

std::string usb_eject(const std::string& root) {
    if (auto d = disco_de(root)) {
        // Solo se lee: basta con soltarlo (la ventana cierra también la conexión de Android).
        detach_usb_drive(d->root);
        return "";
    }
    std::shared_ptr<Lector> l;
    {
        std::lock_guard<std::mutex> lock(g_mutex);
        auto it = g_lectores.find(root);
        if (it == g_lectores.end()) return "?";
        l = it->second;
    }
    std::lock_guard<std::mutex> lock(l->m);
    uint8_t permitir[6] = {0x1E, 0, 0, 0, 0, 0}, sacar[6] = {0x1B, 0, 0, 0, 0x02, 0}, sense[3];
    l->t->command(permitir, 6, nullptr, 0, false, 10000, sense);
    const int r = l->t->command(sacar, 6, nullptr, 0, false, 30000, sense);
    sin_disco(*l);
    if (r != 0) return tr("El lector no se ha abierto: puede que algún programa esté usando el disco.");
    return "";
}

std::string usb_drive_name(const std::string& root) {
    if (auto d = disco_de(root)) return d->vendor + (d->product.empty() ? "" : (d->vendor.empty() ? "" : " ") + d->product);
    std::lock_guard<std::mutex> lock(g_mutex);
    auto it = g_lectores.find(root);
    if (it == g_lectores.end()) return "";
    std::string n = it->second->vendor;
    if (!it->second->product.empty()) n += (n.empty() ? "" : " ") + it->second->product;
    return n;
}

}  // namespace totalteca
