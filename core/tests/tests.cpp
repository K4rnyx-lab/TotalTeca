// TotalTeca 2026 – pruebas automáticas del núcleo.
// Se ejecutan en cada compilación de GitHub (Windows, Linux, macOS).
#include <cstdio>
#include <iostream>
#include <string>

#include "totalteca/ruta.hpp"
#include "totalteca/archive.hpp"
#include "totalteca/collection.hpp"
#include "totalteca/hashing.hpp"
#include "totalteca/catalog.hpp"
#include "totalteca/query.hpp"
#include "totalteca/report.hpp"
#include "totalteca/scanner.hpp"

#include <filesystem>
#include <fstream>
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

    // Orden natural (pedido por el usuario): 2 antes que 10; 1 = 01 (desempata por los bytes); sin mayúsculas.
    CHECK(natural_less("Pista 2", "Pista 10"));
    CHECK(natural_less("CD 9", "cd 10"));
    CHECK(natural_compare("01 - Uno", "1 - Uno") != 0);
    CHECK(natural_less("1 - Uno", "02 - Dos") && natural_less("01 - Uno", "2 - Dos"));
    CHECK(natural_less("Disco 007", "Disco 8"));
    CHECK(natural_less("abc", "ABD") && natural_compare("Abc", "abc") != 0);
    CHECK(natural_less("Vol 2", "Vol 2 extra"));
    {
        Catalog cat("tt_test_natural.ttc");
        for (const char* n : {"Pendrive 10", "pendrive 2", "Pendrive 01", "Pendrive 1b"}) {
            Group g;
            g.name = n;
            cat.add_group(g);
        }
        std::vector<std::string> orden;
        for (auto& g : cat.groups()) orden.push_back(g.name);
        CHECK(orden == (std::vector<std::string>{"Pendrive 01", "Pendrive 1b", "pendrive 2", "Pendrive 10"}));
    }
    std::remove("tt_test_natural.ttc");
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
        o.query = "espanol";  // carpeta y archivo: la ruta guardada por carpeta es la misma que path_of
        for (auto& h : cat.search(o)) CHECK_EQ(h.path, cat.path_of(h.entry.id));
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
        // Sin texto: solo por extensión o tamaño (búsquedas guardadas como «todos los .flac»).
        o.query = "  ";
        CHECK_EQ(cat.search(o).size(), size_t(1));
        o.extensions.clear();
        o.min_size = 300;
        CHECK_EQ(cat.search(o).size(), size_t(2));
        o.min_size.reset();
        bool sin_nada = false;  // sin texto ni filtros sigue siendo un error
        try {
            cat.search(o);
        } catch (const std::exception&) {
            sin_nada = true;
        }
        CHECK(sin_nada);

        // Guardar comprimido y volver a abrir.
        save_catalog_as(cat, "tt_test.ttcz", SaveFormat::Compressed);
        CHECK(is_compressed_catalog("tt_test.ttcz"));
        // Rutas con tildes y eñes (en Windows fallaban al abrir el archivo con la página ANSI).
        const std::string con_tildes = "tt_test_cat\xC3\xA1logo_\xC3\xB1" "and\xC3\xBA.tteca";
        save_catalog_as(cat, con_tildes, SaveFormat::Compressed);
        CHECK(is_compressed_catalog(con_tildes));
        decompress_catalog(con_tildes, "tt_test_cat\xC3\xA1logo_abierto.ttc");
        {
            Catalog t("tt_test_cat\xC3\xA1logo_abierto.ttc");
            CHECK_EQ(t.stats().files, 2);
        }
        for (const char* f : {"tt_test_cat\xC3\xA1logo_abierto.ttc", "tt_test_cat\xC3\xA1logo_abierto.ttc-wal",
                              "tt_test_cat\xC3\xA1logo_abierto.ttc-shm"})
            std::filesystem::remove(ruta_utf8(f));
        std::filesystem::remove(ruta_utf8(con_tildes));
    }
    {
        // Formato actual: zstd ("TTCZ0002") y sin índice de búsqueda dentro.
        std::ifstream f("tt_test.ttcz", std::ios::binary);
        char cab[8] = {};
        f.read(cab, 8);
        CHECK(std::string(cab, 8) == "TTCZ0002");
    }
    decompress_catalog("tt_test.ttcz", "tt_test_abierto.ttc");
    {
        // Al abrir se rehace el índice: las búsquedas dan lo mismo que antes de guardar.
        Catalog again("tt_test_abierto.ttc");
        CHECK_EQ(again.stats().files, 2);
        SearchOptions o;
        o.query = "espanol";
        CHECK_EQ(again.search(o).size(), size_t(2));
        o.query = "wemb";
        CHECK_EQ(again.search(o).size(), size_t(1));
    }
    for (const char* f : {"tt_test_catalogo.ttc", "tt_test_catalogo.ttc-wal", "tt_test_catalogo.ttc-shm",
                          "tt_test.ttcz", "tt_test_abierto.ttc", "tt_test_abierto.ttc-wal",
                          "tt_test_abierto.ttc-shm"})
        std::remove(f);
}

static void test_report_text() {
    // "Canción de la Niña" en UTF-8
    const std::string s = "Canci\xC3\xB3n de la Ni\xC3\xB1" "a";
    CHECK_EQ(strip_marks(s, AccentMode::NoAccents), std::string("Cancion de la Ni\xC3\xB1" "a"));
    CHECK_EQ(strip_marks(s, AccentMode::NoMarks), std::string("Cancion de la Nina"));
    CHECK_EQ(strip_marks(s, AccentMode::NoMarks, EnyeAs::NY), std::string("Cancion de la Ninya"));
    CHECK_EQ(apply_case(s, CaseMode::Upper), std::string("CANCI\xC3\x93N DE LA NI\xC3\x91" "A"));
    CHECK_EQ(apply_case("hola mundo", CaseMode::Title), std::string("Hola Mundo"));
    CHECK_EQ(apply_case("HOLA MUNDO", CaseMode::Sentence), std::string("Hola mundo"));
    CHECK_EQ(format_date(1798675200, "dd/mm/aaaa"), std::string("31/12/2026"));
    CHECK_EQ(format_date(1798675200, "aaaammdd"), std::string("20261231"));
    CHECK_EQ(format_date(1798675200, "ddmmaa"), std::string("311226"));
    CHECK_EQ(type_label("flac"), std::string("Audio FLAC"));
    CHECK_EQ(type_label("", true), std::string("Carpeta"));

    ReportTable t;
    t.title = "Prueba";
    t.headers = {"Nombre", "Tama\xC3\xB1o"};
    t.rows = {{"a;b", "1 KB"}};
    auto csv = render_report(t, ReportFormat::Csv);
    CHECK(csv.rfind("\xEF\xBB\xBF", 0) == 0);           // BOM para Excel
    CHECK(csv.find("\"a;b\"") != std::string::npos);    // separador escapado
    auto html = render_report(t, ReportFormat::Html);
    CHECK(html.find("charset=\"utf-8\"") != std::string::npos);  // el fallo del HTML de CD Bank
    auto rtf = render_report(t, ReportFormat::Rtf);
    CHECK(rtf.find("\\u241?") != std::string::npos);    // ñ en RTF
    CHECK(rtf.find("\\landscape") == std::string::npos);  // hoja en vertical
    ReportTable ancha = t;
    ancha.headers = {"Nombre", "Carpeta", "Unidad", "Grupo", "Tipo", "Tama\xC3\xB1o", "Fecha", "Artista"};
    ancha.rows = {{"a", "b", "c", "d", "e", "f", "g", "h"}};
    CHECK(render_report(ancha, ReportFormat::Rtf).find("\\landscape") == std::string::npos);  // siempre vertical
    CHECK(render_report(ancha, ReportFormat::Rtf).find("\\paperw11906") != std::string::npos);  // A4
}

static void test_scanner() {
    namespace fs = std::filesystem;
    fs::path base = fs::temp_directory_path() / "tt_prueba_usb";
    fs::remove_all(base);
    fs::create_directories(base / "FAMILIA" / "fotos");
    fs::create_directories(base / "Musica");
    std::ofstream(base / "FAMILIA" / "fotos" / "boda.jpg") << std::string(500, 'x');
    std::ofstream(base / "Musica" / "01.flac") << std::string(300, 'x');
    // Carpetas del sistema: no se leen salvo que se pida.
    fs::create_directories(base / "System Volume Information");
    std::ofstream(base / "System Volume Information" / "x.dat") << "x";
    {
        ScanOptions con;
        con.include_system = true;
        CHECK_EQ(scan(base.string(), con).entries.size(), size_t(7));
        fs::remove_all(base / "System Volume Information");
        fs::create_directories(base / "System Volume Information");
        std::ofstream(base / "System Volume Information" / "x.dat") << "x";
    }
    const std::string cat_path = "tt_test_scan.ttc";
    std::remove(cat_path.c_str());
    {
        Catalog cat(cat_path);
        auto whole = scan(base.string());
        CHECK_EQ(whole.entries.size(), size_t(5));
        int64_t u1 = add_scan_as_unit(cat, whole, "USB");
        CHECK_EQ(cat.stats().files, 2);

        // Leer otra vez sin cambiar nada no debe dar «modificados» (antes la fecha bailaba un segundo).
        for (int i = 0; i < 20; ++i) {
            auto otra = plan_update(cat, u1, scan(base.string()));
            CHECK_EQ(otra.modified, 0);
            CHECK_EQ(otra.added + otra.removed, 0);
        }

        // Catalogar solo una carpeta NO sustituye la unidad completa (fallo de CD Bank).
        auto part = scan((base / "FAMILIA").string());
        CHECK_EQ(find_matching_unit(cat, part), int64_t(0));
        CHECK_EQ(units_on_same_volume(cat, part).size(), size_t(1));
        add_scan_as_unit(cat, part, "FAMILIA");
        CHECK_EQ(cat.stats().units, 2);
        CHECK_EQ(cat.stats().files, 3);

        // Actualizar la unidad completa tras borrar una carpeta.
        fs::remove_all(base / "Musica");
        std::ofstream(base / "FAMILIA" / "fotos" / "viaje.jpg") << std::string(700, 'x');
        auto again = scan(base.string());
        CHECK_EQ(find_matching_unit(cat, again), u1);
        auto plan = plan_update(cat, u1, again);
        CHECK_EQ(plan.added, 1);
        CHECK_EQ(plan.removed, 2);
        CHECK(!plan.scope_mismatch);
        // Las huellas de los archivos que no cambian deben sobrevivir a la actualización.
        compute_unit_hashes(cat, u1, base.string(), {});
        // Un alias puesto a mano debe sobrevivir a la actualización.
        for (auto& e : cat.unit_entries(u1))
            if (e.name == "boda.jpg") add_alias(cat, e.id, "Fotos de la boda");
        apply_update(cat, u1, again);
        SearchOptions o;
        o.query = "fotos boda";
        CHECK_EQ(cat.search(o).size(), size_t(1));
        {
            auto rep = verify_unit(cat, u1, base.string(), {});
            CHECK_EQ(rep.ok.size(), size_t(1));          // boda.jpg conserva su huella
            CHECK_EQ(rep.not_hashed.size(), size_t(1));  // viaje.jpg es nuevo
        }
        o.query = "viaje";
        CHECK_EQ(cat.search(o).size(), size_t(1));  // solo en «USB»: «FAMILIA» no se ha actualizado
        o.query = "flac";
        CHECK_EQ(cat.search(o).size(), size_t(0));

        // Aviso al sustituir casi todo por casi nada.
        auto small = scan((base / "FAMILIA" / "fotos").string());
        auto p2 = plan_update(cat, u1, small);
        CHECK(p2.scope_mismatch);
        CHECK(!p2.warning.empty());
    }
    for (const char* f : {"tt_test_scan.ttc", "tt_test_scan.ttc-wal", "tt_test_scan.ttc-shm"}) std::remove(f);
    fs::remove_all(base);
}

// Informe por unidades: ordenado por grupo, «Sin grupo» escrito y sin «0 B» si no se sabe la capacidad.
static void test_report_units_grupos() {
    const std::string path = "tt_test_informe_unidades.ttc";
    std::remove(path.c_str());
    {
        Catalog cat(path);
        Group g;
        g.name = "Archivo";
        int64_t ga = cat.add_group(g);
        g.name = "CD de audio";
        int64_t gc = cat.add_group(g);
        auto unidad = [&](const char* n, int64_t cap, std::optional<int64_t> grupo) {
            Unit u;
            u.name = n;
            u.capacity = cap;
            u.used = cap ? cap / 2 : 500;
            u.free_space = cap / 2;
            int64_t id = cat.add_unit(u);
            if (grupo) cat.add_unit_to_group(id, *grupo);
        };
        unidad("A disco", 1000, ga);
        unidad("B suelta", 1000, std::nullopt);
        unidad("C disco", 1000, ga);
        unidad("D musica", 0, gc);
        TextOptions txt;
        auto t = report_units(cat, {}, txt);
        CHECK_EQ(t.rows.size(), size_t(4));
        // Archivo (A, C), CD de audio (D), Sin grupo (B) al final; el grupo solo en su primera fila.
        CHECK_EQ(t.rows[0][1], std::string("A disco"));
        CHECK_EQ(t.rows[0][0], std::string("Archivo"));
        CHECK_EQ(t.rows[1][1], std::string("C disco"));
        CHECK_EQ(t.rows[1][0], std::string(""));
        CHECK_EQ(t.rows[2][0], std::string("CD de audio"));
        CHECK_EQ(t.rows[2][5], std::string(""));  // capacidad desconocida
        CHECK_EQ(t.rows[2][7], std::string(""));  // libre
        CHECK_EQ(t.rows[3][0], std::string("Sin grupo"));
        CHECK_EQ(t.rows[3][1], std::string("B suelta"));
        auto e = report_space(cat, txt);
        bool vacia = false;
        for (auto& r : e.rows)
            if (r[0] == "D musica") vacia = r[1].empty() && r[3].empty();
        CHECK(vacia);
    }
    std::remove(path.c_str());
}

int main() {
    test_text();
    test_query();
    test_report_text();
    try {
        test_report_units_grupos();
    } catch (const std::exception& e) {
        ++failures;
        std::cerr << "FALLO excepción (informe por unidades): " << e.what() << "\n";
    }
    try {
        test_scanner();
    } catch (const std::exception& e) {
        ++failures;
        std::cerr << "FALLO excepción (lectura): " << e.what() << "\n";
    }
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
