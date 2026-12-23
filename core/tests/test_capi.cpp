// TotalTeca 2026 – pruebas de la interfaz en C (la que usarán las pantallas).
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <iterator>
#include <string>
#include <thread>

#include "totalteca/capi.h"

static int failures = 0;
#define CHECK(c)                                                                     \
    do {                                                                             \
        if (!(c)) {                                                                  \
            ++failures;                                                              \
            std::cerr << "FALLO " << __LINE__ << ": " #c " · " << tt_last_error() << "\n"; \
        }                                                                            \
    } while (0)

static std::string take(char* p) {
    std::string s = p ? p : "";
    tt_free(p);
    return s;
}

int main() {
    namespace fs = std::filesystem;
    fs::path base = fs::temp_directory_path() / "tt_capi_usb";
    fs::remove_all(base);
    // Rutas creadas desde UTF-8 (en Windows una cadena normal sería ANSI).
    const fs::path musica = fs::u8path("M\xC3\xBAsica");  // «Música»
    fs::create_directories(base / musica);
    std::ofstream(base / musica / fs::u8path("01 Canci\xC3\xB3n.flac")) << std::string(300, 'x');
    std::ofstream(base / "notas.txt") << "hola";
    const std::string b8 = base.u8string();  // la interfaz en C recibe UTF-8
    const char* path = "tt_capi.ttc";
    std::remove(path);

    TTCatalog* c = tt_open(path);
    CHECK(c != nullptr);
    CHECK(std::string(tt_version()).find("TotalTeca 2026") == 0);

    auto vol = take(tt_volume_of(b8.c_str()));
    CHECK(vol.find("\"serial\":") != std::string::npos && vol.find("\"root\":") != std::string::npos);

    auto plan = take(tt_scan_plan(c, b8.c_str()));
    CHECK(plan.find("\"match_unit_id\":0") != std::string::npos);
    int64_t gid = tt_group_add(c, "Copias", -1);
    CHECK(gid > 0);
    CHECK(tt_group_add(c, "", -1) == -1);
    int64_t uid = tt_scan_add(c, b8.c_str(), "USB", gid);
    CHECK(uid > 0);
    int64_t sub = tt_group_add(c, "Externos", gid);
    CHECK(sub > 0 && tt_group_add_unit(c, uid, sub) == 0);
    auto groups = take(tt_groups(c));
    CHECK(groups.find("\"name\":\"Externos\",") != std::string::npos ||
          groups.find("\"name\":\"Externos\"") != std::string::npos);
    CHECK(groups.find("\"parent_id\":" + std::to_string(gid)) != std::string::npos);
    // «Copias» contiene la unidad directamente; «Externos» también; y las de subgrupos cuentan en units.
    CHECK(groups.find("\"direct_units\":[" + std::to_string(uid) + "]") != std::string::npos);

    auto stats = take(tt_stats(c));
    CHECK(stats.find("\"files\":2") != std::string::npos);
    auto units = take(tt_units(c));
    CHECK(units.find("\"name\":\"USB\"") != std::string::npos);

    auto roots = take(tt_children(c, uid, -1));
    CHECK(roots.find("M\xC3\xBAsica") != std::string::npos);
    CHECK(roots.find("\"is_dir\":true") < roots.find("notas.txt"));  // carpetas primero

    {
        auto pos = roots.find("\"id\":");
        int64_t first = std::stoll(roots.substr(pos + 5));
        auto one = take(tt_entry(c, first));
        CHECK(one.find("M\xC3\xBAsica") != std::string::npos && one.find("\"parent_id\":null") != std::string::npos);
        CHECK(tt_entry(c, 999999) == nullptr);
    }

    auto hits = take(tt_search(c, "cancion", -1, -1, nullptr, 0, 10));
    CHECK(hits.find("01 Canci\xC3\xB3n.flac") != std::string::npos);
    CHECK(hits.find("\"path\":\"USB:\\\\") != std::string::npos);
    CHECK(take(tt_search_ex(c, "cancion", -1, -1, nullptr, 1, 10, 100, -1)).find("01 Canci") != std::string::npos);
    CHECK(take(tt_search_ex(c, "cancion", -1, -1, nullptr, 1, 10, 1000, -1)) == "[]");
    CHECK(take(tt_search_ex(c, "cancion", -1, -1, nullptr, 1, 10, -1, 100)) == "[]");
    auto none = take(tt_search(c, "cancion", -1, -1, "mp3", 0, 10));
    CHECK(none == "[]");

    auto again = take(tt_scan_plan(c, b8.c_str()));
    CHECK(again.find("\"plan\"") != std::string::npos);
    CHECK(tt_scan_update(c, b8.c_str(), uid) == 0);

    {
        const std::string st = take(tt_stats_detail(c));
        CHECK(st.find("\"categories\":[") != std::string::npos && st.find("\"largest_units\":[") != std::string::npos);
        CHECK(st.find("\"key\":\"flac\"") != std::string::npos);
        CHECK(tt_report_stats(c, "html", "tt_capi_est.html") == 0);
        std::remove("tt_capi_est.html");
        CHECK(tt_stats_detail(nullptr) == nullptr);
    }
    CHECK(tt_report(c, "unidades", "xlsx", "tt_capi.xlsx", -1, -1, 0) == 0);
    CHECK(tt_report(c, "lista", "html", "tt_capi.html", uid, -1, 1) == 0);
    auto read_all = [](const char* f) {
        std::ifstream in(f, std::ios::binary);
        return std::string(std::istreambuf_iterator<char>(in), {});
    };
    // Lista con subcarpetas: columna «Carpeta» con la carpeta de cada archivo.
    CHECK(tt_report_ex(c, "lista", "txt", "tt_capi_l.txt", uid, -1, 1, 0) == 0);
    {
        auto txt = read_all("tt_capi_l.txt");
        CHECK(txt.find("Carpeta") != std::string::npos);
        auto pf = txt.find("01 Canci\xC3\xB3n.flac ");
        CHECK(pf != std::string::npos && txt.find(" M\xC3\xBAsica ", pf) < txt.find("\r\n", pf));
    }
    // En árbol: el archivo sangrado debajo de su carpeta, y la carpeta con el tamaño de su contenido.
    CHECK(tt_report_ex(c, "lista", "txt", "tt_capi_a.txt", uid, -1, 1, 1) == 0);
    {
        auto txt = read_all("tt_capi_a.txt");
        auto pm = txt.find("\r\nM\xC3\xBAsica ");
        auto pc = txt.find("\r\n    01 Canci\xC3\xB3n.flac");
        CHECK(pm != std::string::npos && pc != std::string::npos && pm < pc);
        auto ph = txt.find("Nombre ");  // encabezados sin columna «Carpeta»
        CHECK(ph != std::string::npos && txt.find("Carpeta", ph) > txt.find("\r\n", ph));
        CHECK(txt.find("300 B") != std::string::npos);
    }
    CHECK(tt_report_ex(c, "lista", "xlsx", "tt_capi_a.xlsx", uid, -1, 1, 1) == 0);
    CHECK(tt_report_ex(c, "lista", "docx", "tt_capi_a.docx", uid, -1, 1, 1) == 0);
    CHECK(tt_report_ex(c, "lista", "odt", "tt_capi_a.odt", uid, -1, 1, 1) == 0);
    CHECK(tt_report_ex(c, "lista", "rtf", "tt_capi_a.rtf", uid, -1, 1, 1) == 0);
    CHECK(tt_report_ex(c, "lista", "html", "tt_capi_a.html", uid, -1, 1, 1) == 0);
    CHECK(read_all("tt_capi_a.html").find("<tr class=\"b\">") != std::string::npos);
    // Informe de lo seleccionado: contenedores con su tipo, sangrados.
    {
        TTCatalog* cs[] = {c};
        const std::string sel = "0 catalog 0\n0 unit " + std::to_string(uid) + "\n";
        CHECK(tt_report_selection(cs, "Prueba", 1, sel.c_str(), "txt", "tt_capi_s.txt", 1) == 0);
        auto txt = read_all("tt_capi_s.txt");
        CHECK(txt.find("Cat\xC3\xA1logo: Prueba") != std::string::npos);
        // La unidad va dentro del catálogo marcado: sale una sola vez, sangrada bajo su grupo.
        CHECK(tt_report_selection(cs, "Prueba", 1, "0 catalog 0\n", "txt", "tt_capi_s3.txt", 1) == 0);
        CHECK(read_all("tt_capi_s3.txt") == txt);
        std::remove("tt_capi_s3.txt");
        CHECK(txt.find("\r\n        Unidad: ") != std::string::npos);
        CHECK(txt.find("Carpeta: M\xC3\xBAsica") != std::string::npos);
        CHECK(tt_report_selection(cs, "Prueba", 1, "0 unit " "1\n", "csv", "tt_capi_s.csv", 0) == 0);
        CHECK(read_all("tt_capi_s.csv").find("Ruta") != std::string::npos);
        CHECK(tt_report_selection(cs, "Prueba", 1, "", "txt", "tt_capi_s2.txt", 1) != 0);
        for (const char* f : {"tt_capi_s.txt", "tt_capi_s.csv"}) std::remove(f);
    }
    // Por unidades y espacio, solo con las unidades elegidas.
    {
        const std::string ids = std::to_string(uid);
        CHECK(tt_report_units(c, "unidades", "txt", "tt_capi_u.txt", ids.c_str()) == 0);
        CHECK(read_all("tt_capi_u.txt").find("1 de 1 unidades") != std::string::npos);
        CHECK(tt_report_units(c, "espacio", "txt", "tt_capi_u.txt", "999999") == 0);  // ninguna de esas
        auto txt = read_all("tt_capi_u.txt");
        CHECK(txt.find("0 de 1 unidades") != std::string::npos);
        CHECK(tt_report_units(c, "espacio", "txt", "tt_capi_u.txt", "") == 0);  // todas
        CHECK(read_all("tt_capi_u.txt").find(" de 1 unidades") == std::string::npos);
        CHECK(tt_report_units(c, "lista", "txt", "tt_capi_u.txt", "") != 0);
        std::remove("tt_capi_u.txt");
    }
    CHECK(tt_report(c, "otro", "html", "tt_capi_x.html", -1, -1, 0) != 0);
    CHECK(std::string(tt_last_error()).find("desconocido") != std::string::npos);

    // Cambiar nombres, mover y borrar (en un catálogo aparte para no alterar lo de arriba).
    {
        const char* p2 = "tt_capi_cambios.ttc";
        std::remove(p2);
        TTCatalog* k = tt_open(p2);
        CHECK(k != nullptr);
        int64_t g1 = tt_group_add(k, "Discos", -1);
        int64_t g2 = tt_group_add(k, "Externos", g1);
        int64_t u1 = tt_scan_add(k, b8.c_str(), "USB", g2);
        int64_t u2 = tt_scan_add(k, b8.c_str(), "Copia", g1);
        CHECK(u1 > 0 && u2 > 0);
        // Un grupo no puede ir dentro de su propio subgrupo.
        CHECK(tt_group_set_parent(k, g1, g2) != 0);
        CHECK(tt_group_set_parent(k, g2, -1) == 0);
        CHECK(tt_unit_set_group(k, u2, g2) == 0);
        CHECK(take(tt_groups(k)).find("\"direct_units\":[" + std::to_string(u1) + "," + std::to_string(u2) + "]") !=
              std::string::npos);
        CHECK(tt_unit_set_group(k, u2, -1) == 0);
        // Orden manual del árbol: cada id recibe su posición (1, 2…).
        CHECK(take(tt_units(k)).find("\"order\":0") != std::string::npos);
        CHECK(tt_set_order(k, "unit", (std::to_string(u2) + "\n" + std::to_string(u1)).c_str()) == 0);
        {
            const std::string us = take(tt_units(k));
            CHECK(us.find("\"order\":1") != std::string::npos && us.find("\"order\":2") != std::string::npos);
        }
        CHECK(tt_set_order(k, "group", (std::to_string(g2) + "\n" + std::to_string(g1)).c_str()) == 0);
        CHECK(take(tt_groups(k)).find("\"order\":2") != std::string::npos);
        CHECK(tt_set_order(k, "otra", "1") != 0);
        // Nombres: también cambia la búsqueda y la extensión.
        CHECK(tt_rename(k, "unidad", u1, "  Pendrive  ") == 0);
        CHECK(take(tt_units(k)).find("\"name\":\"Pendrive\"") != std::string::npos);
        CHECK(tt_rename(k, "grupo", g1, "") != 0);
        auto hit = take(tt_search(k, "notas", u1, -1, nullptr, 0, 10));
        auto pid = hit.find("\"id\":");
        CHECK(pid != std::string::npos);
        int64_t notas = std::stoll(hit.substr(pid + 5));
        CHECK(tt_rename(k, "entrada", notas, "apuntes.md") == 0);
        CHECK(take(tt_search(k, "notas", u1, -1, nullptr, 0, 10)) == "[]");
        CHECK(take(tt_search(k, "apuntes", u1, -1, nullptr, 0, 10)).find("\"ext\":\"md\"") != std::string::npos);
        CHECK(tt_rename(k, "entrada", notas, "a/b") != 0);
        // Copiar a otro catálogo: la unidad entera y solo una carpeta.
        {
            const char* p3 = "tt_capi_destino.ttc";
            std::remove(p3);
            TTCatalog* d = tt_open(p3);
            int64_t gd = tt_group_add(d, "Copias", -1);
            int64_t cu = tt_copy_unit(k, d, u1, -1, gd, nullptr);
            CHECK(cu > 0);
            CHECK(take(tt_units(d)).find("\"name\":\"Pendrive\"") != std::string::npos);
            CHECK(take(tt_search(d, "cancion", -1, -1, nullptr, 0, 10)).find("01 Canci") != std::string::npos);
            auto m = take(tt_search(k, "musica", u1, -1, nullptr, 0, 10));
            int64_t fm = std::stoll(m.substr(m.find("\"id\":") + 5));
            int64_t cf = tt_copy_unit(k, d, u1, fm, -1, "Solo m\xC3\xBAsica");
            CHECK(cf > 0);
            auto us = take(tt_units(d));
            CHECK(us.find("M\xC3\xBAsica\",\"media_type\"") != std::string::npos);  // …/Música
            CHECK(take(tt_children(d, cf, -1)).find("01 Canci") != std::string::npos);  // el archivo, en la raíz
            CHECK(take(tt_stats(d)).find("\"units\":2") != std::string::npos);
            CHECK(tt_copy_unit(k, d, u1, 999999, -1, nullptr) < 0);
            // Duplicar dentro del mismo catálogo.
            int64_t dup = tt_copy_unit(k, k, u1, -1, -1, "Copia");
            CHECK(dup > 0 && dup != u1);
            CHECK(tt_delete_unit(k, dup) == 0);
            tt_close(d);
            std::remove(p3);
        }
        // Borrar una carpeta con su contenido.
        auto mus = take(tt_search(k, "musica", u1, -1, nullptr, 0, 10));
        int64_t carpeta = std::stoll(mus.substr(mus.find("\"id\":") + 5));
        CHECK(take(tt_folder_totals(k, carpeta)).rfind("{\"folders\":0,\"files\":1,\"bytes\":300,\"newest\":", 0) == 0);
        CHECK(take(tt_unit_newest(k, u1)).rfind("{\"newest\":", 0) == 0);
        CHECK(take(tt_stats(k)).find("\"created\":\"20") != std::string::npos);
        CHECK(tt_delete_entry(k, carpeta) == 0);
        CHECK(take(tt_search(k, "cancion", u1, -1, nullptr, 0, 10)) == "[]");
        CHECK(tt_delete_entry(k, carpeta) != 0);
        // Borrar un grupo dejando sus unidades: pasan a «Sin grupo».
        CHECK(tt_delete_group(k, g2, 0) == 0);
        CHECK(take(tt_stats(k)).find("\"units\":2") != std::string::npos);
        // Borrar una unidad: desaparece también de la búsqueda.
        CHECK(tt_delete_unit(k, u2) == 0);
        CHECK(take(tt_search(k, "cancion", -1, -1, nullptr, 0, 10)) == "[]");
        CHECK(take(tt_stats(k)).find("\"units\":1") != std::string::npos);
        // Borrar un grupo con sus unidades.
        int64_t g3 = tt_group_add(k, "Viejos", -1);
        CHECK(tt_unit_set_group(k, u1, g3) == 0);
        CHECK(tt_delete_group(k, g3, 1) == 0);
        CHECK(take(tt_stats(k)).find("\"units\":0") != std::string::npos);
        CHECK(take(tt_search(k, "apuntes", -1, -1, nullptr, 0, 10)) == "[]");
        CHECK(tt_delete_unit(k, u1) != 0);
        tt_close(k);
        std::remove(p2);
    }

    // Solo algunas carpetas: Fotos/Viaje y Docs, con todo su contenido; Otros y raiz.txt no.
    {
        fs::path sel = fs::temp_directory_path() / "tt_capi_sel";
        fs::remove_all(sel);
        fs::create_directories(sel / "Fotos" / "Viaje" / "Dia1");
        fs::create_directories(sel / "Fotos" / "Casa");
        fs::create_directories(sel / "Docs" / "Sub");
        fs::create_directories(sel / "Otros");
        std::ofstream(sel / "Fotos" / "Viaje" / "Dia1" / "playa.jpg") << "x";
        std::ofstream(sel / "Fotos" / "Casa" / "salon.jpg") << "x";
        std::ofstream(sel / "Docs" / "Sub" / "carta.txt") << "x";
        std::ofstream(sel / "Otros" / "nada.txt") << "x";
        std::ofstream(sel / "raiz.txt") << "x";
        const std::string s8 = sel.u8string();
        const char* p4 = "tt_capi_sel.ttc";
        std::remove(p4);
        TTCatalog* k = tt_open(p4);
        auto pl = take(tt_scan_plan_ex(k, s8.c_str(), "Fotos/Viaje\nDocs/\n"));
        CHECK(pl.find("\"only_paths\":\"Docs\\nFotos/Viaje\"") != std::string::npos);
        int64_t su = tt_scan_add_ex(k, s8.c_str(), "Seleccion", -1, "Fotos/Viaje\nDocs/\n");
        CHECK(su > 0);
        auto found = [&](const char* q) { return take(tt_search(k, q, su, -1, nullptr, 0, 10)) != "[]"; };
        CHECK(found("playa") && found("carta") && found("Fotos"));
        CHECK(!found("salon") && !found("nada") && !found("raiz") && !found("Casa") && !found("Otros"));
        CHECK(take(tt_units(k)).find("\"only_paths\":\"Docs\\nFotos/Viaje\"") != std::string::npos);
        // Al actualizar se vuelven a leer solo esas carpetas.
        std::ofstream(sel / "Fotos" / "Viaje" / "monte.jpg") << "x";
        std::ofstream(sel / "Otros" / "nuevo.txt") << "x";
        CHECK(tt_scan_update(k, s8.c_str(), su) == 0);
        CHECK(found("monte") && found("playa") && !found("nuevo") && !found("salon"));
        // El plan con la misma selección reconoce la unidad.
        pl = take(tt_scan_plan_ex(k, s8.c_str(), "Docs\nFotos/Viaje"));
        CHECK(pl.find("\"match_unit_id\":" + std::to_string(su)) != std::string::npos);
        // Una unidad con todo el disco es distinta.
        pl = take(tt_scan_plan(k, s8.c_str()));
        CHECK(pl.find("\"match_unit_id\":0") != std::string::npos);
        // Copiar solo «Fotos»: la selección pasa a ser relativa («Viaje»).
        auto fh = take(tt_search(k, "Fotos", su, -1, nullptr, 0, 10));
        int64_t ff = std::stoll(fh.substr(fh.find("\"id\":") + 5));
        int64_t cf = tt_copy_unit(k, k, su, ff, -1, nullptr);
        CHECK(cf > 0);
        CHECK(take(tt_units(k)).find("\"only_paths\":\"Viaje\"") != std::string::npos);
        tt_close(k);
        for (auto f : {"tt_capi_sel.ttc", "tt_capi_sel.ttc-wal", "tt_capi_sel.ttc-shm"}) std::remove(f);
        fs::remove_all(sel);
    }

    // Duplicados: la misma carpeta leída dos veces (dos unidades) y su informe.
    {
        const char* p5 = "tt_capi_dup.ttc";
        std::remove(p5);
        TTCatalog* k = tt_open(p5);
        int64_t u1 = tt_scan_add(k, b8.c_str(), "USB", -1);
        int64_t u2 = tt_scan_add(k, b8.c_str(), "Copia", -1);
        CHECK(u1 > 0 && u2 > 0);
        auto d = take(tt_duplicates(k, 1, -1, -1, nullptr, 0));
        CHECK(d.rfind("{\"groups_found\":2,\"total_wasted\":304,\"duplicate_items\":2,", 0) == 0);
        CHECK(d.find("\"kind\":\"name_size\"") != std::string::npos);
        CHECK(d.find("\"unit_name\":\"Copia\"") != std::string::npos);
        CHECK(d.find("\"relative\":\"\\\\M\xC3\xBAsica\\\\01 Canci\xC3\xB3n.flac\"") != std::string::npos);
        // El de más espacio primero; el archivo de la raíz no tiene carpeta.
        CHECK(d.find("01 Canci") < d.find("notas.txt"));
        CHECK(d.find("\"parent_id\":null,\"path\":\"Copia:\\\\notas.txt\"") != std::string::npos);
        // Tamaño mínimo y unidades.
        CHECK(take(tt_duplicates(k, 1, 100, -1, nullptr, 0)).rfind("{\"groups_found\":1,", 0) == 0);
        CHECK(take(tt_duplicates(k, 1, -1, -1, std::to_string(u1).c_str(), 0)).rfind("{\"groups_found\":0,", 0) == 0);
        const std::string ambas = std::to_string(u1) + "," + std::to_string(u2);
        CHECK(take(tt_duplicates(k, 3, -1, 0, ambas.c_str(), 1)).rfind("{\"groups_found\":2,\"total_wasted\":300,", 0) ==
              0);  // como mucho 1 grupo: el que más libera
        CHECK(tt_duplicates(k, 0, -1, -1, nullptr, 0) == nullptr);
        auto read_all = [](const char* f) {
            std::ifstream in(f, std::ios::binary);
            return std::string(std::istreambuf_iterator<char>(in), {});
        };
        CHECK(tt_report_duplicates(k, 1, -1, -1, nullptr, "txt", "tt_capi_d.txt", 1) == 0);
        {
            auto txt = read_all("tt_capi_d.txt");
            CHECK(txt.find("Informe de duplicados") != std::string::npos);
            CHECK(txt.find("Mismo nombre y tama\xC3\xB1o") != std::string::npos);
            auto pg = txt.find("\r\n01 Canci\xC3\xB3n.flac ");
            auto pc = txt.find("\r\n    01 Canci\xC3\xB3n.flac ");
            CHECK(pg != std::string::npos && pc != std::string::npos && pg < pc);
            CHECK(txt.find("Total: 2 grupos, 2 copias de m\xC3\xA1s") != std::string::npos);
        }
        CHECK(tt_report_duplicates(k, 1, -1, -1, std::to_string(u2).c_str(), "txt", "tt_capi_d2.txt", 1) == 0);
        CHECK(read_all("tt_capi_d2.txt").find("Unidad: Copia") != std::string::npos);
        CHECK(tt_report_duplicates(k, 1, -1, -1, nullptr, "csv", "tt_capi_d.csv", 1) == 0);
        CHECK(read_all("tt_capi_d.csv").find("Grupo;Nombre;Tipo;Copias") != std::string::npos);
        for (const char* f : {"xlsx", "html", "docx", "ods", "odt", "rtf"}) {
            const std::string out = std::string("tt_capi_d.") + f;
            CHECK(tt_report_duplicates(k, 7, -1, -1, nullptr, f, out.c_str(), 1) == 0);
            CHECK(fs::file_size(out) > 0);
            std::remove(out.c_str());
        }
        tt_close(k);
        for (const char* f : {"tt_capi_dup.ttc", "tt_capi_dup.ttc-wal", "tt_capi_dup.ttc-shm", "tt_capi_d.txt",
                              "tt_capi_d2.txt", "tt_capi_d.csv"})
            std::remove(f);
    }

    CHECK(tt_save_as(c, "tt_capi.ttcz", 1) == 0);
    const std::string unidades_guardadas = take(tt_units(c)), totales_guardados = take(tt_stats(c));
    {
        // Disco de vídeo: una carpeta VIDEO_TS (aunque esté en minúsculas) en el primer nivel.
        const fs::path peli = fs::temp_directory_path() / "tt_capi_peli";
        fs::remove_all(peli);
        fs::create_directories(peli / "video_ts");
        std::ofstream(peli / "video_ts" / "VTS_01_1.VOB") << std::string(100, 'v');
        int64_t pid = tt_scan_add(c, peli.u8string().c_str(), "Peli", -1);
        CHECK(pid > 0);
        const auto us = take(tt_units(c));
        const auto at = us.find("\"name\":\"Peli\"");
        CHECK(at != std::string::npos && us.find("\"video_disc\":\"dvd\"", at) != std::string::npos);
        CHECK(us.find("\"video_disc\":\"\"") != std::string::npos);  // las demás, no
        CHECK(tt_delete_unit(c, pid) == 0);
        fs::remove_all(peli);
    }
    tt_close(c);
    TTCatalog* c2 = tt_open_compressed("tt_capi.ttcz", "tt_capi_abierto.ttc");
    CHECK(c2 != nullptr);
    CHECK(take(tt_stats(c2)).find("\"files\":2") != std::string::npos);
    CHECK(take(tt_search(c2, "cancion", -1, -1, nullptr, 0, 10)).find("01 Canci") != std::string::npos);
    // Los recuentos guardados dentro del comprimido (tt_recuentos) dan lo mismo que contarlos...
    CHECK(take(tt_units(c2)) == unidades_guardadas);
    CHECK(take(tt_stats(c2)) == totales_guardados);
    {
        // ...y dejan de valer en cuanto cambian las entradas.
        const fs::path otra = fs::temp_directory_path() / "tt_capi_otra";
        fs::remove_all(otra);
        fs::create_directories(otra);
        std::ofstream(otra / "a.txt") << "hola";
        const int64_t id = tt_scan_add(c2, otra.u8string().c_str(), "Otra", -1);
        CHECK(id > 0);
        CHECK(take(tt_stats(c2)).find("\"files\":3") != std::string::npos);
        CHECK(tt_delete_unit(c2, id) == 0);
        CHECK(take(tt_stats(c2)).find("\"files\":2") != std::string::npos);
        fs::remove_all(otra);
    }
    tt_close(c2);
    {
        // Índice de búsqueda rehecho después, en otro hilo y con otra conexión, mientras se usa el catálogo.
        TTCatalog* c3 = tt_open_compressed_ex("tt_capi.ttcz", "tt_capi_luego.ttc", 1);
        CHECK(c3 != nullptr);
        CHECK(take(tt_search(c3, "cancion", -1, -1, nullptr, 0, 10)).find("01 Canci") == std::string::npos);
        int rc = -2;
        std::thread hilo([&] { rc = tt_rebuild_index_at("tt_capi_luego.ttc"); });
        CHECK(take(tt_stats(c3)).find("\"files\":2") != std::string::npos);  // se puede leer mientras tanto
        hilo.join();
        CHECK(rc == 0);
        CHECK(take(tt_search(c3, "cancion", -1, -1, nullptr, 0, 10)).find("01 Canci") != std::string::npos);
        tt_close(c3);
        for (const char* f : {"tt_capi_luego.ttc", "tt_capi_luego.ttc-wal", "tt_capi_luego.ttc-shm"}) std::remove(f);
    }

#ifndef _WIN32
    {
        // Android: nombre y número de serie de una unidad, dados por el sistema.
        const fs::path raiz = fs::temp_directory_path() / "tt_capi_pista";
        fs::remove_all(raiz);
        fs::create_directories(raiz / "sub");
        const std::string r = raiz.u8string();
        CHECK(tt_set_volume_hints((r + "\tPENDRIVE\t1234ABCD\t3\t1\n").c_str()) == 0);
        const auto v = take(tt_volume_of((r + "/sub").c_str()));
        CHECK(v.find("\"label\":\"PENDRIVE\"") != std::string::npos);
        CHECK(v.find("\"serial\":\"1234ABCD\"") != std::string::npos);
        CHECK(v.find("\"root\":\"" + r + "\"") != std::string::npos);
        CHECK(take(tt_volume_of((r + "x").c_str())).find("PENDRIVE") == std::string::npos);  // otra carpeta
        CHECK(tt_set_volume_hints("") == 0);
        CHECK(take(tt_volume_of(r.c_str())).find("PENDRIVE") == std::string::npos);
        fs::remove_all(raiz);
    }
#endif
    CHECK(tt_stats(nullptr) == nullptr);  // sin catálogo: error, no cierre del programa

    for (const char* f : {"tt_capi.ttc", "tt_capi.ttc-wal", "tt_capi.ttc-shm", "tt_capi.xlsx", "tt_capi.html",
                          "tt_capi.ttcz", "tt_capi_abierto.ttc", "tt_capi_abierto.ttc-wal", "tt_capi_abierto.ttc-shm"})
        std::remove(f);
    fs::remove_all(base);
    if (failures) return 1;
    std::cout << "Interfaz en C: todo correcto\n";
    return 0;
}
