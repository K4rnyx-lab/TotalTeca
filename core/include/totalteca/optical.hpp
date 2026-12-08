// TotalTeca 2026 – lectores de CD/DVD/Blu-ray: estado del disco (vacío, en blanco,
// Audio CD, datos), pistas de un Audio CD y expulsar o quitar con seguridad.
#pragma once

#include <cstdint>
#include <string>
#include <vector>

namespace totalteca {

// Una entrada de la tabla de contenidos (TOC) del disco; la última es el final
// del disco (lead-out, pista 0xAA).
struct TocEntry {
    int track = 0;
    bool data = false;  // pista de datos (no de audio)
    int64_t lba = 0;    // sector donde empieza
};

struct AudioTrack {
    int number = 0;
    int64_t sectors = 0;  // de 2352 bytes; 75 sectores = 1 segundo
    int64_t bytes() const { return sectors * 2352; }
    int64_t duration_ms() const { return sectors * 1000 / 75; }
};

// Pistas de audio a partir de la TOC (sin las de datos). En los CD mixtos
// (CD Extra) la última pista de audio acaba 11 400 sectores antes de la sesión de datos.
std::vector<AudioTrack> audio_tracks_from_toc(const std::vector<TocEntry>& toc);

// Identificador de disco de MusicBrainz (28 caracteres, p. ej. "xUp1F2NkfP8s8jaeFn_Av3jNEI4-")
// calculado con la TOC; solo cuenta las pistas de audio (en los CD Extra el final del audio es
// el principio de la sesión de datos menos 11 400 sectores). "" si no hay pistas de audio.
std::string musicbrainz_disc_id(const std::vector<TocEntry>& toc);

// Nombre del perfil de un disco (MMC «current profile»): 0x09 → "CD-R"…
std::string profile_name(int profile);

// Capacidad aproximada de un disco en blanco según su perfil (0 si no se sabe).
int64_t blank_capacity(int profile);

struct OpticalDrive {
    std::string root;          // "E:\"
    bool media = false;        // hay un disco dentro
    bool blank = false;        // disco sin grabar (o sin sistema de archivos que Windows reconozca)
    int profile = 0;           // tipo de disco (ver profile_name)
    int audio_tracks = 0;      // pistas de audio
    bool data_tracks = false;  // también tiene datos (CD mixto) o es de datos
    int64_t audio_ms = 0;      // duración total del audio
    std::string label;         // etiqueta del volumen ("Audio CD", "FOTOS 2019"…)
};

// Lectores de CD/DVD/Blu-ray del equipo (vacío en Linux: solo se usa para desarrollo).
std::vector<OpticalDrive> optical_drives();

// Tabla de contenidos del disco de la unidad [root] ("E:\"); vacía si no hay disco o no se puede leer.
std::vector<TocEntry> read_toc(const std::string& root);

// Expulsa un CD/DVD o quita con seguridad un pendrive o disco USB. Devuelve "" si
// se pudo, o el motivo en castellano.
std::string eject_drive(const std::string& root);

}  // namespace totalteca
