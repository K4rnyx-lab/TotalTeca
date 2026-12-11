// TotalTeca 2026 – propiedades de archivos de audio y vídeo.
//
// Solo se lee la cabecera de cada archivo (unos pocos KB; en MP4 la caja «moov»),
// nunca el contenido entero: duración, resolución, códecs, canales, frecuencia y
// bitrate. Formatos: MP3, FLAC, WAV, OGG (Vorbis/Opus), MP4/M4A/MOV/3GP,
// MKV/WebM/MKA y AVI. También las etiquetas básicas, como las columnas del Explorador de
// Windows: título, artista, álbum, año y género (ID3, Vorbis/FLAC, MP4, RIFF INFO).
#pragma once

#include <cstdint>
#include <filesystem>
#include <string>

namespace totalteca {

struct MediaInfo {
    int64_t duration_ms = 0;
    int width = 0, height = 0;
    std::string video_codec;  // «H.264», «H.265/HEVC», «VP9»…
    std::string audio_codec;  // «AAC», «MP3», «FLAC»…
    int channels = 0;
    int sample_rate = 0;      // Hz
    int bitrate_kbps = 0;     // total del archivo (o del audio en MP3)
    std::string title, artist, album, year, genre;
    bool empty() const {
        return duration_ms == 0 && width == 0 && video_codec.empty() && audio_codec.empty() && channels == 0 &&
               title.empty() && artist.empty() && album.empty() && year.empty() && genre.empty();
    }
};

// ¿Tiene sentido leer las propiedades de un archivo con esta extensión (minúsculas, sin punto)?
bool is_media_ext(const std::string& ext);

// Lee la cabecera. Si no se reconoce o falla, devuelve una MediaInfo vacía (nunca lanza).
// level 1: solo duración y calidad (códecs, resolución, canales, frecuencia, bitrate);
// level 2: también las etiquetas. Nunca se leen carátulas ni tablas grandes: se saltan.
MediaInfo read_media(const std::filesystem::path& file, const std::string& ext, int64_t size, int level = 2);

// Forma compacta para guardar en el catálogo: una línea "clave=valor" por dato
// (w, h, v, a, ch, hz, br, ti, ar, al, y, g). La duración va aparte (entries.duration).
std::string media_to_string(const MediaInfo& m);
MediaInfo media_from_string(const std::string& s);

}  // namespace totalteca
