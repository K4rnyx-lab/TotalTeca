// TotalTeca 2026 – idioma de los textos del núcleo (informes, avisos y errores).
//
// Como en la ventana: el texto en castellano es la clave y la traducción inglesa está en
// src/idioma_en.inc. Lo que no tenga traducción sale en castellano (la prueba test_idioma
// comprueba que no falte ninguna).
#pragma once

#include <initializer_list>
#include <string>
#include <utility>
#include <vector>

namespace totalteca {

enum class Idioma { Castellano = 0, Ingles = 1 };

void set_language(Idioma idioma);
Idioma language();
inline bool in_english() { return language() == Idioma::Ingles; }

// Texto traducido al idioma actual.
const char* tr(const char* es);
// Con huecos {0}, {1}…: trf("No se puede abrir «{0}».", {ruta}).
std::string trf(const char* es, std::initializer_list<std::string> datos);
// «x» en castellano, “x” en inglés.
std::string comillas(const std::string& texto);
// Formas por cantidad: cuenta(3, "archivo", "archivos") = "3 archivos" (sin separar miles).
const char* plural(long long n, const char* singular, const char* plural);

// Para la prueba: todas las parejas castellano → inglés.
const std::vector<std::pair<const char*, const char*>>& tabla_ingles();

}  // namespace totalteca
