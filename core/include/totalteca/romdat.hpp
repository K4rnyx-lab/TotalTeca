// TotalTeca 2026 – listados de ROMs (archivos DAT) y verificación de ROMs.
//
// Lee los DAT de No-Intro y Redump en los dos formatos habituales:
//  - Logiqx XML: <datafile><header>…</header><game name="…"><rom …/></game></datafile>
//  - ClrMamePro (antiguo): clrmamepro ( name "…" ) game ( name "…" rom ( name "…" size … crc … ) )
// El lector XML está escrito a mano (sin librerías externas): acepta atributos
// en cualquier orden, entidades (&amp; &#233; …), comentarios, CDATA y archivos
// de decenas de MB.
//
// La verificación clasifica archivos contra un DAT buscando por SHA-1, luego
// MD5 y luego CRC32 + tamaño: correcto, nombre distinto al oficial (con
// propuesta de renombrado) o desconocido; y lista los juegos que faltan.
// Un .zip con una sola ROM se puede comprobar con el CRC32 de su cabecera
// central, sin descomprimirlo.
#pragma once

#include <cstdint>
#include <optional>
#include <string>
#include <vector>

#include "totalteca/hashing.hpp"

namespace totalteca {

struct DatRom {
    std::string name;
    int64_t size = -1;   // -1 = no consta
    std::string crc;     // huellas normalizadas: minúsculas; CRC con 8 cifras
    std::string md5;
    std::string sha1;
    std::string status;  // "", "baddump", "nodump", "verified"...
};

struct DatGame {
    std::string name;
    std::string description;
    std::string cloneof;
    std::vector<DatRom> roms;
};

struct DatFile {
    std::string name;  // "Nintendo - Game Boy"
    std::string description;
    std::string version;
    std::string author;
    std::string homepage;
    std::string format;  // "logiqx" o "clrmamepro"
    std::vector<DatGame> games;
};

// Lectores. Lanzan std::runtime_error si el contenido no es un DAT válido.
DatFile parse_logiqx_xml(const std::string& content);
DatFile parse_clrmamepro(const std::string& content);
// Detecta el formato (XML o ClrMamePro) y lo lee.
DatFile parse_dat(const std::string& content);
// Lee un archivo DAT del disco (ruta en UTF-8).
DatFile load_dat(const std::string& path);

// Decodifica las entidades XML de un texto (&amp; &lt; &gt; &quot; &apos;
// &#NNN; &#xHH;). Las desconocidas se dejan tal cual.
std::string xml_unescape(const std::string& s);

// ---------------------------------------------------------------------------
// ZIP: lectura del directorio central sin descomprimir
// ---------------------------------------------------------------------------

struct ZipMember {
    std::string name;  // tal como está en el ZIP (puede llevar carpetas con '/')
    uint32_t crc32 = 0;
    int64_t size = 0;             // sin comprimir
    int64_t compressed_size = 0;
    uint16_t method = 0;          // 0 STORED, 8 DEFLATE…
    bool is_dir = false;
};

// Lee el directorio central de un ZIP (admite ZIP64). Lanza std::runtime_error
// si el archivo no es un ZIP válido.
std::vector<ZipMember> zip_members(const std::string& path);
std::vector<ZipMember> zip_members_from_memory(const std::string& data);

// Lo que hay dentro de un .7z (nombre, tamaño y CRC32 de cada archivo) leyendo solo su índice, sin descomprimir.
// Lanza std::runtime_error si no se puede abrir o no es un .7z válido.
std::vector<ZipMember> sevenzip_members(const std::string& path);

// ---------------------------------------------------------------------------
// Verificación de ROMs
// ---------------------------------------------------------------------------

// Un archivo que se quiere comprobar. Las huellas vacías no se usan.
struct RomCandidate {
    std::string path;        // ruta del archivo (UTF-8)
    int64_t size = -1;       // -1 = desconocido
    std::string crc32, md5, sha1;
    std::string inner_name;  // si es un .zip: nombre de la ROM dentro
    bool from_zip_header = false;  // huellas tomadas de la cabecera ZIP o del índice del .7z (solo CRC32)
};

// Prepara un candidato desde un archivo real. Si es un .zip con una sola ROM y
// use_zip_header es true, toma el CRC32 y el tamaño de la cabecera sin
// descomprimir; si no, calcula CRC32, MD5 y SHA-1 del archivo.
// Devuelve std::nullopt si se cancela; lanza si no se puede leer.
std::optional<RomCandidate> make_rom_candidate(const std::string& path, bool use_zip_header = true,
                                               const HashProgress& progress = {});

enum class RomStatus {
    Correct,    // huella conocida y nombre oficial
    WrongName,  // huella conocida, pero el archivo tiene otro nombre
    Unknown,    // la huella no está en el DAT
};

struct RomMatch {
    std::string path;
    RomStatus status = RomStatus::Unknown;
    std::string matched_by;     // "sha1", "md5" o "crc32"
    std::string game;           // nombre del juego en el DAT
    std::string rom;            // nombre oficial de la ROM
    std::string proposed_name;  // nombre de archivo propuesto (si WrongName)
};

struct RomVerifyReport {
    std::vector<RomMatch> files;              // uno por candidato, en el mismo orden
    std::vector<std::string> missing_games;   // juegos sin ninguna ROM encontrada
    std::vector<std::string> incomplete_games;  // juegos con alguna ROM, pero no todas
    int64_t correct = 0, wrong_name = 0, unknown = 0;
};

// Clasifica los candidatos contra el DAT (SHA-1, luego MD5, luego CRC32 + tamaño).
// Los archivos sueltos se comparan con el nombre de la ROM; los .zip, con el
// nombre del juego + ".zip". Las ROM «nodump» (sin huellas) no cuentan como faltantes.
RomVerifyReport verify_roms(const DatFile& dat, const std::vector<RomCandidate>& files);

}  // namespace totalteca
