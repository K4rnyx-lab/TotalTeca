// TotalTeca 2026 – pruebas de etiquetas propias, valoración (estrellas) y notas de unidades.
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <iterator>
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

static bool has(const std::string& s, const std::string& what) { return s.find(what) != std::string::npos; }

// El objeto JSON (sin anidar más allá de listas de números) de la fila que tiene ese nombre.
static std::string obj_of(const std::string& json, const std::string& name) {
    size_t n = json.find("\"name\":\"" + name + "\"");
    if (n == std::string::npos) return "";
    size_t a = json.rfind('{', n);
    size_t b = json.find('}', n);
    return json.substr(a, b - a + 1);
}

static int64_t id_of(const std::string& json, const std::string& name) {
    std::string o = obj_of(json, name);
    if (o.empty()) return -1;
    return std::stoll(o.substr(o.find("\"id\":") + 5));
}

int main() {
    namespace fs = std::filesystem;
    fs::path base = fs::temp_directory_path() / "tt_etiquetas_usb";
    fs::remove_all(base);
    fs::create_directories(base / "Fotos" / "Viaje");
    std::ofstream(base / "Fotos" / "Viaje" / "playa.jpg") << std::string(500, 'x');
    std::ofstream(base / "Fotos" / "retrato.jpg") << std::string(200, 'x');
    std::ofstream(base / "notas.txt") << "hola";
    const std::string b8 = base.u8string();
    const char* path = "tt_etiquetas.ttc";
    const char* path2 = "tt_etiquetas_2.ttc";
    std::remove(path);
    std::remove(path2);

    TTCatalog* c = tt_open(path);
    CHECK(c != nullptr);
    int64_t uid = tt_scan_add(c, b8.c_str(), "USB", -1);
    CHECK(uid > 0);
    auto roots = take(tt_children(c, uid, -1));
    int64_t fotos = id_of(roots, "Fotos"), notas = id_of(roots, "notas.txt");
    CHECK(fotos > 0 && notas > 0);
    auto en_fotos = take(tt_children(c, uid, fotos));
    int64_t viaje = id_of(en_fotos, "Viaje"), retrato = id_of(en_fotos, "retrato.jpg");
    CHECK(viaje > 0 && retrato > 0);
    // Sin marcas al principio.
    CHECK(has(obj_of(roots, "notas.txt"), "\"rating\":0,\"tags\":[]"));
    CHECK(has(take(tt_units(c)), "\"rating\":0,\"tags\":[]"));

    // Crear etiquetas: el nombre no se repite (sin distinguir mayúsculas) ni puede ir vacío.
    int64_t fav = tt_tag_add(c, "Favoritos", 0xFFF59E0B);
    int64_t rev = tt_tag_add(c, "  Revisar ", 0);
    CHECK(fav > 0 && rev > 0);
    CHECK(tt_tag_add(c, "favoritos", 0) == -1);
    CHECK(tt_tag_add(c, "   ", 0) == -1);
    auto tags = take(tt_tags(c));
    CHECK(has(tags, "\"name\":\"Revisar\""));  // sin espacios
    CHECK(has(tags, "\"color\":" + std::to_string(0xFFF59E0BLL)));

    // Varias a la vez: la unidad, una carpeta y un archivo.
    const std::string items = "unit " + std::to_string(uid) + "\nentry " + std::to_string(fotos) + "\nfile " +
                              std::to_string(notas) + "\n";
    CHECK(tt_set_tag(c, items.c_str(), fav, 1) == 0);
    CHECK(tt_set_tag(c, items.c_str(), fav, 1) == 0);  // repetir no duplica
    CHECK(tt_set_tag(c, ("entry " + std::to_string(notas)).c_str(), rev, 1) == 0);
    CHECK(tt_set_rating(c, items.c_str(), 4) == 0);
    CHECK(tt_set_rating(c, ("entry " + std::to_string(retrato)).c_str(), 2) == 0);
    CHECK(tt_set_rating(c, items.c_str(), 6) == -1);
    CHECK(tt_set_tag(c, items.c_str(), 9999, 1) == -1);
    CHECK(tt_set_tag(c, "cosa 3", fav, 1) == -1);
    roots = take(tt_children(c, uid, -1));
    CHECK(has(obj_of(roots, "Fotos"), "\"rating\":4,\"tags\":[" + std::to_string(fav) + "]"));
    CHECK(has(obj_of(roots, "notas.txt"),
              "\"rating\":4,\"tags\":[" + std::to_string(fav) + "," + std::to_string(rev) + "]"));
    CHECK(has(take(tt_entry(c, notas)), "\"tags\":[" + std::to_string(fav) + "," + std::to_string(rev) + "]"));
    auto units = take(tt_units(c));
    CHECK(has(units, "\"rating\":4,\"tags\":[" + std::to_string(fav) + "]"));
    tags = take(tt_tags(c));
    CHECK(has(obj_of(tags, "Favoritos"), "\"uses\":3"));

    // Notas de la unidad (es su «description»).
    CHECK(tt_unit_set_notes(c, uid, "Caja azul\nVarias líneas") == 0);
    CHECK(has(take(tt_units(c)), "\"description\":\"Caja azul\\nVarias líneas\""));
    CHECK(tt_unit_set_notes(c, 9999, "x") == -1);

    // Búsqueda por etiqueta y por estrellas, también sin texto.
    auto r = take(tt_search_marks(c, "", -1, -1, nullptr, 0, 100, -1, -1, std::to_string(fav).c_str(), 0));
    CHECK(has(r, "\"name\":\"Fotos\"") && has(r, "\"name\":\"notas.txt\"") && !has(r, "retrato"));
    r = take(tt_search_marks(c, "", -1, -1, nullptr, 0, 100, -1, -1,
                             (std::to_string(fav) + "," + std::to_string(rev)).c_str(), 0));
    CHECK(has(r, "notas.txt") && !has(r, "\"name\":\"Fotos\""));
    r = take(tt_search_marks(c, "", -1, -1, nullptr, 0, 100, -1, -1, nullptr, 2));
    CHECK(has(r, "retrato.jpg") && has(r, "notas.txt") && !has(r, "playa"));
    r = take(tt_search_marks(c, "", -1, -1, nullptr, 0, 100, -1, -1, nullptr, 3));
    CHECK(!has(r, "retrato.jpg") && has(r, "notas.txt"));
    r = take(tt_search_marks(c, "jpg", -1, -1, nullptr, 0, 100, -1, -1, nullptr, 1));
    CHECK(has(r, "retrato.jpg") && !has(r, "playa.jpg") && has(r, "\"rating\":2"));
    r = take(tt_search_marks(c, "notas", -1, -1, nullptr, 1, 100, -1, -1, std::to_string(rev).c_str(), 0));
    CHECK(has(r, "notas.txt"));
    // La búsqueda de siempre sigue igual.
    r = take(tt_search_ex(c, "jpg", -1, -1, nullptr, 0, 100, -1, -1));
    CHECK(has(r, "retrato.jpg") && has(r, "playa.jpg"));

    // Al volver a leer la unidad se conservan valoración, etiquetas y comentario (por ruta).
    CHECK(tt_set_comment(c, retrato, "La buena") == 0);
    std::ofstream(base / "nuevo.txt") << "nuevo";
    CHECK(tt_scan_update(c, b8.c_str(), uid) == 0);
    roots = take(tt_children(c, uid, -1));
    CHECK(id_of(roots, "nuevo.txt") > 0);
    CHECK(has(obj_of(roots, "notas.txt"),
              "\"rating\":4,\"tags\":[" + std::to_string(fav) + "," + std::to_string(rev) + "]"));
    fotos = id_of(roots, "Fotos");
    en_fotos = take(tt_children(c, uid, fotos));
    CHECK(has(obj_of(en_fotos, "retrato.jpg"), "\"comment\":\"La buena\""));
    CHECK(has(obj_of(en_fotos, "retrato.jpg"), "\"rating\":2"));
    CHECK(has(take(tt_units(c)), "\"rating\":4,\"tags\":[" + std::to_string(fav) + "]"));

    // Copiar a otro catálogo: las etiquetas se crean allí por nombre y color, y se llevan las estrellas.
    TTCatalog* d = tt_open(path2);
    CHECK(d != nullptr);
    int64_t otra = tt_tag_add(d, "Otra", 0);
    int64_t rev_d = tt_tag_add(d, "REVISAR", 0x11223344);  // ya existe: se usa esa
    CHECK(otra > 0 && rev_d > 0);
    int64_t nu = tt_copy_unit(c, d, uid, -1, -1, nullptr);
    CHECK(nu > 0);
    auto dtags = take(tt_tags(d));
    int64_t fav_d = id_of(dtags, "Favoritos");
    CHECK(fav_d > 0 && has(obj_of(dtags, "Favoritos"), "\"color\":" + std::to_string(0xFFF59E0BLL)));
    CHECK(!has(dtags, "\"name\":\"Revisar\""));
    auto droots = take(tt_children(d, nu, -1));
    CHECK(has(obj_of(droots, "notas.txt"),
              "\"rating\":4,\"tags\":[" + std::to_string(rev_d) + "," + std::to_string(fav_d) + "]"));
    CHECK(has(take(tt_units(d)), "\"rating\":4,\"tags\":[" + std::to_string(fav_d) + "]"));
    // Copiar solo una carpeta: la nueva unidad lleva la valoración y las etiquetas de la carpeta.
    CHECK(tt_set_rating(c, ("entry " + std::to_string(fotos)).c_str(), 5) == 0);
    int64_t nf = tt_copy_unit(c, d, uid, fotos, -1, "Solo fotos");
    CHECK(nf > 0);
    auto du = take(tt_units(d));
    CHECK(has(obj_of(du, "Solo fotos"), "\"rating\":5,\"tags\":[" + std::to_string(fav_d) + "]"));
    auto en_solo = take(tt_children(d, nf, -1));
    CHECK(has(obj_of(en_solo, "retrato.jpg"), "\"rating\":2"));

    // Los informes llevan las columnas «Valoración» y «Etiquetas» cuando se usan.
    {
        auto leer = [](const char* f) {
            std::ifstream in(f, std::ios::binary);
            return std::string((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
        };
        CHECK(tt_report(c, "lista", "csv", "tt_etiquetas_lista.csv", uid, -1, 0) == 0);
        auto csv = leer("tt_etiquetas_lista.csv");
        CHECK(has(csv, "Valoración") && has(csv, "Etiquetas") && has(csv, "\xE2\x98\x85\xE2\x98\x85\xE2\x98\x85\xE2\x98\x85\xE2\x98\x86"));
        CHECK(has(csv, "Favoritos, Revisar"));
        CHECK(tt_report(c, "unidades", "csv", "tt_etiquetas_unidades.csv", -1, -1, 0) == 0);
        CHECK(has(leer("tt_etiquetas_unidades.csv"), "Valoración"));
        std::remove("tt_etiquetas_lista.csv");
        std::remove("tt_etiquetas_unidades.csv");
    }
    tt_close(d);

    // Cambiar nombre y color; no se puede usar el nombre de otra.
    CHECK(tt_tag_update(c, rev, "Pendiente", 0xFF0000FF) == 0);
    CHECK(tt_tag_update(c, rev, "favoritos", 0) == -1);
    CHECK(has(take(tt_tags(c)), "\"name\":\"Pendiente\",\"color\":" + std::to_string(0xFF0000FFLL)));
    // Quitar una etiqueta de varios a la vez.
    CHECK(tt_set_tag(c, ("entry " + std::to_string(notas)).c_str(), fav, 0) == 0);
    // Eliminar una etiqueta la quita de todo.
    CHECK(tt_tag_delete(c, fav) == 0);
    CHECK(tt_tag_delete(c, fav) == -1);
    CHECK(has(take(tt_units(c)), "\"rating\":4,\"tags\":[]"));
    roots = take(tt_children(c, uid, -1));
    CHECK(has(obj_of(roots, "Fotos"), "\"rating\":5,\"tags\":[]"));
    // Borrar la unidad borra también sus enlaces a etiquetas.
    CHECK(tt_delete_unit(c, uid) == 0);
    CHECK(has(take(tt_tags(c)), "\"uses\":0"));
    // Sin nada valorado ni etiquetado, el informe no lleva esas columnas.
    CHECK(tt_report(c, "unidades", "csv", "tt_etiquetas_unidades.csv", -1, -1, 0) == 0);
    {
        std::ifstream in("tt_etiquetas_unidades.csv", std::ios::binary);
        std::string csv((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
        CHECK(has(csv, "Unidad") && !has(csv, "Valoración"));
    }
    std::remove("tt_etiquetas_unidades.csv");
    CHECK(tt_save_as(c, "tt_etiquetas_copia.ttc", 0) == 0);
    tt_close(c);

    std::remove(path);
    std::remove(path2);
    std::remove("tt_etiquetas_copia.ttc");
    fs::remove_all(base);
    if (failures) std::cerr << failures << " fallos\n";
    else std::cout << "Etiquetas, valoración y notas: todo bien\n";
    return failures ? 1 : 0;
}
