// TotalTeca 2026 – guardar el catálogo comprimido o sin comprimir.
#include "totalteca/archive.hpp"

#include <sqlite3.h>
#include <zlib.h>

#include <algorithm>
#include <atomic>
#include <cstdio>
#include <fstream>
#include <stdexcept>
#include <vector>

namespace totalteca {

namespace {

constexpr char kMagic[8] = {'T', 'T', 'C', 'Z', '0', '0', '0', '1'};

void replace_file(const std::string& tmp, const std::string& dest) {
    std::remove(dest.c_str());
    if (std::rename(tmp.c_str(), dest.c_str()) != 0)
        throw std::runtime_error("No se pudo escribir " + dest);
}

void vacuum_into(Catalog& cat, const std::string& path) {
    std::remove(path.c_str());
    sqlite3_stmt* s = nullptr;
    if (sqlite3_prepare_v2(cat.handle(), "VACUUM INTO ?", -1, &s, nullptr) != SQLITE_OK)
        throw std::runtime_error(sqlite3_errmsg(cat.handle()));
    sqlite3_bind_text(s, 1, path.c_str(), -1, SQLITE_TRANSIENT);
    int rc = sqlite3_step(s);
    sqlite3_finalize(s);
    if (rc != SQLITE_DONE) throw std::runtime_error(std::string("No se pudo guardar: ") + sqlite3_errmsg(cat.handle()));
}

void deflate_file(const std::string& in_path, const std::string& out_path) {
    std::ifstream in(in_path, std::ios::binary);
    std::ofstream out(out_path, std::ios::binary | std::ios::trunc);
    if (!in || !out) throw std::runtime_error("No se pudo crear el archivo comprimido.");
    out.write(kMagic, sizeof kMagic);
    z_stream zs{};
    deflateInit(&zs, 6);
    std::vector<char> ibuf(1 << 20), obuf(1 << 20);
    int flush;
    do {
        in.read(ibuf.data(), static_cast<std::streamsize>(ibuf.size()));
        zs.next_in = reinterpret_cast<Bytef*>(ibuf.data());
        zs.avail_in = static_cast<uInt>(in.gcount());
        flush = in.eof() ? Z_FINISH : Z_NO_FLUSH;
        do {
            zs.next_out = reinterpret_cast<Bytef*>(obuf.data());
            zs.avail_out = static_cast<uInt>(obuf.size());
            deflate(&zs, flush);
            out.write(obuf.data(), static_cast<std::streamsize>(obuf.size() - zs.avail_out));
        } while (zs.avail_out == 0);
    } while (flush != Z_FINISH);
    deflateEnd(&zs);
    if (!out) throw std::runtime_error("Error al escribir el archivo comprimido (¿disco lleno?).");
}

}  // namespace

bool is_compressed_catalog(const std::string& path) {
    std::ifstream in(path, std::ios::binary);
    char head[8] = {};
    in.read(head, 8);
    return in.gcount() == 8 && std::equal(head, head + 8, kMagic);
}

void save_catalog_as(Catalog& cat, const std::string& dest, SaveFormat fmt) {
    const std::string tmp_db = dest + ".tmp-db";
    vacuum_into(cat, tmp_db);  // copia compacta y coherente, aunque haya cambios sin guardar en otra sesión
    if (fmt == SaveFormat::Uncompressed) {
        replace_file(tmp_db, dest);
        return;
    }
    const std::string tmp_z = dest + ".tmp-z";
    try {
        deflate_file(tmp_db, tmp_z);
    } catch (...) {
        std::remove(tmp_db.c_str());
        std::remove(tmp_z.c_str());
        throw;
    }
    std::remove(tmp_db.c_str());
    replace_file(tmp_z, dest);
}

namespace {
std::atomic<int> g_progreso_descompresion{-1};
}

int decompress_progress() { return g_progreso_descompresion.load(); }

void decompress_catalog(const std::string& src, const std::string& work) {
    if (!is_compressed_catalog(src)) throw std::runtime_error("No es un catálogo comprimido de TotalTeca.");
    std::ifstream in(src, std::ios::binary | std::ios::ate);
    const double total = static_cast<double>(in.tellg());
    g_progreso_descompresion = 0;
    struct Fin {
        ~Fin() { g_progreso_descompresion = -1; }
    } fin;
    in.seekg(sizeof kMagic);
    const std::string tmp = work + ".tmp";
    std::ofstream out(tmp, std::ios::binary | std::ios::trunc);
    z_stream zs{};
    inflateInit(&zs);
    std::vector<char> ibuf(1 << 20), obuf(1 << 20);
    int rc = Z_OK;
    while (rc != Z_STREAM_END) {
        in.read(ibuf.data(), static_cast<std::streamsize>(ibuf.size()));
        zs.next_in = reinterpret_cast<Bytef*>(ibuf.data());
        zs.avail_in = static_cast<uInt>(in.gcount());
        if (zs.avail_in == 0) break;
        if (total > 0 && in.good())
            g_progreso_descompresion = static_cast<int>(1000.0 * static_cast<double>(in.tellg()) / total);
        do {
            zs.next_out = reinterpret_cast<Bytef*>(obuf.data());
            zs.avail_out = static_cast<uInt>(obuf.size());
            rc = inflate(&zs, Z_NO_FLUSH);
            if (rc != Z_OK && rc != Z_STREAM_END) {
                inflateEnd(&zs);
                throw std::runtime_error("El catálogo comprimido está dañado.");
            }
            out.write(obuf.data(), static_cast<std::streamsize>(obuf.size() - zs.avail_out));
        } while (zs.avail_out == 0 && rc != Z_STREAM_END);
    }
    inflateEnd(&zs);
    out.close();
    if (rc != Z_STREAM_END) {
        std::remove(tmp.c_str());
        throw std::runtime_error("El catálogo comprimido está incompleto.");
    }
    replace_file(tmp, work);
}

}  // namespace totalteca
