// TotalTeca 2026 – importación de catálogos de CD Bank Cataloguer (.cba).
//
// Formato (deducido de un catálogo real de CD Bank 2.8.0):
//   archivo comprimido con zlib -> contenedor "CBA This file is a cdbank archive."
//   con N archivos internos (nombre Pascal de 24 bytes + tamaño uint32):
//     cd.dat, group.dat, ag.dat, specimen.dat, v.dat,
//     folders_<id>.dat y files_<id>.dat por cada disco.
//   Cada .dat es una tabla autodescrita: "Ver" + double + nº de campos +
//   (tamaño, tipo, nombre) por campo, y después los registros.
#pragma once

#include <functional>
#include <string>

#include "totalteca/catalog.hpp"

namespace totalteca {

struct ImportReport {
    int groups = 0;
    int units = 0;
    int64_t folders = 0;
    int64_t files = 0;
    int64_t bytes = 0;
    // Comprobación contra los totales que guarda el propio CD Bank.
    int units_with_mismatch = 0;
};

using ProgressFn = std::function<void(const std::string& unit_name, int index, int total)>;

ImportReport import_cdbank(const std::string& cba_path, Catalog& catalog,
                           const ProgressFn& progress = {});

}  // namespace totalteca
