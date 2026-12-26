// TotalTeca 2026 – pruebas de añadir un CD de audio sin leer el disco (tt_add_audio_cd), como hace la
// ventana «Buscar disco en MusicBrainz».
#include <filesystem>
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
    fs::path base = fs::temp_directory_path() / "tt_cd_audio";
    fs::remove_all(base);
    fs::create_directories(base);

    TTCatalog* c = tt_open((base / "c.db").u8string().c_str());
    CHECK(c != nullptr);
    CHECK(tt_undo_enable(c, (base / "c.db.deshacer").u8string().c_str(), 5) == 0);
    const int64_t g = tt_group_add(c, "Música", -1);
    CHECK(g > 0);

    // 3:45 (16 875 sectores), 1 s y 0,5 s (37,5 sectores: se redondea a 38).
    CHECK(tt_undo_begin(c, "Añadir disco") == 0);
    const int64_t u = tt_add_audio_cd(c, "Ana - Álbum", g, "225000\r\n1000\n\n500\n");
    CHECK(u > 0);

    const auto units = take(tt_units(c));
    CHECK(tiene(units, "\"name\":\"Ana - Álbum\""));
    CHECK(tiene(units, "\"media_type\":5"));
    CHECK(tiene(units, "\"serial\":\"\""));
    CHECK(tiene(units, "\"source_path\":\"\""));
    CHECK(tiene(units, "\"used\":" + std::to_string((16875 + 75 + 38) * 2352LL)));
    CHECK(tiene(take(tt_groups(c)), "\"direct_units\":[" + std::to_string(u) + "]"));

    const auto hijos = take(tt_children(c, u, -1));
    CHECK(tiene(hijos, "\"name\":\"Pista 01\""));
    CHECK(tiene(hijos, "\"name\":\"Pista 03\""));
    CHECK(!tiene(hijos, "Pista 04"));
    CHECK(tiene(hijos, "\"ext\":\"cda\""));
    CHECK(tiene(hijos, "\"size\":" + std::to_string(16875 * 2352LL)));  // 225 s × 176 400 bytes/s
    CHECK(tiene(hijos, "\"size\":176400"));
    CHECK(tiene(hijos, "\"duration\":225000"));
    CHECK(tiene(hijos, "\"duration\":500"));

    // Se deshace de una vez.
    take(tt_undo(c));
    CHECK(!tiene(take(tt_units(c)), "Ana - Álbum"));

    // Sin grupo y sin nombre.
    const int64_t v = tt_add_audio_cd(c, "", -1, "1000");
    CHECK(v > 0);
    CHECK(tiene(take(tt_units(c)), "\"name\":\"CD de audio\""));

    // Errores: sin pistas o con una duración que no es un número.
    CHECK(tt_add_audio_cd(c, "X", -1, "") == -1);
    CHECK(std::string(tt_last_error()) == "El disco no tiene pistas.");
    CHECK(tt_add_audio_cd(c, "X", -1, nullptr) == -1);
    CHECK(tt_add_audio_cd(c, "X", -1, "100\nabc") == -1);
    CHECK(tt_add_audio_cd(c, "X", -1, "-5") == -1);
    CHECK(!tiene(take(tt_units(c)), "\"name\":\"X\""));
    CHECK(tt_add_audio_cd(nullptr, "X", -1, "100") == -1);

    // Juego y libro en papel (tt_add_item): unidad sin archivos, con su soporte y sus notas.
    const int64_t gj = tt_group_add(c, "Juegos", -1);
    CHECK(tt_undo_begin(c, "Añadir juego") == 0);
    const int64_t j = tt_add_item(c, "Super Mario World (Super Nintendo, 1992)", gj, 8, "Plataforma: Super Nintendo\nAño: 1992");
    CHECK(j > 0);
    auto todas = take(tt_units(c));
    CHECK(tiene(todas, "\"name\":\"Super Mario World (Super Nintendo, 1992)\""));
    CHECK(tiene(todas, "\"media_type\":8"));
    CHECK(tiene(todas, "Plataforma: Super Nintendo"));
    CHECK(take(tt_children(c, j, -1)) == "[]");
    take(tt_undo(c));
    CHECK(!tiene(take(tt_units(c)), "Super Mario World"));
    const int64_t l = tt_add_item(c, "", -1, 9, nullptr);
    CHECK(l > 0);
    todas = take(tt_units(c));
    CHECK(tiene(todas, "\"name\":\"Libro o revista\""));
    CHECK(tiene(todas, "\"media_type\":9"));
    const int64_t pel = tt_add_item(c, "", -1, 10, "Formato: DVD");
    CHECK(pel > 0);
    todas = take(tt_units(c));
    CHECK(tiene(todas, "\"name\":\"Película\""));
    CHECK(tiene(todas, "\"media_type\":10"));
    CHECK(tt_add_item(c, "X", -1, 11, "") == -1);
    CHECK(tt_add_item(c, "X", -1, 4, "") == -1);
    CHECK(tt_add_item(nullptr, "X", -1, 8, "") == -1);

    tt_close(c);
    fs::remove_all(base);
    if (failures) {
        std::cerr << failures << " fallos\n";
        return 1;
    }
    std::cout << "CD de audio sin leer el disco: bien\n";
    return 0;
}
