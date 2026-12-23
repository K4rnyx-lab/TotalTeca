// TotalTeca 2026 – guardar el catálogo comprimido (.tteca).
//
// Formato actual (decisión del 09/12/2026): "TTCZ0002" + la base de datos comprimida con zstd
// (nivel 9), sin el índice de búsqueda, que se rehace al abrir (tarda décimas de segundo y
// ahorra casi una cuarta parte). Ocupa un 35 % menos que el formato anterior y guarda y abre
// más deprisa. Los "TTCZ0001" (zlib) se siguen abriendo.
#include "totalteca/archive.hpp"
#include "totalteca/idioma.hpp"
#include "totalteca/ruta.hpp"

#include <sqlite3.h>
#include <zlib.h>
#include <zstd.h>

#include <algorithm>
#include <atomic>
#include <cstdio>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <stdexcept>
#include <thread>
#include <vector>

namespace totalteca {

namespace {

constexpr char kMagicZlib[8] = {'T', 'T', 'C', 'Z', '0', '0', '0', '1'};
constexpr char kMagicZstd[8] = {'T', 'T', 'C', 'Z', '0', '0', '0', '2'};
constexpr int kNivelZstd = 9;

void borrar(const std::string& path) {
    std::error_code ec;
    std::filesystem::remove(ruta_utf8(path), ec);
}

void replace_file(const std::string& tmp, const std::string& dest) {
    std::error_code ec;
    std::filesystem::rename(ruta_utf8(tmp), ruta_utf8(dest), ec);  // sustituye el destino si existe
    if (ec) throw std::runtime_error(tr("No se pudo escribir ") + dest);
}

void vacuum_into(Catalog& cat, const std::string& path) {
    borrar(path);
    // Sin esperar a que el disco confirme cada escritura (la copia es temporal: si algo falla, se
    // descarta). En Windows esas esperas hacían el guardado muchas veces más lento.
    sqlite3_exec(cat.handle(), "PRAGMA synchronous=OFF", nullptr, nullptr, nullptr);
    struct Restaurar {
        sqlite3* db;
        ~Restaurar() { sqlite3_exec(db, "PRAGMA synchronous=NORMAL", nullptr, nullptr, nullptr); }
    } restaurar{cat.handle()};
    sqlite3_stmt* s = nullptr;
    if (sqlite3_prepare_v2(cat.handle(), "VACUUM INTO ?", -1, &s, nullptr) != SQLITE_OK)
        throw std::runtime_error(sqlite3_errmsg(cat.handle()));
    sqlite3_bind_text(s, 1, path.c_str(), -1, SQLITE_TRANSIENT);
    int rc = sqlite3_step(s);
    sqlite3_finalize(s);
    if (rc != SQLITE_DONE) throw std::runtime_error(std::string(tr("No se pudo guardar: ")) + sqlite3_errmsg(cat.handle()));
}

// Quita el índice de búsqueda de una copia (se rehace al abrir). En vez de compactarla (reescribirla
// entera), las páginas que deja libres se llenan de ceros, que al comprimir no ocupan casi nada.
void quitar_indice(const std::string& path, const std::string& extra_sql) {
    sqlite3* db = nullptr;
    if (sqlite3_open(path.c_str(), &db) != SQLITE_OK) {
        sqlite3_close(db);
        throw std::runtime_error(tr("No se pudo preparar la copia para guardar."));
    }
    char* err = nullptr;
    int rc = sqlite3_exec(db, "PRAGMA journal_mode=OFF; PRAGMA synchronous=OFF; PRAGMA secure_delete=ON;"
                          "DROP TABLE IF EXISTS entries_fts; DROP TABLE IF EXISTS aliases_fts;", nullptr,
                          nullptr, &err);
    if (rc == SQLITE_OK && !extra_sql.empty()) rc = sqlite3_exec(db, extra_sql.c_str(), nullptr, nullptr, &err);
    std::string msg = err ? err : "";
    sqlite3_free(err);
    sqlite3_close(db);
    if (rc != SQLITE_OK) throw std::runtime_error(tr("No se pudo guardar: ") + msg);
}

// Progreso del guardado en curso (0–1000; -1 = ninguno): hasta 500 la copia compacta (lo calcula la
// ventana por lo que ocupa), 550 sin el índice y de ahí a 1000 la compresión.
std::atomic<int> g_progreso_guardado{-1};

void compress_file(const std::string& in_path, const std::string& out_path) {
    std::ifstream in(ruta_utf8(in_path), std::ios::binary | std::ios::ate);
    const double total = static_cast<double>(in.tellg());
    in.seekg(0);
    double leidos = 0;
    std::ofstream out(ruta_utf8(out_path), std::ios::binary | std::ios::trunc);
    if (!in || !out) throw std::runtime_error(tr("No se pudo crear el archivo comprimido."));
    out.write(kMagicZstd, sizeof kMagicZstd);
    ZSTD_CCtx* cc = ZSTD_createCCtx();
    ZSTD_CCtx_setParameter(cc, ZSTD_c_compressionLevel, kNivelZstd);
    ZSTD_CCtx_setParameter(cc, ZSTD_c_checksumFlag, 1);
    // Con todos los núcleos del procesador (el resultado es el mismo; si la biblioteca no admite
    // hilos, se ignora y comprime con uno).
    const unsigned nucleos = std::thread::hardware_concurrency();
    if (nucleos > 1) ZSTD_CCtx_setParameter(cc, ZSTD_c_nbWorkers, static_cast<int>(nucleos));
    std::vector<char> ibuf(ZSTD_CStreamInSize() * 8), obuf(ZSTD_CStreamOutSize() * 8);
    bool fin = false;
    while (!fin) {
        in.read(ibuf.data(), static_cast<std::streamsize>(ibuf.size()));
        const size_t leido = static_cast<size_t>(in.gcount());
        leidos += static_cast<double>(leido);
        if (total > 0) g_progreso_guardado = 550 + static_cast<int>(450.0 * leidos / total);
        fin = in.eof() || leido == 0;
        const ZSTD_EndDirective modo = fin ? ZSTD_e_end : ZSTD_e_continue;
        ZSTD_inBuffer entrada{ibuf.data(), leido, 0};
        bool hecho = false;
        while (!hecho) {
            ZSTD_outBuffer salida{obuf.data(), obuf.size(), 0};
            const size_t queda = ZSTD_compressStream2(cc, &salida, &entrada, modo);
            if (ZSTD_isError(queda)) {
                ZSTD_freeCCtx(cc);
                throw std::runtime_error(std::string(tr("Error al comprimir: ")) + ZSTD_getErrorName(queda));
            }
            out.write(obuf.data(), static_cast<std::streamsize>(salida.pos));
            hecho = fin ? queda == 0 : entrada.pos == entrada.size;
        }
    }
    ZSTD_freeCCtx(cc);
    if (!out) throw std::runtime_error(tr("Error al escribir el archivo comprimido (¿disco lleno?)."));
}

std::atomic<int> g_progreso_descompresion{-1};

// Escribe la copia descomprimida saltándose los bloques de ceros (las páginas libres que dejó quitar el índice de
// búsqueda: con millones de archivos, cientos de MB): el archivo queda igual, pero esos bloques no se escriben
// (en Android/Linux quedan como huecos). En una tableta de 2013, escribirlos eran unos 17 s de la apertura.
class SalidaDispersa {
public:
    explicit SalidaDispersa(std::ofstream& out) : out_(out) {}
    void write(const char* p, size_t n) {
        constexpr size_t kBloque = 4096;
        while (n > 0) {
            const size_t k = std::min(n, kBloque);
            if (k == kBloque && ceros(p, k)) {
                hueco_ += static_cast<std::streamoff>(k);
            } else {
                saltar();
                out_.write(p, static_cast<std::streamsize>(k));
            }
            p += k;
            n -= k;
        }
    }
    // Al terminar: si acaba en ceros, el último byte se escribe para que el archivo tenga su tamaño.
    void terminar() {
        if (hueco_ == 0) return;
        hueco_ -= 1;
        saltar();
        out_.put('\0');
    }

private:
    static bool ceros(const char* p, size_t n) {
        static const char cero[4096] = {};
        return std::memcmp(p, cero, n) == 0;
    }
    void saltar() {
        if (hueco_ == 0) return;
        out_.seekp(hueco_, std::ios::cur);
        hueco_ = 0;
    }
    std::ofstream& out_;
    std::streamoff hueco_ = 0;
};

void progreso(std::ifstream& in, double total) {
    if (total > 0 && in.good())
        g_progreso_descompresion = static_cast<int>(1000.0 * static_cast<double>(in.tellg()) / total);
}

// Devuelve false si el archivo está incompleto.
bool inflar_zlib(std::ifstream& in, std::ofstream& out, double total) {
    z_stream zs{};
    inflateInit(&zs);
    std::vector<char> ibuf(1 << 20), obuf(1 << 20);
    int rc = Z_OK;
    while (rc != Z_STREAM_END) {
        in.read(ibuf.data(), static_cast<std::streamsize>(ibuf.size()));
        zs.next_in = reinterpret_cast<Bytef*>(ibuf.data());
        zs.avail_in = static_cast<uInt>(in.gcount());
        if (zs.avail_in == 0) break;
        progreso(in, total);
        do {
            zs.next_out = reinterpret_cast<Bytef*>(obuf.data());
            zs.avail_out = static_cast<uInt>(obuf.size());
            rc = inflate(&zs, Z_NO_FLUSH);
            if (rc != Z_OK && rc != Z_STREAM_END) {
                inflateEnd(&zs);
                throw std::runtime_error(tr("El catálogo comprimido está dañado."));
            }
            out.write(obuf.data(), static_cast<std::streamsize>(obuf.size() - zs.avail_out));
        } while (zs.avail_out == 0 && rc != Z_STREAM_END);
    }
    inflateEnd(&zs);
    return rc == Z_STREAM_END;
}

bool inflar_zstd(std::ifstream& in, std::ofstream& archivo, double total) {
    SalidaDispersa out(archivo);
    ZSTD_DCtx* dc = ZSTD_createDCtx();
    std::vector<char> ibuf(ZSTD_DStreamInSize() * 8), obuf(ZSTD_DStreamOutSize() * 8);
    size_t ultimo = 1;  // 0 = el marco se ha terminado
    while (true) {
        in.read(ibuf.data(), static_cast<std::streamsize>(ibuf.size()));
        const size_t leido = static_cast<size_t>(in.gcount());
        if (leido == 0) break;
        progreso(in, total);
        ZSTD_inBuffer entrada{ibuf.data(), leido, 0};
        while (entrada.pos < entrada.size) {
            ZSTD_outBuffer salida{obuf.data(), obuf.size(), 0};
            ultimo = ZSTD_decompressStream(dc, &salida, &entrada);
            if (ZSTD_isError(ultimo)) {
                ZSTD_freeDCtx(dc);
                throw std::runtime_error(tr("El catálogo comprimido está dañado."));
            }
            out.write(obuf.data(), salida.pos);
        }
    }
    // Lo que quede dentro del descompresor.
    while (ultimo != 0) {
        ZSTD_inBuffer vacia{nullptr, 0, 0};
        ZSTD_outBuffer salida{obuf.data(), obuf.size(), 0};
        ultimo = ZSTD_decompressStream(dc, &salida, &vacia);
        if (ZSTD_isError(ultimo) || salida.pos == 0) break;
        out.write(obuf.data(), salida.pos);
    }
    out.terminar();
    ZSTD_freeDCtx(dc);
    return ultimo == 0;
}

}  // namespace

bool is_compressed_catalog(const std::string& path) {
    std::ifstream in(ruta_utf8(path), std::ios::binary);
    char head[8] = {};
    in.read(head, 8);
    return in.gcount() == 8 &&
           (std::equal(head, head + 8, kMagicZstd) || std::equal(head, head + 8, kMagicZlib));
}

void save_catalog_as(Catalog& cat, const std::string& dest, SaveFormat fmt, const std::string& extra_sql) {
    const std::string tmp_db = dest + ".tmp-db";
    g_progreso_guardado = 0;
    struct Fin {
        ~Fin() { g_progreso_guardado = -1; }
    } fin;
    vacuum_into(cat, tmp_db);
    g_progreso_guardado = 500;  // copia compacta y coherente, aunque haya cambios sin guardar en otra sesión
    if (fmt == SaveFormat::Uncompressed) {
        replace_file(tmp_db, dest);
        return;
    }
    const std::string tmp_z = dest + ".tmp-z";
    try {
        quitar_indice(tmp_db, extra_sql);
        g_progreso_guardado = 550;
        compress_file(tmp_db, tmp_z);
    } catch (...) {
        borrar(tmp_db);
        borrar(tmp_z);
        throw;
    }
    borrar(tmp_db);
    replace_file(tmp_z, dest);
}

int decompress_progress() { return g_progreso_descompresion.load(); }

int save_progress() { return g_progreso_guardado.load(); }

void decompress_catalog(const std::string& src, const std::string& work, bool rebuild_index) {
    std::ifstream in(ruta_utf8(src), std::ios::binary | std::ios::ate);
    const double total = static_cast<double>(in.tellg());
    in.seekg(0);
    char head[8] = {};
    in.read(head, 8);
    const bool zstd = in.gcount() == 8 && std::equal(head, head + 8, kMagicZstd);
    if (!zstd && !(in.gcount() == 8 && std::equal(head, head + 8, kMagicZlib)))
        throw std::runtime_error(tr("No es un catálogo comprimido de TotalTeca."));
    g_progreso_descompresion = 0;
    struct Fin {
        ~Fin() { g_progreso_descompresion = -1; }
    } fin;
    const std::string tmp = work + ".tmp";
    std::ofstream out(ruta_utf8(tmp), std::ios::binary | std::ios::trunc);
    const bool completo = zstd ? inflar_zstd(in, out, total) : inflar_zlib(in, out, total);
    out.close();
    if (!completo) {
        borrar(tmp);
        throw std::runtime_error(tr("El catálogo comprimido está incompleto."));
    }
    if (zstd && rebuild_index) {
        // Se guardó sin índice de búsqueda: al abrir se crean sus tablas y se rellena (o después, en otro
        // hilo: ver rebuild_search_index_at).
        try {
            Catalog cat(tmp);
            cat.rebuild_search_index();
        } catch (...) {
            borrar(tmp);
            throw;
        }
    }
    replace_file(tmp, work);
}

void rebuild_search_index_at(const std::string& work) {
    Catalog cat(work);
    cat.rebuild_search_index();
}

}  // namespace totalteca
