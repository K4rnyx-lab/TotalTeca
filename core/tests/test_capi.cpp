// TotalTeca 2026 – pruebas de la interfaz en C (la que usarán las pantallas).
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <string>

#include "totalteca/capi.h"

static int failures = 0;
#define CHECK(c)                                                                     \
    do {                                                                             \
        if (!(c)) {                                                                  \
            ++failures;                                                              \
            std::cerr << "FALLO " << __LINE__ << ": " #c " · " << tt_last_error() << "\n"; \
        }                                                                            \
    } while (0)

static std::string take(char* p) {
    std::string s = p ? p : "";
    tt_free(p);
    return s;
}

int main() {
    namespace fs = std::filesystem;
    fs::path base = fs::temp_directory_path() / "tt_capi_usb";
    fs::remove_all(base);
    // Rutas creadas desde UTF-8 (en Windows una cadena normal sería ANSI).
    const fs::path musica = fs::u8path("M\xC3\xBAsica");  // «Música»
    fs::create_directories(base / musica);
    std::ofstream(base / musica / fs::u8path("01 Canci\xC3\xB3n.flac")) << std::string(300, 'x');
    std::ofstream(base / "notas.txt") << "hola";
    const std::string b8 = base.u8string();  // la interfaz en C recibe UTF-8
    const char* path = "tt_capi.ttc";
    std::remove(path);

    TTCatalog* c = tt_open(path);
    CHECK(c != nullptr);
    CHECK(std::string(tt_version()).find("TotalTeca 2026") == 0);

    auto plan = take(tt_scan_plan(c, b8.c_str()));
    CHECK(plan.find("\"match_unit_id\":0") != std::string::npos);
    int64_t uid = tt_scan_add(c, b8.c_str(), "USB", -1);
    CHECK(uid > 0);

    auto stats = take(tt_stats(c));
    CHECK(stats.find("\"files\":2") != std::string::npos);
    auto units = take(tt_units(c));
    CHECK(units.find("\"name\":\"USB\"") != std::string::npos);

    auto roots = take(tt_children(c, uid, -1));
    CHECK(roots.find("M\xC3\xBAsica") != std::string::npos);
    CHECK(roots.find("\"is_dir\":true") < roots.find("notas.txt"));  // carpetas primero

    auto hits = take(tt_search(c, "cancion", -1, -1, nullptr, 0, 10));
    CHECK(hits.find("01 Canci\xC3\xB3n.flac") != std::string::npos);
    CHECK(hits.find("\"path\":\"USB:\\\\") != std::string::npos);
    auto none = take(tt_search(c, "cancion", -1, -1, "mp3", 0, 10));
    CHECK(none == "[]");

    auto again = take(tt_scan_plan(c, b8.c_str()));
    CHECK(again.find("\"plan\"") != std::string::npos);
    CHECK(tt_scan_update(c, b8.c_str(), uid) == 0);

    CHECK(tt_report(c, "unidades", "xlsx", "tt_capi.xlsx", -1, -1, 0) == 0);
    CHECK(tt_report(c, "lista", "html", "tt_capi.html", uid, -1, 1) == 0);
    CHECK(tt_report(c, "otro", "html", "tt_capi_x.html", -1, -1, 0) != 0);
    CHECK(std::string(tt_last_error()).find("desconocido") != std::string::npos);

    CHECK(tt_save_as(c, "tt_capi.ttcz", 1) == 0);
    tt_close(c);
    TTCatalog* c2 = tt_open_compressed("tt_capi.ttcz", "tt_capi_abierto.ttc");
    CHECK(c2 != nullptr);
    CHECK(take(tt_stats(c2)).find("\"files\":2") != std::string::npos);
    tt_close(c2);

    CHECK(tt_stats(nullptr) == nullptr);  // sin catálogo: error, no cierre del programa

    for (const char* f : {"tt_capi.ttc", "tt_capi.ttc-wal", "tt_capi.ttc-shm", "tt_capi.xlsx", "tt_capi.html",
                          "tt_capi.ttcz", "tt_capi_abierto.ttc", "tt_capi_abierto.ttc-wal", "tt_capi_abierto.ttc-shm"})
        std::remove(f);
    fs::remove_all(base);
    if (failures) return 1;
    std::cout << "Interfaz en C: todo correcto\n";
    return 0;
}
