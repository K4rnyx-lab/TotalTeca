// TotalTeca 2026 – rutas en UTF-8 (las que llegan de la aplicación) a rutas del sistema.
// En Windows, abrir un archivo con un std::string usa la página de códigos ANSI y falla con
// tildes, eñes u otros caracteres; con std::filesystem::path desde UTF-8 funciona siempre.
#pragma once

#include <filesystem>
#include <string>

namespace totalteca {

inline std::filesystem::path ruta_utf8(const std::string& s) {
#if defined(__cpp_char8_t)
    return std::filesystem::path(std::u8string(s.begin(), s.end()));
#else
    return std::filesystem::u8path(s);
#endif
}

}  // namespace totalteca
