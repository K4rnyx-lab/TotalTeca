// TotalTeca 2026 – pruebas de deshacer y rehacer (tt_undo_*).
#include <cstdio>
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
    fs::path base = fs::temp_directory_path() / "tt_deshacer";
    fs::remove_all(base);
    fs::create_directories(base / "disco" / "Fotos");
    std::ofstream(base / "disco" / "Fotos" / "playa.jpg") << std::string(500, 'x');
    std::ofstream(base / "disco" / "notas.txt") << "hola";
    const std::string disco = (base / "disco").u8string();
    const std::string ruta = (base / "c.db").u8string();
    const std::string log = (base / "c.db.deshacer").u8string();

    TTCatalog* c = tt_open(ruta.c_str());
    CHECK(c != nullptr);
    CHECK(tt_undo_enable(c, log.c_str(), 3) == 0);
    CHECK(fs::exists(log));
    CHECK(tiene(take(tt_undo_state(c)), "\"undo_count\":0"));
    // Sin nada que deshacer: cadena vacía.
    CHECK(take(tt_undo(c)).empty());

    CHECK(tt_undo_begin(c, "Nuevo grupo") == 0);
    const int64_t g = tt_group_add(c, "Copias", -1);
    CHECK(g > 0);
    CHECK(tt_undo_begin(c, "Añadir unidad") == 0);
    const int64_t u = tt_scan_add(c, disco.c_str(), "Disco", g);
    CHECK(u > 0);
    CHECK(tiene(take(tt_search(c, "playa", -1, -1, nullptr, 0, 10)), "playa.jpg"));

    // Cambiar el nombre de un archivo (también su índice de búsqueda).
    const std::string hit = take(tt_search(c, "playa", -1, -1, nullptr, 0, 10));
    const auto p = hit.find("\"id\":");
    const int64_t foto = std::stoll(hit.substr(p + 5));
    CHECK(tt_undo_begin(c, "Cambiar nombre") == 0);
    CHECK(tt_rename(c, "entrada", foto, "verano.jpg") == 0);
    CHECK(tiene(take(tt_search(c, "verano", -1, -1, nullptr, 0, 10)), "verano.jpg"));
    CHECK(tiene(take(tt_undo_state(c)), "\"undo\":\"Cambiar nombre\""));

    // Eliminar la unidad (con todas sus carpetas y archivos, en cascada).
    CHECK(tt_undo_begin(c, "Eliminar «Disco»") == 0);
    CHECK(tt_delete_unit(c, u) == 0);
    CHECK(!tiene(take(tt_units(c)), "\"Disco\""));
    CHECK(take(tt_search(c, "verano", -1, -1, nullptr, 0, 10)) == "[]");

    // Deshacer: vuelve la unidad con su contenido, su grupo y su índice de búsqueda.
    CHECK(take(tt_undo(c)) == "Eliminar «Disco»");
    CHECK(tiene(take(tt_units(c)), "\"Disco\""));
    CHECK(tiene(take(tt_search(c, "verano", -1, -1, nullptr, 0, 10)), "verano.jpg"));
    CHECK(tiene(take(tt_groups(c)), "\"direct_units\":[" + std::to_string(u) + "]"));
    CHECK(tiene(take(tt_undo_state(c)), "\"redo\":\"Eliminar «Disco»\""));

    // Deshacer el cambio de nombre; rehacerlo; volver a deshacerlo.
    CHECK(take(tt_undo(c)) == "Cambiar nombre");
    CHECK(tiene(take(tt_search(c, "playa", -1, -1, nullptr, 0, 10)), "playa.jpg"));
    CHECK(take(tt_search(c, "verano", -1, -1, nullptr, 0, 10)) == "[]");
    CHECK(take(tt_redo(c)) == "Cambiar nombre");
    CHECK(tiene(take(tt_search(c, "verano", -1, -1, nullptr, 0, 10)), "verano.jpg"));
    CHECK(take(tt_search(c, "playa", -1, -1, nullptr, 0, 10)) == "[]");
    CHECK(take(tt_redo(c)) == "Eliminar «Disco»");
    CHECK(!tiene(take(tt_units(c)), "\"Disco\""));
    CHECK(take(tt_undo(c)) == "Eliminar «Disco»");
    CHECK(take(tt_undo(c)) == "Cambiar nombre");

    // Una acción nueva borra lo que se podía rehacer.
    CHECK(tt_undo_begin(c, "Valorar") == 0);
    CHECK(tt_set_rating(c, ("unit " + std::to_string(u)).c_str(), 4) == 0);
    const std::string st = take(tt_undo_state(c));
    CHECK(tiene(st, "\"redo_count\":0"));

    // Como mucho 3 pasos: «Nuevo grupo» se olvidó al eliminar (era el cuarto); quedan Añadir y Valorar.
    CHECK(tiene(st, "\"undo_count\":2"));
    CHECK(tt_undo_begin(c, "Grupo B") == 0);
    CHECK(tt_group_add(c, "B", -1) > 0);
    CHECK(tiene(take(tt_undo_state(c)), "\"undo_count\":3"));
    CHECK(take(tt_undo(c)) == "Grupo B");
    CHECK(take(tt_undo(c)) == "Valorar");
    CHECK(take(tt_undo(c)) == "Añadir unidad");
    CHECK(take(tt_units(c)) == "[]");
    CHECK(take(tt_search(c, "playa", -1, -1, nullptr, 0, 10)) == "[]");
    CHECK(take(tt_undo(c)).empty());  // «Nuevo grupo» ya se olvidó
    CHECK(tiene(take(tt_groups(c)), "\"Copias\""));
    // Y rehacer «Añadir unidad» la trae otra vez, con el índice.
    CHECK(take(tt_redo(c)) == "Añadir unidad");
    CHECK(tiene(take(tt_search(c, "playa", -1, -1, nullptr, 0, 10)), "playa.jpg"));

    // Una acción que falla no deja nada que deshacer.
    CHECK(tt_undo_begin(c, "Fallido") == 0);
    CHECK(tt_rename(c, "entrada", 999999, "x") != 0);
    CHECK(!tiene(take(tt_undo_state(c)), "Fallido"));

    // Una pista de CD de audio renombrada «01 - Título» (como hace MusicBrainz) sigue siendo «cda».
    {
        const std::string h = take(tt_search(c, "playa", -1, -1, nullptr, 0, 10));
        const int64_t e = std::stoll(h.substr(h.find("\"id\":") + 5));
        CHECK(tt_rename(c, "entrada", e, "Pista 01.cda") == 0);
        CHECK(tt_rename(c, "entrada", e, "01 - Mr. Blue Sky") == 0);
        CHECK(tiene(take(tt_search(c, "blue", -1, -1, nullptr, 0, 10)), "\"ext\":\"cda\""));
        CHECK(tt_rename(c, "entrada", e, "playa.jpg") == 0);
    }

    // Guardar no lleva las anotaciones; al cerrar se borra el archivo.
    const std::string copia = (base / "c.tteca").u8string();
    CHECK(tt_save_as(c, copia.c_str(), 1) == 0);
    tt_close(c);
    CHECK(!fs::exists(log));
    TTCatalog* d = tt_open_compressed(copia.c_str(), (base / "d.db").u8string().c_str());
    CHECK(d != nullptr);
    CHECK(tiene(take(tt_search(d, "playa", -1, -1, nullptr, 0, 10)), "playa.jpg"));
    tt_close(d);

    fs::remove_all(base);
    if (failures == 0) std::cout << "deshacer: todo bien\n";
    return failures ? 1 : 0;
}
