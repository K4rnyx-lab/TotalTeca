// TotalTeca 2026 – importación de catálogos de CD Bank Cataloguer (.cba).
#include "totalteca/ruta.hpp"
#include "totalteca/cdbank.hpp"

#include <zlib.h>

#include <algorithm>
#include <cstdio>
#include <cstring>
#include <ctime>
#include <fstream>
#include <map>
#include <stdexcept>
#include <variant>
#include <vector>

#include "totalteca/text.hpp"

namespace totalteca {

namespace {

using Bytes = std::vector<unsigned char>;

Bytes read_file(const std::string& path) {
    std::ifstream f(ruta_utf8(path), std::ios::binary);
    if (!f) throw std::runtime_error("No se puede abrir " + path);
    return Bytes(std::istreambuf_iterator<char>(f), {});
}

Bytes inflate_all(const Bytes& in) {
    z_stream zs{};
    if (inflateInit(&zs) != Z_OK) throw std::runtime_error("zlib");
    zs.next_in = const_cast<Bytef*>(in.data());
    zs.avail_in = static_cast<uInt>(in.size());
    Bytes out;
    out.reserve(in.size() * 5);
    unsigned char buf[1 << 16];
    int rc;
    do {
        zs.next_out = buf;
        zs.avail_out = sizeof buf;
        rc = inflate(&zs, Z_NO_FLUSH);
        if (rc != Z_OK && rc != Z_STREAM_END) {
            inflateEnd(&zs);
            throw std::runtime_error("El archivo de CD Bank está dañado (descompresión).");
        }
        out.insert(out.end(), buf, buf + (sizeof buf - zs.avail_out));
    } while (rc != Z_STREAM_END);
    inflateEnd(&zs);
    return out;
}

template <class T>
T rd(const unsigned char* p) {
    T v;
    std::memcpy(&v, p, sizeof v);
    return v;
}

struct Part {
    const unsigned char* data;
    size_t size;
};

std::map<std::string, Part> split_archive(const Bytes& raw) {
    static const char kMagic[] = "CBA This file is a cdbank archive.";
    size_t p = 0;
    size_t hlen = raw.at(0);
    if (hlen != sizeof kMagic - 1 || std::memcmp(raw.data() + 1, kMagic, hlen) != 0)
        throw std::runtime_error("No es un catálogo de CD Bank (.cba).");
    p = 1 + hlen + 1;
    uint32_t n = rd<uint32_t>(&raw.at(p));
    p += 4;
    std::vector<std::pair<std::string, uint32_t>> dir;
    for (uint32_t i = 0; i < n; ++i) {
        size_t len = raw.at(p);
        std::string name(reinterpret_cast<const char*>(&raw.at(p + 1)), len);
        p += 24;
        dir.emplace_back(name, rd<uint32_t>(&raw.at(p)));
        p += 4;
    }
    std::map<std::string, Part> parts;
    for (auto& [name, size] : dir) {
        if (p + size > raw.size()) throw std::runtime_error("El archivo de CD Bank está incompleto.");
        parts[name] = {raw.data() + p, size};
        p += size;
    }
    return parts;
}

// --- Tablas autodescritas ---------------------------------------------------

enum FieldType : uint16_t {
    kString = 1, kInt16 = 2, kInt32 = 3, kBool = 5, kFloat = 6,
    kDate = 9, kDateTime = 11, kMemo = 14, kInt64 = 21,
};

struct Field {
    std::string name;
    uint16_t type;
    uint32_t size;
};

using Value = std::variant<std::monostate, int64_t, double, std::string>;
using Row = std::map<std::string, Value>;

// Fecha/hora de Delphi (BDE): milisegundos desde 01/01/0001 (día 1) -> segundos Unix.
int64_t delphi_ms_to_unix(double ms) {
    return static_cast<int64_t>(ms / 1000.0) - 86400LL * (1 + 719162);
}
// Fecha como ordinal de días (01/01/0001 = 1) -> segundos Unix.
int64_t ordinal_to_unix(int32_t n) { return (static_cast<int64_t>(n) - 719163) * 86400; }

class Table {
public:
    explicit Table(Part part) : p_(part.data), end_(part.data + part.size) {
        if (part.size < 15 || std::memcmp(p_, "Ver", 3) != 0)
            throw std::runtime_error("Tabla de CD Bank con formato desconocido.");
        p_ += 3 + 8;
        uint32_t nf = take<uint32_t>();
        for (uint32_t i = 0; i < nf; ++i) {
            Field f;
            f.size = take<uint32_t>();
            f.type = take<uint16_t>();
            uint16_t nl = take<uint16_t>();
            need(nl);
            f.name.assign(reinterpret_cast<const char*>(p_), nl ? nl - 1 : 0);
            p_ += nl;
            fields_.push_back(std::move(f));
        }
    }

    bool next(Row& row) {
        if (p_ >= end_) return false;
        row.clear();
        for (const auto& f : fields_) {
            if (f.type == kString || f.type == kMemo) {
                uint32_t len = take<uint32_t>();
                need(len);
                std::string s(reinterpret_cast<const char*>(p_), len);
                p_ += len;
                if (f.type == kString && !s.empty() && s.back() == '\0') s.pop_back();
                row[f.name] = cp1252_to_utf8(s);
                continue;
            }
            need(1);
            bool present = *p_++ != 0;
            need(f.size);
            if (!present) {
                p_ += f.size;  // los campos vacíos ocupan igualmente su tamaño
                row[f.name] = std::monostate{};
                continue;
            }
            switch (f.type) {
                case kInt16: row[f.name] = static_cast<int64_t>(rd<int16_t>(p_)); break;
                case kInt32: row[f.name] = static_cast<int64_t>(rd<int32_t>(p_)); break;
                case kInt64: row[f.name] = rd<int64_t>(p_); break;
                case kBool: row[f.name] = static_cast<int64_t>(*p_ != 0); break;
                case kFloat: row[f.name] = rd<double>(p_); break;
                case kDate: row[f.name] = ordinal_to_unix(rd<int32_t>(p_)); break;
                case kDateTime: row[f.name] = delphi_ms_to_unix(rd<double>(p_)); break;
                default: row[f.name] = std::monostate{}; break;
            }
            p_ += f.size;
        }
        return true;
    }

private:
    template <class T>
    T take() {
        need(sizeof(T));
        T v = rd<T>(p_);
        p_ += sizeof(T);
        return v;
    }
    void need(size_t n) {
        if (static_cast<size_t>(end_ - p_) < n) throw std::runtime_error("Tabla de CD Bank truncada.");
    }
    const unsigned char* p_;
    const unsigned char* end_;
    std::vector<Field> fields_;
};

int64_t as_int(const Row& r, const char* k, int64_t def = 0) {
    auto it = r.find(k);
    if (it == r.end()) return def;
    if (auto v = std::get_if<int64_t>(&it->second)) return *v;
    return def;
}
std::string as_str(const Row& r, const char* k) {
    auto it = r.find(k);
    if (it == r.end()) return {};
    if (auto v = std::get_if<std::string>(&it->second)) return *v;
    return {};
}
std::optional<double> as_double(const Row& r, const char* k) {
    auto it = r.find(k);
    if (it == r.end()) return std::nullopt;
    if (auto v = std::get_if<double>(&it->second)) return *v;
    return std::nullopt;
}

std::string iso(int64_t unix_secs) {
    if (!unix_secs) return {};
    std::time_t t = static_cast<std::time_t>(unix_secs);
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

std::string serial_hex(int64_t sn) {
    char buf[16];
    std::snprintf(buf, sizeof buf, "%08X", static_cast<uint32_t>(sn));
    return buf;
}

}  // namespace

ImportReport import_cdbank(const std::string& cba_path, Catalog& cat, const ProgressFn& progress) {
    Bytes file = read_file(cba_path);
    Bytes raw = (file.size() > 2 && file[0] == 0x78) ? inflate_all(file) : file;
    auto parts = split_archive(raw);
    ImportReport rep;

    auto get = [&](const std::string& n) -> Part {
        auto it = parts.find(n);
        if (it == parts.end()) throw std::runtime_error("Falta " + n + " en el catálogo de CD Bank.");
        return it->second;
    };

    cat.begin();
    try {
        // Grupos (CD Bank: group.dat; Parent = grupo padre).
        std::map<int64_t, int64_t> group_map;
        std::vector<std::pair<int64_t, int64_t>> pending_parents;
        {
            Table t(get("group.dat"));
            Row r;
            while (t.next(r)) {
                Group g;
                g.name = as_str(r, "Name");
                g.description = as_str(r, "Descript");
                g.created = iso(as_int(r, "Create_Date"));
                g.modified = iso(as_int(r, "Last_Modify"));
                int64_t old_id = as_int(r, "Id");
                group_map[old_id] = cat.add_group(g);
                if (int64_t parent = as_int(r, "Parent", 0)) pending_parents.emplace_back(old_id, parent);
                ++rep.groups;
            }
        }
        for (auto& [child, parent] : pending_parents) {
            if (!group_map.count(parent)) continue;
            cat.set_group_parent(group_map[child], group_map[parent]);
        }

        // Discos (cd.dat) y su espejo (folders_<id>.dat + files_<id>.dat).
        std::vector<Row> discs;
        {
            Table t(get("cd.dat"));
            Row r;
            while (t.next(r)) discs.push_back(r);
        }
        int index = 0;
        for (const auto& d : discs) {
            int64_t old_id = as_int(d, "Id");
            Unit u;
            u.name = as_str(d, "Name");
            u.label = as_str(d, "Volume_Label");
            u.serial = serial_hex(as_int(d, "CD_SN"));
            u.filesystem = as_str(d, "File_System");
            u.media_type = static_cast<int>(as_int(d, "CDType"));
            u.used = as_int(d, "Used_Size");
            u.free_space = as_int(d, "Free_Space");
            u.capacity = as_int(d, "PreSize", u.used + u.free_space);
            u.cataloged_at = iso(as_int(d, "Loading_Date"));
            u.modified_at = iso(as_int(d, "Last_Modify"));
            u.description = as_str(d, "Descript");
            u.barcode = as_str(d, "Barcode");
            u.code = as_str(d, "Code");
            u.price = as_double(d, "Price");
            if (progress) progress(u.name, ++index, static_cast<int>(discs.size()));
            int64_t unit_id = cat.add_unit(u);
            if (int64_t g = as_int(d, "Heading_ID", 0); group_map.count(g)) cat.add_unit_to_group(unit_id, group_map[g]);
            ++rep.units;

            // Los ID de carpetas y archivos de CD Bank son locales a cada disco:
            // se desplazan a un rango propio para que sean únicos en el catálogo.
            std::vector<Row> folders, files;
            int64_t max_folder = 0, max_file = 0;
            {
                Table t(get("folders_" + std::to_string(old_id) + ".dat"));
                Row r;
                while (t.next(r)) {
                    max_folder = std::max(max_folder, as_int(r, "ID"));
                    folders.push_back(r);
                }
            }
            {
                Table t(get("files_" + std::to_string(old_id) + ".dat"));
                Row r;
                while (t.next(r)) {
                    max_file = std::max(max_file, as_int(r, "ID"));
                    files.push_back(std::move(r));
                }
            }
            int64_t folder_base = cat.next_entry_id();
            int64_t file_base = folder_base + max_folder + 1;
            auto folder_id = [&](int64_t local) -> std::optional<int64_t> {
                if (local <= 0) return std::nullopt;  // 0 = raíz de la unidad
                return folder_base + local;
            };

            for (const auto& r : folders) {
                Entry e;
                e.id = folder_base + as_int(r, "ID");
                e.unit_id = unit_id;
                e.parent_id = folder_id(as_int(r, "Parent_ID"));
                e.is_dir = true;
                e.name = as_str(r, "Folder_Name");
                e.size = as_int(r, "Size");
                e.mtime = as_int(r, "Folder_Date");
                e.attr = static_cast<int32_t>(as_int(r, "Attr"));
                cat.add_entry(e);
            }
            int64_t sum = 0;
            for (const auto& r : files) {
                Entry e;
                e.id = file_base + as_int(r, "ID");
                e.unit_id = unit_id;
                e.parent_id = folder_id(as_int(r, "Folder_ID"));
                e.is_dir = false;
                e.name = as_str(r, "Name");
                e.ext = extension_of(e.name);
                e.size = as_int(r, "Size");
                e.mtime = as_int(r, "File_Date");
                e.attr = static_cast<int32_t>(as_int(r, "Attr"));
                cat.add_entry(e);
                sum += e.size;
            }
            rep.folders += static_cast<int64_t>(folders.size());
            rep.files += static_cast<int64_t>(files.size());
            rep.bytes += sum;
            if (static_cast<int64_t>(folders.size()) != as_int(d, "FoldersCount", -1) || sum != u.used)
                ++rep.units_with_mismatch;
        }
        cat.rebuild_search_index();
        cat.commit();
    } catch (...) {
        cat.rollback();
        throw;
    }
    return rep;
}

}  // namespace totalteca
