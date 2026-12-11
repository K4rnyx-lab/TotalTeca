// TotalTeca 2026 – pruebas de ubicaciones, préstamos, exportar/importar (xlsx y CSV) y
// «Comparar con lo catalogado», a través de la interfaz en C.
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <iterator>
#include <string>

#include "totalteca/capi.h"

static int failures = 0;
#define CHECK(c)                                                                                  \
    do {                                                                                          \
        if (!(c)) {                                                                               \
            ++failures;                                                                           \
            std::cerr << "FALLO " << __LINE__ << ": " #c " · " << tt_last_error() << "\n";       \
        }                                                                                         \
    } while (0)

static std::string take(char* p) {
    std::string s = p ? p : "";
    tt_free(p);
    return s;
}

static bool has(const std::string& s, const std::string& what) { return s.find(what) != std::string::npos; }

static size_t count(const std::string& s, const std::string& what) {
    size_t n = 0;
    for (size_t p = s.find(what); p != std::string::npos; p = s.find(what, p + 1)) ++n;
    return n;
}

namespace fs = std::filesystem;

static void write(const fs::path& p, const std::string& data) {
    std::ofstream(p, std::ios::binary) << data;
}

int main() {
    fs::path base = fs::temp_directory_path() / "tt_prestamos";
    fs::remove_all(base);
    fs::create_directories(base / "disco" / "Fotos");
    fs::create_directories(base / "disco" / "Viejo");
    write(base / "disco" / "Fotos" / "a.jpg", std::string(100, 'a'));
    write(base / "disco" / "Fotos" / "b.jpg", std::string(200, 'b'));
    write(base / "disco" / "Viejo" / "c.txt", "c");
    write(base / "disco" / "notas.txt", "hola");
    const std::string disco = (base / "disco").u8string();
    const std::string path = (base / "p.ttc").u8string();

    TTCatalog* c = tt_open(path.c_str());
    CHECK(c != nullptr);
    int64_t u1 = tt_scan_add(c, disco.c_str(), "Disco 1", -1);
    int64_t u2 = tt_scan_add(c, (base / "disco" / "Fotos").u8string().c_str(), "Fotos sueltas", -1);
    CHECK(u1 > 0 && u2 > 0);

    // ---- Ubicaciones
    int64_t l1 = tt_location_add(c, "Estantería 2", "Salón");
    int64_t l2 = tt_location_add(c, "Caja azul", "");
    CHECK(l1 > 0 && l2 > 0);
    CHECK(tt_location_add(c, "  ", "") == -1);
    CHECK(tt_unit_set_location(c, u1, l1) == 0);
    auto locs = take(tt_locations(c));
    CHECK(has(locs, "\"name\":\"Caja azul\""));
    CHECK(has(locs, "\"name\":\"Estantería 2\",\"description\":\"Salón\",\"units\":1"));
    auto units = take(tt_units(c));
    CHECK(has(units, "\"location\":\"Estantería 2\""));
    CHECK(has(units, "\"location_id\":" + std::to_string(l1)));
    CHECK(tt_location_update(c, l1, "Estantería 3", "Salón") == 0);
    CHECK(has(take(tt_units(c)), "\"location\":\"Estantería 3\""));
    CHECK(tt_location_delete(c, l2) == 0);
    CHECK(!has(take(tt_locations(c)), "Caja azul"));

    // ---- Personas y préstamos
    int64_t ana = tt_borrower_add(c, "Ana", "ana@example.com", "");
    int64_t luis = tt_borrower_add(c, "Luis", "", "");
    CHECK(ana > 0 && luis > 0);
    int64_t p1 = tt_lend(c, u1, ana, "2026-01-10", 30, "con funda");
    CHECK(p1 > 0);
    CHECK(tt_lend(c, u1, luis, "", 30, "") == -1);  // ya está prestada
    int64_t p2 = tt_lend(c, u2, luis, "", 30, "");
    CHECK(p2 > 0);
    auto activos = take(tt_loans(c, 0, 0, nullptr));
    CHECK(count(activos, "\"id\":") == 2);
    CHECK(has(activos, "\"due_at\":\"2026-02-09\""));
    auto vencidos = take(tt_loans(c, 1, 0, "2026-03-01"));
    CHECK(count(vencidos, "\"id\":") == 1 && has(vencidos, "\"borrower_name\":\"Ana\""));
    CHECK(has(take(tt_loans(c, 1, 0, nullptr)), "\"overdue\":true"));  // el de enero ya venció hoy
    CHECK(tt_borrower_delete(c, ana) == -1);
    CHECK(tt_loan_update(c, p1, "2026-02-20", "con funda y libreto") == 0);
    CHECK(tt_loan_update(c, p1, "2025-01-01", "") == -1);
    CHECK(tt_loan_return(c, p1, "2026-02-15") == 0);
    CHECK(tt_loan_return(c, p1, "") == -1);  // ya devuelto
    auto hist = take(tt_loans(c, 2, u1, nullptr));
    CHECK(has(hist, "\"returned_at\":\"2026-02-15\"") && has(hist, "con funda y libreto"));
    CHECK(count(take(tt_loans(c, 3, 0, nullptr)), "\"id\":") == 2);
    auto pers = take(tt_borrowers(c));
    CHECK(has(pers, "\"name\":\"Ana\",\"contact\":\"ana@example.com\",\"notes\":\"\",\"active\":0,\"loans\":1"));

    // ---- Exportar e importar en el mismo catálogo: todo igual
    const std::string xlsx = (base / "prestamos.xlsx").u8string();
    const std::string csv = (base / "prestamos.csv").u8string();
    CHECK(tt_loans_export(c, "xlsx", xlsx.c_str()) == 0);
    CHECK(tt_loans_export(c, "csv", csv.c_str()) == 0);
    CHECK(tt_loans_export(c, "pdf", csv.c_str()) == -1);
    for (const auto& f : {xlsx, csv}) {
        auto plan = take(tt_loans_import(c, f.c_str(), 0));
        CHECK(has(plan, "\"add\":0,\"update\":0"));
        CHECK(has(plan, "\"skip\":0"));
        CHECK(count(plan, "\"action\":\"same\"") == 6);  // 1 ubicación, 2 personas, 1 unidad, 2 préstamos
    }

    // ---- Importar en otro catálogo con las mismas unidades
    const std::string path2 = (base / "q.ttc").u8string();
    TTCatalog* d = tt_open(path2.c_str());
    CHECK(d != nullptr);
    int64_t v1 = tt_scan_add(d, disco.c_str(), "Disco 1", -1);
    CHECK(v1 > 0);
    auto plan = take(tt_loans_import(d, xlsx.c_str(), 0));
    // Ubicación, 2 personas, ubicación de «Disco 1», préstamo de Disco 1; «Fotos sueltas» no está.
    CHECK(has(plan, "\"add\":4,\"update\":1,\"same\":0,\"skip\":1"));
    CHECK(has(plan, "No hay ninguna unidad con ese nombre"));
    CHECK(take(tt_locations(d)) == "[]");  // la vista previa no cambia nada
    auto hecho = take(tt_loans_import(d, xlsx.c_str(), 1));
    CHECK(has(hecho, "\"add\":4,\"update\":1"));
    CHECK(has(take(tt_units(d)), "\"location\":\"Estantería 3\""));
    auto h2 = take(tt_loans(d, 2, v1, nullptr));
    CHECK(has(h2, "\"lent_at\":\"2026-01-10\"") && has(h2, "\"due_at\":\"2026-02-20\"") &&
          has(h2, "\"returned_at\":\"2026-02-15\""));
    CHECK(has(take(tt_loans_import(d, csv.c_str(), 0)), "\"add\":0,\"update\":0"));

    // ---- CSV escrito a mano (Excel: Windows-1252, comas, fechas d/m/aaaa, sin columna Tipo)
    const std::string mano = (base / "mano.csv").u8string();
    write(base / "mano.csv",
          "Unidad,Persona,Prestado el,Devolver el\r\n"
          "Disco 1,Mar\xED" "a,1/3/2026,15/03/2026\r\n"
          "Otro,Pepe,01/03/2026,\r\n");
    auto pm = take(tt_loans_import(d, mano.c_str(), 0));
    CHECK(has(pm, "\"name\":\"María\""));  // persona nueva, con la tilde bien
    CHECK(has(pm, "Prestado el 01/03/2026, devolver el 15/03/2026"));
    CHECK(has(pm, "\"skip\":1"));
    CHECK(tt_loans_import(d, (base / "disco" / "notas.txt").u8string().c_str(), 0) == nullptr);  // sin títulos
    tt_close(d);

    // ---- Comparar con lo catalogado (sin cambiar el catálogo)
    write(base / "disco" / "Fotos" / "b.jpg", std::string(250, 'b'));       // cambia de tamaño
    write(base / "disco" / "Fotos" / "nueva.jpg", std::string(10, 'n'));   // nuevo
    fs::remove_all(base / "disco" / "Viejo");                               // carpeta y archivo eliminados
    auto cmp = take(tt_compare_unit(c, disco.c_str(), u1));
    CHECK(has(cmp, "\"added_count\":1,\"removed_count\":2,\"changed_count\":1"));
    CHECK(has(cmp, "\"path\":\"Fotos/nueva.jpg\",\"is_dir\":false,\"size\":10"));
    CHECK(has(cmp, "\"path\":\"Viejo\",\"is_dir\":true"));
    CHECK(has(cmp, "\"path\":\"Viejo/c.txt\",\"is_dir\":false,\"size\":1"));
    CHECK(has(cmp, "\"path\":\"Fotos/b.jpg\",\"is_dir\":false,\"size_before\":200,\"size_now\":250"));
    CHECK(has(cmp, "\"unchanged\":3"));  // Fotos, Fotos/a.jpg y notas.txt
    CHECK(has(cmp, "\"same\":[{\"path\":\"Fotos\"") && has(cmp, "{\"path\":\"notas.txt\""));  // y su lista
    CHECK(has(cmp, "\"scope_mismatch\":false"));
    // Sigue igual en el catálogo: comparar otra vez da lo mismo.
    // (Se comparan los recuentos, no el texto entero: en Windows el recuento de elementos leídos o de errores
    // puede variar por el indexador o el antivirus.)
    {
        auto again = take(tt_compare_unit(c, disco.c_str(), u1));
        CHECK(has(again, "\"added_count\":1,\"removed_count\":2,\"changed_count\":1"));
        CHECK(has(again, "\"unchanged\":3"));
    }
    // Una carpeta de la unidad en lugar de la unidad: aviso.
    auto otra = take(tt_compare_unit(c, (base / "disco" / "Fotos").u8string().c_str(), u1));
    CHECK(has(otra, "\"scope_mismatch\":true"));
    CHECK(tt_compare_unit(c, disco.c_str(), 9999) == nullptr);
    // Tras actualizar, todo igual.
    CHECK(tt_scan_update(c, disco.c_str(), u1) == 0);
    CHECK(has(take(tt_compare_unit(c, disco.c_str(), u1)), "\"added_count\":0,\"removed_count\":0,\"changed_count\":0"));
    // El préstamo y la ubicación siguen tras actualizar la unidad.
    CHECK(has(take(tt_loans(c, 2, u1, nullptr)), "\"borrower_name\":\"Ana\""));
    CHECK(has(take(tt_units(c)), "\"location\":\"Estantería 3\""));

    // ---- Borrar
    CHECK(tt_loan_delete(c, p1) == 0);
    CHECK(tt_loan_delete(c, p1) == -1);
    CHECK(tt_borrower_delete(c, ana) == 0);

    tt_close(c);
    fs::remove_all(base);
    if (failures) std::cerr << failures << " fallos\n";
    else std::cout << "test_capi_prestamos: todo bien\n";
    return failures ? 1 : 0;
}
