// TotalTeca 2026 – utilidades de texto, tamaños y fechas.
#pragma once

#include <cstdint>
#include <string>
#include <string_view>

#include "totalteca/idioma.hpp"

namespace totalteca {

// Convierte texto Windows-1252 (el que usa CD Bank) a UTF-8.
std::string cp1252_to_utf8(const std::string& in);
// Al revés: lo que no existe en Windows-1252 sale como «?» (y se cuenta en unmapped).
std::string utf8_to_cp1252(const std::string& in, int* unmapped = nullptr);

// Extensión en minúsculas sin punto ("Foto.JPG" -> "jpg"; sin extensión -> "").
std::string extension_of(const std::string& name);

enum class SizeBase { Decimal, Binary };  // 1 KB = 1000 B (como el fabricante) o 1024 B (como Windows)

struct NumberFormat {
    // Según el idioma: 1.234,5 en castellano y 1,234.5 en inglés.
    char decimal_sep = in_english() ? '.' : ',';
    char thousands_sep = in_english() ? ',' : '.';
};

// "1,09 TB", "57,6 GB", "512 B"...
std::string human_size(int64_t bytes, SizeBase base = SizeBase::Decimal,
                       const NumberFormat& nf = {});

// "2.515.553"
std::string group_thousands(int64_t n, const NumberFormat& nf = {});

// Orden «natural» por nombre (pedido por el usuario el 14/12/2026): sin distinguir mayúsculas (ASCII,
// como COLLATE NOCASE) y con los números por su valor, de modo que «2» va antes que «10» y «1» = «01».
// Si solo difieren en eso (o en mayúsculas), se desempata por los bytes, para que el orden sea fijo.
// Devuelve <0, 0 o >0.
int natural_compare(std::string_view a, std::string_view b);
inline bool natural_less(std::string_view a, std::string_view b) { return natural_compare(a, b) < 0; }

// Registra en la conexión la regla de comparación «TTNATURAL» (ORDER BY name COLLATE TTNATURAL).
// Recibe un sqlite3* (aquí como void* para no incluir sqlite3.h).
void register_natural_collation(void* db);

}  // namespace totalteca
