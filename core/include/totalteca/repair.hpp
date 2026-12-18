// TotalTeca 2026 – «Reparar nombres mal leídos» (pedido por el usuario el 18/12/2026): nombres guardados en
// UTF-8 que CD Bank (u otro programa) leyó como Windows-1252, y que salen como «SÃ©nÃ©gal» o «â€“». Se
// arreglan sin tener el disco: el texto estropeado se vuelve a pasar a sus bytes de Windows-1252 y esos bytes
// se leen como UTF-8.
#pragma once

#include <cstdint>
#include <string>
#include <utility>
#include <vector>

namespace totalteca {

class Catalog;

// El texto reparado, o "" si no tiene nada que reparar. Las letras que la importación antigua guardó como
// «�» (los bytes 0x81, 0x8D, 0x8F, 0x90 y 0x9D se perdían) se reconstruyen con lo más probable (p. ej.
// «Ì�» = tilde aguda) y entonces *guessed = true. Las tildes sueltas se juntan con su letra («e» + «´» = «é»).
std::string repair_mojibake(const std::string& text, bool* guessed = nullptr);

struct NameRepair {
    std::string kind;       // "grupo", "unidad", "etiqueta" (del volumen), "entrada" o "alias"
    int64_t id = 0;         // del grupo, unidad, entrada o nombre alternativo
    std::string where;      // dónde está («UNIDAD:\\carpeta»; para grupos y unidades, "")
    std::string what;       // «Grupo», «Unidad», «Etiqueta del volumen», «Carpeta», «Archivo», «Nombre alternativo»
    std::string original, repaired;
    bool guessed = false;   // alguna letra perdida se ha reconstruido con lo más probable
};

// Lo que se puede reparar en el catálogo (como mucho [limit]).
std::vector<NameRepair> find_name_repairs(Catalog& cat, size_t limit = 200000);

// Repara lo indicado (kind, id); con [only] vacío, todo. Devuelve cuántos nombres ha cambiado.
int64_t apply_name_repairs(Catalog& cat, const std::vector<std::pair<std::string, int64_t>>& only = {});

}  // namespace totalteca
