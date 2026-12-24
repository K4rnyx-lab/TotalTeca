// TotalTeca 2026 – pruebas de las estadísticas detalladas (pantalla «Estadísticas» e informe).
#include <algorithm>
#include <cstdio>
#include <fstream>
#include <iostream>
#include <iterator>
#include <string>

#include <sqlite3.h>

#include "totalteca/catalog.hpp"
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

static const StatsBucket* find(const std::vector<StatsBucket>& v, const std::string& key) {
    for (auto& b : v)
        if (b.key == key) return &b;
    return nullptr;
}

int main() {
    const std::string path = "tt_estadisticas.ttc";
    remove_db(path);
    {
        Catalog cat(path);
        // Grupos: «Discos» (con el subgrupo «DVD») y «Copias» vacío.
        Group g;
        g.name = "Discos";
        const int64_t discos = cat.add_group(g);
        g.name = "DVD";
        g.parent_id = discos;
        const int64_t dvd_grupo = cat.add_group(g);
        g.name = "Copias";
        g.parent_id.reset();
        cat.add_group(g);

        Unit u;
        u.name = "Disco duro";
        u.media_type = 4;
        u.capacity = 1000000000000;
        const int64_t hdd = cat.add_unit(u);
        cat.add_unit_to_group(hdd, discos);
        u.name = "Película";
        u.media_type = 2;
        u.capacity = 4700000000;
        const int64_t dvd = cat.add_unit(u);
        cat.add_unit_to_group(dvd, dvd_grupo);
        u.name = "Blu-ray";
        u.media_type = 2;
        u.capacity = 25000000000;
        const int64_t bd = cat.add_unit(u);  // sin grupo

        auto add = [&](int64_t unit, bool dir, const std::string& name, const std::string& ext, int64_t size,
                       int64_t mtime, std::optional<int64_t> parent = std::nullopt) {
            Entry e;
            e.id = cat.next_entry_id();
            e.unit_id = unit;
            e.parent_id = parent;
            e.is_dir = dir;
            e.name = name;
            e.ext = ext;
            e.size = size;
            e.mtime = mtime;
            cat.add_entry(e);
            return e.id;
        };
        const int64_t y2020 = 1590000000;  // mayo de 2020
        const int64_t y2024 = 1710000000;  // marzo de 2024
        const int64_t musica = add(hdd, true, "Música", "", 0, 0);
        add(hdd, false, "01.flac", "flac", 30000000, y2020, musica);
        add(hdd, false, "02.MP3", "MP3", 5000000, y2020, musica);  // mayúsculas: se juntan con mp3
        add(hdd, false, "03.mp3", "mp3", 4000000, y2024, musica);
        add(hdd, false, "foto.jpg", "jpg", 2000000, y2024);
        add(hdd, false, "notas.txt", "txt", 1000, 0);  // sin fecha
        add(hdd, false, "setup.exe", "exe", 50000000, y2024);
        add(hdd, false, "LEEME", "", 500, y2024);
        add(dvd, false, "peli.mkv", "mkv", 4000000000, y2020);
        add(bd, false, "peli.m2ts", "m2ts", 20000000000, y2024);
        add(bd, false, "copia.zip", "zip", 1000000, y2024);

        auto s = detailed_stats(cat);
        CHECK_EQ(s.groups, 3);
        CHECK_EQ(s.units, 3);
        CHECK_EQ(s.folders, 1);
        CHECK_EQ(s.files, 10);
        const int64_t total = 30000000LL + 5000000 + 4000000 + 2000000 + 1000 + 50000000 + 500 + 4000000000LL +
                              20000000000LL + 1000000;
        CHECK_EQ(s.bytes, total);

        // Categorías: siempre las 7 y en orden.
        CHECK_EQ(s.categories.size(), size_t(7));
        CHECK_EQ(s.categories[0].key, std::string("video"));
        CHECK_EQ(s.categories[0].files, 2);
        CHECK_EQ(s.categories[0].bytes, 24000000000LL);
        CHECK_EQ(s.categories[1].key, std::string("audio"));
        CHECK_EQ(s.categories[1].files, 3);
        CHECK_EQ(s.categories[2].files, 1);  // imagen
        CHECK_EQ(s.categories[3].files, 1);  // documentos (los textos cuentan aquí)
        CHECK_EQ(s.categories[4].files, 1);  // comprimidos
        CHECK_EQ(s.categories[5].bytes, 50000000);  // programas
        CHECK_EQ(s.categories[6].files, 1);  // otros: el archivo sin extensión
        int64_t suma = 0;
        for (auto& c : s.categories) suma += c.bytes;
        CHECK_EQ(suma, total);

        // Extensiones: de más a menos bytes, sin distinguir mayúsculas.
        CHECK_EQ(s.extensions.front().key, std::string("m2ts"));
        auto mp3 = find(s.extensions, "mp3");
        CHECK(mp3);
        if (mp3) {
            CHECK_EQ(mp3->files, 2);
            CHECK_EQ(mp3->bytes, 9000000);
        }
        CHECK(find(s.extensions, "MP3") == nullptr);

        // Soportes: el DVD de 25 GB cuenta como Blu-ray.
        auto br = find(s.media, "Blu-ray");
        CHECK(br && br->bluray && br->id == 2 && br->units == 1 && br->files == 2);
        auto d = find(s.media, "DVD");
        CHECK(d && !d->bluray && d->bytes == 4000000000LL);
        CHECK_EQ(s.media.front().key, std::string("Blu-ray"));

        // Grupos de primer nivel: «Discos» suma su subgrupo; «Copias» vacío; «Sin grupo» con el Blu-ray.
        auto gd = find(s.groups_top, "Discos");
        CHECK(gd && gd->units == 2 && gd->files == 8);
        auto gc = find(s.groups_top, "Copias");
        CHECK(gc && gc->units == 0 && gc->bytes == 0);
        auto gs = find(s.groups_top, "Sin grupo");
        CHECK(gs && gs->units == 1 && gs->id == 0);
        CHECK(find(s.groups_top, "DVD") == nullptr);

        // Años: sin fecha (0), 2020 y 2024, en orden.
        CHECK_EQ(s.years.size(), size_t(3));
        CHECK_EQ(s.years[0].id, 0);
        CHECK_EQ(s.years[1].id, 2020);
        CHECK_EQ(s.years[1].files, 3);
        CHECK_EQ(s.years[2].id, 2024);

        // Unidades más grandes.
        CHECK_EQ(s.largest_units.size(), size_t(3));
        CHECK_EQ(s.largest_units[0].key, std::string("Blu-ray"));
        CHECK_EQ(s.largest_units[2].key, std::string("Disco duro"));

        auto json = detailed_stats_json(s);
        CHECK(json.find("\"categories\":[{\"key\":\"video\"") != std::string::npos);
        CHECK(json.find("\"largest_units\":[{\"id\":" + std::to_string(bd)) != std::string::npos);
        CHECK(json.find("\"name\":\"Pel\xC3\xAD" "cula\"") != std::string::npos);

        // Informe en texto: apartados y porcentajes.
        TextOptions txt;
        save_report(report_stats(s, txt), ReportFormat::Text, "tt_estadisticas.txt");
        std::ifstream in("tt_estadisticas.txt", std::ios::binary);
        std::string t((std::istreambuf_iterator<char>(in)), {});
        CHECK(t.find("Por tipo de archivo") != std::string::npos);
        CHECK(t.find("Unidades m\xC3\xA1s grandes") != std::string::npos);
        CHECK(t.find(".m2ts") != std::string::npos);
        CHECK(t.find("Sin fecha") != std::string::npos);
        save_report(report_stats(s, txt), ReportFormat::Xlsx, "tt_estadisticas.xlsx");
        // Barras en texto (columna «Gráfico») y solo los apartados elegidos.
        CHECK(t.find("Gr\xC3\xA1""fico (tama\xC3\xB1o)") != std::string::npos);
        CHECK(t.find("\xE2\x96\x88") != std::string::npos);  // bloque de la barra
        {
            StatsReportOptions o;
            o.sections = kSecCategories | kSecYears;
            o.by_files = true;
            auto r = report_stats(s, txt, o);
            bool hay_ext = false, hay_tipos = false, hay_anios = false;
            double mayor = 0;
            for (size_t k = 0; k < r.rows.size(); ++k) {
                if (r.rows[k][0].rfind("Extensiones", 0) == 0) hay_ext = true;
                if (r.rows[k][0] == "Por tipo de archivo") hay_tipos = true;
                if (r.rows[k][0] == "Por a\xC3\xB1o de modificaci\xC3\xB3n") hay_anios = true;
                mayor = std::max(mayor, r.row_bar[k]);
            }
            CHECK(!hay_ext && hay_tipos && hay_anios);
            CHECK_EQ(r.rows.size(), r.row_bar.size());
            CHECK(mayor > 0.999 && mayor < 1.001);  // la mayor de cada apartado llena la barra
            CHECK(r.bar_header == "Gr\xC3\xA1""fico (archivos)");
            save_report(r, ReportFormat::Html, "tt_estadisticas.html");
            std::ifstream h("tt_estadisticas.html", std::ios::binary);
            std::string html((std::istreambuf_iterator<char>(h)), {});
            CHECK(html.find("<div class=\"g\" style=\"width:200.0px\">") != std::string::npos);
            for (auto f : {ReportFormat::Docx, ReportFormat::Odt, ReportFormat::Rtf, ReportFormat::Csv, ReportFormat::Ods})
                save_report(r, f, "tt_estadisticas.bin");
            // En CSV no hay columna de barras.
            save_report(r, ReportFormat::Csv, "tt_estadisticas.bin");
            std::ifstream c("tt_estadisticas.bin", std::ios::binary);
            std::string csv((std::istreambuf_iterator<char>(c)), {});
            CHECK(csv.find("Gr\xC3\xA1""fico") == std::string::npos);
            std::remove("tt_estadisticas.html");
            std::remove("tt_estadisticas.bin");
        }
        {
            // Gráficos como imágenes: PNG de 1×1 punto debajo del título de su apartado.
            static const unsigned char png1[] = {
                0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
                0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
                0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0xF0,
                0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF, 0x89, 0x99, 0x3D, 0x1D, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45,
                0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82};
            StatsReportOptions o;
            ReportTable::Image im;
            im.png.assign(reinterpret_cast<const char*>(png1), sizeof png1);
            im.width = im.height = 400;
            o.images[kSecCategories] = im;
            auto r = report_stats(s, txt, o);
            CHECK_EQ(r.images.size(), size_t(1));
            CHECK(r.images[0].row < r.rows.size() && r.rows[r.images[0].row][0] == "Por tipo de archivo");
            save_report(r, ReportFormat::Html, "tt_estadisticas.html");
            std::ifstream h("tt_estadisticas.html", std::ios::binary);
            std::string html((std::istreambuf_iterator<char>(h)), {});
            CHECK(html.find("data:image/png;base64,iVBORw0KGgo") != std::string::npos);
            CHECK(html.find("<div class=\"g\"") == std::string::npos);  // con gráficos, sin columna de barras
            for (auto f : {ReportFormat::Docx, ReportFormat::Odt}) {
                save_report(r, f, "tt_estadisticas.bin");
                std::ifstream z("tt_estadisticas.bin", std::ios::binary);
                std::string zip((std::istreambuf_iterator<char>(z)), {});
                CHECK(zip.find(f == ReportFormat::Docx ? "word/media/grafico1.png" : "Pictures/grafico1.png") !=
                      std::string::npos);
            }
            save_report(r, ReportFormat::Rtf, "tt_estadisticas.bin");
            std::ifstream rf("tt_estadisticas.bin", std::ios::binary);
            std::string rtf((std::istreambuf_iterator<char>(rf)), {});
            CHECK(rtf.find("\\pngblip") != std::string::npos);
            save_report(r, ReportFormat::Text, "tt_estadisticas.bin");  // en texto, barras y sin imagen
            std::remove("tt_estadisticas.html");
            std::remove("tt_estadisticas.bin");
        }
        std::remove("tt_estadisticas.txt");
        std::remove("tt_estadisticas.xlsx");

        // Catálogo vacío: todo a cero y sin fallos.
        remove_db("tt_estadisticas_vacio.ttc");
        {
            Catalog vacio("tt_estadisticas_vacio.ttc");
            auto v = detailed_stats(vacio);
            CHECK_EQ(v.files, 0);
            CHECK_EQ(v.categories.size(), size_t(7));
            CHECK(v.years.empty() && v.largest_units.empty());
            save_report(report_stats(v, txt), ReportFormat::Html, "tt_estadisticas.html");
            std::remove("tt_estadisticas.html");
        }
        remove_db("tt_estadisticas_vacio.ttc");

        // Años contados en la pasada única (sin strftime de SQLite): los bordes de año y los bisiestos
        // dan lo mismo que strftime('%Y', x, 'unixepoch').
        remove_db("tt_estadisticas_anios.ttc");
        {
            Catalog c("tt_estadisticas_anios.ttc");
            Unit un;
            un.name = "U";
            const int64_t uid = c.add_unit(un);
            const int64_t instantes[] = {1,           946684799,  946684800,  951782400,  4107542399LL,
                                         4107542400LL, 4107715200LL, 1767225599, 1767225600, 2524607999LL};
            for (auto t : instantes) {
                Entry e;
                e.id = c.next_entry_id();
                e.unit_id = uid;
                e.name = "a" + std::to_string(t);
                e.size = 1;
                e.mtime = t;
                c.add_entry(e);
            }
            auto v = detailed_stats(c);
            std::string obtenidos, esperados;
            for (auto& y : v.years) obtenidos += y.key + "x" + std::to_string(y.files) + " ";
            sqlite3_stmt* st = nullptr;
            sqlite3_prepare_v2(c.handle(),
                               "SELECT strftime('%Y',mtime,'unixepoch'),COUNT(*) FROM entries GROUP BY 1 ORDER BY 1",
                               -1, &st, nullptr);
            while (sqlite3_step(st) == SQLITE_ROW)
                esperados += std::to_string(std::stoi(reinterpret_cast<const char*>(sqlite3_column_text(st, 0)))) +
                             "x" + std::to_string(sqlite3_column_int64(st, 1)) + " ";
            sqlite3_finalize(st);
            CHECK_EQ(obtenidos, esperados);
            CHECK_EQ(obtenidos, std::string("1970x1 1999x1 2000x2 2025x1 2026x1 2049x1 2100x3 "));
        }
        remove_db("tt_estadisticas_anios.ttc");
    }
    remove_db(path);
    if (failures) std::cerr << failures << " fallo(s)\n";
    else std::cout << "Estadísticas: todo bien\n";
    return failures ? 1 : 0;
}
