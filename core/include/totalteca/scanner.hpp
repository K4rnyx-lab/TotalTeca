// TotalTeca 2026 – lectura de unidades y carpetas (espejo).
//
// Recorre una unidad o una carpeta y guarda su espejo en el catálogo: nombres,
// rutas, tamaños, fechas y tipos, sin copiar ningún archivo.
//
// Corrige el fallo de CD Bank: cada entrada se identifica por número de serie
// de la unidad + ruta de origen. Catalogar una carpeta suelta nunca sustituye la
// unidad completa, y antes de actualizar se calcula un resumen de cambios.
#pragma once

#include <cstdint>
#include <functional>
#include <string>
#include <vector>

#include "totalteca/catalog.hpp"

namespace totalteca {

struct VolumeInfo {
    std::string root;        // "E:\" o "/media/usuario/USBDISK"
    std::string label;       // "USBDISK"
    std::string serial;      // "1234ABCD" (vacío si el sistema no lo da)
    std::string filesystem;  // "FAT32", "NTFS", "exfat"...
    int64_t capacity = 0;
    int64_t free_space = 0;
    // Tipo de soporte, como Unit::media_type: 0 desconocido, 1 CD, 2 DVD,
    // 3 extraíble (pendrive, tarjeta), 4 disco duro, 5 Audio CD, 6 CD mixto (audio y datos).
    int media_type = 0;
    // Se conecta por USB, FireWire o lector de tarjetas (se puede quitar con seguridad).
    // Los lectores de CD/DVD se expulsan aparte; los discos internos y las particiones, no.
    bool external = false;
};

// Datos de una unidad que da el sistema y no se pueden leer desde aquí (Android: nombre, número de serie y si
// es extraíble, de StorageManager). volume_of los usa para cualquier ruta dentro de esa raíz. Lo pone la
// ventana antes de mirar o leer las unidades; replace_volume_hints sustituye todos los anteriores.
void replace_volume_hints(const std::vector<VolumeInfo>& hints);

// ¿Es un disco (o carpeta) de vídeo? "dvd" (VIDEO_TS), "bluray" (BDMV), "hddvd" (HVDVD_TS), "vcd" (Video CD y
// Super Video CD: MPEGAV, MPEG2, SVCD, VCD), "files" (sin esas carpetas, pero con archivos de vídeo en los dos primeros
// niveles: .mkv, .avi, .mp4…) o "" (nada de eso). Mira también los discos virtuales (lectores USB de Android).
std::string video_disc_kind(const std::string& path);

// ¿Es un disco (o carpeta) de juego de consola? "Plataforma|serie" ("PlayStation|SLES-01234", "Saturn|T-12705H",
// "PlayStation 3|"…) o "" si no lo parece. PlayStation 1/2/3 y PSP por sus archivos (SYSTEM.CNF, PS3_GAME,
// PSP_GAME); Neo Geo CD por IPL.TXT; Saturn, Mega-CD, Dreamcast, 3DO, GameCube y Wii por el primer sector (solo los
// discos de los lectores USB, que lo guardan al leerlos). "PC|" = CD o DVD de datos con
// programas (.exe en sus tres primeros niveles): puede ser un juego o cualquier programa.
std::string game_disc_kind(const std::string& path);

// Información de la unidad que contiene la ruta.
VolumeInfo volume_of(const std::string& path);

struct ScannedEntry {
    std::string rel_path;  // ruta relativa al origen, con '/' ("Música/Disco 1/01.flac")
    bool is_dir = false;
    int64_t size = 0;
    int64_t mtime = 0;
    int32_t attr = 0;
    int64_t duration_ms = 0;  // pistas de Audio CD, y audio y vídeo (ScanOptions::media)
    std::string media;        // propiedades y etiquetas de audio y vídeo (media.hpp)
    std::string ext;          // si no está vacío, en lugar de la extensión del nombre («Pista 01» → "cda")
};

// Un disco leído por otro camino (Android: lector de CD/DVD por USB, cuyo sistema de archivos lee la ventana): su
// volumen y todo su contenido. volume_of y scan lo dan para [root] y lo que haya dentro, como si estuviera montado.
// Las pistas de un CD de audio salen de su TOC (set_virtual_toc).
// [boot] = primer sector de datos del disco (para game_disc_kind; vacío si no se leyó).
void set_virtual_disc(const std::string& root, const VolumeInfo& volume, const std::vector<ScannedEntry>& entries,
                      const std::string& boot = {});
void remove_virtual_disc(const std::string& root);
// Igual, pero el contenido se lee la primera vez que hace falta (un disco USB grande en NTFS o exFAT): [load] llena
// la lista y recibe el progreso (elementos leídos; false = cancelar); si falla o se cancela, se vuelve a intentar.
using VirtualLoader = std::function<bool(std::vector<ScannedEntry>&, const std::function<bool(int64_t)>&)>;
void set_virtual_disc_lazy(const std::string& root, const VolumeInfo& volume, VirtualLoader load);
// Lo que hay directamente dentro de [path] en un disco virtual (para elegir carpetas). false si no es un disco virtual.
bool list_virtual_dir(const std::string& path, std::vector<ScannedEntry>& out);

struct ScanResult {
    VolumeInfo volume;
    std::string source_path;  // relativa a la raíz de la unidad; "" = unidad completa
    std::vector<ScannedEntry> entries;
    int errors = 0;           // carpetas o archivos que no se pudieron leer
    std::string only_paths;   // las carpetas elegidas (ver ScanOptions::only), una por línea
};

struct ScanOptions {
    bool folders_only = false;  // «Leer sólo carpetas», como en CD Bank
    // Propiedades de audio y vídeo: 0 = no se leen, 1 = duración y calidad, 2 = también las etiquetas.
    int media = 2;
    // Carpetas internas del sistema en el primer nivel (System Volume Information, papeleras de
    // Windows y las de macOS en pendrives): false = no se leen (salvo que se elijan en «only»).
    bool include_system = false;
    // Solo estas carpetas (rutas relativas a la ruta leída, con '/'), con todo su
    // contenido; vacío = todo. Se incluyen también las carpetas que llevan hasta ellas.
    std::vector<std::string> only;
    std::function<bool(int64_t items, const std::string& current)> progress;  // false = cancelar
};

// Carpeta interna del sistema (System Volume Information, $RECYCLE.BIN, .Trashes…), sin distinguir mayúsculas.
bool is_system_folder(const std::string& name);

// Lee una unidad completa o una carpeta.
ScanResult scan(const std::string& path, const ScanOptions& opt = {});

// Resumen de lo que cambiaría al actualizar una entrada ya catalogada.
struct UpdatePlan {
    int64_t unit_id = 0;
    int64_t added = 0, removed = 0, modified = 0, unchanged = 0;
    int64_t before_total = 0, after_total = 0;
    bool scope_mismatch = false;  // el origen no coincide (unidad entera frente a carpeta)
    std::string warning;          // texto para el aviso, vacío si todo cuadra
};

// Busca en el catálogo la entrada que corresponde a este escaneo
// (mismo número de serie y misma ruta de origen). 0 si no existe.
int64_t find_matching_unit(Catalog& cat, const ScanResult& scan);

// Busca entradas de la misma unidad física (mismo número de serie) con otra ruta.
std::vector<Unit> units_on_same_volume(Catalog& cat, const ScanResult& scan);

// Añade el escaneo como entrada nueva del catálogo.
int64_t add_scan_as_unit(Catalog& cat, const ScanResult& scan, const std::string& name,
                         std::optional<int64_t> group_id = std::nullopt,
                         const std::string& description = {});

// Calcula qué cambiaría al actualizar la entrada unit_id con este escaneo.
UpdatePlan plan_update(Catalog& cat, int64_t unit_id, const ScanResult& scan);

// Comparación detallada de una unidad catalogada con lo que hay ahora en el disco, sin
// cambiar el catálogo («Comparar con lo catalogado»).
struct ComparedItem {
    std::string path;  // ruta relativa con '/'
    bool is_dir = false;
    int64_t size_before = 0, size_now = 0;    // en el catálogo y en el disco
    int64_t mtime_before = 0, mtime_now = 0;
};

struct UnitComparison {
    // Nuevos (solo en el disco), eliminados (solo en el catálogo) y archivos cambiados
    // (tamaño o fecha distintos), ordenados por ruta.
    std::vector<ComparedItem> added, removed, changed;
    std::vector<ComparedItem> same;  // iguales (también ordenados por ruta)
    int64_t unchanged = 0;        // carpetas y archivos iguales
    int64_t unchanged_bytes = 0;  // tamaño de los archivos iguales
    bool scope_mismatch = false;  // ver UpdatePlan
    std::string warning;
};

// Diferencias en la fecha de hasta 2 segundos no cuentan (FAT guarda la hora de 2 en 2 segundos).
UnitComparison compare_with_catalog(Catalog& cat, int64_t unit_id, const ScanResult& scan);

// Sustituye el contenido de la entrada unit_id por el del escaneo (tras confirmar el plan).
void apply_update(Catalog& cat, int64_t unit_id, const ScanResult& scan);

// Actualiza solo una carpeta dentro de una unidad ya catalogada, sin tocar el resto.
// folder_entry_id es la carpeta del catálogo que corresponde a la carpeta escaneada.
void update_subfolder(Catalog& cat, int64_t unit_id, int64_t folder_entry_id, const ScanResult& scan);

}  // namespace totalteca
