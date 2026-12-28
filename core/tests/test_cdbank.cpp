// TotalTeca 2026 – pruebas de importar y exportar catálogos de CD Bank (.cba).
// Usa tests/cdbank/muestra.cba, hecha en CD Bank 2.8 con dos pendrives de prueba (ver docs/formato-cba.md):
// grupos con subgrupo, grupo extra, ubicación, ejemplar, alias de archivos, persona y préstamos «a» y «de».
#include <sqlite3.h>

#include <filesystem>
#include <iostream>
#include <string>

#include "totalteca/catalog.hpp"
#include "totalteca/cdbank.hpp"
#include "totalteca/collection.hpp"

namespace fs = std::filesystem;
using namespace totalteca;

static int failures = 0;
#define CHECK(c)                                                                  \
    do {                                                                          \
        if (!(c)) {                                                               \
            ++failures;                                                           \
            std::cerr << "FALLO " << __FILE__ << ":" << __LINE__ << "  " #c "\n"; \
        }                                                                         \
    } while (0)

static fs::path muestra() { return fs::path(__FILE__).parent_path() / "cdbank" / "muestra.cba"; }

static bool has(const std::string& s, const std::string& what) { return s.find(what) != std::string::npos; }

// Todo lo que pasa de un catálogo a otro, en texto, para comparar.
static std::string resumen(Catalog& cat) {
    const char* sql =
        "SELECT 'G|'||g.name||'|'||coalesce(p.name,'')||'|'||g.description FROM groups g "
        "LEFT JOIN groups p ON p.id=g.parent_id "
        "UNION ALL SELECT 'U|'||u.name||'|'||u.label||'|'||u.serial||'|'||u.filesystem||'|'||u.description||'|'||"
        "u.barcode||'|'||u.code||'|'||coalesce(u.price,'')||'|'||u.location||'|'||u.capacity||'|'||u.free_space||'|'||"
        "substr(u.cataloged_at,1,10)||'|'||(SELECT group_concat(g.name) FROM unit_groups ug JOIN groups g ON "
        "g.id=ug.group_id WHERE ug.unit_id=u.id) FROM units u "
        "UNION ALL SELECT 'E|'||u.name||'|'||e.is_dir||'|'||e.name||'|'||coalesce(p.name,'')||'|'||e.size||'|'||"
        "e.mtime||'|'||e.attr FROM entries e JOIN units u ON u.id=e.unit_id LEFT JOIN entries p ON p.id=e.parent_id "
        "UNION ALL SELECT 'A|'||e.name||'|'||a.alias FROM aliases a JOIN entries e ON e.id=a.entry_id "
        "UNION ALL SELECT 'B|'||name FROM borrowers "
        "UNION ALL SELECT 'L|'||u.name||'|'||b.name||'|'||l.lent_at||'|'||l.due_at||'|'||coalesce(l.returned_at,'-')||"
        "'|'||l.notes||'|'||l.direction FROM loans l JOIN units u ON u.id=l.unit_id JOIN borrowers b ON "
        "b.id=l.borrower_id "
        "UNION ALL SELECT 'P|'||name FROM locations "
        "ORDER BY 1";
    sqlite3_stmt* s = nullptr;
    sqlite3_prepare_v2(cat.handle(), sql, -1, &s, nullptr);
    std::string out;
    while (sqlite3_step(s) == SQLITE_ROW) {
        auto t = sqlite3_column_text(s, 0);
        out += (t ? reinterpret_cast<const char*>(t) : "(null)");
        out += "\n";
    }
    sqlite3_finalize(s);
    return out;
}

static int prueba();

int main() {
    try {
        return prueba();
    } catch (const std::exception& e) {
        std::cerr << "EXCEPCION: " << e.what() << "\n";
        return 2;
    }
}

static int prueba() {
    fs::path dir = fs::temp_directory_path() / "tt_test_cdbank";
    std::error_code ec0;
    fs::remove_all(dir, ec0);
    fs::create_directories(dir);

    // 1. Importar la muestra.
    Catalog a((dir / "a.db").string());
    auto ri = import_cdbank(muestra().string(), a);
    CHECK(ri.groups == 3);
    CHECK(ri.units == 2);
    CHECK(ri.folders == 8);
    CHECK(ri.files == 9);
    CHECK(ri.units_with_mismatch == 0);
    CHECK(ri.aliases == 2);
    CHECK(ri.borrowers == 1);
    CHECK(ri.loans == 2);
    std::string ra = resumen(a);
    CHECK(has(ra, "G|Subgrupo A1|Grupo A|"));
    CHECK(has(ra, "A|Canción ñandú.txt|Canción del ñandú (alias)"));
    CHECK(has(ra, "A|Bohemian Rhapsody - Queen.mp3|Mi canción favorita"));
    CHECK(has(ra, "P|Estantería 1"));
    CHECK(has(ra, "B|Persona Prueba"));
    // UNIDAD2 prestada «a» la persona (sin devolver) y UNIDAD1 prestada «de» ella (devuelta).
    CHECK(has(ra, "L|UNIDAD2|Persona Prueba|2026-12-17|2027-01-16|-|Préstamo de prueba|0"));
    CHECK(has(ra, "L|UNIDAD1|Persona Prueba|2026-12-17|2027-01-16|2026-12-17|Me lo prestaron y ya lo devolví|1"));
    // Ejemplares y grupos extra, en las notas; ubicación, código de barras, precio y código, en su sitio.
    CHECK(has(ra, "Comentario de la unidad 1: canción, ñandú, «comillas» y 10 € de prueba"));
    CHECK(has(ra, "Ejemplares en CD Bank: Copia en caja azul"));
    CHECK(has(ra, "También en los grupos de CD Bank: Grupo A / Subgrupo A1"));
    CHECK(has(ra, "|8412345678905|U1-001|12.5|Estantería 1|"));
    CHECK(has(ra, "U|UNIDAD2|UNIDAD2|"));

    // 2. Exportar y volver a importar: tiene que quedar igual.
    fs::path cba = dir / "Muestra (CDBANK).cba";
    auto re = export_cdbank(a, cba.string());
    CHECK(re.groups == 3);
    CHECK(re.units == 2);
    CHECK(re.folders == 8);
    CHECK(re.files == 9);
    CHECK(re.aliases == 2);
    CHECK(re.borrowers == 1);
    CHECK(re.loans == 2);
    CHECK(re.locations == 1);
    CHECK(re.specimens == 1);
    CHECK(re.unmapped_chars == 0);
    CHECK(re.truncated == 0);
    Catalog b((dir / "b.db").string());
    auto rb = import_cdbank(cba.string(), b);
    CHECK(rb.units_with_mismatch == 0);
    std::string rb_text = resumen(b);
    CHECK(rb_text == ra);
    if (rb_text != ra) std::cerr << "--- importada\n" << ra << "--- exportada e importada\n" << rb_text;

    // 3. Lo que CD Bank no tiene se cuenta (y no rompe nada); las letras que no existen salen como «?».
    sqlite3_exec(a.handle(),
                 "UPDATE entries SET comment='Nota', rating=4 WHERE name='Canción ñandú.txt';"
                 "UPDATE units SET name='Unidad ✓' WHERE name='UNIDAD2';"
                 "UPDATE borrowers SET contact='600 000 000';",
                 nullptr, nullptr, nullptr);
    add_alias(a, [&] {
        sqlite3_stmt* s = nullptr;
        sqlite3_prepare_v2(a.handle(), "SELECT id FROM entries WHERE name='Música'", -1, &s, nullptr);
        sqlite3_step(s);
        int64_t id = sqlite3_column_int64(s, 0);
        sqlite3_finalize(s);
        return id;
    }(), "Carpeta de música");
    auto rl = export_cdbank(a, (dir / "otra.cba").string());
    CHECK(rl.lost_entry_comments == 1);
    CHECK(rl.lost_ratings == 1);
    CHECK(rl.lost_folder_aliases == 1);
    CHECK(rl.lost_borrower_contacts == 1);
    CHECK(rl.unmapped_chars == 1);
    // La lista de textos que cambian dice dónde está, qué es y cómo queda.
    CHECK(rl.changed_texts == 1 && rl.changes.size() == 1);
    if (!rl.changes.empty()) {
        CHECK(rl.changes[0].what == "Unidad");
        CHECK(rl.changes[0].original == "Unidad ✓");
        CHECK(rl.changes[0].result == "Unidad ?");
    }
    // Un archivo: «Archivo», en su carpeta.
    sqlite3_exec(a.handle(), "UPDATE entries SET name='Canción ✓.txt' WHERE name='Canción ñandú.txt';", nullptr,
                 nullptr, nullptr);
    auto rf = export_cdbank(a, (dir / "archivo.cba").string());
    bool visto = false;
    for (const auto& ch : rf.changes)
        if (ch.what == "Archivo") {
            visto = true;
            CHECK(ch.where == "UNIDAD1:\\Documentos de prueba\\Año 2024\\Diciembre");
            CHECK(ch.result == "Canción ?.txt");
        }
    CHECK(visto);
    Catalog c((dir / "c.db").string());
    import_cdbank((dir / "otra.cba").string(), c);
    CHECK(has(resumen(c), "U|Unidad ?|"));

    // 4. Un catálogo con unidades sin grupo: van a «Sin grupo».
    Catalog d((dir / "d.db").string());
    Unit u;
    u.name = "Suelta";
    d.add_unit(u);
    export_cdbank(d, (dir / "suelta.cba").string());
    Catalog e((dir / "e.db").string());
    import_cdbank((dir / "suelta.cba").string(), e);
    CHECK(has(resumen(e), "U|Suelta|") && has(resumen(e), "|Sin grupo\n"));
    // Las notas de varias líneas van con \r\n (CD Bank las enseña seguidas si solo llevan \n).
    sqlite3_exec(d.handle(), "UPDATE units SET description='Formato: DVD'||char(10)||'Año: 1979' WHERE name='Suelta';",
                 nullptr, nullptr, nullptr);
    export_cdbank(d, (dir / "notas.cba").string());
    Catalog n((dir / "n.db").string());
    import_cdbank((dir / "notas.cba").string(), n);
    {
        sqlite3_stmt* s = nullptr;
        sqlite3_prepare_v2(n.handle(), "SELECT description FROM units WHERE name='Suelta'", -1, &s, nullptr);
        CHECK(sqlite3_step(s) == SQLITE_ROW);
        const char* t = reinterpret_cast<const char*>(sqlite3_column_text(s, 0));
        CHECK(t && std::string(t) == "Formato: DVD\r\nAño: 1979");
        sqlite3_finalize(s);
    }

    // 5. Pistas de CD de audio («Pista 01», ext "cda"): en CD Bank con «.cda»; las que ya lo llevan, igual.
    sqlite3_exec(d.handle(),
                 "INSERT INTO entries(unit_id,parent_id,is_dir,name,ext,size,mtime,attr) SELECT id,NULL,0,"
                 "'01 - Tanzila','cda',1000,0,0 FROM units WHERE name='Suelta';"
                 "INSERT INTO entries(unit_id,parent_id,is_dir,name,ext,size,mtime,attr) SELECT id,NULL,0,"
                 "'Pista 02.CDA','cda',1000,0,0 FROM units WHERE name='Suelta';",
                 nullptr, nullptr, nullptr);
    export_cdbank(d, (dir / "pistas.cba").string());
    Catalog f((dir / "f.db").string());
    import_cdbank((dir / "pistas.cba").string(), f);
    CHECK(has(resumen(f), "|01 - Tanzila.cda|") && has(resumen(f), "|Pista 02.CDA|"));

    // 6. CD de audio añadido antes del 12/12/2026: pistas renombradas por MusicBrainz sin ext; con duración y en la
    // raíz de un CD de audio, también salen con «.cda». Un archivo sin extensión de una unidad normal, no.
    sqlite3_exec(d.handle(),
                 "UPDATE units SET media_type=5 WHERE name='Suelta';"
                 "INSERT INTO entries(unit_id,parent_id,is_dir,name,ext,size,mtime,attr,duration) SELECT id,NULL,0,"
                 "'03 - El Salton','',1000,0,0,180000 FROM units WHERE name='Suelta';"
                 "INSERT INTO entries(unit_id,parent_id,is_dir,name,ext,size,mtime,attr,duration) SELECT id,NULL,0,"
                 "'LEEME','',10,0,0,0 FROM units WHERE name<>'Suelta' LIMIT 1;",
                 nullptr, nullptr, nullptr);
    export_cdbank(d, (dir / "pistas2.cba").string());
    Catalog g((dir / "g.db").string());
    import_cdbank((dir / "pistas2.cba").string(), g);
    CHECK(has(resumen(g), "|03 - El Salton.cda|"));
    CHECK(!has(resumen(g), "LEEME.cda"));

    std::error_code ec;  // en Windows los catálogos siguen abiertos hasta salir: lo que no se pueda, se queda
    fs::remove_all(dir, ec);
    if (failures) {
        std::cerr << failures << " fallos\n";
        return 1;
    }
    std::cout << "test_cdbank: todo bien\n";
    return 0;
}
