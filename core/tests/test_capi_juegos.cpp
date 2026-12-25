// TotalTeca 2026 – pruebas de las huellas de una ROM (tt_rom_hashes) y de la búsqueda en DAT (tt_dat_find), que usa
// la ventana de juegos para decir qué juego es un archivo según No-Intro o Redump.
#include <filesystem>
#include <fstream>
#include <iostream>
#include <string>

#include "totalteca/capi.h"

static int failures = 0;
#define CHECK(c)                                                                          \
    do {                                                                                  \
        if (!(c)) {                                                                       \
            ++failures;                                                                   \
            std::cerr << "FALLO " << __LINE__ << ": " #c " · " << tt_last_error() << "\n"; \
        }                                                                                 \
    } while (0)

static std::string take(char* p) {
    std::string s = p ? p : "";
    tt_free(p);
    return s;
}

static bool tiene(const std::string& s, const std::string& x) { return s.find(x) != std::string::npos; }

int main() {
    namespace fs = std::filesystem;
    fs::path base = fs::temp_directory_path() / "tt_juegos";
    fs::remove_all(base);
    fs::create_directories(base / "dats");

    // «abc»: CRC32 352441c2, MD5 900150983cd24fb0d6963f7d28e17f72, SHA-1 a9993e36….
    { std::ofstream(base / "Juego (Europe).nes", std::ios::binary) << "abc"; }
    const auto rom = (base / "Juego (Europe).nes").u8string();
    auto h = take(tt_rom_hashes(rom.c_str(), 0));
    CHECK(tiene(h, "\"crc32\":\"352441c2\""));
    CHECK(tiene(h, "\"md5\":\"900150983cd24fb0d6963f7d28e17f72\""));
    CHECK(tiene(h, "\"sha1\":\"a9993e364706816aba3e25717850c26c9cd0d89d\""));
    CHECK(tiene(h, "\"size\":3"));
    // Más grande que el tope: solo el tamaño.
    h = take(tt_rom_hashes(rom.c_str(), 2));
    CHECK(tiene(h, "\"partial\":true") && tiene(h, "\"crc32\":\"\""));
    CHECK(tt_rom_hashes((base / "no.nes").u8string().c_str(), 0) == nullptr);

    {
        std::ofstream d(base / "dats" / "Nintendo - NES.dat");
        d << "<?xml version=\"1.0\"?>\n<datafile><header><name>Nintendo - Nintendo Entertainment System</name></header>"
             "<game name=\"Juego Oficial (Europe)\"><description>Juego Oficial (Europe)</description>"
             "<rom name=\"Juego Oficial (Europe).nes\" size=\"3\" crc=\"352441C2\" "
             "md5=\"900150983cd24fb0d6963f7d28e17f72\"/></game></datafile>\n";
    }
    { std::ofstream(base / "dats" / "nota.txt") << "no es un DAT"; }
    { std::ofstream(base / "dats" / "roto.dat") << "esto no es un DAT"; }
    const auto dats = (base / "dats").u8string();
    auto r = take(tt_dat_find(dats.c_str(), "352441c2", "", "", 3));
    CHECK(tiene(r, "\"game\":\"Juego Oficial (Europe)\""));
    CHECK(tiene(r, "\"dat\":\"Nintendo - Nintendo Entertainment System\""));
    CHECK(tiene(r, "\"by\":\"crc32\""));
    r = take(tt_dat_find(dats.c_str(), "", "900150983CD24FB0D6963F7D28E17F72", "", -1));
    CHECK(tiene(r, "\"by\":\"md5\""));
    // CRC igual y tamaño distinto: no es ese.
    CHECK(take(tt_dat_find(dats.c_str(), "352441c2", "", "", 4)) == "[]");
    CHECK(take(tt_dat_find(dats.c_str(), "", "", "", -1)) == "[]");

    // DAT en una subcarpeta (como el paquete de No-Intro: «No-Intro/Nintendo - Game Boy.dat»).
    fs::create_directories(base / "dats" / "No-Intro");
    {
        std::ofstream d(base / "dats" / "No-Intro" / "Nintendo - Game Boy.dat");
        d << "<?xml version=\"1.0\"?>\n<datafile><header><name>Nintendo - Game Boy</name></header>"
             "<game name=\"Otro (Japan)\"><rom name=\"Otro (Japan).gb\" size=\"5\" crc=\"8587D865\"/></game></datafile>\n";
    }
    r = take(tt_dat_find(dats.c_str(), "8587d865", "", "", 5));
    CHECK(tiene(r, "\"game\":\"Otro (Japan)\""));

    // ROM dentro de un .7z: el CRC del índice, sin descomprimir (LZMA2 con índice comprimido, PPMd, índice sin
    // comprimir con un nombre con eñe, una carpeta dentro). Con varias ROM: la huella del .7z entero.
    const fs::path siete = fs::path(TT_FUENTES).parent_path() / "tests" / "7z";
    h = take(tt_rom_hashes((siete / "juego.7z").u8string().c_str(), 2));
    CHECK(tiene(h, "\"crc32\":\"352441c2\"") && tiene(h, "\"size\":3") && tiene(h, "\"zip\":true"));
    CHECK(tiene(h, "\"inner\":\"Juego (Europe).nes\""));
    h = take(tt_rom_hashes((siete / "ppmd.7z").u8string().c_str(), 0));
    CHECK(tiene(h, "\"crc32\":\"3610a686\"") && tiene(h, "\"inner\":\"Otro (Japan).gb\""));
    h = take(tt_rom_hashes((siete / "espana.7z").u8string().c_str(), 0));
    CHECK(tiene(h, "\"crc32\":\"352441c2\"") && tiene(h, "\"inner\":\"España (Spain).nes\""));
    h = take(tt_rom_hashes((siete / "carpeta.7z").u8string().c_str(), 0));
    CHECK(tiene(h, "\"crc32\":\"3610a686\"") && tiene(h, "\"inner\":\"carpeta/Otro (Japan).gb\""));
    h = take(tt_rom_hashes((siete / "varios.7z").u8string().c_str(), 0));
    CHECK(tiene(h, "\"zip\":false") && tiene(h, "\"size\":204"));
    // Un .7z roto: la huella del archivo entero, sin fallar.
    { std::ofstream(base / "roto.7z", std::ios::binary) << "7z no"; }
    h = take(tt_rom_hashes((base / "roto.7z").u8string().c_str(), 0));
    CHECK(tiene(h, "\"zip\":false") && tiene(h, "\"size\":5"));
    r = take(tt_dat_find(dats.c_str(), "352441c2", "", "", 3));
    CHECK(tiene(r, "\"game\":\"Juego Oficial (Europe)\""));

    fs::remove_all(base);
    if (failures) {
        std::cerr << failures << " fallos\n";
        return 1;
    }
    std::cout << "test_capi_juegos: todo bien\n";
    return 0;
}
