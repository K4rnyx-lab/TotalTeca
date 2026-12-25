// Lista de lo que hay dentro de un archivo .7z (nombre, tamaño y CRC32 de cada archivo) leyendo solo su índice,
// sin descomprimir los datos: así se reconocen las ROM guardadas en .7z, como las de los .zip por su cabecera.
// Usa el LZMA SDK de 7-Zip (dominio público, third_party/lzma-sdk): el índice suele ir comprimido con LZMA.
#include <cstdint>
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <mutex>
#include <stdexcept>
#include <string>
#include <vector>

#include "totalteca/romdat.hpp"

extern "C" {
#include "7z.h"
#include "7zAlloc.h"
#include "7zCrc.h"
}

namespace fs = std::filesystem;

namespace totalteca {

namespace {

fs::path ruta(const std::string& s) {
#if defined(__cpp_char8_t)
    return fs::path(std::u8string(s.begin(), s.end()));
#else
    return fs::u8path(s);
#endif
}

// Flujo de entrada para el SDK sobre un std::ifstream. `vt` va primero: el SDK pasa el puntero a `vt`.
struct Flujo {
    ISeekInStream vt;
    std::ifstream in;
};

SRes leer(ISeekInStreamPtr p, void* buf, size_t* size) {
    auto* f = reinterpret_cast<Flujo*>(const_cast<ISeekInStream*>(p));
    if (*size == 0) return SZ_OK;
    f->in.read(static_cast<char*>(buf), static_cast<std::streamsize>(*size));
    const auto n = f->in.gcount();
    *size = n > 0 ? static_cast<size_t>(n) : 0;
    if (f->in.bad()) return SZ_ERROR_READ;
    f->in.clear();  // el final del archivo no es un error: se devuelve lo leído
    return SZ_OK;
}

SRes mover(ISeekInStreamPtr p, Int64* pos, ESzSeek origen) {
    auto* f = reinterpret_cast<Flujo*>(const_cast<ISeekInStream*>(p));
    f->in.clear();
    const auto dir = origen == SZ_SEEK_SET ? std::ios::beg : origen == SZ_SEEK_CUR ? std::ios::cur : std::ios::end;
    f->in.seekg(static_cast<std::streamoff>(*pos), dir);
    if (!f->in) return SZ_ERROR_READ;
    *pos = static_cast<Int64>(f->in.tellg());
    return SZ_OK;
}

std::string utf8_de_utf16(const std::vector<UInt16>& w) {
    std::string out;
    for (size_t i = 0; i < w.size() && w[i] != 0; ++i) {
        uint32_t c = w[i];
        if (c >= 0xD800 && c <= 0xDBFF && i + 1 < w.size() && w[i + 1] >= 0xDC00 && w[i + 1] <= 0xDFFF) {
            c = 0x10000 + ((c - 0xD800) << 10) + (w[i + 1] - 0xDC00);
            ++i;
        }
        if (c < 0x80) {
            out += static_cast<char>(c);
        } else if (c < 0x800) {
            out += static_cast<char>(0xC0 | (c >> 6));
            out += static_cast<char>(0x80 | (c & 0x3F));
        } else if (c < 0x10000) {
            out += static_cast<char>(0xE0 | (c >> 12));
            out += static_cast<char>(0x80 | ((c >> 6) & 0x3F));
            out += static_cast<char>(0x80 | (c & 0x3F));
        } else {
            out += static_cast<char>(0xF0 | (c >> 18));
            out += static_cast<char>(0x80 | ((c >> 12) & 0x3F));
            out += static_cast<char>(0x80 | ((c >> 6) & 0x3F));
            out += static_cast<char>(0x80 | (c & 0x3F));
        }
    }
    return out;
}

const ISzAlloc kAlloc = {SzAlloc, SzFree};
const ISzAlloc kAllocTemp = {SzAllocTemp, SzFreeTemp};

}  // namespace

std::vector<ZipMember> sevenzip_members(const std::string& path) {
    static std::once_flag crc;
    std::call_once(crc, [] { CrcGenerateTable(); });

    Flujo f;
    f.vt.Read = leer;
    f.vt.Seek = mover;
    f.in.open(ruta(path), std::ios::binary);
    if (!f.in) throw std::runtime_error("No se puede abrir el archivo: " + path);

    CLookToRead2 look;
    LookToRead2_CreateVTable(&look, False);
    std::vector<Byte> buf(1 << 16);
    look.buf = buf.data();
    look.bufSize = buf.size();
    look.realStream = &f.vt;
    LookToRead2_INIT(&look);

    CSzArEx db;
    SzArEx_Init(&db);
    const SRes r = SzArEx_Open(&db, &look.vt, &kAlloc, &kAllocTemp);
    if (r != SZ_OK) {
        SzArEx_Free(&db, &kAlloc);
        throw std::runtime_error("El archivo no es un .7z válido: " + path);
    }
    std::vector<ZipMember> out;
    std::vector<UInt16> nombre;
    for (UInt32 i = 0; i < db.NumFiles; ++i) {
        ZipMember m;
        const size_t len = SzArEx_GetFileNameUtf16(&db, i, nullptr);
        nombre.assign(len + 1, 0);
        SzArEx_GetFileNameUtf16(&db, i, nombre.data());
        m.name = utf8_de_utf16(nombre);
        for (auto& c : m.name)
            if (c == '\\') c = '/';
        m.is_dir = SzArEx_IsDir(&db, i) != 0;
        m.size = static_cast<int64_t>(SzArEx_GetFileSize(&db, i));
        m.compressed_size = -1;
        m.crc32 = SzBitWithVals_Check(&db.CRCs, i) ? db.CRCs.Vals[i] : 0;
        out.push_back(std::move(m));
    }
    SzArEx_Free(&db, &kAlloc);
    return out;
}

}  // namespace totalteca
