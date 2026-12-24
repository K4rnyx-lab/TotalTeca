// TotalTeca 2026 – pruebas del análisis del catálogo: duplicados, comparación
// de unidades, álbumes incompletos, planificador de copias y espacio libre.
//
// Uso extra (no lo ejecutan las pruebas automáticas):
//   test_analysis --catalogo copia.ttc   mide los duplicados en un catálogo real
//   (solo muestra tiempos y recuentos, nunca nombres de archivos).
#include <chrono>
#include <cstdio>
#include <initializer_list>
#include <iostream>
#include <random>
#include <string>

#include "totalteca/analysis.hpp"
#include "totalteca/catalog.hpp"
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

// Catálogo temporal que se borra al terminar.
struct TempCatalog {
    std::string path;
    Catalog* cat = nullptr;
    int64_t next = 0;
    explicit TempCatalog(const std::string& p) : path(p) {
        remove_files();
        cat = new Catalog(path);
        cat->begin();
        next = cat->next_entry_id();
    }
    ~TempCatalog() {
        delete cat;
        remove_files();
    }
    void remove_files() {
        for (const char* suf : {"", "-wal", "-shm"}) std::remove((path + suf).c_str());
    }
    int64_t unit(const std::string& name, int64_t free_space = 0, int64_t capacity = 0) {
        Unit u;
        u.name = name;
        u.free_space = free_space;
        u.capacity = capacity;
        return cat->add_unit(u);
    }
    int64_t dir(int64_t unit_id, int64_t parent, const std::string& name) {
        Entry e;
        e.id = next++;
        e.unit_id = unit_id;
        if (parent) e.parent_id = parent;
        e.is_dir = true;
        e.name = name;
        cat->add_entry(e);
        return e.id;
    }
    int64_t file(int64_t unit_id, int64_t parent, const std::string& name, int64_t size, int64_t mtime = 1700000000) {
        Entry e;
        e.id = next++;
        e.unit_id = unit_id;
        if (parent) e.parent_id = parent;
        e.name = name;
        e.ext = extension_of(name);
        e.size = size;
        e.mtime = mtime;
        cat->add_entry(e);
        return e.id;
    }
    void done() {
        cat->rebuild_search_index();
        cat->commit();
    }
};

static double seconds_since(std::chrono::steady_clock::time_point t0) {
    return std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
}

static void test_fold() {
    CHECK_EQ(fold_name("Canci\xC3\xB3n.MP3"), std::string("cancion.mp3"));
    CHECK_EQ(fold_name("NI\xC3\x91O"), std::string("nino"));
    CHECK_EQ(fold_name("NI\xC3\x91O", false), std::string("ni\xC3\xB1o"));
    CHECK_EQ(fold_name("Cafe\xCC\x81"), std::string("cafe"));          // NFD (como en macOS)
    CHECK_EQ(fold_name("\xC5\xA0koda"), std::string("skoda"));         // Š
    CHECK_EQ(fold_name("\xC5\xA0koda", false), std::string("\xC5\xA1koda"));
    CHECK_EQ(fold_name("Stra\xC3\x9F" "e"), std::string("stra\xC3\x9F" "e"));  // ß se conserva
    CHECK_EQ(fold_name(std::string("mal\xFF")), std::string("maly"));  // byte suelto no UTF-8: se toma como Latin-1
}

static void test_track_numbers() {
    auto t = parse_track_number("01 - Tema.mp3");
    CHECK(t && t->track == 1 && t->disc == 0);
    t = parse_track_number("1. Tema.flac");
    CHECK(t && t->track == 1);
    t = parse_track_number("12_Tema.ogg");
    CHECK(t && t->track == 12);
    t = parse_track_number("07.flac");
    CHECK(t && t->track == 7);
    t = parse_track_number("1-03 Tema.mp3");
    CHECK(t && t->disc == 1 && t->track == 3);
    t = parse_track_number("203 Tema.mp3");
    CHECK(t && t->disc == 2 && t->track == 3);
    t = parse_track_number("05-Tema.mp3");
    CHECK(t && t->disc == 0 && t->track == 5);
    CHECK(!parse_track_number("1984 - Van Halen.mp3"));  // año
    CHECK(!parse_track_number("Tema 01.mp3"));
    CHECK(!parse_track_number("00 - Intro oculta.mp3"));
    CHECK(!parse_track_number("3D Tema.mp3"));
}

static void test_duplicates() {
    TempCatalog tc("tt_test_analisis_dup.ttc");
    int64_t a = tc.unit("A");
    int64_t b = tc.unit("B");
    int64_t musica = tc.dir(a, 0, "Musica");
    int64_t album_a = tc.dir(a, musica, "Album");
    tc.file(a, album_a, "01 Canci\xC3\xB3n.mp3", 5000);
    tc.file(a, album_a, "02.mp3", 6000);
    int64_t copia = tc.dir(b, 0, "Copia");
    int64_t album_b = tc.dir(b, copia, "ALBUM");
    tc.file(b, album_b, "01 CANCION.MP3", 5000);
    tc.file(b, album_b, "02.mp3", 6000);
    // Fuera de las carpetas duplicadas:
    tc.file(a, 0, "vacio.txt", 0);
    tc.file(b, 0, "vacio.txt", 0);
    tc.file(a, 0, "Thumbs.db", 300);
    tc.file(b, 0, "Thumbs.db", 300);
    tc.file(a, 0, "pelicula.mkv", 200'000'000);
    tc.file(b, 0, "movie.mkv", 200'000'000);
    tc.file(a, 0, "mismo nombre.txt", 10);
    tc.file(b, 0, "mismo nombre.txt", 11);  // distinto tamaño: no es duplicado
    tc.done();
    Catalog& cat = *tc.cat;

    // Mismo nombre y tamaño.
    auto r = find_duplicates(cat);
    CHECK_EQ(r.groups.size(), size_t(3));  // 01 canción, 02.mp3, thumbs.db (los de 0 bytes no)
    CHECK_EQ(r.total_wasted, int64_t(11300));
    if (!r.groups.empty()) {
        CHECK(r.groups[0].kind == DuplicateKind::NameAndSize);
        CHECK_EQ(r.groups[0].size, int64_t(6000));  // ordenado por espacio liberable
        CHECK_EQ(r.groups[1].items.size(), size_t(2));
        if (r.groups[1].items.size() == 2) {
            CHECK_EQ(r.groups[1].items[0].path, std::string("A:\\Musica\\Album\\01 Canci\xC3\xB3n.mp3"));
            CHECK_EQ(r.groups[1].items[1].path, std::string("B:\\Copia\\ALBUM\\01 CANCION.MP3"));
        }
    }

    // Excluir extensiones (con punto y mayúsculas da igual).
    DuplicateOptions o;
    o.excluded_extensions = {".DB"};
    r = find_duplicates(cat, o);
    CHECK_EQ(r.groups.size(), size_t(2));
    CHECK_EQ(r.duplicate_items, int64_t(2));

    // Solo tamaño (archivos grandes).
    o.by_size_only = true;
    r = find_duplicates(cat, o);
    CHECK_EQ(r.groups.size(), size_t(3));
    if (!r.groups.empty()) {
        CHECK(r.groups[0].kind == DuplicateKind::SizeOnly);
        CHECK_EQ(r.groups[0].wasted, int64_t(200'000'000));
    }
    o.by_name_and_size = false;
    o.size_only_min_bytes = 1000;
    r = find_duplicates(cat, o);
    CHECK_EQ(r.groups.size(), size_t(3));  // película, 6000 y 5000 por tamaño

    // Carpetas duplicadas: esconden los archivos que contienen.
    DuplicateOptions f;
    f.folders = true;
    r = find_duplicates(cat, f);
    CHECK_EQ(r.groups.size(), size_t(2));  // carpeta Album + Thumbs.db
    bool folder_found = false;
    for (auto& g : r.groups)
        if (g.kind == DuplicateKind::Folder) {
            folder_found = true;
            CHECK_EQ(g.files, int64_t(2));
            CHECK_EQ(g.size, int64_t(11000));
            CHECK_EQ(g.items.size(), size_t(2));
            if (g.items.size() == 2) {
                CHECK_EQ(g.items[0].path, std::string("A:\\Musica\\Album"));
                CHECK_EQ(g.items[1].path, std::string("B:\\Copia\\ALBUM"));
            }
        }
    CHECK(folder_found);
    f.hide_files_in_duplicate_folders = false;
    CHECK_EQ(find_duplicates(cat, f).groups.size(), size_t(4));

    // Sin exigir el mismo nombre: Musica y Copia (las de dentro no se repiten).
    f.folders_same_name = false;
    f.hide_files_in_duplicate_folders = true;
    r = find_duplicates(cat, f);
    int folder_groups = 0;
    for (auto& g : r.groups)
        if (g.kind == DuplicateKind::Folder) {
            ++folder_groups;
            if (g.items.size() == 2) {
                CHECK_EQ(g.items[0].path, std::string("A:\\Musica"));
                CHECK_EQ(g.items[1].path, std::string("B:\\Copia"));
            }
        }
    CHECK_EQ(folder_groups, 1);

    // Solo una unidad: no hay duplicados entre unidades.
    DuplicateOptions u;
    u.unit_ids = {a};
    CHECK_EQ(find_duplicates(cat, u).groups.size(), size_t(0));

    // Límite de grupos.
    DuplicateOptions m;
    m.max_groups = 1;
    r = find_duplicates(cat, m);
    CHECK_EQ(r.groups.size(), size_t(1));
    CHECK_EQ(r.groups_found, size_t(3));

    // Con muchos grupos se recortan por el camino: con límite salen los mismos (y en el mismo orden, con empates)
    // que los primeros sin límite, con sus nombres.
    TempCatalog mc("tt_test_analisis_dup_muchos.ttc");
    int64_t x = mc.unit("X");
    int64_t y = mc.unit("Y");
    for (int i = 0; i < 3000; ++i) {
        const std::string n = "Archivo " + std::to_string(i) + ".dat";
        const int64_t tam = 1000 + (i % 700) * 10;  // muchos empates de tamaño (y de espacio liberable)
        mc.file(x, 0, n, tam);
        mc.file(y, 0, i % 3 ? n : "ARCHIVO " + std::to_string(i) + ".DAT", tam);
    }
    mc.done();
    auto todos = find_duplicates(*mc.cat);
    DuplicateOptions pocos;
    pocos.max_groups = 10;
    auto diez = find_duplicates(*mc.cat, pocos);
    CHECK_EQ(todos.groups.size(), size_t(3000));
    CHECK_EQ(diez.groups_found, size_t(3000));
    CHECK_EQ(diez.groups.size(), size_t(10));
    for (size_t i = 0; i < diez.groups.size() && i < todos.groups.size(); ++i) {
        CHECK_EQ(diez.groups[i].name, todos.groups[i].name);
        CHECK_EQ(diez.groups[i].wasted, todos.groups[i].wasted);
        CHECK(!diez.groups[i].name.empty());
        CHECK(diez.groups[i].items.size() == 2 && diez.groups[i].items[0].path.rfind("X:\\Archivo ", 0) == 0);
    }
}

static void test_compare() {
    TempCatalog tc("tt_test_analisis_cmp.ttc");
    const int64_t t = 1700000000;
    int64_t orig = tc.unit("Original");
    int64_t docs = tc.dir(orig, 0, "Docs");
    tc.file(orig, docs, "a.txt", 100, t);
    tc.file(orig, docs, "b.txt", 200, t);
    tc.file(orig, docs, "d.txt", 70, t);
    int64_t sub = tc.dir(orig, docs, "Sub");
    tc.file(orig, sub, "c.txt", 50, t);
    int64_t fotos = tc.dir(orig, 0, "Fotos");
    tc.file(orig, fotos, "x.jpg", 10, t);

    int64_t copia = tc.unit("Copia");
    int64_t docs2 = tc.dir(copia, 0, "DOCS");
    tc.file(copia, docs2, "A.TXT", 100, t + 3600);  // cambio de hora: igual
    tc.file(copia, docs2, "b.txt", 250, t);         // distinto tamaño
    tc.file(copia, docs2, "d.txt", 70, t + 100);    // distinta fecha
    int64_t extra = tc.dir(copia, 0, "Extra");
    tc.file(copia, extra, "z.txt", 5, t);
    tc.done();
    Catalog& cat = *tc.cat;

    CompareSide s1{orig, {}}, s2{copia, {}};
    auto r = compare_entries(cat, s1, s2);
    auto& s = r.summary;
    CHECK_EQ(s.only_first_files, int64_t(2));
    CHECK_EQ(s.only_first_bytes, int64_t(60));
    CHECK_EQ(s.only_first_folders, int64_t(2));
    CHECK_EQ(s.only_second_files, int64_t(1));
    CHECK_EQ(s.only_second_folders, int64_t(1));
    CHECK_EQ(s.different_files, int64_t(2));
    CHECK_EQ(s.equal_files, int64_t(1));
    CHECK_EQ(s.equal_bytes, int64_t(100));
    // Lista: Docs\b.txt, Docs\d.txt, Docs\Sub (colapsada), Extra, Fotos.
    CHECK_EQ(r.items.size(), size_t(5));
    if (r.items.size() == 5) {
        CHECK_EQ(r.items[0].relative_path, std::string("Docs\\b.txt"));
        CHECK(r.items[0].status == CompareStatus::Different && r.items[0].size_differs);
        CHECK(r.items[1].mtime_differs && !r.items[1].size_differs);
        CHECK_EQ(r.items[2].relative_path, std::string("Docs\\Sub"));
        CHECK(r.items[2].status == CompareStatus::OnlyFirst);
        CHECK_EQ(r.items[2].files, int64_t(1));
        CHECK_EQ(r.items[2].bytes, int64_t(50));
        CHECK(r.items[3].status == CompareStatus::OnlySecond);
        CHECK_EQ(r.items[4].relative_path, std::string("Fotos"));
    }

    // Sin colapsar, con lo igual y sin mirar fechas.
    CompareOptions o;
    o.collapse_folders = false;
    o.include_equal = true;
    o.compare_mtime = false;
    r = compare_entries(cat, s1, s2, o);
    CHECK_EQ(r.summary.different_files, int64_t(1));
    CHECK_EQ(r.items.size(), size_t(10));  // Docs, a, b, d, Sub, c, Extra, z, Fotos, x

    // Comparar dos carpetas concretas.
    r = compare_entries(cat, CompareSide{orig, docs}, CompareSide{copia, docs2});
    CHECK_EQ(r.summary.only_first_files, int64_t(1));  // Sub\c.txt
    CHECK_EQ(r.summary.only_second_files, int64_t(0));
    if (!r.items.empty()) CHECK_EQ(r.items[0].relative_path, std::string("b.txt"));
}

static void test_albums() {
    TempCatalog tc("tt_test_analisis_alb.ttc");
    int64_t u = tc.unit("Musica");
    int64_t a1 = tc.dir(u, 0, "Incompleto");
    for (const char* n : {"01 - A.mp3", "02 - B.mp3", "03 - C.mp3", "05 - E.mp3", "cover.jpg"}) tc.file(u, a1, n, 100);
    int64_t a2 = tc.dir(u, 0, "Completo");
    for (const char* n : {"1. A.flac", "2. B.flac", "3. C.flac", "4. D.flac"}) tc.file(u, a2, n, 100);
    int64_t a3 = tc.dir(u, 0, "Doble");
    for (const char* n : {"1-01 A.mp3", "1-02 B.mp3", "1-03 C.mp3", "2-01 A.mp3", "2-03 C.mp3", "2-04 D.mp3"})
        tc.file(u, a3, n, 100);
    int64_t a4 = tc.dir(u, 0, "Anos");
    for (const char* n : {"1984 - x.mp3", "1999 - y.mp3", "2001 - z.mp3"}) tc.file(u, a4, n, 100);
    int64_t a5 = tc.dir(u, 0, "Empieza en 3");
    for (const char* n : {"03_A.ogg", "04_B.ogg", "05_C.ogg"}) tc.file(u, a5, n, 100);
    tc.done();

    auto r = find_incomplete_albums(*tc.cat);
    CHECK_EQ(r.size(), size_t(2));
    if (r.size() == 2) {
        CHECK_EQ(r[0].path, std::string("Musica:\\Doble"));
        CHECK_EQ(r[0].disc, 2);
        CHECK_EQ(r[0].missing.size(), size_t(1));
        if (!r[0].missing.empty()) CHECK_EQ(r[0].missing[0], 2);
        CHECK_EQ(r[1].path, std::string("Musica:\\Incompleto"));
        CHECK_EQ(r[1].audio_files, 4);
        if (!r[1].missing.empty()) CHECK_EQ(r[1].missing[0], 4);
    }
    IncompleteAlbumOptions o;
    o.missing_at_start = true;
    CHECK_EQ(find_incomplete_albums(*tc.cat, o).size(), size_t(3));
}

static void test_planner() {
    CHECK_EQ(media_capacity(MediaKind::DVD5), int64_t(4'700'372'992LL));
    CHECK_EQ(media_capacity(MediaKind::CD700), int64_t(737'280'000LL));
    CHECK_EQ(media_capacity(MediaKind::BD50), int64_t(50'050'629'632LL));

    // First Fit Decreasing puro.
    BackupPlanOptions o;
    o.media = MediaKind::Custom;
    o.custom_capacity = 1000;
    o.safety_margin = 0;
    std::vector<PlanItem> items;
    for (int64_t sz : {200, 600, 300, 500, 400}) {
        PlanItem p;
        p.size = sz;
        p.path = std::to_string(sz);
        items.push_back(p);
    }
    auto p = pack_items(items, o);
    CHECK_EQ(p.discs.size(), size_t(2));
    if (p.discs.size() == 2) {
        CHECK_EQ(p.discs[0].used, int64_t(1000));  // 600 + 400
        CHECK_EQ(p.discs[1].used, int64_t(1000));  // 500 + 300 + 200
        CHECK_EQ(p.discs[1].free, int64_t(0));
    }
    o.safety_margin = 0.01;  // útil 990
    p = pack_items(items, o);
    CHECK_EQ(p.usable, int64_t(990));
    CHECK_EQ(p.discs.size(), size_t(3));

    // Con el catálogo: una carpeta demasiado grande se parte en su contenido.
    TempCatalog tc("tt_test_analisis_plan.ttc");
    int64_t u = tc.unit("HD");
    int64_t big = tc.dir(u, 0, "Grande");
    int64_t s1 = tc.dir(u, big, "Sub1");
    tc.file(u, s1, "a.bin", 4000);
    tc.file(u, s1, "b.bin", 3000);
    int64_t s2 = tc.dir(u, big, "Sub2");
    tc.file(u, s2, "c.bin", 5000);
    tc.file(u, big, "suelto.bin", 2000);
    int64_t small = tc.dir(u, 0, "Pequena");
    tc.file(u, small, "d.bin", 1000);
    int64_t huge = tc.dir(u, 0, "Enorme");
    tc.file(u, huge, "imagen.iso", 20000);
    int64_t tiny = tc.dir(u, 0, "Diminuta");
    tc.file(u, tiny, "uno.txt", 1);
    tc.done();

    BackupPlanOptions c;
    c.media = MediaKind::Custom;
    c.custom_capacity = 10000;  // útil 9.900 con el 1 %
    c.sector_size = 0;
    auto plan = plan_backup(*tc.cat, {big, small, huge}, c);
    CHECK_EQ(plan.usable, int64_t(9900));
    CHECK_EQ(plan.too_large.size(), size_t(1));
    if (!plan.too_large.empty()) CHECK_EQ(plan.too_large[0].path, std::string("HD:\\Enorme\\imagen.iso"));
    CHECK_EQ(plan.discs.size(), size_t(2));  // Sub1 7000 + suelto 2000 | Sub2 5000 + Pequena 1000
    if (plan.discs.size() == 2) {
        CHECK_EQ(plan.discs[0].used, int64_t(9000));
        CHECK_EQ(plan.discs[1].used, int64_t(6000));
        CHECK_EQ(plan.discs[1].free, int64_t(3900));
        bool partial = false;
        for (auto& it : plan.discs[0].items) partial = partial || it.partial;
        CHECK(partial);
        if (!plan.discs[0].items.empty()) CHECK_EQ(plan.discs[0].items[0].path, std::string("HD:\\Grande\\Sub1"));
    }
    // Redondeo a sectores: 1 byte ocupa 2048.
    c.sector_size = 2048;
    plan = plan_backup(*tc.cat, {tiny}, c);
    CHECK_EQ(plan.total_bytes, int64_t(2048));
}

static void test_free_space() {
    TempCatalog tc("tt_test_analisis_libre.ttc");
    tc.unit("Lleno", 0, 700);
    int64_t a = tc.unit("Medio", 500, 1000);
    int64_t b = tc.unit("Grande", 2000, 4000);
    tc.done();
    auto s = free_space_summary(*tc.cat);
    CHECK_EQ(s.total_free, int64_t(2500));
    CHECK_EQ(s.total_capacity, int64_t(5700));
    CHECK_EQ(s.units_with_free_space, int64_t(2));
    if (s.units.size() == 2) {
        CHECK_EQ(s.units[0].id, b);
        CHECK_EQ(s.units[1].id, a);
    }
    auto w = units_with_space_for(*tc.cat, 1000);
    CHECK_EQ(w.size(), size_t(1));
    CHECK_EQ(units_with_space_for(*tc.cat, 100).size(), size_t(2));
    CHECK_EQ(units_with_space_for(*tc.cat, 5000).size(), size_t(0));
}

// Unos 200.000 archivos sintéticos: los duplicados deben salir en pocos segundos.
static void test_performance() {
    TempCatalog tc("tt_test_analisis_rend.ttc");
    std::mt19937_64 rng(2026);
    std::uniform_int_distribution<int64_t> size_dist(1, 50'000'000);
    const int units = 20, folders = 100, files = 100;
    auto t0 = std::chrono::steady_clock::now();
    for (int un = 0; un < units; ++un) {
        int64_t u = tc.unit("Disco " + std::to_string(un));
        for (int f = 0; f < folders; ++f) {
            int64_t d = tc.dir(u, 0, "Carpeta " + std::to_string(f));
            int64_t sd = tc.dir(u, d, "Sub");
            for (int i = 0; i < files; ++i) {
                // Una de cada diez se repite en todas las unidades (mismo nombre y tamaño).
                bool shared = i % 10 == 0;
                std::string name = shared ? "Comun " + std::to_string(f) + "_" + std::to_string(i) + ".mp3"
                                          : "Archivo " + std::to_string(un) + "_" + std::to_string(f) + "_" +
                                                std::to_string(i) + ".jpg";
                int64_t size = shared ? 1'000'000 + f * 1000 + i : size_dist(rng);
                tc.file(u, i % 2 ? sd : d, name, size);
            }
        }
    }
    tc.done();
    std::cout << "  catálogo sintético de " << group_thousands(tc.cat->stats().files) << " archivos creado en "
              << seconds_since(t0) << " s\n";

    t0 = std::chrono::steady_clock::now();
    auto r = find_duplicates(*tc.cat);
    double secs = seconds_since(t0);
    std::cout << "  duplicados (nombre y tamaño): " << r.groups.size() << " grupos en " << secs << " s\n";
    CHECK(r.groups.size() >= size_t(folders * files / 10));
    CHECK(secs < 5.0);

    DuplicateOptions all;
    all.by_size_only = true;
    all.size_only_min_bytes = 10'000'000;
    all.folders = true;
    all.folders_same_name = false;
    t0 = std::chrono::steady_clock::now();
    r = find_duplicates(*tc.cat, all);
    secs = seconds_since(t0);
    std::cout << "  duplicados (todos los criterios): " << r.groups.size() << " grupos en " << secs << " s\n";
    CHECK(secs < 8.0);
}

// Medición sobre un catálogo real (copia): solo tiempos y recuentos.
static int bench_real(const std::string& path) {
    Catalog cat(path);
    auto st = cat.stats();
    std::cout << "Catálogo: " << group_thousands(st.units) << " entradas, " << group_thousands(st.folders)
              << " carpetas, " << group_thousands(st.files) << " archivos\n";
    auto run = [&](const char* label, const DuplicateOptions& o) {
        auto t0 = std::chrono::steady_clock::now();
        auto r = find_duplicates(cat, o);
        double secs = seconds_since(t0);
        int64_t items = 0;
        for (auto& g : r.groups) items += static_cast<int64_t>(g.items.size());
        std::cout << label << ": " << group_thousands(static_cast<int64_t>(r.groups_found)) << " grupos, "
                  << group_thousands(items) << " elementos, " << human_size(r.total_wasted)
                  << " liberables, " << secs << " s\n";
    };
    DuplicateOptions o;
    run("Nombre y tamaño", o);
    o.by_name_and_size = false;
    o.by_size_only = true;
    run("Solo tamaño (>= 100 MB)", o);
    o.by_size_only = false;
    o.folders = true;
    run("Carpetas (mismo nombre)", o);
    o.by_name_and_size = true;
    o.by_size_only = true;
    run("Todos los criterios", o);

    auto t0 = std::chrono::steady_clock::now();
    auto albums = find_incomplete_albums(cat);
    std::cout << "Álbumes incompletos: " << albums.size() << " en " << seconds_since(t0) << " s\n";
    t0 = std::chrono::steady_clock::now();
    auto fs = free_space_summary(cat);
    std::cout << "Espacio libre: " << human_size(fs.total_free) << " en " << fs.units_with_free_space
              << " entradas (" << seconds_since(t0) << " s)\n";
    return 0;
}

int main(int argc, char** argv) {
    if (argc == 3 && std::string(argv[1]) == "--catalogo") return bench_real(argv[2]);
    try {
        test_fold();
        test_track_numbers();
        test_duplicates();
        test_compare();
        test_albums();
        test_planner();
        test_free_space();
        test_performance();
    } catch (const std::exception& e) {
        std::cerr << "EXCEPCIÓN: " << e.what() << "\n";
        return 1;
    }
    if (failures) {
        std::cerr << failures << " fallos\n";
        return 1;
    }
    std::cout << "Análisis: todas las pruebas correctas\n";
    return 0;
}
