// TotalTeca 2026 – importación de catálogos de CD Bank Cataloguer (.cba).
//
// Formato (deducido de un catálogo real de CD Bank 2.8.0):
// Importación y exportación.
//   archivo comprimido con zlib -> contenedor "CBA This file is a cdbank archive."
//   con N archivos internos (nombre Pascal de 24 bytes + tamaño uint32):
//     cd.dat, group.dat, ag.dat, specimen.dat, v.dat,
//     folders_<id>.dat y files_<id>.dat por cada disco.
//   Cada .dat es una tabla autodescrita: "Ver" + double + nº de campos +
//   (tamaño, tipo, nombre) por campo, y después los registros.
#pragma once

#include <functional>
#include <string>
#include <vector>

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
    int64_t aliases = 0;
    int borrowers = 0;
    int loans = 0;
};

// CD Bank guarda en cada disco ejemplares y grupos extra que TotalTeca no tiene: al importar
// van a las notas de la unidad en estas líneas, y «Exportar a CD Bank» las vuelve a convertir.
inline constexpr const char* kCdBankSpecimensNote = "Ejemplares en CD Bank: ";
inline constexpr const char* kCdBankGroupsNote = "También en los grupos de CD Bank: ";
inline constexpr const char* kCdBankListSep = "; ";
inline constexpr const char* kCdBankGroupSep = " / ";

using ProgressFn = std::function<void(const std::string& unit_name, int index, int total)>;

ImportReport import_cdbank(const std::string& cba_path, Catalog& catalog,
                           const ProgressFn& progress = {});

// Exportación a un .cba que CD Bank abre con «Open from archive» (ver docs/formato-cba.md).
// Un texto que no pasa igual a CD Bank (letras que no tiene o recortado por largo).
struct ExportChange {
    std::string where;     // «UNIDAD1:\Música», «Grupo A»…
    std::string what;      // «Archivo», «Carpeta», «Unidad», «Notas de la unidad»…
    std::string original;  // como está en TotalTeca
    std::string result;    // como queda en CD Bank
};

struct ExportReport {
    int groups = 0;
    int units = 0;
    int64_t folders = 0;
    int64_t files = 0;
    int64_t aliases = 0;
    int borrowers = 0;
    int loans = 0;
    int locations = 0;
    int specimens = 0;
    // Lo que CD Bank no tiene y no se exporta.
    int64_t lost_entry_comments = 0;   // comentarios de carpetas y archivos
    int64_t lost_tags = 0;             // etiquetas propias (unidades, carpetas y archivos)
    int64_t lost_ratings = 0;          // valoraciones
    int64_t lost_media = 0;            // datos de audio y vídeo
    int64_t lost_folder_aliases = 0;   // alias de carpetas
    int64_t lost_extra_aliases = 0;    // alias de más (CD Bank muestra uno por archivo)
    int lost_unit_aliases = 0;
    int lost_borrower_contacts = 0;    // contacto y notas de las personas
    int lost_location_descriptions = 0;
    int64_t unmapped_chars = 0;        // letras que no existen en CD Bank (salen como «?»)
    int64_t truncated = 0;             // textos recortados al largo máximo de CD Bank
    // Los textos que cambian (como mucho kMaxExportChanges; el resto solo se cuenta).
    std::vector<ExportChange> changes;
    int64_t changed_texts = 0;
};
constexpr size_t kMaxExportChanges = 5000;

ExportReport export_cdbank(Catalog& catalog, const std::string& out_path, const ProgressFn& progress = {});

}  // namespace totalteca
