// TotalTeca 2026 – exportar e importar préstamos y ubicaciones (Excel .xlsx y CSV).
//
// Una sola hoja con una fila por cosa y una columna «Tipo»:
//   Ubicación · Persona · Unidad (su ubicación) · Préstamo
// Así el archivo se puede editar en Excel o LibreOffice y volver a importar.
// Creado por KnX & Claude (Anthropic).
#pragma once

#include <cstdint>
#include <string>
#include <vector>

#include "totalteca/catalog.hpp"

namespace totalteca {

// Columnas del archivo, en este orden al exportar (al importar se buscan por el título).
std::vector<std::string> loan_columns();  // títulos de las columnas, en el idioma actual

// Exporta ubicaciones, personas, la ubicación de cada unidad y todos los préstamos
// (activos y devueltos). format: "xlsx" o "csv".
void export_loans(Catalog& cat, const std::string& format, const std::string& path);

// Lee la primera hoja de un .xlsx o un CSV (separado por «;», «,» o tabuladores; UTF-8 o
// Windows-1252). El formato se reconoce por el contenido, no por la extensión.
std::vector<std::vector<std::string>> read_sheet(const std::string& path);

struct ImportAction {
    std::string kind;    // "location", "borrower", "unit" o "loan"
    std::string action;  // "add", "update", "same" (ya está igual) o "skip" (no se puede)
    std::string name;    // lo principal: nombre de la ubicación, persona o unidad
    std::string detail;  // qué se hará o por qué no, en castellano
    int row = 0;         // fila de la hoja (desde 1); 0 = deducida de otra fila
};

struct ImportResult {
    std::vector<ImportAction> actions;
    int64_t add = 0, update = 0, same = 0, skip = 0;
};

// Calcula qué haría la importación (apply = false, no cambia nada) o la hace (apply = true,
// todo o nada). Las unidades se asocian por nombre y, si el archivo lo trae, número de serie.
ImportResult import_loans(Catalog& cat, const std::vector<std::vector<std::string>>& rows, bool apply);

}  // namespace totalteca
