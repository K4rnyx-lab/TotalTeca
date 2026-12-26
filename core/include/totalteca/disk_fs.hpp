// TotalTeca 2026 – lectura de discos y pendrives que el sistema no monta (Android sin NTFS, o sin exFAT): tabla de
// particiones (MBR, también extendidas, o GPT) y sistemas de archivos NTFS y exFAT leídos byte a byte, solo para
// leer. Lo usa usb_drive con los discos USB que Android no monta, y las pruebas con imágenes de disco.
#pragma once

#include <cstdint>
#include <cstdio>
#include <functional>
#include <string>
#include <vector>

#include "totalteca/disc_fs.hpp"

namespace totalteca {

// Algo de donde se leen bytes (un disco USB por SCSI, una imagen).
class ByteSource {
public:
    virtual ~ByteSource() = default;
    // Lee [len] bytes desde [offset]. false = no se ha podido.
    virtual bool read(int64_t offset, size_t len, uint8_t* out) = 0;
    virtual int64_t size() = 0;
    // Tamaño del sector lógico (512 casi siempre; 4096 en algunos discos).
    virtual uint32_t block_size() { return 512; }
};

class FileByteSource : public ByteSource {
public:
    explicit FileByteSource(const std::string& path);
    ~FileByteSource() override;
    bool ok() const { return f_ != nullptr; }
    bool read(int64_t offset, size_t len, uint8_t* out) override;
    int64_t size() override { return size_; }

private:
    std::FILE* f_ = nullptr;
    int64_t size_ = 0;
};

struct DiskPartition {
    int number = 0;          // 1, 2… en el orden de la tabla
    int64_t offset = 0;      // en bytes
    int64_t length = 0;
    std::string filesystem;  // "NTFS", "exFAT", "FAT32", "FAT", o "" si no se reconoce
};

// Particiones del disco (sin tabla, «superfloppy», una sola desde el principio).
std::vector<DiskPartition> disk_partitions(ByteSource& src);

// Volumen NTFS o exFAT que empieza en [offset]. Con [with_files] = false, solo etiqueta, número de serie (el de
// Windows), capacidad y espacio libre. [progress] recibe los elementos leídos; false = cancelar.
DiscFiles read_volume(ByteSource& src, int64_t offset, bool with_files = true,
                      const std::function<bool(int64_t)>& progress = {});

}  // namespace totalteca
