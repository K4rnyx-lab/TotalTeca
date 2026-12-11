// TotalTeca 2026 – pruebas de «Juntar» dos unidades (tt_merge_unit).
#include <chrono>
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

static int cuantas(const std::string& s, const std::string& x) {
    int n = 0;
    for (auto p = s.find(x); p != std::string::npos; p = s.find(x, p + 1)) ++n;
    return n;
}

int main() {
    namespace fs = std::filesystem;
    fs::path base = fs::temp_directory_path() / "tt_juntar";
    fs::remove_all(base);
    const auto viejo = fs::file_time_type::clock::now() - std::chrono::hours(24 * 30);
    const auto nuevo = fs::file_time_type::clock::now() - std::chrono::hours(1);
    auto archivo = [&](const fs::path& p, size_t n, fs::file_time_type t) {
        fs::create_directories(p.parent_path());
        std::ofstream(p) << std::string(n, 'x');
        fs::last_write_time(p, t);
    };
    archivo(base / "uno" / "Fotos" / "playa.jpg", 500, viejo);
    archivo(base / "uno" / "notas.txt", 40, nuevo);
    archivo(base / "dos" / "fotos" / "PLAYA.jpg", 800, nuevo);  // la misma, más reciente (y en otra caja)
    archivo(base / "dos" / "fotos" / "sol.jpg", 300, viejo);
    archivo(base / "dos" / "musica.mp3", 1000, viejo);
    archivo(base / "dos" / "notas.txt", 10, viejo);  // la misma, más antigua: se queda la de «uno»

    TTCatalog* c = tt_open((base / "c.db").u8string().c_str());
    CHECK(c != nullptr);
    CHECK(tt_undo_enable(c, (base / "c.db.deshacer").u8string().c_str(), 5) == 0);
    const int64_t u1 = tt_scan_add(c, (base / "uno").u8string().c_str(), "Uno", -1);
    const int64_t u2 = tt_scan_add(c, (base / "dos").u8string().c_str(), "Dos", -1);
    CHECK(u1 > 0 && u2 > 0);

    CHECK(tt_undo_begin(c, "Juntar") == 0);
    const auto r = take(tt_merge_unit(c, c, u2, -1, u1));
    CHECK(tiene(r, "\"added\":2"));
    CHECK(tiene(r, "\"replaced\":1"));
    CHECK(tiene(r, "\"kept\":1"));
    // Una sola «playa» en «Uno», la de 800 bytes, dentro de su carpeta «Fotos» (no se crea otra «fotos»).
    const auto playa = take(tt_search(c, "playa", u1, -1, nullptr, 0, 10));
    CHECK(cuantas(playa, "\"id\":") == 1);
    CHECK(tiene(playa, "\"size\":800"));
    CHECK(cuantas(take(tt_search(c, "fotos", u1, -1, nullptr, 0, 10)), "\"id\":") == 1);
    CHECK(tiene(take(tt_search(c, "sol", u1, -1, nullptr, 0, 10)), "sol.jpg"));
    CHECK(tiene(take(tt_search(c, "notas", u1, -1, nullptr, 0, 10)), "\"size\":40"));
    // Lo usado se pone al día: 800 + 300 + 1000 + 40.
    CHECK(tiene(take(tt_units(c)), "\"used\":2140"));
    // «Dos» no cambia.
    CHECK(tiene(take(tt_search(c, "musica", u2, -1, nullptr, 0, 10)), "musica.mp3"));

    // Deshacer lo deja como estaba.
    CHECK(take(tt_undo(c)) == "Juntar");
    CHECK(tiene(take(tt_search(c, "playa", u1, -1, nullptr, 0, 10)), "\"size\":500"));
    CHECK(take(tt_search(c, "musica", u1, -1, nullptr, 0, 10)).find("musica.mp3") == std::string::npos);

    // Solo una carpeta: su contenido va a la raíz de la unidad.
    const auto fotos = take(tt_search(c, "fotos", u2, -1, nullptr, 0, 10));
    const int64_t carpeta = std::stoll(fotos.substr(fotos.find("\"id\":") + 5));
    const auto r2 = take(tt_merge_unit(c, c, u2, carpeta, u1));
    CHECK(tiene(r2, "\"added\":2"));  // PLAYA.jpg y sol.jpg (en la raíz de «Uno» no había ninguna)
    CHECK(tt_merge_unit(c, c, u1, -1, u1) == nullptr);  // consigo misma, no
    CHECK(tt_merge_unit(c, c, u2, 999999, u1) == nullptr);

    // Dentro de una carpeta de la unidad de destino: todo «Dos» va a parar a «Uno/Fotos».
    const auto fotos1 = take(tt_search(c, "fotos", u1, -1, nullptr, 0, 10));
    const int64_t cf1 = std::stoll(fotos1.substr(fotos1.find("\"id\":") + 5));
    const auto r3 = take(tt_merge_into(c, c, u2, -1, u1, cf1));
    CHECK(tiene(r3, "\"added\":4"));  // fotos/PLAYA.jpg, fotos/sol.jpg, musica.mp3 y notas.txt, todo nuevo allí
    CHECK(tiene(take(tt_search(c, "musica", u1, -1, nullptr, 0, 10)), "Fotos"));
    CHECK(tt_merge_into(c, c, u1, -1, u1, cf1) == nullptr);   // una unidad dentro de sí misma, no
    CHECK(tt_merge_into(c, c, u1, cf1, u1, cf1) == nullptr);  // una carpeta dentro de sí misma, no
    CHECK(tt_merge_into(c, c, u2, -1, u1, 999999) == nullptr);

    // Entre dos catálogos.
    TTCatalog* k = tt_open((base / "k.db").u8string().c_str());
    const int64_t ku = tt_scan_add(k, (base / "uno").u8string().c_str(), "Uno", -1);
    CHECK(tiene(take(tt_merge_unit(c, k, u2, -1, ku)), "\"added\":2"));
    CHECK(tiene(take(tt_search(k, "musica", ku, -1, nullptr, 0, 10)), "musica.mp3"));
    tt_close(k);
    tt_close(c);
    fs::remove_all(base);
    if (failures) return 1;
    std::cout << "juntar: todo bien\n";
    return 0;
}
