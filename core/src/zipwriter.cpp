// TotalTeca 2026 – escritor de archivos ZIP en memoria.
#include "totalteca/zipwriter.hpp"
#include "totalteca/idioma.hpp"

#include <ctime>
#include <limits>
#include <stdexcept>

#include <zlib.h>

namespace totalteca {

namespace {

constexpr uint16_t kFlagUtf8 = 0x0800;  // bit 11: nombre en UTF-8
constexpr uint16_t kVersion = 20;       // 2.0: deflate y carpetas
constexpr uint16_t kStored = 0;
constexpr uint16_t kDeflated = 8;

void put16(std::string& o, uint16_t v) {
    o += static_cast<char>(v & 0xFF);
    o += static_cast<char>((v >> 8) & 0xFF);
}

void put32(std::string& o, uint32_t v) {
    for (int i = 0; i < 4; ++i) o += static_cast<char>((v >> (8 * i)) & 0xFF);
}

uint32_t checked32(size_t v, const char* what) {
    if (v > std::numeric_limits<uint32_t>::max())
        throw std::runtime_error(std::string("ZIP demasiado grande: ") + what + tr(" supera 4 GB."));
    return static_cast<uint32_t>(v);
}

// Deflate crudo (sin cabecera zlib), como pide el formato ZIP.
std::string raw_deflate(const std::string& data) {
    z_stream zs{};
    if (deflateInit2(&zs, Z_DEFAULT_COMPRESSION, Z_DEFLATED, -15, 8, Z_DEFAULT_STRATEGY) != Z_OK)
        throw std::runtime_error(tr("No se pudo iniciar la compresión zlib."));
    std::string out;
    out.resize(deflateBound(&zs, static_cast<uLong>(data.size())));
    zs.next_in = reinterpret_cast<Bytef*>(const_cast<char*>(data.data()));
    zs.avail_in = static_cast<uInt>(data.size());
    zs.next_out = reinterpret_cast<Bytef*>(&out[0]);
    zs.avail_out = static_cast<uInt>(out.size());
    int r = deflate(&zs, Z_FINISH);
    size_t produced = out.size() - zs.avail_out;
    deflateEnd(&zs);
    if (r != Z_STREAM_END) throw std::runtime_error(tr("Fallo al comprimir con zlib."));
    out.resize(produced);
    return out;
}

}  // namespace

ZipWriter::ZipWriter(int64_t unix_secs) {
    std::time_t t = unix_secs ? static_cast<std::time_t>(unix_secs) : std::time(nullptr);
    std::tm tm{};
#ifdef _WIN32
    localtime_s(&tm, &t);
#else
    localtime_r(&t, &tm);
#endif
    int year = tm.tm_year + 1900;
    if (year < 1980) { year = 1980; tm.tm_mon = 0; tm.tm_mday = 1; tm.tm_hour = tm.tm_min = tm.tm_sec = 0; }
    if (year > 2107) year = 2107;
    // Formato MS-DOS: la hora con segundos de 2 en 2.
    dos_time_ = static_cast<uint16_t>((tm.tm_hour << 11) | (tm.tm_min << 5) | (tm.tm_sec / 2));
    dos_date_ = static_cast<uint16_t>(((year - 1980) << 9) | ((tm.tm_mon + 1) << 5) | tm.tm_mday);
}

void ZipWriter::add(const std::string& name, const std::string& data, bool compress) {
    if (finished_) throw std::runtime_error(tr("El ZIP ya está cerrado."));
    if (name.empty() || name.size() > 0xFFFF) throw std::runtime_error(tr("Nombre de entrada ZIP no válido."));
    if (entries_.size() >= 0xFFFF) throw std::runtime_error(tr("Demasiadas entradas en el ZIP."));
    if (data.size() > std::numeric_limits<uInt>::max()) throw std::runtime_error(tr("Entrada ZIP demasiado grande."));

    Entry e;
    e.name = name;
    e.usize = checked32(data.size(), tr("una entrada"));
    e.crc = static_cast<uint32_t>(
        crc32(crc32(0L, Z_NULL, 0), reinterpret_cast<const Bytef*>(data.data()), static_cast<uInt>(data.size())));
    e.offset = checked32(out_.size(), tr("el archivo"));

    std::string packed;
    if (compress && !data.empty()) packed = raw_deflate(data);
    const bool deflated = compress && !data.empty() && packed.size() < data.size();
    const std::string& body = deflated ? packed : data;
    e.method = deflated ? kDeflated : kStored;
    e.csize = checked32(body.size(), tr("una entrada"));

    // Cabecera local.
    put32(out_, 0x04034b50);
    put16(out_, kVersion);
    put16(out_, kFlagUtf8);
    put16(out_, e.method);
    put16(out_, dos_time_);
    put16(out_, dos_date_);
    put32(out_, e.crc);
    put32(out_, e.csize);
    put32(out_, e.usize);
    put16(out_, static_cast<uint16_t>(name.size()));
    put16(out_, 0);  // sin campo extra
    out_ += name;
    out_ += body;
    checked32(out_.size(), tr("el archivo"));
    entries_.push_back(std::move(e));
}

std::string ZipWriter::finish() {
    if (finished_) throw std::runtime_error(tr("El ZIP ya está cerrado."));
    finished_ = true;
    const uint32_t cd_offset = checked32(out_.size(), tr("el archivo"));
    for (const auto& e : entries_) {
        put32(out_, 0x02014b50);
        put16(out_, kVersion);  // creado por: MS-DOS / FAT, versión 2.0
        put16(out_, kVersion);
        put16(out_, kFlagUtf8);
        put16(out_, e.method);
        put16(out_, dos_time_);
        put16(out_, dos_date_);
        put32(out_, e.crc);
        put32(out_, e.csize);
        put32(out_, e.usize);
        put16(out_, static_cast<uint16_t>(e.name.size()));
        put16(out_, 0);  // campo extra
        put16(out_, 0);  // comentario
        put16(out_, 0);  // disco
        put16(out_, 0);  // atributos internos
        put32(out_, 0);  // atributos externos
        put32(out_, e.offset);
        out_ += e.name;
    }
    const uint32_t cd_size = checked32(out_.size() - cd_offset, tr("el directorio central"));
    // Fin del directorio central.
    put32(out_, 0x06054b50);
    put16(out_, 0);
    put16(out_, 0);
    put16(out_, static_cast<uint16_t>(entries_.size()));
    put16(out_, static_cast<uint16_t>(entries_.size()));
    put32(out_, cd_size);
    put32(out_, cd_offset);
    put16(out_, 0);  // sin comentario
    checked32(out_.size(), tr("el archivo"));
    std::string result;
    result.swap(out_);
    return result;
}

}  // namespace totalteca
