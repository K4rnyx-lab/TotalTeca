// TotalTeca 2026 – escritor de archivos ZIP en memoria.
//
// Lo usan los informes de Excel (.xlsx), Word (.docx) y LibreOffice (.ods, .odt),
// que son archivos ZIP con XML dentro. Comprime con zlib (deflate crudo), guarda
// los nombres en UTF-8 (bit 11 del indicador) y no usa ZIP64: cada entrada y el
// archivo completo deben ocupar menos de 4 GB, y como mucho 65.535 entradas.
#pragma once

#include <cstdint>
#include <string>
#include <vector>

namespace totalteca {

class ZipWriter {
public:
    // Fecha y hora que se guardan en las entradas (segundos Unix; 0 = ahora).
    explicit ZipWriter(int64_t unix_secs = 0);

    // Añade una entrada. Con compress = false se guarda sin comprimir (STORED),
    // como exige el archivo «mimetype» de OpenDocument. Si comprimir no ahorra
    // espacio también se guarda sin comprimir.
    void add(const std::string& name, const std::string& data, bool compress = true);

    // Escribe el directorio central y devuelve el archivo ZIP completo.
    // Después de llamarla no se pueden añadir más entradas.
    std::string finish();

private:
    struct Entry {
        std::string name;
        uint32_t crc = 0;
        uint32_t csize = 0;
        uint32_t usize = 0;
        uint16_t method = 0;
        uint32_t offset = 0;
    };
    std::vector<Entry> entries_;
    std::string out_;
    uint16_t dos_time_ = 0;
    uint16_t dos_date_ = 0;
    bool finished_ = false;
};

}  // namespace totalteca
