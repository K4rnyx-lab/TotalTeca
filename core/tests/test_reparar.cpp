// TotalTeca 2026 – pruebas de «Reparar nombres mal leídos» (UTF-8 leído como Windows-1252, pedido por el
// usuario el 18/12/2026): el arreglo de cada texto, los «�» de importaciones antiguas, y buscar y reparar en
// un catálogo (también con Buscar después).
#include <cstdio>
#include <iostream>
#include <optional>
#include <string>

#include <sqlite3.h>

#include "totalteca/catalog.hpp"
#include "totalteca/repair.hpp"
#include "totalteca/text.hpp"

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

static std::string texto(Catalog& cat, const std::string& sql) {
    sqlite3_stmt* st = nullptr;
    sqlite3_prepare_v2(cat.handle(), sql.c_str(), -1, &st, nullptr);
    std::string r;
    if (sqlite3_step(st) == SQLITE_ROW) {
        auto* t = sqlite3_column_text(st, 0);
        r = t ? reinterpret_cast<const char*>(t) : "";
    }
    sqlite3_finalize(st);
    return r;
}

static void remove_db(const std::string& path) {
    std::remove(path.c_str());
    std::remove((path + "-wal").c_str());
    std::remove((path + "-shm").c_str());
}

// Lo que haría CD Bank: el nombre UTF-8 leído como si fuera Windows-1252.
static std::string estropear(const std::string& utf8) { return cp1252_to_utf8(utf8); }

int main() {
    // Los bytes que Windows-1252 no usa ya no se pierden y vuelven a salir igual.
    CHECK_EQ(cp1252_to_utf8("\x81"), std::string("\xC2\x81"));
    CHECK_EQ(utf8_to_cp1252("\xC2\x81\xC2\x9D"), std::string("\x81\x9D"));

    // Textos sueltos.
    bool g = true;
    CHECK_EQ(repair_mojibake(estropear("Sénégal"), &g), std::string("Sénégal"));
    CHECK(!g);
    CHECK_EQ(repair_mojibake("SÃ©nÃ©gal"), std::string("Sénégal"));
    // Leído mal dos veces: se repara de una sola vez (n266).
    CHECK_EQ(repair_mojibake(estropear(estropear("Canción española"))), std::string("Canción española"));
    // También con signos (◁) y con la tilde aparte de los nombres de Mac («e» + U+0301), n267.
    CHECK_EQ(repair_mojibake(estropear(estropear("ost \u25C1 the kraken"))), std::string("ost \u25C1 the kraken"));
    CHECK_EQ(repair_mojibake(estropear(estropear("pre\u0301folk.jpg"))), std::string("préfolk.jpg"));
    CHECK_EQ(repair_mojibake("Pista â€“ 1"), std::string("Pista – 1"));
    CHECK_EQ(repair_mojibake(estropear("Canción ñandú «Ä»")), std::string("Canción ñandú «Ä»"));
    CHECK_EQ(repair_mojibake(estropear("日本語")), std::string("日本語"));
    // Bien escritos: nada que reparar.
    CHECK_EQ(repair_mojibake("Canción del ñandú"), std::string());
    CHECK_EQ(repair_mojibake("Café «París» 2º ¿Qué?"), std::string());
    CHECK_EQ(repair_mojibake("Queen - Bohemian Rhapsody.mp3"), std::string());
    // Mezclado: lo bien escrito se queda y lo estropeado se arregla.
    CHECK_EQ(repair_mojibake("Canción " + estropear("Sénégal")), std::string("Canción Sénégal"));
    // Tilde descompuesta (e + U+0301, como guarda macOS): se junta con su letra.
    const std::string descompuesta = "Se\xCC\x81ne\xCC\x81gal";
    CHECK_EQ(repair_mojibake(estropear(descompuesta), &g), std::string("Sénégal"));
    CHECK(!g);
    // Importado antes de este arreglo: el 0x81 de la tilde se perdió como «�» → lo más probable.
    std::string perdida = estropear(descompuesta);
    for (size_t p; (p = perdida.find("\xC2\x81")) != std::string::npos;) perdida.replace(p, 2, "\xEF\xBF\xBD");
    CHECK_EQ(repair_mojibake(perdida, &g), std::string("Sénégal"));
    CHECK(g);
    CHECK_EQ(repair_mojibake("â€\xEF\xBF\xBDHola", &g), std::string("”Hola"));
    CHECK(g);

    // En un catálogo: buscar lo que se puede reparar y repararlo (todo o solo lo elegido).
    const std::string path = "tt_reparar.ttc";
    remove_db(path);
    {
        Catalog cat(path);
        Group grupo;
        grupo.name = estropear("Música del Sénégal");
        const int64_t gid = cat.add_group(grupo);
        Unit u;
        u.name = estropear("Disco «Sénégal»");
        u.label = estropear("ÉTIQUETTE");
        const int64_t d1 = cat.add_unit(u);
        cat.add_unit_to_group(d1, gid);
        u.name = "Bien";
        u.label = "";
        const int64_t d2 = cat.add_unit(u);
        auto add = [&](int64_t unit, bool dir, const std::string& name, std::optional<int64_t> parent = {}) {
            Entry e;
            e.id = cat.next_entry_id();
            e.unit_id = unit;
            e.parent_id = parent;
            e.is_dir = dir;
            e.name = name;
            e.ext = dir ? "" : extension_of(name);
            e.mtime = 1710000000;
            cat.add_entry(e);
            return e.id;
        };
        const int64_t carpeta = add(d1, true, estropear("Canción"));
        const int64_t archivo = add(d1, false, estropear("Sénégal.MP3"), carpeta);
        add(d1, false, "Bien escrito.mp3", carpeta);
        const int64_t otro = add(d2, false, perdida + ".txt");
        sqlite3_exec(cat.handle(),
                     ("INSERT INTO aliases(entry_id,alias) VALUES(" + std::to_string(archivo) + ",'" +
                      estropear("Canción del Sénégal") + "')")
                         .c_str(),
                     nullptr, nullptr, nullptr);
        cat.rebuild_search_index();

        auto lista = find_name_repairs(cat);
        CHECK_EQ(lista.size(), static_cast<size_t>(7));  // grupo, unidad, etiqueta, carpeta, 2 archivos, alias
        for (const auto& r : lista) {
            if (r.kind == "entrada" && r.id == archivo) {
                CHECK_EQ(r.what, std::string("Archivo"));
                CHECK_EQ(r.where, estropear("Disco «Sénégal»") + ":\\" + estropear("Canción"));
                CHECK_EQ(r.repaired, std::string("Sénégal.MP3"));
            }
            if (r.kind == "entrada" && r.id == carpeta) CHECK_EQ(r.where, estropear("Disco «Sénégal»") + ":\\");
            if (r.kind == "entrada" && r.id == otro) CHECK(r.guessed);
            if (r.kind == "alias") CHECK_EQ(r.repaired, std::string("Canción del Sénégal"));
        }

        // Solo la unidad.
        CHECK_EQ(apply_name_repairs(cat, {{"unidad", d1}}), static_cast<int64_t>(1));
        CHECK_EQ(find_name_repairs(cat).size(), static_cast<size_t>(6));
        // El resto.
        CHECK_EQ(apply_name_repairs(cat), static_cast<int64_t>(6));
        CHECK(find_name_repairs(cat).empty());
        CHECK_EQ(cat.unit(d1)->name, std::string("Disco «Sénégal»"));
        CHECK_EQ(cat.unit(d1)->label, std::string("ÉTIQUETTE"));
        CHECK_EQ(texto(cat, "SELECT name FROM entries WHERE id=" + std::to_string(archivo)), std::string("Sénégal.MP3"));
        CHECK_EQ(texto(cat, "SELECT ext FROM entries WHERE id=" + std::to_string(archivo)), std::string("mp3"));
        CHECK_EQ(texto(cat, "SELECT name FROM entries WHERE id=" + std::to_string(otro)), std::string("Sénégal.txt"));
        CHECK_EQ(texto(cat, "SELECT name FROM groups"), std::string("Música del Sénégal"));
        CHECK_EQ(texto(cat, "SELECT alias FROM aliases"), std::string("Canción del Sénégal"));
        // Buscar ya los encuentra por su nombre bueno (y sin tildes).
        SearchOptions o;
        o.query = "senegal";
        CHECK_EQ(cat.search(o).size(), static_cast<size_t>(2));
    }
    remove_db(path);

    if (failures) {
        std::cerr << failures << " fallos\n";
        return 1;
    }
    std::cout << "Reparar nombres: todo bien\n";
    return 0;
}
