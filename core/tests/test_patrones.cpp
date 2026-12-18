// TotalTeca 2026 – pruebas del filtro de archivos como en Windows (*.mp3, -*.tmp…): patrones, Buscar,
// duplicados, estadísticas e informes «lista» y de lo seleccionado.
#include <cstdio>
#include <iostream>
#include <string>

#include "totalteca/analysis.hpp"
#include "totalteca/catalog.hpp"
#include "totalteca/patterns.hpp"
#include "totalteca/report.hpp"
#include "totalteca/stats.hpp"

using namespace totalteca;

static int failures = 0;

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
#define CHECK(c) CHECK_EQ(static_cast<bool>(c), true)

static void remove_db(const std::string& path) {
    std::remove(path.c_str());
    std::remove((path + "-wal").c_str());
    std::remove((path + "-shm").c_str());
}

static std::string nombres(const std::vector<SearchHit>& v) {
    std::string s;
    for (auto& h : v) s += (s.empty() ? "" : "|") + h.entry.name;
    return s;
}

static std::string columna0(const ReportTable& t) {
    std::string s;
    for (auto& r : t.rows) s += (s.empty() ? "" : "|") + r[0];
    return s;
}

int main() {
    // Patrones sueltos.
    CHECK(glob_match("*.mp3", "cancion.mp3"));
    CHECK(!glob_match("*.mp3", "cancion.mp3.txt"));
    CHECK(glob_match("*.mp?", "video.mp4"));
    CHECK(glob_match("canci?n*", "canción 1.flac"));  // ? = una letra aunque lleve tilde
    CHECK(glob_match("*", ""));
    {
        auto f = parse_name_filter("mp3, .FLAC;*.ogg -*.tmp \"mi foto*.jpg\"");
        CHECK_EQ(f.include.size(), size_t{4});
        CHECK_EQ(f.include[0], std::string("*.mp3"));
        CHECK_EQ(f.include[1], std::string("*.flac"));
        CHECK_EQ(f.include[3], std::string("mi foto*.jpg"));
        CHECK_EQ(f.exclude.size(), size_t{1});
        CHECK(f.matches("Canción.MP3"));
        CHECK(f.matches("Mi Foto de 2024.JPG"));
        CHECK(!f.matches("otra.jpg"));
        CHECK_EQ(f.describe(), std::string("*.mp3, *.flac, *.ogg, mi foto*.jpg; excepto *.tmp"));
        CHECK(parse_name_filter("*.*").matches("lo que sea"));
        CHECK(parse_name_filter("*.").matches("LEEME"));
        CHECK(!parse_name_filter("*.").matches("leeme.txt"));
    }
    {
        NameFilter f;
        CHECK_EQ(take_name_patterns("queen *.flac -*.tmp \"a*.b\" conci*", f), std::string("queen \"a*.b\" conci*"));
        CHECK_EQ(f.include.size(), size_t{1});
        CHECK_EQ(f.exclude.size(), size_t{1});
    }

    const std::string path = "tt_patrones.ttc";
    remove_db(path);
    {
        Catalog cat(path);
        Unit u;
        u.name = "DISCO1";
        const int64_t d1 = cat.add_unit(u);
        u.name = "DISCO2";
        const int64_t d2 = cat.add_unit(u);
        auto add = [&](int64_t unit, bool dir, const std::string& name, int64_t size,
                       std::optional<int64_t> parent = std::nullopt) {
            Entry e;
            e.id = cat.next_entry_id();
            e.unit_id = unit;
            e.parent_id = parent;
            e.is_dir = dir;
            e.name = name;
            e.ext = dir ? "" : extension_of(name);
            e.size = size;
            e.mtime = 1710000000;
            cat.add_entry(e);
            return e.id;
        };
        const int64_t musica = add(d1, true, "Música Queen", 0);
        add(d1, false, "Queen - Bohemian Rhapsody.FLAC", 30000000, musica);
        add(d1, false, "Queen - Bohemian Rhapsody.mp3", 5000000, musica);
        add(d1, false, "Queen - Notas.txt", 1000, musica);
        const int64_t fotos = add(d1, true, "Fotos", 0);
        add(d1, false, "Playa.jpg", 2000000, fotos);
        add(d1, false, "Playa.tmp", 2000000, fotos);
        add(d1, false, "LEEME", 500);
        add(d2, false, "Queen - Bohemian Rhapsody.FLAC", 30000000);
        add(d2, false, "Playa.jpg", 2000000);
        add(d2, false, "Playa.tmp", 2000000);

        cat.rebuild_search_index();
        // Buscar: en la barra y en el campo.
        SearchOptions o;
        o.query = "queen *.flac";
        CHECK_EQ(nombres(cat.search(o)), std::string("Queen - Bohemian Rhapsody.FLAC|Queen - Bohemian Rhapsody.FLAC"));
        o.query = "*.mp?";
        CHECK_EQ(nombres(cat.search(o)), std::string("Queen - Bohemian Rhapsody.mp3"));
        o.query = "queen -*.flac -*.mp3";  // las carpetas no se filtran
        CHECK_EQ(nombres(cat.search(o)), std::string("Música Queen|Queen - Notas.txt"));
        o.query = "";
        o.name_filter = parse_name_filter("jpg");
        o.unit_ids = {d1};
        CHECK_EQ(nombres(cat.search(o)), std::string("Playa.jpg"));
        o.unit_ids.clear();
        o.name_filter = parse_name_filter("*.");
        CHECK_EQ(nombres(cat.search(o)), std::string("LEEME"));
        o.name_filter = {};
        o.query = "*.FLAC";
        o.extensions = {"txt"};  // categoría + patrón: vale cualquiera de los dos
        CHECK_EQ(nombres(cat.search(o)),
                 std::string("Queen - Bohemian Rhapsody.FLAC|Queen - Bohemian Rhapsody.FLAC|Queen - Notas.txt"));
        o.extensions.clear();
        o.query = "rhap*sody*.flac";  // patrón del nombre entero
        CHECK_EQ(nombres(cat.search(o)), std::string(""));
        o.query = "queen*rhap*.flac";
        CHECK_EQ(cat.search(o).size(), size_t{2});

        // Duplicados: solo *.jpg y excepto *.tmp.
        DuplicateOptions dop;
        dop.name_filter = parse_name_filter("*.jpg");
        auto r = find_duplicates(cat, dop);
        CHECK_EQ(r.groups.size(), size_t{1});
        if (!r.groups.empty()) CHECK_EQ(r.groups[0].items[0].path.find("Playa.jpg") != std::string::npos, true);
        dop.name_filter = parse_name_filter("-*.tmp");
        CHECK_EQ(find_duplicates(cat, dop).groups.size(), size_t{2});  // flac y jpg
        dop.name_filter = {};
        CHECK_EQ(find_duplicates(cat, dop).groups.size(), size_t{3});

        // Estadísticas.
        auto s = detailed_stats(cat, parse_name_filter("flac mp3"));
        CHECK_EQ(s.files, int64_t{3});
        CHECK_EQ(s.bytes, int64_t{65000000});
        CHECK_EQ(s.largest_units.size(), size_t{2});
        s = detailed_stats(cat, parse_name_filter("*.txt"));
        CHECK_EQ(s.largest_units.size(), size_t{1});  // DISCO2 no tiene ninguno
        CHECK_EQ(s.filter, std::string("*.txt"));
        CHECK_EQ(detailed_stats(cat).files, int64_t{9});

        // Informe «Lista de archivos»: sin las carpetas que no tienen ninguno.
        TextOptions txt;
        ListingOptions lo;
        lo.unit_id = d1;
        lo.tree = true;
        lo.filter = parse_name_filter("*.jpg");
        auto t = report_listing(cat, lo, txt);
        CHECK_EQ(columna0(t), std::string("Fotos|Playa.jpg"));
        CHECK(t.subtitle.find("Solo: *.jpg") != std::string::npos);
        lo.tree = false;
        lo.recursive = true;
        lo.col_path = true;
        lo.filter = parse_name_filter("-*.tmp -*.flac -*.mp3");
        CHECK_EQ(columna0(t = report_listing(cat, lo, txt)), std::string("Fotos|Playa.jpg|Música Queen|Queen - Notas.txt|LEEME"));

        // Informe de lo seleccionado.
        SelectionReportOptions so;
        so.filter = parse_name_filter("*.flac");
        auto t2 = report_selection({{&cat, "Prueba"}}, {{0, "catalog", 0}}, so, txt);
        CHECK_EQ(columna0(t2), std::string("Catálogo: Prueba|Grupo: Sin grupo|Unidad: DISCO1|Carpeta: Música Queen|"
                                           "Queen - Bohemian Rhapsody.FLAC|Unidad: DISCO2|Queen - Bohemian Rhapsody.FLAC"));
        so.filter = parse_name_filter("*.zip");
        CHECK_EQ(report_selection({{&cat, "Prueba"}}, {{0, "catalog", 0}}, so, txt).rows.size(), size_t{0});
        so.filter = parse_name_filter("*.jpg");
        CHECK_EQ(columna0(report_selection({{&cat, "Prueba"}}, {{0, "folder", musica}, {0, "folder", fotos}}, so, txt)),
                 std::string("Catálogo: Prueba|Unidad: DISCO1|Carpeta: Fotos|Playa.jpg"));
    }
    remove_db(path);
    if (failures) std::cerr << failures << " fallos\n";
    else std::cout << "Filtro de archivos: todo bien\n";
    return failures ? 1 : 0;
}
