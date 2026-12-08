// TotalTeca 2026 – pruebas de las propiedades y etiquetas de audio y vídeo.
// Los archivos de tests/media son de 1-3 s, generados con ffmpeg (seno de 440 Hz y
// la imagen de prueba testsrc de 64x48), con las etiquetas Canción/Artista/Álbum/2024/Rock.
#include <filesystem>
#include <iostream>
#include <string>

#include "totalteca/media.hpp"

using namespace totalteca;
namespace fs = std::filesystem;

static int failures = 0;

#define CHECK(cond)                                                                   \
    do {                                                                              \
        if (!(cond)) {                                                                \
            ++failures;                                                               \
            std::cerr << "FALLO " << __FILE__ << ":" << __LINE__ << "  " #cond "\n"; \
        }                                                                             \
    } while (0)

static MediaInfo leer(const std::string& nombre) {
    fs::path p = fs::path(__FILE__).parent_path() / "media" / nombre;
    auto ext = p.extension().string().substr(1);
    return read_media(p, ext, static_cast<int64_t>(fs::file_size(p)));
}

static bool cerca(int64_t ms, int64_t esperado) { return ms > esperado - 150 && ms < esperado + 150; }

static void etiquetas(const MediaInfo& m) {
    CHECK(m.title == "Canción");
    CHECK(m.artist == "Artista");
    CHECK(m.album == "Álbum");
    CHECK(m.year == "2024");
    CHECK(m.genre == "Rock");
}

int main() {
    {
        auto m = leer("cbr.mp3");
        CHECK(m.audio_codec == "MP3");
        CHECK(m.channels == 1 && m.sample_rate == 22050 && m.bitrate_kbps == 32);
        CHECK(cerca(m.duration_ms, 3000));
        etiquetas(m);
    }
    {
        auto m = leer("vbr.mp3");  // con cabecera Xing
        CHECK(m.audio_codec == "MP3" && m.channels == 2);
        CHECK(cerca(m.duration_ms, 3000));
        etiquetas(m);
    }
    for (auto n : {"audio.flac", "audio.ogg", "audio.opus", "audio.m4a"}) {
        auto m = leer(n);
        CHECK(m.channels == 2);
        CHECK(cerca(m.duration_ms, 3000));
        etiquetas(m);
    }
    CHECK(leer("audio.flac").audio_codec == "FLAC");
    CHECK(leer("audio.ogg").audio_codec == "Vorbis");
    CHECK(leer("audio.opus").audio_codec == "Opus");
    CHECK(leer("audio.m4a").audio_codec == "AAC");
    {
        auto m = leer("audio.wav");  // etiquetas RIFF INFO en UTF-8
        CHECK(m.audio_codec == "PCM" && m.channels == 1 && m.sample_rate == 8000);
        CHECK(cerca(m.duration_ms, 1000));
        etiquetas(m);
    }
    {
        auto m = leer("video.mp4");
        CHECK(m.video_codec == "H.264" && m.audio_codec == "AAC");
        CHECK(m.width == 64 && m.height == 48);
        CHECK(cerca(m.duration_ms, 3000));
        etiquetas(m);
    }
    {
        auto m = leer("video.mkv");
        CHECK(m.video_codec == "H.264" && m.audio_codec == "Opus" && m.width == 64 && m.height == 48);
        CHECK(cerca(m.duration_ms, 3000));
    }
    {
        auto m = leer("video.webm");
        CHECK(m.video_codec == "VP9" && m.audio_codec == "Opus" && m.channels == 1);
        CHECK(cerca(m.duration_ms, 3000));
    }
    {
        auto m = leer("video.avi");
        CHECK(m.video_codec == "MPEG-4" && m.audio_codec == "MP3" && m.width == 64 && m.height == 48);
        CHECK(cerca(m.duration_ms, 3000));
    }
    // Guardar y volver a leer el texto compacto.
    {
        auto m = leer("video.mp4");
        auto r = media_from_string(media_to_string(m));
        CHECK(r.width == 64 && r.video_codec == "H.264" && r.title == "Canción" && r.genre == "Rock");
    }
    // Lo que no se reconoce no da error.
    CHECK(read_media(fs::path(__FILE__), "mp4", 100).empty());
    CHECK(is_media_ext("mkv") && is_media_ext("flac") && !is_media_ext("txt"));

    if (failures) std::cerr << failures << " fallos\n";
    else std::cout << "Propiedades de audio y vídeo: todo bien\n";
    return failures ? 1 : 0;
}
