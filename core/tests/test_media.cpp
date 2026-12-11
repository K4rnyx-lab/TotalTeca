// TotalTeca 2026 – pruebas de las propiedades y etiquetas de audio y vídeo.
// Los archivos de tests/media son de 1-3 s, generados con ffmpeg (seno de 440 Hz y
// la imagen de prueba testsrc de 64x48), con las etiquetas Canción/Artista/Álbum/2024/Rock.
#include <filesystem>
#include <fstream>
#include <iostream>
#include <iterator>
#include <string>
#include <vector>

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

static fs::path ruta(const std::string& nombre) { return fs::path(__FILE__).parent_path() / "media" / nombre; }

static MediaInfo leer(const std::string& nombre, int nivel = 2) {
    fs::path p = ruta(nombre);
    auto ext = p.extension().string().substr(1);
    return read_media(p, ext, static_cast<int64_t>(fs::file_size(p)), nivel);
}

using Bytes = std::vector<unsigned char>;

static Bytes cargar(const fs::path& p) {
    std::ifstream f(p, std::ios::binary);
    return Bytes(std::istreambuf_iterator<char>(f), {});
}

static MediaInfo leer_bytes(const Bytes& b, const std::string& ext) {
    auto p = fs::temp_directory_path() / ("tt_media_prueba." + ext);
    {
        std::ofstream f(p, std::ios::binary);
        f.write(reinterpret_cast<const char*>(b.data()), static_cast<std::streamsize>(b.size()));
    }
    auto m = read_media(p, ext, static_cast<int64_t>(b.size()));
    fs::remove(p);
    return m;
}

static void be32(Bytes& b, uint32_t v) {
    for (int k = 3; k >= 0; --k) b.push_back(static_cast<unsigned char>(v >> (8 * k)));
}

// MP3 con una etiqueta ID3v2.3 cuya carátula (2 MB) va antes que el título: antes se leía solo
// el primer MB de la etiqueta y el título se perdía.
static Bytes mp3_con_caratula() {
    Bytes o = cargar(ruta("cbr.mp3"));
    size_t ini = 0;
    if (o.size() > 10 && o[0] == 'I' && o[1] == 'D' && o[2] == '3')
        ini = 10 + ((size_t(o[6] & 0x7F) << 21) | (size_t(o[7] & 0x7F) << 14) | (size_t(o[8] & 0x7F) << 7) | (o[9] & 0x7F));
    Bytes marcos;
    auto marco = [&](const char* id, const Bytes& datos) {
        marcos.insert(marcos.end(), id, id + 4);
        be32(marcos, uint32_t(datos.size()));
        marcos.push_back(0), marcos.push_back(0);
        marcos.insert(marcos.end(), datos.begin(), datos.end());
    };
    Bytes foto = {0};
    const std::string mime = "image/jpeg";
    foto.insert(foto.end(), mime.begin(), mime.end());
    foto.push_back(0), foto.push_back(3), foto.push_back(0);
    foto.resize(foto.size() + 2 * 1024 * 1024, 0xAB);
    marco("APIC", foto);
    const std::string titulo = "Lejos";
    Bytes t = {0};
    t.insert(t.end(), titulo.begin(), titulo.end());
    marco("TIT2", t);
    Bytes b = {'I', 'D', '3', 3, 0, 0};
    uint32_t n = uint32_t(marcos.size());
    b.push_back((n >> 21) & 0x7F), b.push_back((n >> 14) & 0x7F), b.push_back((n >> 7) & 0x7F), b.push_back(n & 0x7F);
    b.insert(b.end(), marcos.begin(), marcos.end());
    b.insert(b.end(), o.begin() + long(ini), o.end());
    return b;
}

// FLAC con un bloque de imagen de 2 MB entre la información del flujo y los comentarios.
static Bytes flac_con_caratula() {
    Bytes o = cargar(ruta("audio.flac"));
    Bytes b = {'f', 'L', 'a', 'C'};
    size_t i = 4;
    bool primero = true;
    while (i + 4 <= o.size()) {
        bool ultimo = o[i] & 0x80;
        size_t l = (size_t(o[i + 1]) << 16) | (size_t(o[i + 2]) << 8) | o[i + 3];
        b.insert(b.end(), o.begin() + long(i), o.begin() + long(i + 4 + l));
        if (primero) {
            b[4] &= 0x7F;  // la información del flujo deja de ser el último bloque
            const uint32_t n = 2 * 1024 * 1024;
            b.push_back(6), b.push_back((n >> 16) & 0xFF), b.push_back((n >> 8) & 0xFF), b.push_back(n & 0xFF);
            b.resize(b.size() + n, 0xCD);
            if (ultimo) b[b.size() - n - 4] |= 0x80;
            primero = false;
        }
        i += 4 + l;
        if (ultimo) break;
    }
    b.insert(b.end(), o.begin() + long(i), o.end());
    return b;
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
    // Solo duración y calidad: lo mismo, pero sin etiquetas; y nivel 0: nada.
    for (auto n : {"cbr.mp3", "vbr.mp3", "audio.flac", "audio.ogg", "audio.opus", "audio.m4a", "audio.wav", "video.mp4",
                   "video.mkv", "video.webm", "video.avi"}) {
        auto todo = leer(n), m = leer(n, 1);
        CHECK(m.audio_codec == todo.audio_codec && m.video_codec == todo.video_codec);
        CHECK(m.duration_ms == todo.duration_ms && m.channels == todo.channels && m.width == todo.width);
        CHECK(m.title.empty() && m.artist.empty() && m.album.empty() && m.year.empty() && m.genre.empty());
        CHECK(leer(n, 0).empty());
    }
    // Las carátulas grandes se saltan sin perder lo que va detrás.
    {
        auto m = leer_bytes(mp3_con_caratula(), "mp3");
        CHECK(m.audio_codec == "MP3" && m.title == "Lejos");
        CHECK(cerca(m.duration_ms, 3000));
    }
    {
        auto m = leer_bytes(flac_con_caratula(), "flac");
        CHECK(m.audio_codec == "FLAC");
        CHECK(cerca(m.duration_ms, 3000));
        etiquetas(m);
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
