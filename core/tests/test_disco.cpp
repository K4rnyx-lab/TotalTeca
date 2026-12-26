// TotalTeca 2026 – pruebas del sistema de archivos leído sector a sector (ISO 9660, Joliet, Rock Ridge y UDF) y
// de los discos virtuales (lo que Android lee de un lector USB) con scan y volume_of.
#include <zlib.h>

#include <iostream>
#include <string>
#include <vector>

#include "totalteca/disc_fs.hpp"
#include "totalteca/optical.hpp"
#include "totalteca/scanner.hpp"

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

static const ScannedEntry* buscar(const DiscFiles& d, const std::string& ruta) {
    for (auto& e : d.entries)
        if (e.rel_path == ruta) return &e;
    return nullptr;
}

static void comun(const DiscFiles& d) {
    CHECK(d.ok);
    CHECK(d.errors == 0);
    auto* cancion = buscar(d, "Música/Álbum Ñandú/01 Canción con nombre bastante largo.txt");
    CHECK(cancion && !cancion->is_dir && cancion->size == 5);
    auto* vob = buscar(d, "VIDEO_TS/VTS_01_1.VOB");
    CHECK(vob && vob->size == 5000);
    auto* leeme = buscar(d, "LEEME.TXT");
    CHECK(leeme && leeme->size == 2 && leeme->mtime == 1589710830);
    auto* vacia = buscar(d, "vacía");
    CHECK(vacia && vacia->is_dir);
    auto* musica = buscar(d, "Música");
    CHECK(musica && musica->is_dir && (musica->attr & 16));
    CHECK(d.entries.size() == 7);
    // Carpetas antes que su contenido.
    size_t i_musica = 0, i_album = 0;
    for (size_t i = 0; i < d.entries.size(); ++i) {
        if (d.entries[i].rel_path == "Música") i_musica = i;
        if (d.entries[i].rel_path == "Música/Álbum Ñandú") i_album = i;
    }
    CHECK(i_musica < i_album);
}

int main() {
    {  // ISO 9660 con Joliet (como graban Windows y casi todos los programas).
        MemorySectorSource s(imagen("joliet.iso"));
        auto d = read_disc_files(s);
        comun(d);
        CHECK(d.filesystem == "CDFS");
        CHECK(d.label == "PRUEBA ISO");
        CHECK(d.serial.size() == 8);
        // Tamaño del volumen de su descriptor (como Windows), no el del lector.
        CHECK(d.capacity > 0 && d.capacity <= static_cast<int64_t>(imagen("joliet.iso").size()));
    }
    {  // Solo Rock Ridge (discos grabados en Linux sin Joliet).
        MemorySectorSource s(imagen("rr.iso"));
        auto d = read_disc_files(s);
        comun(d);
        CHECK(d.label == "SOLO_RR");
    }
    {  // UDF 1.02 con ISO a la vez («puente UDF», como los DVD-Vídeo): manda UDF, como en Windows.
        MemorySectorSource s(imagen("udf.iso"));
        auto d = read_disc_files(s);
        comun(d);
        CHECK(d.filesystem == "UDF");
        CHECK(d.label == "DVD UDF");
        CHECK(d.serial == "DB0E3912");  // «winserialnum» de udfinfo
        CHECK(d.capacity > 0 && d.capacity <= static_cast<int64_t>(imagen("udf.iso").size()));
    }
    {  // UDF 2.50 de Blu-ray con partición de metadatos (vacío).
        MemorySectorSource s(imagen("bd.img"));
        auto d = read_disc_files(s);
        CHECK(d.ok && d.filesystem == "UDF" && d.label == "BLURAY TEST" && d.entries.empty());
        CHECK(d.serial == "186092BF");
    }
    {  // CD-R grabado por partes con tabla VAT (vacío).
        MemorySectorSource s(imagen("cdr.img"));
        auto d = read_disc_files(s);
        CHECK(d.ok && d.filesystem == "UDF" && d.label == "CDR VAT");
        CHECK(d.serial == "F80C06F3");
    }
    {  // Cancelar desde el progreso.
        MemorySectorSource s(imagen("joliet.iso"));
        auto d = read_disc_files(s, 0, [](int64_t) { return false; });
        CHECK(d.entries.size() <= 7);
    }
    {  // Sin sistema de archivos: nada.
        MemorySectorSource s(std::vector<uint8_t>(2048 * 300, 0));
        auto d = read_disc_files(s);
        CHECK(!d.ok && d.entries.empty());
    }
    {  // Disco virtual: volume_of y scan como si estuviera montado.
        MemorySectorSource s(imagen("joliet.iso"));
        auto d = read_disc_files(s);
        VolumeInfo v;
        v.label = d.label;
        v.serial = d.serial;
        v.filesystem = d.filesystem;
        v.media_type = 1;
        v.external = true;
        set_virtual_disc("/lector-usb/7", v, d.entries);
        auto vol = volume_of("/lector-usb/7/Música");
        CHECK(vol.root == "/lector-usb/7" && vol.label == "PRUEBA ISO" && vol.media_type == 1);
        CHECK(video_disc_kind("/lector-usb/7") == "dvd");
        CHECK(video_disc_kind("/lector-usb/7/Música").empty());
        auto r = scan("/lector-usb/7");
        CHECK(r.source_path.empty() && r.entries.size() == 7);
        auto r2 = scan("/lector-usb/7/Música");
        CHECK(r2.source_path == "Música" && r2.entries.size() == 2);
        CHECK(r2.entries.size() == 2 && r2.entries[0].rel_path == "Álbum Ñandú");
        ScanOptions o;
        o.only = {"VIDEO_TS"};
        auto r3 = scan("/lector-usb/7", o);
        CHECK(r3.entries.size() == 2 && r3.only_paths == "VIDEO_TS");
        // CD mixto: las pistas de audio de la TOC en su carpeta.
        v.media_type = 6;
        set_virtual_disc("/lector-usb/7", v, d.entries);
        set_virtual_toc("/lector-usb/7", {{1, false, 0}, {2, false, 7500}, {3, true, 30000}, {0xAA, true, 40000}});
        auto r4 = scan("/lector-usb/7");
        CHECK(r4.entries.size() == 7 + 3);
        // CD de audio: solo las pistas.
        v.media_type = 5;
        set_virtual_disc("/lector-usb/7", v, {});
        set_virtual_toc("/lector-usb/7", {{1, false, 0}, {2, false, 7500}, {0xAA, false, 15000}});
        auto r5 = scan("/lector-usb/7");
        CHECK(r5.entries.size() == 2 && r5.entries[0].rel_path == "Pista 01" && r5.entries[0].duration_ms == 100000);
        remove_virtual_disc("/lector-usb/7");
        set_virtual_toc("/lector-usb/7", {});
        CHECK(volume_of("/lector-usb/7").label != "PRUEBA ISO");
        CHECK(read_toc("/lector-usb/7").empty());
    }
    {  // Discos de juegos: por sus archivos o por el primer sector.
        VolumeInfo v;
        v.media_type = 1;
        auto archivo = [](const std::string& n, bool dir = false) {
            ScannedEntry e;
            e.rel_path = n;
            e.is_dir = dir;
            return e;
        };
        set_virtual_disc("/lector-usb/8", v, {archivo("SYSTEM.CNF"), archivo("SLES_012.34"), archivo("DATA", true)});
        CHECK(game_disc_kind("/lector-usb/8") == "PlayStation|SLES-01234");
        v.media_type = 2;  // DVD: PlayStation 2
        set_virtual_disc("/lector-usb/8", v, {archivo("SYSTEM.CNF"), archivo("SLUS_209.46")});
        CHECK(game_disc_kind("/lector-usb/8") == "PlayStation 2|SLUS-20946");
        v.media_type = 1;  // CD azul de PlayStation 2: módulos .IRX
        set_virtual_disc("/lector-usb/8", v, {archivo("SYSTEM.CNF"), archivo("IOP", true), archivo("IOP/CDVD.IRX")});
        CHECK(game_disc_kind("/lector-usb/8") == "PlayStation 2|");
        set_virtual_disc("/lector-usb/8", v, {archivo("PS3_GAME", true), archivo("PS3_DISC.SFB")});
        CHECK(game_disc_kind("/lector-usb/8") == "PlayStation 3|");
        std::string sec(2048, '\0');
        sec.replace(0, 16, "SEGA SEGASATURN ");
        sec.replace(0x20, 10, "T-12705H  ");
        set_virtual_disc("/lector-usb/8", v, {archivo("ABS.TXT")}, sec);
        CHECK(game_disc_kind("/lector-usb/8") == "Saturn|T-12705H");
        CHECK(game_disc_kind("/lector-usb/8/DATA").empty());
        std::string mcd(2048, '\0');
        mcd.replace(0, 14, "SEGADISCSYSTEM");
        set_virtual_disc("/lector-usb/8", v, {}, mcd);
        CHECK(game_disc_kind("/lector-usb/8").rfind("Mega-CD|", 0) == 0);
        set_virtual_disc("/lector-usb/8", v, {archivo("LEEME.TXT"), archivo("FOTOS", true)});
        CHECK(game_disc_kind("/lector-usb/8").empty());
        // CD de juego de PC («Monkey4_cd1»: Install/, Monkey4/Monkey4.exe…).
        set_virtual_disc("/lector-usb/8", v,
                         {archivo("Install", true), archivo("Monkey4", true), archivo("Monkey4/Monkey4.exe")});
        CHECK(game_disc_kind("/lector-usb/8") == "PC|");
        // Con película no es un juego; y un .exe muy hondo tampoco cuenta.
        set_virtual_disc("/lector-usb/8", v, {archivo("VIDEO_TS", true), archivo("PC/menu.exe")});
        CHECK(game_disc_kind("/lector-usb/8").empty());
        set_virtual_disc("/lector-usb/8", v, {archivo("a/b/c/d.exe")});
        CHECK(game_disc_kind("/lector-usb/8").empty());
        remove_virtual_disc("/lector-usb/8");
    }
    CHECK(is_system_folder("LOST.DIR") && is_system_folder("lost.dir") && !is_system_folder("Music"));
    {  // Número de serie de Windows de un CD de audio (como Wine): 2 pistas, con el arreglo de menos de 3.
        // Pista 1 en 00:02:00 (LBA 0), pista 2 en 01:42:00 (LBA 7500), final en 03:22:00 (LBA 15000).
        // Suma MSF: 0x000200 + 0x012A00 = 0x012C00; arreglo: 0 + (15150 - 150) = 15000 = 0x3A98 → 0x016698.
        CHECK(windows_audio_serial({{1, false, 0}, {2, false, 7500}, {0xAA, false, 15000}}) == "00016698");
        CHECK(windows_audio_serial({}).empty());
    }
    if (fallos) std::cerr << fallos << " fallos\n";
    else std::cout << "test_disco: todo bien\n";
    return fallos ? 1 : 0;
}
