// TotalTeca 2026 – pruebas del idioma del núcleo: toda clave tr("…")/trf("…") de src/ tiene traducción
// inglesa con los mismos huecos {n}, y fechas, números e informes salen según el idioma.
#include <filesystem>
#include <fstream>
#include <iostream>
#include <map>
#include <regex>
#include <set>
#include <sstream>
#include <string>

#include "totalteca/catalog.hpp"
#include "totalteca/collection.hpp"
#include "totalteca/idioma.hpp"
#include "totalteca/loans_io.hpp"
#include "totalteca/report.hpp"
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

// Quita los escapes de un literal de C++ (solo los que se usan en los textos: \\ \" \n \t).
static std::string sin_escapes(const std::string& s) {
    std::string out;
    for (size_t i = 0; i < s.size(); ++i) {
        if (s[i] == '\\' && i + 1 < s.size()) {
            char c = s[++i];
            out += c == 'n' ? '\n' : c == 't' ? '\t' : c;
        } else {
            out += s[i];
        }
    }
    return out;
}

static std::set<std::string> huecos(const std::string& s) {
    std::set<std::string> r;
    static const std::regex h(R"(\{\d\})");
    for (auto it = std::sregex_iterator(s.begin(), s.end(), h); it != std::sregex_iterator(); ++it) r.insert(it->str());
    return r;
}

// Claves de tr("…") y trf("…") en los fuentes, juntando literales seguidos ("a" "b").
static std::set<std::string> claves_de_fuentes() {
    std::set<std::string> claves;
    static const std::regex llamada(R"re(\btrf?\(\s*((?:"(?:[^"\\]|\\.)*"\s*)+))re");
    static const std::regex literal(R"re("((?:[^"\\]|\\.)*)")re");
    for (auto& f : std::filesystem::directory_iterator(TT_FUENTES)) {
        if (f.path().extension() != ".cpp") continue;
        std::ifstream in(f.path(), std::ios::binary);
        std::stringstream ss;
        ss << in.rdbuf();
        const std::string s = ss.str();
        for (auto it = std::sregex_iterator(s.begin(), s.end(), llamada); it != std::sregex_iterator(); ++it) {
            const std::string grupo = (*it)[1].str();
            std::string clave;
            for (auto l = std::sregex_iterator(grupo.begin(), grupo.end(), literal); l != std::sregex_iterator(); ++l)
                clave += sin_escapes((*l)[1].str());
            claves.insert(clave);
        }
    }
    return claves;
}

int main() {
    std::map<std::string, std::string> tabla;
    for (auto& [es, en] : tabla_ingles()) {
        if (tabla.count(es)) {
            ++failures;
            std::cerr << "Clave repetida en idioma_en.inc: [" << es << "]\n";
        }
        tabla[es] = en;
    }

    const auto claves = claves_de_fuentes();
    CHECK(claves.size() > 200);
    for (auto& k : claves) {
        auto it = tabla.find(k);
        if (it == tabla.end()) {
            ++failures;
            std::cerr << "Falta la traducción inglesa de: [" << k << "]\n";
            continue;
        }
        if (huecos(k) != huecos(it->second)) {
            ++failures;
            std::cerr << "Huecos distintos en: [" << k << "] → [" << it->second << "]\n";
        }
        if (it->second.find("\xC2\xAB") != std::string::npos || it->second.find("\xC2\xBB") != std::string::npos) {
            ++failures;
            std::cerr << "Comillas «» en la traducción inglesa de: [" << k << "]\n";
        }
    }
    for (auto& [es, en] : tabla)
        if (!claves.count(es)) std::cerr << "Aviso: traducción que ya no se usa: [" << es << "]\n";

    // En castellano todo queda como estaba.
    set_language(Idioma::Castellano);
    CHECK_EQ(std::string(tr("Carpeta")), std::string("Carpeta"));
    CHECK_EQ(group_thousands(1234567), std::string("1.234.567"));
    CHECK_EQ(human_size(1500000), std::string("1,50 MB"));
    CHECK_EQ(TextOptions{}.date_format, std::string("dd/mm/aaaa"));
    CHECK_EQ(comillas("x"), std::string("\xC2\xABx\xC2\xBB"));
    CHECK_EQ(trf("Generado el {0} por TotalTeca 2026", {"19/12/2026"}),
             std::string("Generado el 19/12/2026 por TotalTeca 2026"));

    // En inglés (Estados Unidos).
    set_language(Idioma::Ingles);
    CHECK_EQ(std::string(tr("Carpeta")), std::string("Folder"));
    CHECK_EQ(std::string(tr("Texto que no existe")), std::string("Texto que no existe"));
    CHECK_EQ(group_thousands(1234567), std::string("1,234,567"));
    CHECK_EQ(human_size(1500000), std::string("1.50 MB"));
    CHECK_EQ(TextOptions{}.date_format, std::string("mm/dd/aaaa"));
    CHECK_EQ(format_date(1766102400, TextOptions{}.date_format), std::string("12/19/2025"));
    CHECK_EQ(comillas("x"), std::string("\xE2\x80\x9Cx\xE2\x80\x9D"));
    CHECK_EQ(trf("Generado el {0} por TotalTeca 2026", {"12/19/2026"}),
             std::string("Generated on 12/19/2026 by TotalTeca 2026"));
    CHECK_EQ(type_label("mp3"), std::string("Audio MP3"));
    CHECK_EQ(type_label("", true), std::string("Folder"));
    set_language(Idioma::Castellano);
    CHECK_EQ(type_label("jpg"), std::string("Imagen JPG"));

    // Préstamos: lo exportado en inglés se vuelve a importar (también con el programa en castellano).
    {
        const auto dir = std::filesystem::temp_directory_path() / "tt_test_idioma";
        std::filesystem::remove_all(dir);
        std::filesystem::create_directories(dir);
        {
            Catalog cat((dir / "c.db").string());
            add_location(cat, {0, "Caja azul", "Estante 2"});
            set_language(Idioma::Ingles);
            export_loans(cat, "csv", (dir / "p.csv").string());
            auto filas = read_sheet((dir / "p.csv").string());
            CHECK(filas.size() >= 2);
            bool titulos = false, fila = false;
            for (auto& f : filas) {
                if (!f.empty() && f[0] == "Type") titulos = true;
                if (f.size() > 3 && f[0] == "Location" && f[3] == "Caja azul") fila = true;
            }
            CHECK(titulos);
            CHECK(fila);
            set_language(Idioma::Castellano);
            auto r = import_loans(cat, filas, false);
            CHECK_EQ(r.same, int64_t{1});
            CHECK_EQ(r.skip, int64_t{0});
        }
        std::filesystem::remove_all(dir);
    }

    if (failures) {
        std::cerr << failures << " fallos\n";
        return 1;
    }
    std::cout << "test_idioma: todo bien (" << claves.size() << " claves)\n";
    return 0;
}
