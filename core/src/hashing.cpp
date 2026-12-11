// TotalTeca 2026 – huellas de archivos (CRC32, MD5 y SHA-1) e integridad de copias.
#include "totalteca/hashing.hpp"

#include <sqlite3.h>

#include <algorithm>
#include <chrono>
#include <cstring>
#include <ctime>
#include <filesystem>
#include <fstream>
#include <initializer_list>
#include <memory>
#include <stdexcept>
#include <unordered_map>
#include <unordered_set>

#include <zlib.h>

namespace fs = std::filesystem;

namespace totalteca {

namespace {

constexpr size_t kBlock = 1 << 20;  // 1 MB por lectura

inline uint32_t rotl(uint32_t x, int n) { return (x << n) | (x >> (32 - n)); }

inline uint32_t load_le32(const uint8_t* p) {
    return uint32_t(p[0]) | (uint32_t(p[1]) << 8) | (uint32_t(p[2]) << 16) | (uint32_t(p[3]) << 24);
}

inline uint32_t load_be32(const uint8_t* p) {
    return (uint32_t(p[0]) << 24) | (uint32_t(p[1]) << 16) | (uint32_t(p[2]) << 8) | uint32_t(p[3]);
}

std::string to_utf8(const fs::path& p) {
#if defined(__cpp_char8_t)
    auto u8 = p.u8string();
    return std::string(u8.begin(), u8.end());
#else
    return p.u8string();
#endif
}

fs::path from_utf8(const std::string& s) {
#if defined(__cpp_char8_t)
    return fs::path(std::u8string(s.begin(), s.end()));
#else
    return fs::u8path(s);
#endif
}

int64_t to_unix(fs::file_time_type t) {
    using namespace std::chrono;
    // El reloj de archivos y el del sistema se diferencian en un número fijo de segundos (en Windows, de 1601 a
    // 1970). Se mide una vez y se redondea: así la misma fecha da siempre el mismo número. Antes se restaban
    // las dos horas actuales en cada archivo y salía a veces un segundo de diferencia («Modificados» falsos).
    static const int64_t desfase = [] {
        const int64_t ms = duration_cast<milliseconds>(fs::file_time_type::clock::now().time_since_epoch()).count() -
                           duration_cast<milliseconds>(system_clock::now().time_since_epoch()).count();
        return (ms >= 0 ? ms + 500 : ms - 500) / 1000;
    }();
    return floor<seconds>(t.time_since_epoch()).count() - desfase;
}

std::string now_iso() {
    std::time_t t = std::time(nullptr);
    std::tm tm{};
#ifdef _WIN32
    gmtime_s(&tm, &t);
#else
    gmtime_r(&t, &tm);
#endif
    char buf[32];
    std::strftime(buf, sizeof buf, "%Y-%m-%dT%H:%M:%S", &tm);
    return buf;
}

// Sentencia preparada mínima (la de catalog.cpp es interna a ese archivo).
class Stmt {
public:
    Stmt(sqlite3* db, const char* sql) : db_(db) {
        if (sqlite3_prepare_v2(db, sql, -1, &s_, nullptr) != SQLITE_OK)
            throw std::runtime_error(std::string("SQLite: ") + sqlite3_errmsg(db));
    }
    ~Stmt() { sqlite3_finalize(s_); }
    Stmt(const Stmt&) = delete;
    Stmt& operator=(const Stmt&) = delete;
    void i64(int i, int64_t v) { sqlite3_bind_int64(s_, i, v); }
    void text(int i, const std::string& v) {
        sqlite3_bind_text(s_, i, v.data(), static_cast<int>(v.size()), SQLITE_TRANSIENT);
    }
    bool step() {
        int rc = sqlite3_step(s_);
        if (rc == SQLITE_ROW) return true;
        if (rc == SQLITE_DONE) return false;
        throw std::runtime_error(std::string("SQLite: ") + sqlite3_errmsg(db_));
    }
    void reset() {
        sqlite3_reset(s_);
        sqlite3_clear_bindings(s_);
    }
    int64_t col_i64(int i) { return sqlite3_column_int64(s_, i); }
    std::string col_text(int i) {
        auto p = reinterpret_cast<const char*>(sqlite3_column_text(s_, i));
        return p ? std::string(p, static_cast<size_t>(sqlite3_column_bytes(s_, i))) : std::string();
    }

private:
    sqlite3* db_;
    sqlite3_stmt* s_ = nullptr;
};

void exec(sqlite3* db, const char* sql) {
    char* err = nullptr;
    if (sqlite3_exec(db, sql, nullptr, nullptr, &err) != SQLITE_OK) {
        std::string msg = err ? err : "error desconocido";
        sqlite3_free(err);
        throw std::runtime_error("SQLite: " + msg);
    }
}

// Tamaño y fecha del archivo real; false si no existe o no es un archivo.
bool file_info(const fs::path& p, int64_t& size, int64_t& mtime) {
    std::error_code ec;
    if (!fs::is_regular_file(p, ec) || ec) return false;
    auto sz = fs::file_size(p, ec);
    if (ec) return false;
    size = static_cast<int64_t>(sz);
    auto t = fs::last_write_time(p, ec);
    mtime = ec ? 0 : to_unix(t);
    return true;
}

}  // namespace

// ---------------------------------------------------------------------------
// MD5 (RFC 1321)
// ---------------------------------------------------------------------------

Md5::Md5() : h_{0x67452301u, 0xefcdab89u, 0x98badcfeu, 0x10325476u}, buf_{} {}

void Md5::block(const uint8_t* p) {
    static const uint32_t K[64] = {
        0xd76aa478, 0xe8c7b756, 0x242070db, 0xc1bdceee, 0xf57c0faf, 0x4787c62a, 0xa8304613, 0xfd469501,
        0x698098d8, 0x8b44f7af, 0xffff5bb1, 0x895cd7be, 0x6b901122, 0xfd987193, 0xa679438e, 0x49b40821,
        0xf61e2562, 0xc040b340, 0x265e5a51, 0xe9b6c7aa, 0xd62f105d, 0x02441453, 0xd8a1e681, 0xe7d3fbc8,
        0x21e1cde6, 0xc33707d6, 0xf4d50d87, 0x455a14ed, 0xa9e3e905, 0xfcefa3f8, 0x676f02d9, 0x8d2a4c8a,
        0xfffa3942, 0x8771f681, 0x6d9d6122, 0xfde5380c, 0xa4beea44, 0x4bdecfa9, 0xf6bb4b60, 0xbebfbc70,
        0x289b7ec6, 0xeaa127fa, 0xd4ef3085, 0x04881d05, 0xd9d4d039, 0xe6db99e5, 0x1fa27cf8, 0xc4ac5665,
        0xf4292244, 0x432aff97, 0xab9423a7, 0xfc93a039, 0x655b59c3, 0x8f0ccc92, 0xffeff47d, 0x85845dd1,
        0x6fa87e4f, 0xfe2ce6e0, 0xa3014314, 0x4e0811a1, 0xf7537e82, 0xbd3af235, 0x2ad7d2bb, 0xeb86d391};
    static const int R[64] = {7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
                              5, 9,  14, 20, 5, 9,  14, 20, 5, 9,  14, 20, 5, 9,  14, 20,
                              4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
                              6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21};
    uint32_t M[16];
    for (int i = 0; i < 16; ++i) M[i] = load_le32(p + 4 * i);
    uint32_t a = h_[0], b = h_[1], c = h_[2], d = h_[3];
    for (int i = 0; i < 64; ++i) {
        uint32_t f;
        int g;
        if (i < 16) {
            f = (b & c) | (~b & d);
            g = i;
        } else if (i < 32) {
            f = (d & b) | (~d & c);
            g = (5 * i + 1) & 15;
        } else if (i < 48) {
            f = b ^ c ^ d;
            g = (3 * i + 5) & 15;
        } else {
            f = c ^ (b | ~d);
            g = (7 * i) & 15;
        }
        uint32_t tmp = d;
        d = c;
        c = b;
        b = b + rotl(a + f + K[i] + M[g], R[i]);
        a = tmp;
    }
    h_[0] += a;
    h_[1] += b;
    h_[2] += c;
    h_[3] += d;
}

void Md5::update(const void* data, size_t len) {
    auto p = static_cast<const uint8_t*>(data);
    total_ += len;
    if (used_) {
        size_t n = std::min(len, 64 - used_);
        std::memcpy(buf_ + used_, p, n);
        used_ += n;
        p += n;
        len -= n;
        if (used_ < 64) return;
        block(buf_);
        used_ = 0;
    }
    for (; len >= 64; p += 64, len -= 64) block(p);
    if (len) {
        std::memcpy(buf_, p, len);
        used_ = len;
    }
}

std::array<uint8_t, 16> Md5::finish() {
    uint64_t bits = total_ * 8;
    static const uint8_t pad[64] = {0x80};
    size_t padlen = (used_ < 56) ? 56 - used_ : 120 - used_;
    update(pad, padlen);
    uint8_t len8[8];
    for (int i = 0; i < 8; ++i) len8[i] = static_cast<uint8_t>(bits >> (8 * i));
    update(len8, 8);
    std::array<uint8_t, 16> out{};
    for (int i = 0; i < 4; ++i)
        for (int j = 0; j < 4; ++j) out[4 * i + j] = static_cast<uint8_t>(h_[i] >> (8 * j));
    return out;
}

// ---------------------------------------------------------------------------
// SHA-1 (FIPS 180-4)
// ---------------------------------------------------------------------------

Sha1::Sha1() : h_{0x67452301u, 0xEFCDAB89u, 0x98BADCFEu, 0x10325476u, 0xC3D2E1F0u}, buf_{} {}

void Sha1::block(const uint8_t* p) {
    uint32_t w[80];
    for (int i = 0; i < 16; ++i) w[i] = load_be32(p + 4 * i);
    for (int i = 16; i < 80; ++i) w[i] = rotl(w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16], 1);
    uint32_t a = h_[0], b = h_[1], c = h_[2], d = h_[3], e = h_[4];
    for (int i = 0; i < 80; ++i) {
        uint32_t f, k;
        if (i < 20) {
            f = (b & c) | (~b & d);
            k = 0x5A827999u;
        } else if (i < 40) {
            f = b ^ c ^ d;
            k = 0x6ED9EBA1u;
        } else if (i < 60) {
            f = (b & c) | (b & d) | (c & d);
            k = 0x8F1BBCDCu;
        } else {
            f = b ^ c ^ d;
            k = 0xCA62C1D6u;
        }
        uint32_t t = rotl(a, 5) + f + e + k + w[i];
        e = d;
        d = c;
        c = rotl(b, 30);
        b = a;
        a = t;
    }
    h_[0] += a;
    h_[1] += b;
    h_[2] += c;
    h_[3] += d;
    h_[4] += e;
}

void Sha1::update(const void* data, size_t len) {
    auto p = static_cast<const uint8_t*>(data);
    total_ += len;
    if (used_) {
        size_t n = std::min(len, 64 - used_);
        std::memcpy(buf_ + used_, p, n);
        used_ += n;
        p += n;
        len -= n;
        if (used_ < 64) return;
        block(buf_);
        used_ = 0;
    }
    for (; len >= 64; p += 64, len -= 64) block(p);
    if (len) {
        std::memcpy(buf_, p, len);
        used_ = len;
    }
}

std::array<uint8_t, 20> Sha1::finish() {
    uint64_t bits = total_ * 8;
    static const uint8_t pad[64] = {0x80};
    size_t padlen = (used_ < 56) ? 56 - used_ : 120 - used_;
    update(pad, padlen);
    uint8_t len8[8];
    for (int i = 0; i < 8; ++i) len8[i] = static_cast<uint8_t>(bits >> (56 - 8 * i));
    update(len8, 8);
    std::array<uint8_t, 20> out{};
    for (int i = 0; i < 5; ++i)
        for (int j = 0; j < 4; ++j) out[4 * i + j] = static_cast<uint8_t>(h_[i] >> (24 - 8 * j));
    return out;
}

// ---------------------------------------------------------------------------
// Utilidades
// ---------------------------------------------------------------------------

std::string to_hex(const uint8_t* data, size_t len) {
    static const char* digits = "0123456789abcdef";
    std::string out;
    out.reserve(len * 2);
    for (size_t i = 0; i < len; ++i) {
        out += digits[data[i] >> 4];
        out += digits[data[i] & 15];
    }
    return out;
}

std::string crc32_hex(uint32_t crc) {
    uint8_t b[4] = {static_cast<uint8_t>(crc >> 24), static_cast<uint8_t>(crc >> 16),
                    static_cast<uint8_t>(crc >> 8), static_cast<uint8_t>(crc)};
    return to_hex(b, 4);
}

std::string normalize_hash(const std::string& h, size_t digits) {
    std::string out;
    out.reserve(h.size());
    for (char c : h) {
        if (c == ' ' || c == '\t' || c == '\r' || c == '\n') continue;
        if (c >= 'A' && c <= 'F') c = static_cast<char>(c - 'A' + 'a');
        out += c;
    }
    if (out.size() > 2 && out[0] == '0' && out[1] == 'x') out.erase(0, 2);
    if (!out.empty() && out.size() < digits) out.insert(0, digits - out.size(), '0');
    return out;
}

void MultiHasher::update(const void* data, size_t len) {
    auto p = static_cast<const Bytef*>(data);
    size_t left = len;
    while (left) {  // zlib recibe uInt: trocear por si len supera 4 GB
        uInt n = static_cast<uInt>(std::min<size_t>(left, 1u << 30));
        crc_ = ::crc32(crc_, p, n);
        p += n;
        left -= n;
    }
    md5_.update(data, len);
    sha1_.update(data, len);
    size_ += static_cast<int64_t>(len);
}

FileHashes MultiHasher::finish() {
    FileHashes h;
    h.crc32 = crc32_hex(static_cast<uint32_t>(crc_));
    auto m = md5_.finish();
    h.md5 = to_hex(m.data(), m.size());
    auto s = sha1_.finish();
    h.sha1 = to_hex(s.data(), s.size());
    h.size = size_;
    return h;
}

FileHashes hash_bytes(const void* data, size_t len) {
    MultiHasher mh;
    mh.update(data, len);
    return mh.finish();
}

std::optional<FileHashes> hash_file(const std::string& path, const HashProgress& progress) {
    fs::path p = from_utf8(path);
    std::ifstream in(p, std::ios::binary);
    if (!in) throw std::runtime_error("No se puede abrir el archivo: " + path);
    std::error_code ec;
    auto total_sz = fs::file_size(p, ec);
    int64_t total = ec ? -1 : static_cast<int64_t>(total_sz);
    std::unique_ptr<char[]> buf(new char[kBlock]);
    MultiHasher mh;
    int64_t done = 0;
    if (progress && !progress(0, total)) return std::nullopt;
    for (;;) {
        in.read(buf.get(), static_cast<std::streamsize>(kBlock));
        std::streamsize n = in.gcount();
        if (n > 0) {
            mh.update(buf.get(), static_cast<size_t>(n));
            done += n;
            if (progress && !progress(done, total)) return std::nullopt;
        }
        if (!in) {
            if (in.eof()) break;
            throw std::runtime_error("Error al leer el archivo: " + path);
        }
    }
    return mh.finish();
}

// ---------------------------------------------------------------------------
// Integridad de copias
// ---------------------------------------------------------------------------

void ensure_hash_schema(Catalog& cat) {
    exec(cat.handle(),
         "CREATE TABLE IF NOT EXISTS file_hashes("
         " entry_id INTEGER PRIMARY KEY REFERENCES entries(id) ON DELETE CASCADE,"
         " crc32 TEXT, md5 TEXT, sha1 TEXT, size INTEGER, mtime INTEGER, computed_at TEXT);");
}

std::optional<StoredHashes> stored_hashes(Catalog& cat, int64_t entry_id) {
    ensure_hash_schema(cat);
    Stmt s(cat.handle(), "SELECT crc32,md5,sha1,size,mtime,computed_at FROM file_hashes WHERE entry_id=?");
    s.i64(1, entry_id);
    if (!s.step()) return std::nullopt;
    StoredHashes h;
    h.entry_id = entry_id;
    h.hashes.crc32 = s.col_text(0);
    h.hashes.md5 = s.col_text(1);
    h.hashes.sha1 = s.col_text(2);
    h.hashes.size = s.col_i64(3);
    h.mtime = s.col_i64(4);
    h.computed_at = s.col_text(5);
    return h;
}

std::vector<std::pair<int64_t, std::string>> unit_file_paths(Catalog& cat, int64_t unit_id) {
    auto entries = cat.unit_entries(unit_id);
    std::unordered_map<int64_t, const Entry*> by_id;
    for (auto& e : entries) by_id[e.id] = &e;
    std::unordered_map<int64_t, std::string> dir_path;  // memoria de rutas de carpetas
    // Ruta de una carpeta, subiendo por los padres (iterativo: sin límite de profundidad).
    auto path_of_dir = [&](int64_t id) -> std::string {
        std::vector<int64_t> chain;
        int64_t cur = id;
        std::string base;
        for (size_t guard = 0; guard <= entries.size(); ++guard) {
            auto m = dir_path.find(cur);
            if (m != dir_path.end()) {
                base = m->second;
                break;
            }
            chain.push_back(cur);
            auto it = by_id.find(cur);
            if (it == by_id.end() || !it->second->parent_id) break;
            cur = *it->second->parent_id;
        }
        for (auto i = chain.rbegin(); i != chain.rend(); ++i) {
            auto it = by_id.find(*i);
            if (it != by_id.end()) base = base.empty() ? it->second->name : base + "/" + it->second->name;
            dir_path[*i] = base;
        }
        return base;
    };
    std::vector<std::pair<int64_t, std::string>> out;
    for (auto& e : entries) {
        if (e.is_dir) continue;
        std::string rel = e.parent_id ? path_of_dir(*e.parent_id) : std::string();
        out.emplace_back(e.id, rel.empty() ? e.name : rel + "/" + e.name);
    }
    return out;
}

namespace {

struct FileJob {
    int64_t entry_id = 0;
    std::string rel;
    fs::path real;
    int64_t size = 0;
    int64_t mtime = 0;
};

// Hashea un archivo dentro de una pasada global, con progreso acumulado.
// Devuelve nullopt si se cancela; lanza si no se puede leer.
std::optional<FileHashes> hash_job(const FileJob& job, const HashRunOptions& opt, int64_t files_done,
                                   int64_t files_total, int64_t bytes_before, int64_t bytes_total) {
    HashProgress prog;
    if (opt.progress)
        prog = [&](int64_t done, int64_t) {
            return opt.progress(files_done, files_total, bytes_before + done, bytes_total, job.rel);
        };
    return hash_file(to_utf8(job.real), prog);
}

}  // namespace

HashRunResult compute_unit_hashes(Catalog& cat, int64_t unit_id, const std::string& root,
                                  const HashRunOptions& opt) {
    ensure_hash_schema(cat);
    HashRunResult r;
    fs::path base = from_utf8(root);
    std::vector<FileJob> jobs;
    int64_t bytes_total = 0;
    for (auto& [id, rel] : unit_file_paths(cat, unit_id)) {
        FileJob j;
        j.entry_id = id;
        j.rel = rel;
        j.real = base / from_utf8(rel);
        if (!file_info(j.real, j.size, j.mtime)) {
            r.missing.push_back(rel);
            continue;
        }
        if (opt.only_missing) {
            auto old = stored_hashes(cat, id);
            if (old && old->hashes.size == j.size && old->mtime == j.mtime) {
                ++r.skipped;
                continue;
            }
        }
        bytes_total += j.size;
        jobs.push_back(std::move(j));
    }

    sqlite3* db = cat.handle();
    exec(db, "SAVEPOINT tt_hashes");
    try {
        Stmt ins(db,
                 "INSERT OR REPLACE INTO file_hashes(entry_id,crc32,md5,sha1,size,mtime,computed_at)"
                 " VALUES(?,?,?,?,?,?,?)");
        const std::string when = now_iso();
        int64_t files_total = static_cast<int64_t>(jobs.size());
        int64_t bytes_done = 0;
        for (size_t i = 0; i < jobs.size(); ++i) {
            const auto& j = jobs[i];
            std::optional<FileHashes> h;
            try {
                h = hash_job(j, opt, static_cast<int64_t>(i), files_total, bytes_done, bytes_total);
            } catch (const std::exception& e) {
                r.errors.push_back(j.rel + ": " + e.what());
                bytes_done += j.size;
                continue;
            }
            if (!h) {
                r.cancelled = true;
                break;
            }
            bytes_done += j.size;
            ins.reset();
            ins.i64(1, j.entry_id);
            ins.text(2, h->crc32);
            ins.text(3, h->md5);
            ins.text(4, h->sha1);
            ins.i64(5, h->size);
            ins.i64(6, j.mtime);
            ins.text(7, when);
            ins.step();
            ++r.hashed;
        }
        if (opt.progress && !r.cancelled) opt.progress(files_total, files_total, bytes_total, bytes_total, "");
        exec(db, "RELEASE tt_hashes");
    } catch (...) {
        exec(db, "ROLLBACK TO tt_hashes; RELEASE tt_hashes");
        throw;
    }
    return r;
}

VerifyReport verify_unit(Catalog& cat, int64_t unit_id, const std::string& root, const HashRunOptions& opt) {
    ensure_hash_schema(cat);
    VerifyReport r;
    fs::path base = from_utf8(root);

    // Huellas guardadas de toda la entrada, de una vez.
    std::unordered_map<int64_t, StoredHashes> stored;
    {
        Stmt s(cat.handle(),
               "SELECT h.entry_id,h.crc32,h.md5,h.sha1,h.size,h.mtime,h.computed_at FROM file_hashes h"
               " JOIN entries e ON e.id=h.entry_id WHERE e.unit_id=?");
        s.i64(1, unit_id);
        while (s.step()) {
            StoredHashes h;
            h.entry_id = s.col_i64(0);
            h.hashes.crc32 = s.col_text(1);
            h.hashes.md5 = s.col_text(2);
            h.hashes.sha1 = s.col_text(3);
            h.hashes.size = s.col_i64(4);
            h.mtime = s.col_i64(5);
            h.computed_at = s.col_text(6);
            stored.emplace(h.entry_id, std::move(h));
        }
    }

    auto files = unit_file_paths(cat, unit_id);
    std::unordered_set<std::string> known;
    std::vector<FileJob> jobs;
    int64_t bytes_total = 0;
    for (auto& [id, rel] : files) {
        known.insert(rel);
        FileJob j;
        j.entry_id = id;
        j.rel = rel;
        j.real = base / from_utf8(rel);
        if (!file_info(j.real, j.size, j.mtime)) {
            r.missing.push_back(rel);
            continue;
        }
        auto it = stored.find(id);
        if (it == stored.end()) {
            r.not_hashed.push_back(rel);
            continue;
        }
        if (it->second.hashes.size != j.size) {  // tamaño distinto: no hace falta leerlo
            r.modified.push_back(rel);
            continue;
        }
        if (opt.quick && it->second.mtime == j.mtime) {
            r.ok.push_back(rel);
            continue;
        }
        bytes_total += j.size;
        jobs.push_back(std::move(j));
    }

    int64_t files_total = static_cast<int64_t>(jobs.size());
    int64_t bytes_done = 0;
    for (size_t i = 0; i < jobs.size(); ++i) {
        const auto& j = jobs[i];
        std::optional<FileHashes> h;
        try {
            h = hash_job(j, opt, static_cast<int64_t>(i), files_total, bytes_done, bytes_total);
        } catch (const std::exception& e) {
            r.errors.push_back(j.rel + ": " + e.what());
            bytes_done += j.size;
            continue;
        }
        if (!h) {
            r.cancelled = true;
            break;
        }
        bytes_done += j.size;
        const auto& old = stored.at(j.entry_id).hashes;
        // La más fuerte que haya guardada decide.
        bool same;
        if (!old.sha1.empty()) same = old.sha1 == h->sha1;
        else if (!old.md5.empty()) same = old.md5 == h->md5;
        else same = old.crc32 == h->crc32;
        (same ? r.ok : r.modified).push_back(j.rel);
    }

    // Archivos nuevos: los que hay en el disco y no en el catálogo.
    if (!r.cancelled) {
        std::error_code ec;
        auto it = fs::recursive_directory_iterator(base, fs::directory_options::skip_permission_denied, ec);
        if (ec) {
            r.errors.push_back(root + ": " + ec.message());
        } else {
            for (auto end = fs::recursive_directory_iterator(); it != end; it.increment(ec)) {
                if (ec) {
                    ec.clear();
                    continue;
                }
                std::error_code e2;
                if (it->is_symlink(e2)) {
                    if (it->is_directory(e2)) it.disable_recursion_pending();
                    continue;  // no seguir enlaces, igual que al leer la unidad
                }
                if (!it->is_regular_file(e2)) continue;
                std::string rel = to_utf8(fs::relative(it->path(), base, e2));
                if (e2) continue;
                std::replace(rel.begin(), rel.end(), '\\', '/');
                if (!known.count(rel)) r.added.push_back(rel);
            }
        }
    }
    if (opt.progress && !r.cancelled) opt.progress(files_total, files_total, bytes_total, bytes_total, "");

    for (auto* v : {&r.ok, &r.modified, &r.missing, &r.added, &r.not_hashed}) std::sort(v->begin(), v->end());
    return r;
}

}  // namespace totalteca
