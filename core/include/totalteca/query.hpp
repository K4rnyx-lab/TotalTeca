// TotalTeca 2026 – traducción de la búsqueda del usuario a FTS5.
//
// Sintaxis admitida (sin distinguir mayúsculas ni tildes):
//   "live at wembley"   frase exacta, en ese orden
//   wembley live        todas las palabras, en cualquier orden
//   queen O beatles     cualquiera de ellas (también OR)
//   queen -greatest     excluir palabra
//   conci*              comodín al final de la palabra
// Las palabras sueltas se buscan también como inicio de palabra
// ("wemb" encuentra "Wembley"), como hacía CD Bank.
#pragma once

#include <stdexcept>
#include <string>

namespace totalteca {

struct QueryError : std::runtime_error {
    using std::runtime_error::runtime_error;
};

std::string to_fts5(const std::string& user_query);

}  // namespace totalteca
