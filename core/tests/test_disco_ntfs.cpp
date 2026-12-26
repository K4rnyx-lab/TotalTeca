// TotalTeca 2026 – pruebas de las particiones (MBR y GPT) y de NTFS y exFAT leídos byte a byte (discos USB que
// Android no monta). Imágenes hechas con tests/discos/hacer_ntfs_exfat.sh (mkntfs, ntfs-3g, mkfs.exfat, sfdisk).
#include <zlib.h>

#include <cstring>
#include <iostream>
#include <string>
#include <vector>

#include "totalteca/disk_fs.hpp"
#include "totalteca/scanner.hpp"
#include "totalteca/usb_drive.hpp"

#include <cstdio>
#include <fstream>

using namespace totalteca;

static int fallos = 0;
#define CHECK(x)                                                  \
    do {                                                          \
        if (!(x)) {                                               \
            ++fallos;                                             \
            std::cerr << "FALLO " << __LINE__ << ": " #x << "\n"; \
        }                                                         \
    } while (0)

static std::vector<uint8_t> imagen(const std::string& nombre) {
    std::vector<uint8_t> out;
    gzFile g = gzopen((std::string(TT_FUENTES) + "/../tests/discos/" + nombre + ".gz").c_str(), "rb");
    if (!g) return out;
    uint8_t buf[65536];
    int n;
    while ((n = gzread(g, buf, sizeof buf)) > 0) out.insert(out.end(), buf, buf + n);
    gzclose(g);
    return out;
}

class Memoria : public ByteSource {
public:
    explicit Memoria(std::vector<uint8_t> d) : d_(std::move(d)) {}
    bool read(int64_t off, size_t len, uint8_t* out) override {
        ++lecturas;
        if (off < 0 || off + static_cast<int64_t>(len) > static_cast<int64_t>(d_.size())) return false;
        std::memcpy(out, d_.data() + off, len);
        return true;
    }
    int64_t size() override { return static_cast<int64_t>(d_.size()); }
    int lecturas = 0;

private:
    std::vector<uint8_t> d_;
};

static const ScannedEntry* buscar(const DiscFiles& d, const std::string& ruta) {
    for (auto& e : d.entries)
        if (e.rel_path == ruta) return &e;
    return nullptr;
}

// Lo mismo en las dos imágenes (ver hacer_ntfs_exfat.sh).
static void contenido(const DiscFiles& d, const std::string& video) {
    CHECK(d.ok);
    int dirs = 0, archivos = 0;
    for (auto& e : d.entries) (e.is_dir ? dirs : archivos)++;
    CHECK(dirs == 6);
    CHECK(archivos == 205);
    auto* l = buscar(d, "LEEME.TXT");
    CHECK(l && !l->is_dir && l->size == 5 && l->mtime == 1589711400);
    auto* m = buscar(d, "Música/Álbum Ñandú/01 Canción.mp3");
    CHECK(m && m->size == 5000 && m->mtime > 1700000000);
    auto* v = buscar(d, video + "/grande.vob");
    CHECK(v && v->size == 300000);
    auto* t = buscar(d, "Troceado.bin");
    CHECK(t && t->size == 600000);
    auto* a = buscar(d, "Música/Álbum Ñandú");
    CHECK(a && a->is_dir && (a->attr & 16));
    CHECK(buscar(d, "Vacía") && buscar(d, "Muchos/archivo con un nombre largo número 200.txt"));
    CHECK(buscar(d, "System Volume Information/x"));  // lo quita scan, como en Windows
    // Carpetas antes que su contenido.
    size_t pos_dir = 0, pos_mp3 = 0;
    for (size_t i = 0; i < d.entries.size(); ++i) {
        if (d.entries[i].rel_path == "Música/Álbum Ñandú") pos_dir = i;
        if (d.entries[i].rel_path == "Música/Álbum Ñandú/01 Canción.mp3") pos_mp3 = i;
    }
    CHECK(pos_dir < pos_mp3);
}

int main() {
    {  // MBR con NTFS y una partición pequeña sin sistema de archivos (como la UEFI_NTFS de Rufus)
        Memoria disco(imagen("mbr.img"));
        auto ps = disk_partitions(disco);
        CHECK(ps.size() == 2);
        if (ps.size() == 2) {
            CHECK(ps[0].number == 1 && ps[0].offset == 1048576 && ps[0].length == 32768LL * 512);
            CHECK(ps[0].filesystem == "NTFS");
            CHECK(ps[1].offset == 34816LL * 512 && ps[1].filesystem.empty());
            auto solo = read_volume(disco, ps[0].offset, false);
            CHECK(solo.ok && solo.entries.empty());
            CHECK(solo.label == "NTFS PRUEBA");
            CHECK(solo.serial == "0A434D98");
            CHECK(solo.filesystem == "NTFS");
            CHECK(solo.capacity == 32767LL * 512);  // mkntfs deja el último sector para la copia del arranque
            CHECK(solo.free_space > 0 && solo.free_space < solo.capacity);
            auto d = read_volume(disco, ps[0].offset);
            contenido(d, "VIDEO_TS");
            CHECK(d.free_space == solo.free_space);
            // Cancelar.
            auto c = read_volume(disco, ps[0].offset, true, [](int64_t) { return false; });
            CHECK(!c.ok);
            CHECK(read_volume(disco, ps[1].offset).ok == false);
        }
    }
    {  // GPT con exFAT
        Memoria disco(imagen("gpt.img"));
        auto ps = disk_partitions(disco);
        CHECK(ps.size() == 1);
        if (ps.size() == 1) {
            CHECK(ps[0].offset == 1048576 && ps[0].length == 16384LL * 512 && ps[0].filesystem == "exFAT");
            auto d = read_volume(disco, ps[0].offset);
            contenido(d, "BDMV");
            CHECK(d.label == "EXFAT PRUEB");
            CHECK(d.serial == "EF6FF2F6");
            CHECK(d.filesystem == "exFAT");
            CHECK(d.capacity == 16384LL * 512);
            CHECK(d.free_space == 1094LL * 4096);  // contado con el mapa de bits a mano
        }
    }
    {  // Sin tabla de particiones («superfloppy»): el volumen empieza en el byte 0.
        auto img = imagen("gpt.img");
        Memoria vol(std::vector<uint8_t>(img.begin() + 1048576, img.begin() + 1048576 + 16384 * 512));
        auto ps = disk_partitions(vol);
        CHECK(ps.size() == 1 && ps[0].offset == 0 && ps[0].filesystem == "exFAT");
        CHECK(read_volume(vol, 0).entries.size() == 211);
    }
    {  // Pendrive USB de mentira con el disco MBR: se ve como unidad, se lee la primera vez y se quita.
        const std::string tmp = std::string(std::tmpnam(nullptr)) + ".img";
        {
            auto img = imagen("mbr.img");
            std::ofstream(tmp, std::ios::binary).write(reinterpret_cast<const char*>(img.data()), static_cast<std::streamsize>(img.size()));
        }
        const std::string raiz = "/lector-usb/77";
        auto info = attach_usb_drive(raiz, image_disk_transport(tmp));
        CHECK(info.disk && !info.optical);
        CHECK(info.volumes.size() == 1 && info.volumes[0] == raiz);
        CHECK(usb_disk_volumes() == std::vector<std::string>{raiz});
        CHECK(usb_drive_name(raiz) == "TOTALTEC PENDRIVE PRUEBA");
        auto v = volume_of(raiz + "/Música");
        CHECK(v.root == raiz && v.label == "NTFS PRUEBA" && v.serial == "0A434D98" && v.filesystem == "NTFS");
        CHECK(v.media_type == 3 && v.external && v.capacity == 32767LL * 512 && v.free_space > 0);
        std::vector<ScannedEntry> hijos;
        CHECK(list_virtual_dir(raiz, hijos));
        CHECK(hijos.size() == 7);  // LEEME.TXT, Muchos, Música, System Volume Information, Troceado.bin, Vacía, VIDEO_TS
        CHECK(list_virtual_dir(raiz + "/Música", hijos) && hijos.size() == 1 && hijos[0].is_dir &&
              hijos[0].rel_path == "Álbum Ñandú");
        CHECK(video_disc_kind(raiz) == "dvd");
        ScanOptions o;
        auto r = scan(raiz, o);
        CHECK(r.entries.size() == 209);  // sin System Volume Information
        o.only = {"Música"};
        CHECK(scan(raiz, o).entries.size() == 3);
        CHECK(usb_eject(raiz).empty());
        CHECK(usb_disk_volumes().empty());
        CHECK(!list_virtual_dir(raiz, hijos));
        // Un disco sin NTFS ni exFAT no se apunta (Android lo monta).
        {
            std::vector<uint8_t> nada(1 << 20, 0);
            std::ofstream(tmp, std::ios::binary).write(reinterpret_cast<const char*>(nada.data()), static_cast<std::streamsize>(nada.size()));
        }
        auto info2 = attach_usb_drive(raiz, image_disk_transport(tmp));
        CHECK(info2.disk && info2.volumes.empty() && usb_disk_volumes().empty());
        std::remove(tmp.c_str());
    }
    {  // Basura: nada.
        Memoria nada(std::vector<uint8_t>(1 << 20, 0x5A));
        CHECK(disk_partitions(nada).empty());
        CHECK(!read_volume(nada, 0).ok);
    }
    if (fallos) std::cerr << fallos << " fallos\n";
    else std::cout << "test_disco_ntfs: bien\n";
    return fallos ? 1 : 0;
}
