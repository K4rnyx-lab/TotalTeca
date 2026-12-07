// TotalTeca 2026 – pruebas automáticas del núcleo.
// Se ejecutan en cada compilación de GitHub (Windows, Linux, macOS).
#include <cstdio>
#include <iostream>
#include <string>

#include "totalteca/archive.hpp"
#include "totalteca/catalog.hpp"
#include "totalteca/query.hpp"
#include "totalteca/text.hpp"

using namespace totalteca;

static int failures = 0;

#define CHECK(cond)                                                              \
    do {                                                                         \
        if (!(cond)) {                                                           \
            ++failures;                                                          \
            std::cerr << "FALLO " << __FILE__ << ":" << __LINE__ << "  " #cond "\n"; \
        }                                                                        \
    } while (0)

#define CHECK_EQ(a, b)                                                                      \
    do {                                                                                    \
        auto va = (a);                                                                      \
        auto vb = (b);                                                                      \
        if (!(va == vb)) {                                                                  \
            ++failures;                                                                     \
            std::cerr << "FALLO " << __FILE__ << ":" << __LINE__ << "  " #a " = [" << va    \
                      << "] esperado [" << vb << "]\n";                                     \
        }                                                                                   \
    } while (0)

static void test_text() {
    CHECK_EQ(human_size(0), std::string("0 B"));
    CHECK_EQ(human_size(512), std::string("512 B"));
    CHECK_EQ(human_size(1'094'680'942'000LL), std::string("1,09 TB"));
    CHECK_EQ(human_size(57'600'000'000LL), std::string("57,6 GB"));
    CHECK_EQ(human_size(16'910'114'843'958LL, SizeBase::Binary), std::string("15,4 TB"));
    CHECK_EQ(group_thousands(2515553), std::string("2.515.553"));
    CHECK_EQ(extension_of("Foto.JPG"), std::string("jpg"));
    CHECK_EQ(extension_of("README"), std::string(""));
    CHECK_EQ(extension_of(".oculto"), std::string(""));
    // "Léame" en Windows-1252: L, 0xE9, a, m, e
    CHECK_EQ(cp1252_to_utf8(std::string("L\xE9" "ame")), std::string("L\xC3\xA9" "ame"));
    CHECK_EQ(cp1252_to_utf8(std::string("\x80")), std::string("\xE2\x82\xAC"));  // €
}

static void test_query() {
    CHECK_EQ(to_fts5("wembley live"), std::string("\"wembley\"* AND \"live\"*"));
    CHECK_EQ(to_fts5("\"live at wembley\""), std::string("\"live at wembley\""));
    CHECK_EQ(to_fts5("queen O beatles"), std::string("(\"queen\"* OR \"beatles\"*)"));
    CHECK_EQ(to_fts5("queen -greatest"), std::string("(\"queen\"*) NOT \"greatest\"*"));
    CHECK_EQ(to_fts5("conci*"), std::string("\"conci\"*"));
    bool threw = false;
    try {
        to_fts5("-solo");
    } catch (const QueryError&) {
        threw = true;
    }
    CHECK(threw);
}

static void test_catalog() {
    const std::string path = "tt_test_catalogo.ttc";
    std::remove(path.c_str());
    {
        Catalog cat(path);
        cat.begin();
        Group g;
        g.name = "Catálogo de pruebas";
        int64_t gid = cat.add_group(g);
        Unit u;
        u.name = "MEMORIA";
        u.serial = "1234ABCD";
        u.used = 1000;
        int64_t uid = cat.add_unit(u);
        cat.add_unit_to_group(uid, gid);

        int64_t id = cat.next_entry_id();
        Entry dir;
        dir.id = id;
        dir.unit_id = uid;
        dir.is_dir = true;
        dir.name = "Música en Español";
        cat.add_entry(dir);
        Entry f1;
        f1.id = id + 1;
        f1.unit_id = uid;
        f1.parent_id = id;
        f1.name = "Super Mario 64 (Español).zip";
        f1.ext = extension_of(f1.name);
        f1.size = 600;
        cat.add_entry(f1);
        Entry f2 = f1;
        f2.id = id + 2;
        f2.parent_id.reset();
        f2.name = "Live at Wembley 1986.flac";
        f2.ext = extension_of(f2.name);
        f2.size = 400;
        cat.add_entry(f2);
        cat.rebuild_search_index();
        cat.commit();

        auto st = cat.stats();
        CHECK_EQ(st.units, 1);
        CHECK_EQ(st.files, 2);
        CHECK_EQ(st.folders, 1);
        CHECK_EQ(st.bytes, 1000);
        CHECK_EQ(cat.units_in_group(gid).size(), size_t(1));

        SearchOptions o;
        o.query = "espanol";  // sin tilde encuentra "Español" y "Española"
        CHECK_EQ(cat.search(o).size(), size_t(2));
        o.query = "\"super mario 64\"";
        auto hits = cat.search(o);
        CHECK_EQ(hits.size(), size_t(1));
        if (!hits.empty())
            CHECK_EQ(hits[0].path, std::string("MEMORIA:\\Música en Español\\Super Mario 64 (Español).zip"));
        o.query = "wemb";  // inicio de palabra
        CHECK_EQ(cat.search(o).size(), size_t(1));
        o.query = "espanol";
        o.folders = false;
        CHECK_EQ(cat.search(o).size(), size_t(1));
        o.folders = true;
        o.within_folder = id;  // solo dentro de la carpeta
        o.query = "zip O flac";
        CHECK_EQ(cat.search(o).size(), size_t(1));
        o.within_folder.reset();
        o.extensions = {"flac"};
        CHECK_EQ(cat.search(o).size(), size_t(1));

        // Guardar comprimido y volver a abrir.
        save_catalog_as(cat, "tt_test.ttcz", SaveFormat::Compressed);
        CHECK(is_compressed_catalog("tt_test.ttcz"));
    }
    decompress_catalog("tt_test.ttcz", "tt_test_abierto.ttc");
    {
        Catalog again("tt_test_abierto.ttc");
        CHECK_EQ(again.stats().files, 2);
    }
    for (const char* f : {"tt_test_catalogo.ttc", "tt_test_catalogo.ttc-wal", "tt_test_catalogo.ttc-shm",
                          "tt_test.ttcz", "tt_test_abierto.ttc", "tt_test_abierto.ttc-wal",
                          "tt_test_abierto.ttc-shm"})
        std::remove(f);
}

int main() {
    test_text();
    test_query();
    try {
        test_catalog();
    } catch (const std::exception& e) {
        ++failures;
        std::cerr << "FALLO excepción: " << e.what() << "\n";
    }
    if (failures) {
        std::cerr << failures << " prueba(s) fallida(s)\n";
        return 1;
    }
    std::cout << "Todas las pruebas del núcleo superadas\n";
    return 0;
}
