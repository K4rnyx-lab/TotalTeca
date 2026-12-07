// TotalTeca 2026 – herramienta de línea de órdenes para probar el núcleo.
//   ttcli importar  <catalogo.cba> <destino.ttc>
//   ttcli resumen   <catalogo.ttc>
//   ttcli buscar    <catalogo.ttc> "<búsqueda>" [--unidad NOMBRE] [--ext mp3,flac] [--carpetas|--archivos]
#include <chrono>
#include <cstdio>
#include <iostream>
#include <string>

#include "totalteca/archive.hpp"
#include "totalteca/catalog.hpp"
#include "totalteca/cdbank.hpp"
#include "totalteca/query.hpp"
#include "totalteca/text.hpp"

using namespace totalteca;
using Clock = std::chrono::steady_clock;

static double secs(Clock::time_point a) {
    return std::chrono::duration<double>(Clock::now() - a).count();
}

static std::vector<std::string> split(const std::string& s, char sep) {
    std::vector<std::string> out;
    size_t a = 0;
    while (a <= s.size()) {
        size_t b = s.find(sep, a);
        if (b == std::string::npos) b = s.size();
        if (b > a) out.push_back(s.substr(a, b - a));
        a = b + 1;
    }
    return out;
}

int main(int argc, char** argv) {
    if (argc < 3) {
        std::cerr << "Uso: ttcli importar|resumen|buscar ...\n";
        return 1;
    }
    std::string cmd = argv[1];
    try {
        if (cmd == "importar" && argc >= 4) {
            auto t0 = Clock::now();
            std::remove(argv[3]);
            Catalog cat(argv[3]);
            auto rep = import_cdbank(argv[2], cat, [](const std::string& n, int i, int total) {
                std::cout << "  [" << i << "/" << total << "] " << n << "\n";
            });
            cat.optimize();
            std::cout << "Importado en " << secs(t0) << " s: " << rep.groups << " grupo(s), " << rep.units
                      << " unidades, " << group_thousands(rep.folders) << " carpetas, "
                      << group_thousands(rep.files) << " archivos, " << human_size(rep.bytes) << "\n"
                      << "Unidades con totales distintos a CD Bank: " << rep.units_with_mismatch << "\n";
        } else if (cmd == "resumen") {
            auto t0 = Clock::now();
            Catalog cat(argv[2]);
            auto st = cat.stats();
            std::cout << "Abierto en " << secs(t0) << " s\n";
            for (auto& u : cat.units())
                std::printf("  %-28s %10s usados de %10s · %s · catalogada %s\n", u.name.c_str(),
                            human_size(u.used).c_str(), human_size(u.capacity).c_str(), u.filesystem.c_str(),
                            u.cataloged_at.substr(0, 10).c_str());
            std::cout << "Total: " << st.units << " unidades, " << group_thousands(st.folders) << " carpetas, "
                      << group_thousands(st.files) << " archivos, " << human_size(st.bytes) << " ("
                      << human_size(st.bytes, SizeBase::Binary) << " al estilo Windows)\n";
        } else if (cmd == "buscar" && argc >= 4) {
            Catalog cat(argv[2]);
            SearchOptions opt;
            opt.query = argv[3];
            opt.limit = 20;
            std::string within;
            for (int i = 4; i < argc; ++i) {
                std::string a = argv[i];
                if (a == "--ext" && i + 1 < argc) opt.extensions = split(argv[++i], ',');
                else if (a == "--carpetas") opt.files = false;
                else if (a == "--archivos") opt.folders = false;
                else if (a == "--unidad" && i + 1 < argc) {
                    std::string n = argv[++i];
                    for (auto& u : cat.units())
                        if (u.name == n) opt.unit_ids.push_back(u.id);
                } else if (a == "--dentro" && i + 1 < argc) {
                    opt.within_folder = std::stoll(argv[++i]);
                }
            }
            auto t0 = Clock::now();
            auto hits = cat.search(opt);
            double t = secs(t0);
            std::cout << "Búsqueda FTS5: " << to_fts5(opt.query) << "\n";
            for (auto& h : hits)
                std::printf("  %s %-10s %s\n", h.entry.is_dir ? "[carpeta]" : "         ",
                            h.entry.is_dir ? "" : human_size(h.entry.size).c_str(), h.path.c_str());
            std::cout << hits.size() << " resultado(s) mostrados en " << t * 1000 << " ms\n";
        } else if ((cmd == "guardar" || cmd == "guardar-comprimido") && argc >= 4) {
            auto t0 = Clock::now();
            Catalog cat(argv[2]);
            save_catalog_as(cat, argv[3], cmd == "guardar" ? SaveFormat::Uncompressed : SaveFormat::Compressed);
            std::cout << "Guardado en " << secs(t0) << " s\n";
        } else if (cmd == "abrir-comprimido" && argc >= 4) {
            auto t0 = Clock::now();
            decompress_catalog(argv[2], argv[3]);
            std::cout << "Descomprimido en " << secs(t0) << " s\n";
        } else {
            std::cerr << "Orden desconocida.\n";
            return 1;
        }
    } catch (const std::exception& e) {
        std::cerr << "Error: " << e.what() << "\n";
        return 2;
    }
    return 0;
}
