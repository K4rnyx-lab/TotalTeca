// TotalTeca 2026 – pruebas de las pistas de Audio CD a partir de la tabla de contenidos.
#include <iostream>

#include "totalteca/optical.hpp"

using namespace totalteca;

static int fallos = 0;
#define CHECK(x)                                                         \
    do {                                                                 \
        if (!(x)) {                                                      \
            ++fallos;                                                    \
            std::cerr << "FALLO " << __LINE__ << ": " #x << "\n";        \
        }                                                                \
    } while (0)

int main() {
    // Audio CD de 3 pistas: 0, 16 875 (3:45) y 35 625; final en 54 000 (12:00).
    std::vector<TocEntry> toc = {{1, false, 0}, {2, false, 16875}, {3, false, 35625}, {0xAA, false, 54000}};
    auto p = audio_tracks_from_toc(toc);
    CHECK(p.size() == 3);
    CHECK(p[0].number == 1 && p[0].duration_ms() == 225000);
    CHECK(p[0].bytes() == 16875LL * 2352);
    CHECK(p[2].sectors == 54000 - 35625);

    // CD Extra: dos pistas de audio y una de datos en otra sesión.
    std::vector<TocEntry> extra = {{1, false, 0}, {2, false, 15000}, {3, true, 45000}, {0xAA, true, 60000}};
    auto q = audio_tracks_from_toc(extra);
    CHECK(q.size() == 2);
    CHECK(q[1].sectors == 45000 - 11400 - 15000);

    // Sin pistas o solo datos: nada.
    CHECK(audio_tracks_from_toc({}).empty());
    CHECK(audio_tracks_from_toc({{1, true, 0}, {0xAA, true, 1000}}).empty());

    CHECK(profile_name(0x09) == "CD-R");
    CHECK(profile_name(0x1B) == "DVD+R");
    CHECK(blank_capacity(0x09) == 700000000LL);
    CHECK(blank_capacity(0x2B) == 8500000000LL);
#ifndef _WIN32
    CHECK(optical_drives().empty());
    CHECK(!eject_drive("E:\\").empty());
#endif
    if (fallos) return 1;
    std::cout << "test_optico: todo correcto\n";
    return 0;
}
