// TotalTeca 2026 – huellas de archivos (CRC32, MD5 y SHA-1) e integridad de copias.
//
// Las tres huellas se calculan a la vez en una sola lectura del archivo, por
// bloques de 1 MB, sin OpenSSL: CRC32 con zlib y MD5/SHA-1 escritos aquí en C++
// portable. Sirven para comprobar copias de seguridad (¿siguen iguales los
// archivos de un disco?) y para verificar ROMs contra listados No-Intro/Redump.
//
// Integridad de copias: las huellas se guardan en la tabla file_hashes del
// catálogo, una fila por archivo catalogado. Verificar una unidad compara los
// archivos reales con esas huellas y da cuatro listas: correctos, modificados,
// que faltan y nuevos.
#pragma once

#include <array>
#include <cstddef>
#include <cstdint>
#include <functional>
#include <optional>
#include <string>
#include <vector>

#include "totalteca/catalog.hpp"

namespace totalteca {

// ---------------------------------------------------------------------------
// Algoritmos
// ---------------------------------------------------------------------------

class Md5 {
public:
    Md5();
    void update(const void* data, size_t len);
    std::array<uint8_t, 16> finish();  // después de llamarla hay que crear otro

private:
    void block(const uint8_t* p);
    uint32_t h_[4];
    uint64_t total_ = 0;
    uint8_t buf_[64];
    size_t used_ = 0;
};

class Sha1 {
public:
    Sha1();
    void update(const void* data, size_t len);
    std::array<uint8_t, 20> finish();

private:
    void block(const uint8_t* p);
    uint32_t h_[5];
    uint64_t total_ = 0;
    uint8_t buf_[64];
    size_t used_ = 0;
};

// Hexadecimal en minúsculas.
std::string to_hex(const uint8_t* data, size_t len);
// CRC32 como 8 cifras hexadecimales en minúsculas ("414fa339").
std::string crc32_hex(uint32_t crc);
// Normaliza una huella escrita por el usuario o un DAT: minúsculas, sin
// espacios; el CRC32 se completa con ceros a la izquierda hasta 8 cifras.
std::string normalize_hash(const std::string& h, size_t digits = 0);

struct FileHashes {
    std::string crc32;  // 8 cifras hex, minúsculas
    std::string md5;    // 32 cifras hex
    std::string sha1;   // 40 cifras hex
    int64_t size = 0;   // bytes leídos
};

// Calcula las tres huellas a la vez mientras se van dando los datos.
class MultiHasher {
public:
    void update(const void* data, size_t len);
    FileHashes finish();

private:
    unsigned long crc_ = 0;
    Md5 md5_;
    Sha1 sha1_;
    int64_t size_ = 0;
};

FileHashes hash_bytes(const void* data, size_t len);
inline FileHashes hash_string(const std::string& s) { return hash_bytes(s.data(), s.size()); }

// Progreso de un archivo: bytes leídos y tamaño total. Devolver false cancela.
using HashProgress = std::function<bool(int64_t done, int64_t total)>;

// Huellas de un archivo (ruta en UTF-8). Lee por bloques de 1 MB.
// Devuelve std::nullopt si se cancela; lanza std::runtime_error si no se puede leer.
std::optional<FileHashes> hash_file(const std::string& path, const HashProgress& progress = {});

// ---------------------------------------------------------------------------
// Integridad de copias (tabla file_hashes del catálogo)
// ---------------------------------------------------------------------------

// Crea la tabla file_hashes si no existe. La llaman también las funciones de abajo.
void ensure_hash_schema(Catalog& cat);

struct StoredHashes {
    int64_t entry_id = 0;
    FileHashes hashes;
    int64_t mtime = 0;        // fecha del archivo real cuando se calcularon (segundos Unix)
    std::string computed_at;  // ISO 8601 (UTC)
};

std::optional<StoredHashes> stored_hashes(Catalog& cat, int64_t entry_id);

struct HashRunOptions {
    // Progreso global: archivos y bytes hechos y totales, y ruta relativa actual.
    // Devolver false cancela (lo ya calculado se conserva).
    std::function<bool(int64_t files_done, int64_t files_total, int64_t bytes_done,
                       int64_t bytes_total, const std::string& current)>
        progress;
    // compute_unit_hashes: no recalcular los archivos que ya tienen huella con
    // el mismo tamaño y fecha.
    bool only_missing = false;
    // verify_unit: dar por correcto, sin leerlo, un archivo con el mismo tamaño
    // y fecha que cuando se calculó su huella (comprobación rápida).
    bool quick = false;
};

struct HashRunResult {
    int64_t hashed = 0;                // archivos calculados y guardados
    int64_t skipped = 0;               // ya tenían huella (only_missing)
    std::vector<std::string> missing;  // rutas relativas que no están en el disco
    std::vector<std::string> errors;   // "ruta: motivo" de los que no se pudieron leer
    bool cancelled = false;
};

// Calcula y guarda las huellas de los archivos de la entrada unit_id del
// catálogo, leyendo los archivos reales desde root (la carpeta que corresponde
// a la raíz de la entrada: la unidad o la carpeta que se catalogó). Usa un
// SAVEPOINT, así que funciona con o sin una transacción abierta.
HashRunResult compute_unit_hashes(Catalog& cat, int64_t unit_id, const std::string& root,
                                  const HashRunOptions& opt = {});

struct VerifyReport {
    // Rutas relativas a la raíz, con '/'.
    std::vector<std::string> ok;          // huella igual
    std::vector<std::string> modified;    // huella o tamaño distinto
    std::vector<std::string> missing;     // catalogados que ya no están
    std::vector<std::string> added;       // en el disco pero no en el catálogo
    std::vector<std::string> not_hashed;  // catalogados sin huella calculada (no se pueden comprobar)
    std::vector<std::string> errors;      // "ruta: motivo" de los que no se pudieron leer
    bool cancelled = false;
};

// Compara los archivos reales bajo root con las huellas guardadas de unit_id.
VerifyReport verify_unit(Catalog& cat, int64_t unit_id, const std::string& root,
                         const HashRunOptions& opt = {});

// Ruta relativa (con '/') de cada archivo (no carpeta) de una entrada del
// catálogo: {entry_id, ruta}. En el orden de unit_entries.
std::vector<std::pair<int64_t, std::string>> unit_file_paths(Catalog& cat, int64_t unit_id);

}  // namespace totalteca
