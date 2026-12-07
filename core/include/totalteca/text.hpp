// TotalTeca 2026 – utilidades de texto, tamaños y fechas.
#pragma once

#include <cstdint>
#include <string>

namespace totalteca {

// Convierte texto Windows-1252 (el que usa CD Bank) a UTF-8.
std::string cp1252_to_utf8(const std::string& in);

// Extensión en minúsculas sin punto ("Foto.JPG" -> "jpg"; sin extensión -> "").
std::string extension_of(const std::string& name);

enum class SizeBase { Decimal, Binary };  // 1 KB = 1000 B (como el fabricante) o 1024 B (como Windows)

struct NumberFormat {
    char decimal_sep = ',';
    char thousands_sep = '.';
};

// "1,09 TB", "57,6 GB", "512 B"...
std::string human_size(int64_t bytes, SizeBase base = SizeBase::Decimal,
                       const NumberFormat& nf = {});

// "2.515.553"
std::string group_thousands(int64_t n, const NumberFormat& nf = {});

}  // namespace totalteca
