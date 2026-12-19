// TotalTeca 2026 – importación de catálogos de CD Bank Cataloguer (.cba).
#include "totalteca/ruta.hpp"
#include "totalteca/idioma.hpp"
#include "totalteca/cdbank.hpp"

#include <sqlite3.h>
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

#include "totalteca/collection.hpp"
#include "totalteca/text.hpp"

namespace totalteca {

namespace {

using Bytes = std::vector<unsigned char>;

Bytes read_file(const std::string& path) {
    std::ifstream f(ruta_utf8(path), std::ios::binary);
    if (!f) throw std::runtime_error(tr("No se puede abrir ") + path);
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
            throw std::runtime_error(tr("El archivo de CD Bank está dañado (descompresión)."));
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
        throw std::runtime_error(tr("No es un catálogo de CD Bank (.cba)."));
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
        if (p + size > raw.size()) throw std::runtime_error(tr("El archivo de CD Bank está incompleto."));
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
            throw std::runtime_error(tr("Tabla de CD Bank con formato desconocido."));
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
        if (static_cast<size_t>(end_ - p_) < n) throw std::runtime_error(tr("Tabla de CD Bank truncada."));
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
    // Cuenta propia (días civiles) en vez de gmtime: en Windows, gmtime_s con fechas anteriores a 1970 falla y
    // strftime con la fecha que deja cierra el programa.
    int64_t days = unix_secs / 86400, rem = unix_secs % 86400;
    if (rem < 0) rem += 86400, --days;
    days += 719468;
    const int64_t era = (days >= 0 ? days : days - 146096) / 146097;
    const int64_t doe = days - era * 146097;
    const int64_t yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
    const int64_t doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    const int64_t mp = (5 * doy + 2) / 153;
    const int64_t d = doy - (153 * mp + 2) / 5 + 1;
    const int64_t m = mp < 10 ? mp + 3 : mp - 9;
    const int64_t y = yoe + era * 400 + (m <= 2 ? 1 : 0);
    if (y < 1 || y > 9999) return {};
    char buf[32];
    std::snprintf(buf, sizeof buf, "%04d-%02d-%02dT%02d:%02d:%02d", static_cast<int>(y), static_cast<int>(m),
                  static_cast<int>(d), static_cast<int>(rem / 3600), static_cast<int>(rem / 60 % 60),
                  static_cast<int>(rem % 60));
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
        if (it == parts.end()) throw std::runtime_error(tr("Falta ") + n + tr(" en el catálogo de CD Bank."));
        return it->second;
    };

    auto rows_of = [&](const std::string& n) {
        std::vector<Row> out;
        auto it = parts.find(n);
        if (it == parts.end()) return out;  // catálogos antiguos o sin esa tabla
        Table t(it->second);
        Row r;
        while (t.next(r)) out.push_back(r);
        return out;
    };

    cat.begin();
    try {
        // Grupos (CD Bank: group.dat; Parent = grupo padre).
        std::map<int64_t, int64_t> group_map;
        std::map<int64_t, std::pair<std::string, int64_t>> group_info;  // id -> (nombre, padre)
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
                group_info[old_id] = {g.name, as_int(r, "Parent", 0)};
                if (int64_t parent = as_int(r, "Parent", 0)) pending_parents.emplace_back(old_id, parent);
                ++rep.groups;
            }
        }
        for (auto& [child, parent] : pending_parents) {
            if (!group_map.count(parent)) continue;
            cat.set_group_parent(group_map[child], group_map[parent]);
        }

        // Ruta de un grupo («Grupo A / Subgrupo A1»), para los grupos extra de cada disco.
        auto group_path = [&](int64_t id) {
            std::string path;
            for (int depth = 0; id && group_info.count(id) && depth < 64; ++depth) {
                path = group_info[id].first + (path.empty() ? "" : kCdBankGroupSep + path);
                id = group_info[id].second;
            }
            return path;
        };
        // Ubicaciones, ejemplares y grupos extra (ag.dat) de cada disco.
        std::map<int64_t, int64_t> location_map;
        for (const auto& r : rows_of("location.dat")) {
            Location l;
            l.name = as_str(r, "Name");
            if (l.name.empty()) continue;
            location_map[as_int(r, "ID")] = add_location(cat, l);
        }
        std::map<int64_t, std::vector<std::string>> specimens;
        for (const auto& r : rows_of("specimen.dat")) {
            std::string code = as_str(r, "Specimen_Code");
            if (!code.empty()) specimens[as_int(r, "ID_Disk")].push_back(code);
        }
        std::map<int64_t, std::vector<std::string>> extra_groups;
        for (const auto& r : rows_of("ag.dat")) {
            std::string path = group_path(as_int(r, "Group_Id"));
            if (!path.empty()) extra_groups[as_int(r, "Disk_Id")].push_back(path);
        }
        std::map<int64_t, int64_t> unit_map;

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
            // Lo que TotalTeca no tiene aparte va a las notas, en líneas que «Exportar a CD Bank»
            // vuelve a convertir en ejemplares y grupos extra.
            auto add_line = [&](const std::string& prefix, const std::vector<std::string>& items) {
                if (items.empty()) return;
                std::string line = prefix;
                for (size_t i = 0; i < items.size(); ++i) line += (i ? kCdBankListSep : "") + items[i];
                if (!u.description.empty() && u.description.back() != '\n') u.description += "\r\n";
                u.description += line;
            };
            add_line(kCdBankSpecimensNote, specimens[old_id]);
            add_line(kCdBankGroupsNote, extra_groups[old_id]);
            if (progress) progress(u.name, ++index, static_cast<int>(discs.size()));
            int64_t unit_id = cat.add_unit(u);
            unit_map[old_id] = unit_id;
            if (int64_t loc = as_int(d, "Location_ID", 0); loc > 0 && location_map.count(loc))
                set_unit_location(cat, unit_id, location_map[loc]);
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
            // Nombres alternativos (tags_<id>.dat): Id_Parent es el archivo (o la carpeta si Folder).
            for (const auto& r : rows_of("tags_" + std::to_string(old_id) + ".dat")) {
                std::string alias = as_str(r, "Value_Str");
                int64_t parent = as_int(r, "Id_Parent", 0);
                if (alias.empty() || parent <= 0 || as_int(r, "TagType", 0) != 0) continue;
                add_alias(cat, (as_int(r, "Folder", 0) ? folder_base : file_base) + parent, alias);
                ++rep.aliases;
            }
            rep.folders += static_cast<int64_t>(folders.size());
            rep.files += static_cast<int64_t>(files.size());
            rep.bytes += sum;
            if (static_cast<int64_t>(folders.size()) != as_int(d, "FoldersCount", -1) || sum != u.used)
                ++rep.units_with_mismatch;
        }
        // Personas y préstamos (Loan_Type 1 = «de»: me lo prestaron).
        std::map<int64_t, int64_t> borrower_map;
        for (const auto& r : rows_of("borrower.dat")) {
            Borrower b;
            b.name = as_str(r, "Name");
            if (b.name.empty()) continue;
            borrower_map[as_int(r, "ID")] = add_borrower(cat, b);
            ++rep.borrowers;
        }
        auto day = [](int64_t unix_secs) { return iso(unix_secs).substr(0, 10); };
        for (const auto& r : rows_of("loans.dat")) {
            int64_t unit = as_int(r, "CD_ID"), who = as_int(r, "Borrower_ID");
            if (!unit_map.count(unit) || !borrower_map.count(who)) continue;
            std::string lent = day(as_int(r, "Date_Start"));
            if (lent.empty()) continue;
            std::string due = day(as_int(r, "Date_Max_Return"));
            std::string done = day(as_int(r, "Date_Complete"));
            sqlite3_stmt* st = nullptr;
            sqlite3_prepare_v2(cat.handle(),
                               "INSERT INTO loans(unit_id,borrower_id,lent_at,due_at,returned_at,notes,direction) "
                               "VALUES(?,?,?,?,?,?,?)",
                               -1, &st, nullptr);
            std::string notes = as_str(r, "Comment");
            sqlite3_bind_int64(st, 1, unit_map[unit]);
            sqlite3_bind_int64(st, 2, borrower_map[who]);
            sqlite3_bind_text(st, 3, lent.c_str(), -1, SQLITE_TRANSIENT);
            sqlite3_bind_text(st, 4, (due.empty() ? lent : due).c_str(), -1, SQLITE_TRANSIENT);
            if (done.empty()) sqlite3_bind_null(st, 5);
            else sqlite3_bind_text(st, 5, done.c_str(), -1, SQLITE_TRANSIENT);
            sqlite3_bind_text(st, 6, notes.c_str(), -1, SQLITE_TRANSIENT);
            sqlite3_bind_int(st, 7, as_int(r, "Loan_Type", 0) == 1 ? 1 : 0);
            int rc = sqlite3_step(st);
            sqlite3_finalize(st);
            if (rc != SQLITE_DONE) throw std::runtime_error(tr("No se pudo importar un préstamo de CD Bank."));
            ++rep.loans;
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
