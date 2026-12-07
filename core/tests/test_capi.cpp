// TotalTeca 2026 – pruebas de la interfaz en C (la que usarán las pantallas).
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <iterator>
#include <string>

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
        // Borrar una carpeta con su contenido.
        auto mus = take(tt_search(k, "musica", u1, -1, nullptr, 0, 10));
        int64_t carpeta = std::stoll(mus.substr(mus.find("\"id\":") + 5));
        CHECK(take(tt_folder_totals(k, carpeta)) == "{\"folders\":0,\"files\":1,\"bytes\":300}");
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

    CHECK(tt_save_as(c, "tt_capi.ttcz", 1) == 0);
    tt_close(c);
    TTCatalog* c2 = tt_open_compressed("tt_capi.ttcz", "tt_capi_abierto.ttc");
    CHECK(c2 != nullptr);
    CHECK(take(tt_stats(c2)).find("\"files\":2") != std::string::npos);
    tt_close(c2);

    CHECK(tt_stats(nullptr) == nullptr);  // sin catálogo: error, no cierre del programa

    for (const char* f : {"tt_capi.ttc", "tt_capi.ttc-wal", "tt_capi.ttc-shm", "tt_capi.xlsx", "tt_capi.html",
                          "tt_capi.ttcz", "tt_capi_abierto.ttc", "tt_capi_abierto.ttc-wal", "tt_capi_abierto.ttc-shm"})
        std::remove(f);
    fs::remove_all(base);
    if (failures) return 1;
    std::cout << "Interfaz en C: todo correcto\n";
    return 0;
}
