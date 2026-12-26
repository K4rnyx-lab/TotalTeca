// TotalTeca 2026 – lectura del sistema de archivos de un CD/DVD/Blu-ray sector a sector, sin que el sistema lo
// monte: ISO 9660 (con Joliet y Rock Ridge) y UDF 1.02–2.60 (también Blu-ray, con partición de metadatos, y discos
// grabados «como un pendrive», con tabla VAT). Lo usa Android con los lectores USB (que no monta) y las pruebas con
// imágenes de disco.
#pragma once

#include <cstdint>
#include <cstdio>
#include <functional>
#include <map>
#include <memory>
#include <string>
#include <vector>

#include "totalteca/scanner.hpp"

namespace totalteca {

// Algo de donde se leen sectores de 2048 bytes (un lector USB, una imagen .iso).
class SectorSource {
public:
    virtual ~SectorSource() = default;
    // Lee [count] sectores desde [lba] en [out] (count * 2048 bytes). false = no se ha podido.
    virtual bool read(int64_t lba, uint32_t count, uint8_t* out) = 0;
    // Número de sectores (0 si no se sabe).
    virtual int64_t sectors() = 0;
};

// Imagen de disco en memoria (pruebas).
class MemorySectorSource : public SectorSource {
public:
    explicit MemorySectorSource(std::vector<uint8_t> data) : data_(std::move(data)) {}
    bool read(int64_t lba, uint32_t count, uint8_t* out) override;
    int64_t sectors() override { return static_cast<int64_t>(data_.size() / 2048); }

private:
    std::vector<uint8_t> data_;
};

// Imagen de disco en un archivo (.iso).
class FileSectorSource : public SectorSource {
public:
    explicit FileSectorSource(const std::string& path);
    ~FileSectorSource() override;
    bool ok() const { return f_ != nullptr; }
    bool read(int64_t lba, uint32_t count, uint8_t* out) override;
    int64_t sectors() override { return sectors_; }

private:
    std::FILE* f_ = nullptr;
    int64_t sectors_ = 0;
};

// Lo que hay en el disco.
struct DiscFiles {
    bool ok = false;
    std::string filesystem;  // "UDF" o "CDFS" (como lo llama Windows)
    std::string label;       // etiqueta del volumen
    std::string serial;      // número de serie (en ISO 9660, el que calcula Windows)
    std::vector<ScannedEntry> entries;  // rutas con '/', carpetas antes que su contenido
    int errors = 0;          // carpetas que no se han podido leer
    int64_t capacity = 0;    // en bytes (discos y pendrives; 0 si no se sabe)
    int64_t free_space = 0;
};

// Lee el sistema de archivos; [session] = primer sector de la última sesión (CD multisesión o CD Extra).
// [progress] recibe los elementos leídos hasta ahora; false = cancelar.
DiscFiles read_disc_files(SectorSource& src, int64_t session = 0,
                          const std::function<bool(int64_t)>& progress = {});

}  // namespace totalteca
