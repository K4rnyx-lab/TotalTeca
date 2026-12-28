// TotalTeca 2026 – exportación de un catálogo a CD Bank Cataloguer (.cba).
// El formato está descrito en docs/formato-cba.md (sacado de una muestra hecha en CD Bank 2.8).
#include <sqlite3.h>
#include <zlib.h>

#include <algorithm>
#include <cctype>
#include <cstdio>
#include <cstring>
#include <ctime>
#include <deque>
#include <filesystem>
#include <functional>
#include <tuple>
#include <fstream>
#include <map>
#include <optional>
#include <set>
#include <stdexcept>
#include <unordered_map>
#include <variant>
#include <vector>

#include "totalteca/cdbank.hpp"
#include "totalteca/idioma.hpp"
#include "totalteca/ruta.hpp"
#include "totalteca/text.hpp"

namespace totalteca {

namespace {

// --- Consultas ----------------------------------------------------------------

struct Q {
    sqlite3_stmt* s = nullptr;
    Q(sqlite3* db, const char* sql) {
        if (sqlite3_prepare_v2(db, sql, -1, &s, nullptr) != SQLITE_OK)
            throw std::runtime_error(std::string("SQL: ") + sqlite3_errmsg(db));
    }
    ~Q() { sqlite3_finalize(s); }
    Q(const Q&) = delete;
    Q& operator=(const Q&) = delete;
    bool row() { return sqlite3_step(s) == SQLITE_ROW; }
    int64_t i(int c) { return sqlite3_column_int64(s, c); }
    double d(int c) { return sqlite3_column_double(s, c); }
    bool null(int c) { return sqlite3_column_type(s, c) == SQLITE_NULL; }
    std::string t(int c) {
        auto p = sqlite3_column_text(s, c);
        return p ? reinterpret_cast<const char*>(p) : "";
    }
    void bind(int k, int64_t v) { sqlite3_bind_int64(s, k, v); }
    void reset() { sqlite3_reset(s); }
};

// --- Fechas -------------------------------------------------------------------

int64_t days_from_civil(int y, unsigned m, unsigned d) {
    y -= m <= 2;
    const int era = (y >= 0 ? y : y - 399) / 400;
    const unsigned yoe = static_cast<unsigned>(y - era * 400);
    const unsigned doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1;
    const unsigned doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    return static_cast<int64_t>(era) * 146097 + static_cast<int64_t>(doe) - 719468;
}

// "aaaa-mm-dd[Thh:mm:ss]" -> segundos Unix; vacío o no válido -> nullopt.
std::optional<int64_t> iso_to_unix(const std::string& s) {
    int y = 0, mo = 0, d = 0, h = 0, mi = 0, se = 0;
    if (std::sscanf(s.c_str(), "%d-%d-%d", &y, &mo, &d) != 3 || mo < 1 || mo > 12 || d < 1 || d > 31) return std::nullopt;
    if (s.size() >= 19) std::sscanf(s.c_str() + 11, "%d:%d:%d", &h, &mi, &se);
    return days_from_civil(y, static_cast<unsigned>(mo), static_cast<unsigned>(d)) * 86400 + h * 3600 + mi * 60 + se;
}

// Fecha y hora de CD Bank: milisegundos desde el 01/01/0001 (día 1).
double unix_to_delphi_ms(int64_t unix_secs) { return static_cast<double>(unix_secs + 86400LL * (1 + 719162)) * 1000.0; }
// Fecha de CD Bank: ordinal de días (01/01/0001 = 1).
int32_t unix_to_ordinal(int64_t unix_secs) {
    int64_t days = unix_secs >= 0 ? unix_secs / 86400 : -((-unix_secs + 86399) / 86400);
    return static_cast<int32_t>(days + 719163);
}

// --- Tablas autodescritas -------------------------------------------------------

// Los cuadros de notas de CD Bank (controles de Windows) solo saltan de línea con \r\n: con \n solo
// todo sale seguido en «Atributos del disco».
std::string con_crlf(const std::string& s) {
    std::string r;
    r.reserve(s.size() + 16);
    for (size_t i = 0; i < s.size(); ++i) {
        if (s[i] == '\n' && (i == 0 || s[i - 1] != '\r')) r += '\r';
        r += s[i];
    }
    return r;
}

enum : uint16_t { kStr = 1, kI16 = 2, kI32 = 3, kBool = 5, kF64 = 6, kDate = 9, kDateTime = 11, kMemo = 14, kI64 = 21 };

struct FieldDef {
    const char* name;
    uint16_t type;
    uint32_t size;
};

using Val = std::variant<std::monostate, int64_t, double, std::string>;
const Val kNone{};

class TableWriter {
public:
    TableWriter(std::initializer_list<FieldDef> fields, ExportReport& rep) : fields_(fields), rep_(rep) {
        buf_ += "Ver";
        put_f64(1.7);
        put_u32(static_cast<uint32_t>(fields_.size()));
        for (const auto& f : fields_) {
            put_u32(f.size);
            put_u16(f.type);
            put_u16(static_cast<uint16_t>(std::strlen(f.name) + 1));
            buf_.append(f.name, std::strlen(f.name) + 1);
        }
    }

    // Dónde está lo de la fila y qué es, para la lista de textos que cambian (solo se pide si hace falta).
    using Lugar = std::function<std::pair<std::string, std::string>()>;

    void row(const std::vector<Val>& vals, const Lugar& lugar = {}) {
        if (vals.size() != fields_.size()) throw std::logic_error(tr("CD Bank: fila con campos de más o de menos."));
        lugar_ = &lugar;
        for (size_t i = 0; i < fields_.size(); ++i) {
            campo_ = fields_[i].name;
            put(fields_[i], vals[i]);
        }
        lugar_ = nullptr;
    }

    std::string take() { return std::move(buf_); }

private:
    void put_u16(uint16_t v) { buf_.append(reinterpret_cast<const char*>(&v), 2); }
    void put_u32(uint32_t v) { buf_.append(reinterpret_cast<const char*>(&v), 4); }
    void put_f64(double v) { buf_.append(reinterpret_cast<const char*>(&v), 8); }

    std::string text(const std::string& utf8, size_t max_bytes) {
        int lost = 0;
        std::string s = utf8_to_cp1252(utf8, &lost);
        rep_.unmapped_chars += lost;
        bool cut = false;
        if (s.size() > max_bytes) {
            s.resize(max_bytes);
            ++rep_.truncated;
            cut = true;
        }
        if (lost || cut) {
            ++rep_.changed_texts;
            if (rep_.changes.size() < kMaxExportChanges) {
                ExportChange c;
                if (lugar_ && *lugar_) std::tie(c.where, c.what) = (*lugar_)();
                const std::string campo = campo_ ? campo_ : "";
                if (campo == "Descript" || campo == "Comment")
                    c.what = c.what == "Unidad"     ? tr("Notas de la unidad")
                             : c.what == "Grupo"    ? tr("Comentario del grupo")
                             : c.what == "Préstamo" ? tr("Notas del préstamo")
                                                    : tr("Notas");
                else if (campo == "Volume_Label") c.what = tr("Etiqueta del volumen");
                else if (campo == "Value_Str") c.what = tr("Nombre alternativo");
                else if (campo == "Specimen_Code") c.what = tr("Ejemplar");
                else if (campo == "Barcode") c.what = tr("Código de barras");
                else if (campo == "Code") c.what = tr("Código");
                else {
                    // «Unidad», «Carpeta», «Archivo»… (vienen sin traducir para poder compararlos arriba).
                    const std::string que = tr(c.what.c_str());
                    c.what = que;
                }
                c.original = utf8;
                c.result = cp1252_to_utf8(s) + (cut ? "…" : "");
                rep_.changes.push_back(std::move(c));
            }
        }
        return s;
    }

    void put(const FieldDef& f, const Val& v) {
        if (f.type == kStr || f.type == kMemo) {
            const std::string* sv = std::get_if<std::string>(&v);
            if (f.type == kMemo) {
                std::string s = sv ? text(con_crlf(*sv), 1u << 30) : std::string();
                put_u32(static_cast<uint32_t>(s.size()));
                buf_ += s;
            } else {
                // Cadena con 0 final, incluido en la longitud; ocupa como mucho el tamaño del campo.
                std::string s = sv ? text(*sv, f.size > 0 ? f.size - 1 : 0) : std::string();
                put_u32(static_cast<uint32_t>(s.size() + 1));
                buf_ += s;
                buf_ += '\0';
            }
            return;
        }
        if (std::holds_alternative<std::monostate>(v)) {
            buf_ += '\0';
            buf_.append(f.size, '\0');  // los campos vacíos ocupan igualmente su tamaño
            return;
        }
        buf_ += '\x01';
        int64_t n = 0;
        double x = 0;
        if (auto p = std::get_if<int64_t>(&v)) { n = *p; x = static_cast<double>(*p); }
        if (auto p = std::get_if<double>(&v)) { x = *p; n = static_cast<int64_t>(*p); }
        switch (f.type) {
            case kI16: { int16_t w = static_cast<int16_t>(n); buf_.append(reinterpret_cast<const char*>(&w), 2); break; }
            case kI32:
            case kDate: { int32_t w = static_cast<int32_t>(n); buf_.append(reinterpret_cast<const char*>(&w), 4); break; }
            case kI64: buf_.append(reinterpret_cast<const char*>(&n), 8); break;
            case kBool: buf_ += static_cast<char>(n != 0); buf_.append(f.size > 1 ? f.size - 1 : 0, '\0'); break;
            case kF64:
            case kDateTime: put_f64(x); break;
            default: buf_.append(f.size, '\0'); break;
        }
    }

    std::vector<FieldDef> fields_;
    ExportReport& rep_;
    const Lugar* lugar_ = nullptr;
    const char* campo_ = nullptr;
    std::string buf_;
};

// --- Datos del catálogo ---------------------------------------------------------

struct GroupRow {
    int64_t id = 0, parent = 0;
    std::string name, description, created, modified;
    int64_t cb = 0;  // id en CD Bank
    int64_t disks = 0, disks_size = 0;
};

struct EntryRow {
    int64_t id = 0, parent = 0;
    bool dir = false;
    std::string name;
    int64_t size = 0, mtime = 0;
    int64_t attr = 0;
};

// Separa de las notas de la unidad las líneas de ejemplares y grupos extra de CD Bank.
std::string split_notes(const std::string& notes, std::vector<std::string>& specimens, std::vector<std::string>& groups) {
    auto split = [](const std::string& s, const std::string& sep) {
        std::vector<std::string> out;
        size_t a = 0;
        while (a <= s.size()) {
            size_t b = s.find(sep, a);
            if (b == std::string::npos) b = s.size();
            if (b > a) out.push_back(s.substr(a, b - a));
            a = b + sep.size();
        }
        return out;
    };
    std::string kept;
    size_t a = 0;
    while (a < notes.size()) {
        size_t b = notes.find('\n', a);
        size_t end = b == std::string::npos ? notes.size() : b + 1;
        std::string line = notes.substr(a, end - a);
        std::string bare = line;
        while (!bare.empty() && (bare.back() == '\n' || bare.back() == '\r')) bare.pop_back();
        const std::string sp = kCdBankSpecimensNote, gr = kCdBankGroupsNote;
        if (bare.rfind(sp, 0) == 0) {
            for (auto& x : split(bare.substr(sp.size()), kCdBankListSep)) specimens.push_back(x);
        } else if (bare.rfind(gr, 0) == 0) {
            for (auto& x : split(bare.substr(gr.size()), kCdBankListSep)) groups.push_back(x);
        } else {
            kept += line;
        }
        a = end;
    }
    while (!kept.empty() && (kept.back() == '\n' || kept.back() == '\r')) kept.pop_back();
    return kept;
}

int32_t serial_to_int(const std::string& hex) {
    if (hex.empty() || hex.size() > 8) return 0;
    uint32_t v = 0;
    for (char c : hex) {
        int d;
        if (c >= '0' && c <= '9') d = c - '0';
        else if (c >= 'a' && c <= 'f') d = c - 'a' + 10;
        else if (c >= 'A' && c <= 'F') d = c - 'A' + 10;
        else return 0;
        v = v * 16 + static_cast<uint32_t>(d);
    }
    return static_cast<int32_t>(v);
}

void write_archive(const std::string& path, const std::vector<std::pair<std::string, std::string>>& parts) {
    static const char kMagic[] = "CBA This file is a cdbank archive.";
    std::string raw;
    raw += static_cast<char>(sizeof kMagic - 1);
    raw.append(kMagic, sizeof kMagic - 1);
    raw += '\0';
    uint32_t n = static_cast<uint32_t>(parts.size());
    raw.append(reinterpret_cast<const char*>(&n), 4);
    for (const auto& [name, data] : parts) {
        char entry[24] = {};
        entry[0] = static_cast<char>(std::min<size_t>(name.size(), 23));
        std::memcpy(entry + 1, name.data(), std::min<size_t>(name.size(), 23));
        raw.append(entry, 24);
        uint32_t sz = static_cast<uint32_t>(data.size());
        raw.append(reinterpret_cast<const char*>(&sz), 4);
    }
    size_t total = raw.size();
    for (const auto& p : parts) total += p.second.size();

    // Comprimido con zlib por trozos, directamente al archivo (los catálogos grandes ocupan mucho).
    std::string tmp = path + ".tmp";
    {
        std::ofstream out(ruta_utf8(tmp), std::ios::binary | std::ios::trunc);
        if (!out) throw std::runtime_error(tr("No se puede crear ") + path);
        z_stream zs{};
        if (deflateInit(&zs, Z_DEFAULT_COMPRESSION) != Z_OK) throw std::runtime_error("zlib");
        unsigned char buf[1 << 16];
        auto feed = [&](const std::string& chunk, bool last) {
            zs.next_in = reinterpret_cast<Bytef*>(const_cast<char*>(chunk.data()));
            zs.avail_in = static_cast<uInt>(chunk.size());
            int rc;
            do {
                zs.next_out = buf;
                zs.avail_out = sizeof buf;
                rc = deflate(&zs, last ? Z_FINISH : Z_NO_FLUSH);
                out.write(reinterpret_cast<const char*>(buf), static_cast<std::streamsize>(sizeof buf - zs.avail_out));
            } while (zs.avail_out == 0 || (last && rc != Z_STREAM_END));
        };
        feed(raw, parts.empty());
        for (size_t i = 0; i < parts.size(); ++i) feed(parts[i].second, i + 1 == parts.size());
        deflateEnd(&zs);
        if (!out) throw std::runtime_error(tr("No se pudo escribir ") + path);
    }
    std::error_code ec;
    std::filesystem::remove(ruta_utf8(path), ec);
    std::filesystem::rename(ruta_utf8(tmp), ruta_utf8(path), ec);
    if (ec) {
        std::error_code ec2;
        std::filesystem::remove(ruta_utf8(tmp), ec2);
        throw std::runtime_error(tr("No se pudo crear ") + path);
    }
    (void)total;
}

}  // namespace

ExportReport export_cdbank(Catalog& cat, const std::string& out_path, const ProgressFn& progress) {
    sqlite3* db = cat.handle();
    ExportReport rep;
    const double now = unix_to_delphi_ms(static_cast<int64_t>(std::time(nullptr)));
    auto dt = [&](const std::string& iso) -> Val {
        if (auto u = iso_to_unix(iso)) return unix_to_delphi_ms(*u);
        return kNone;
    };

    // Grupos: ids nuevos 1..N en orden (padres antes que hijos no hace falta: Parent es un id).
    std::vector<GroupRow> groups;
    std::unordered_map<int64_t, size_t> group_index;
    {
        Q q(db, "SELECT id,coalesce(parent_id,0),name,description,created,modified FROM groups ORDER BY sort_order,id");
        while (q.row()) {
            GroupRow g;
            g.id = q.i(0);
            g.parent = q.i(1);
            g.name = q.t(2);
            g.description = q.t(3);
            g.created = q.t(4);
            g.modified = q.t(5);
            g.cb = static_cast<int64_t>(groups.size()) + 1;
            group_index[g.id] = groups.size();
            groups.push_back(g);
        }
    }
    auto group_path = [&](int64_t id) {
        std::string path;
        for (int depth = 0; group_index.count(id) && depth < 64; ++depth) {
            const auto& g = groups[group_index[id]];
            path = g.name + (path.empty() ? "" : kCdBankGroupSep + path);
            id = g.parent;
        }
        return path;
    };
    std::map<std::string, int64_t> group_by_path;
    for (const auto& g : groups) group_by_path.emplace(group_path(g.id), g.cb);

    std::unordered_map<int64_t, std::vector<int64_t>> unit_groups;  // unidad -> grupos (TotalTeca)
    {
        Q q(db, "SELECT ug.unit_id,ug.group_id FROM unit_groups ug JOIN groups g ON g.id=ug.group_id "
                "ORDER BY g.sort_order,g.id");
        while (q.row()) unit_groups[q.i(0)].push_back(q.i(1));
    }

    // Ubicaciones.
    std::unordered_map<int64_t, int64_t> location_cb;
    TableWriter loc_t({{"ID", kI32, 4}, {"Name", kStr, 256}, {"Last_Modify", kDateTime, 8}, {"GID", kStr, 51}}, rep);
    {
        Q q(db, "SELECT id,name,description FROM locations ORDER BY id");
        while (q.row()) {
            int64_t cb = static_cast<int64_t>(location_cb.size()) + 1;
            location_cb[q.i(0)] = cb;
            if (!q.t(2).empty()) ++rep.lost_location_descriptions;
            loc_t.row({cb, q.t(1), now, std::string()},
                      [] { return std::pair<std::string, std::string>(tr("Ubicaciones"), "Ubicación"); });
            ++rep.locations;
        }
    }

    // Alias de carpetas y archivos.
    std::unordered_map<int64_t, std::vector<std::string>> aliases;
    {
        Q q(db, "SELECT entry_id,alias FROM aliases ORDER BY id");
        while (q.row()) aliases[q.i(0)].push_back(q.t(1));
    }

    // Lo que CD Bank no tiene.
    {
        Q q(db, "SELECT (SELECT count(*) FROM entries WHERE comment<>''),(SELECT count(*) FROM entries WHERE rating>0)"
                "+(SELECT count(*) FROM units WHERE rating>0),(SELECT count(*) FROM entries WHERE media<>''),"
                "(SELECT count(*) FROM entry_tags)+(SELECT count(*) FROM unit_tags),"
                "(SELECT count(*) FROM units WHERE alias<>''),"
                "(SELECT count(*) FROM borrowers WHERE contact<>'' OR notes<>'')");
        q.row();
        rep.lost_entry_comments = q.i(0);
        rep.lost_ratings = q.i(1);
        rep.lost_media = q.i(2);
        rep.lost_tags = q.i(3);
        rep.lost_unit_aliases = static_cast<int>(q.i(4));
        rep.lost_borrower_contacts = static_cast<int>(q.i(5));
    }

    // Unidades.
    struct UnitRow {
        int64_t id = 0;
        std::string name, label, serial, fs, cataloged, modified, notes, barcode, code;
        int64_t media = 0, capacity = 0, free = 0;
        std::optional<double> price;
        std::optional<int64_t> location;
    };
    std::vector<UnitRow> units;
    {
        Q q(db, "SELECT id,name,label,serial,filesystem,media_type,capacity,free_space,cataloged_at,modified_at,"
                "description,barcode,code,price,location_id FROM units ORDER BY sort_order,id");
        while (q.row()) {
            UnitRow u;
            u.id = q.i(0);
            u.name = q.t(1);
            u.label = q.t(2);
            u.serial = q.t(3);
            u.fs = q.t(4);
            u.media = q.i(5);
            u.capacity = q.i(6);
            u.free = q.i(7);
            u.cataloged = q.t(8);
            u.modified = q.t(9);
            u.notes = q.t(10);
            u.barcode = q.t(11);
            u.code = q.t(12);
            if (!q.null(13)) u.price = q.d(13);
            if (!q.null(14)) u.location = q.i(14);
            units.push_back(std::move(u));
        }
    }
    // Las unidades sin grupo van a «Sin grupo» (en CD Bank todo disco está en un grupo).
    int64_t no_group_cb = 0;
    for (const auto& u : units)
        if (unit_groups[u.id].empty() && !no_group_cb) {
            GroupRow g;
            g.name = tr("Sin grupo");
            g.cb = static_cast<int64_t>(groups.size()) + 1;
            no_group_cb = g.cb;
            groups.push_back(g);
        }

    TableWriter cd_t({{"Id", kI32, 4}, {"Volume_Label", kStr, 21}, {"Name", kStr, 256}, {"Heading_ID", kI32, 4},
                      {"CD_SN", kI32, 4}, {"File_System", kStr, 9}, {"Descript", kMemo, 0}, {"Loading_Date", kDate, 4},
                      {"Used_Size", kI64, 8}, {"Free_Space", kI64, 8}, {"FoldersCount", kI32, 4}, {"CDType", kI32, 4},
                      {"HaveTags", kI32, 4}, {"DriveL", kI32, 4}, {"HaveBodies", kI32, 4}, {"Last_Modify", kDateTime, 8},
                      {"Cover_Image_FN", kStr, 51}, {"Location_ID", kI32, 4}, {"Adding_Mode", kI32, 4},
                      {"Barcode", kStr, 51}, {"Price", kF64, 8}, {"CDDB_ID", kI64, 8}, {"Track_Count", kI32, 4},
                      {"PreSize", kI64, 8}, {"Code", kStr, 256}, {"CodeFlag", kI32, 4}, {"GID", kStr, 51}},
                     rep);
    TableWriter spec_t({{"ID", kI32, 4}, {"ID_Disk", kI32, 4}, {"Specimen_Code", kStr, 256}}, rep);
    TableWriter ag_t({{"Id", kI32, 4}, {"Group_Id", kI32, 4}, {"Disk_Id", kI32, 4}, {"Last_Modify", kDateTime, 8},
                      {"GID", kStr, 51}},
                     rep);
    std::vector<std::pair<std::string, std::string>> disk_parts;
    std::unordered_map<int64_t, int64_t> unit_cb;
    int64_t spec_id = 0, ag_id = 0;

    // La última columna dice si es una pista de CD de audio: ext «cda» o, en catálogos con CD añadidos antes del
    // 12/12/2026 (MusicBrainz, al poner «01 - Título», le quitaba el tipo), un archivo sin extensión en la raíz de
    // un CD de audio o mixto que tiene duración (n265: en CD Bank salían como «Archivo ""»).
    Q eq(db,
         "SELECT e.id,coalesce(e.parent_id,0),e.is_dir,e.name,e.size,e.mtime,e.attr,"
         "lower(e.ext)='cda' OR (e.is_dir=0 AND e.parent_id IS NULL AND coalesce(e.ext,'')='' AND "
         "coalesce(e.duration,0)>0 AND u.media_type IN (5,6)) "
         "FROM entries e JOIN units u ON u.id=e.unit_id WHERE e.unit_id=?");
    int index = 0;
    for (const auto& u : units) {
        const int64_t cb = static_cast<int64_t>(unit_cb.size()) + 1;
        unit_cb[u.id] = cb;
        if (progress) progress(u.name, ++index, static_cast<int>(units.size()));

        // Espejo: carpetas en anchura (padres antes que hijos) con ids locales 1..N.
        std::vector<EntryRow> rows;
        eq.reset();
        eq.bind(1, u.id);
        while (eq.row()) {
            EntryRow e;
            e.id = eq.i(0);
            e.parent = eq.i(1);
            e.dir = eq.i(2) != 0;
            e.name = eq.t(3);
            e.size = eq.i(4);
            e.mtime = eq.i(5);
            e.attr = eq.i(6);
            // Pistas de CD de audio («Pista 01», ext "cda"): con «.cda» en CD Bank, para que su Tipo diga que son
            // pistas de CD y no archivos de música (decidido por el usuario el 18/12/2026).
            if (!e.dir && eq.i(7) != 0) {
                std::string x = extension_of(e.name);
                for (auto& ch : x) ch = static_cast<char>(std::tolower(static_cast<unsigned char>(ch)));
                if (x != "cda") e.name += ".cda";
            }
            rows.push_back(std::move(e));
        }
        // Sin fecha propia (pistas de CD de audio): la del día en que se añadió la unidad, en vez de 01/01/1970.
        const int64_t sin_fecha = iso_to_unix(u.cataloged).value_or(0);
        for (auto& e : rows)
            if (e.mtime <= 0) e.mtime = sin_fecha;
        std::unordered_map<int64_t, size_t> pos;
        for (size_t i = 0; i < rows.size(); ++i) pos[rows[i].id] = i;
        std::unordered_map<int64_t, std::vector<size_t>> children;  // 0 = raíz
        for (size_t i = 0; i < rows.size(); ++i) {
            int64_t p = rows[i].parent;
            if (p && (!pos.count(p) || !rows[pos[p]].dir)) p = 0;  // huérfanos, a la raíz
            rows[i].parent = p;
            children[p].push_back(i);
        }
        std::vector<size_t> folder_order, file_order;
        std::deque<int64_t> pending{0};
        while (!pending.empty()) {
            int64_t p = pending.front();
            pending.pop_front();
            auto it = children.find(p);
            if (it == children.end()) continue;
            std::vector<size_t> kids = it->second;
            std::sort(kids.begin(), kids.end(),
                      [&](size_t a, size_t b) { return natural_less(rows[a].name, rows[b].name); });
            for (size_t k : kids) {
                if (rows[k].dir) {
                    folder_order.push_back(k);
                    pending.push_back(rows[k].id);
                } else {
                    file_order.push_back(k);
                }
            }
        }
        std::unordered_map<int64_t, int64_t> local;  // id de carpeta -> id local
        for (size_t i = 0; i < folder_order.size(); ++i) local[rows[folder_order[i]].id] = static_cast<int64_t>(i) + 1;
        // Tamaño, subcarpetas y archivos de cada carpeta, contando todo lo que tiene dentro (como CD Bank).
        std::unordered_map<int64_t, int64_t> total, sub_dirs, sub_files;
        int64_t used = 0;
        for (size_t k : file_order) {
            used += rows[k].size;
            for (int64_t p = rows[k].parent; p; p = rows[pos[p]].parent) {
                total[p] += rows[k].size;
                ++sub_files[p];
            }
        }
        for (size_t k : folder_order)
            for (int64_t p = rows[k].parent; p; p = rows[pos[p]].parent) ++sub_dirs[p];

        TableWriter fo_t({{"ID", kI32, 4}, {"Parent_ID", kI32, 4}, {"Folder_Name", kStr, 256}, {"Attr", kI32, 4},
                          {"Folder_Date", kDateTime, 8}, {"Size", kI64, 8}, {"Sub_Folders", kI32, 4},
                          {"Sub_Files", kI32, 4}},
                         rep);
        // «UNIDAD:\carpeta\…» donde está una fila (solo se calcula si un texto cambia).
        auto carpeta_de = [&](int64_t parent) {
            std::string ruta;
            for (int depth = 0; parent && depth < 512; ++depth) {
                const auto& r = rows[pos[parent]];
                ruta = "\\" + r.name + ruta;
                parent = r.parent;
            }
            return u.name + ":" + (ruta.empty() ? std::string("\\") : ruta);
        };
        for (size_t k : folder_order) {
            const auto& e = rows[k];
            TableWriter::Lugar lugar = [&] { return std::pair<std::string, std::string>(carpeta_de(e.parent), "Carpeta"); };
            fo_t.row({local[e.id], e.parent ? local[e.parent] : int64_t{0}, e.name, e.attr ? e.attr : int64_t{16},
                      unix_to_delphi_ms(e.mtime), total[e.id], sub_dirs[e.id], sub_files[e.id]},
                     lugar);
            if (aliases.count(e.id)) rep.lost_folder_aliases += static_cast<int64_t>(aliases[e.id].size());
        }
        TableWriter fi_t({{"ID", kI32, 4}, {"Folder_ID", kI32, 4}, {"Name", kStr, 256}, {"Size", kI64, 8},
                          {"File_Date", kDateTime, 8}, {"Attr", kI32, 4}, {"UF", kI64, 8}, {"Id_in_FS", kI32, 4},
                          {"CRC32", kI32, 4}, {"Virt", kI16, 2}},
                         rep);
        TableWriter tag_t({{"Id", kI32, 4}, {"Id_Parent", kI32, 4}, {"Folder", kI32, 4}, {"TagType", kI32, 4},
                           {"Value_Str", kStr, 256}},
                          rep);
        int64_t tag_id = 0;
        for (size_t i = 0; i < file_order.size(); ++i) {
            const auto& e = rows[file_order[i]];
            const int64_t fid = static_cast<int64_t>(i) + 1;
            auto al = aliases.find(e.id);
            bool has_alias = al != aliases.end() && !al->second.empty();
            TableWriter::Lugar lugar = [&] { return std::pair<std::string, std::string>(carpeta_de(e.parent), "Archivo"); };
            TableWriter::Lugar lugar_alias = [&] {
                return std::pair<std::string, std::string>(carpeta_de(e.parent) + "\\" + e.name, tr("Nombre alternativo"));
            };
            fi_t.row({fid, e.parent ? local[e.parent] : int64_t{0}, e.name, e.size, unix_to_delphi_ms(e.mtime),
                      e.attr ? e.attr : int64_t{32}, has_alias ? Val{int64_t{1}} : kNone, int64_t{0}, int64_t{0},
                      kNone},
                     lugar);
            if (has_alias) {
                // CD Bank muestra un nombre alternativo por archivo: el primero.
                tag_t.row({++tag_id, fid, int64_t{0}, int64_t{0}, al->second.front()}, lugar_alias);
                ++rep.aliases;
                rep.lost_extra_aliases += static_cast<int64_t>(al->second.size()) - 1;
            }
        }
        rep.folders += static_cast<int64_t>(folder_order.size());
        rep.files += static_cast<int64_t>(file_order.size());
        disk_parts.emplace_back("folders_" + std::to_string(cb) + ".dat", fo_t.take());
        disk_parts.emplace_back("files_" + std::to_string(cb) + ".dat", fi_t.take());
        disk_parts.emplace_back("tags_" + std::to_string(cb) + ".dat", tag_t.take());

        // Grupo principal y grupos extra (los de más en TotalTeca y los apuntados en las notas).
        std::vector<std::string> specimens, extra_paths;
        std::string notes = split_notes(u.notes, specimens, extra_paths);
        const auto& ug = unit_groups[u.id];
        int64_t heading = ug.empty() ? no_group_cb : groups[group_index[ug.front()]].cb;
        std::set<int64_t> extra;
        for (size_t i = 1; i < ug.size(); ++i) extra.insert(groups[group_index[ug[i]]].cb);
        for (const auto& p : extra_paths)
            if (auto it = group_by_path.find(p); it != group_by_path.end()) extra.insert(it->second);
        extra.erase(heading);
        for (int64_t g : extra) ag_t.row({++ag_id, g, cb, now, std::string()});
        for (auto& g : groups)
            if (g.cb == heading) {
                ++g.disks;
                g.disks_size += used;
            }
        for (const auto& s : specimens) {
            spec_t.row({++spec_id, cb, s}, [&] { return std::pair<std::string, std::string>(u.name, "Ejemplar"); });
            ++rep.specimens;
        }

        int media = static_cast<int>(u.media);
        if (media == 5 || media == 6) media = 1;  // CD de audio y mixto: CD
        if (media > 6) media = 0;                // juego o libro en papel: CD Bank no tiene ese tipo
        Val loc = int64_t{-1};
        if (u.location && location_cb.count(*u.location)) loc = location_cb[*u.location];
        Val cataloged = kNone;
        if (auto t = iso_to_unix(u.cataloged)) cataloged = int64_t{unix_to_ordinal(*t)};
        Val modified = dt(u.modified);
        if (std::holds_alternative<std::monostate>(modified)) modified = now;
        cd_t.row({cb, u.label, u.name, heading, int64_t{serial_to_int(u.serial)}, u.fs, notes, cataloged, used, u.free,
                  static_cast<int64_t>(folder_order.size()), int64_t{media}, int64_t{tag_id > 0 ? 1 : 0}, kNone,
                  int64_t{0}, modified, std::string(), loc, int64_t{0}, u.barcode,
                  u.price ? Val{*u.price} : kNone, kNone, kNone, u.capacity, u.code,
                  int64_t{u.code.empty() ? 0 : 1}, std::string()},
                 [&] { return std::pair<std::string, std::string>(u.name, "Unidad"); });
        ++rep.units;
    }

    TableWriter gr_t({{"Id", kI32, 4}, {"Name", kStr, 51}, {"Create_Date", kDateTime, 8}, {"Disk_Count", kI32, 4},
                      {"Disks_Size", kI64, 8}, {"Parent", kI32, 4}, {"Descript", kMemo, 0},
                      {"Last_Modify", kDateTime, 8}, {"GID", kStr, 51}},
                     rep);
    for (const auto& g : groups) {
        int64_t parent = g.parent && group_index.count(g.parent) ? groups[group_index[g.parent]].cb : 0;
        Val created = dt(g.created);
        if (std::holds_alternative<std::monostate>(created)) created = now;
        Val modified = dt(g.modified);
        if (std::holds_alternative<std::monostate>(modified)) modified = created;
        gr_t.row({g.cb, g.name, created, g.disks, g.disks_size, parent, g.description, modified, std::string()},
                 [&] { return std::pair<std::string, std::string>(group_path(g.id), "Grupo"); });
        ++rep.groups;
    }

    // Personas y préstamos.
    TableWriter bo_t({{"ID", kI32, 4}, {"Name", kStr, 256}, {"Last_Modify", kDateTime, 8}, {"GID", kStr, 51}}, rep);
    std::unordered_map<int64_t, int64_t> borrower_cb;
    {
        Q q(db, "SELECT id,name FROM borrowers ORDER BY id");
        while (q.row()) {
            int64_t cb = static_cast<int64_t>(borrower_cb.size()) + 1;
            borrower_cb[q.i(0)] = cb;
            bo_t.row({cb, q.t(1), now, std::string()},
                     [] { return std::pair<std::string, std::string>(tr("Personas"), "Persona"); });
            ++rep.borrowers;
        }
    }
    TableWriter lo_t({{"ID", kI32, 4}, {"CD_ID", kI32, 4}, {"Loan_Type", kI32, 4}, {"Borrower_ID", kI32, 4},
                      {"Date_Start", kDateTime, 8}, {"Date_Max_Return", kDateTime, 8}, {"Date_Complete", kDateTime, 8},
                      {"Comment", kMemo, 0}, {"Specimen_ID", kI32, 4}, {"Last_Modify", kDateTime, 8},
                      {"GID", kStr, 51}},
                     rep);
    {
        Q q(db, "SELECT unit_id,borrower_id,lent_at,due_at,returned_at,notes,direction FROM loans ORDER BY lent_at,id");
        int64_t id = 0;
        while (q.row()) {
            if (!unit_cb.count(q.i(0)) || !borrower_cb.count(q.i(1))) continue;
            // CD Bank guarda los días a medianoche.
            auto day = [&](int c) -> Val {
                if (q.null(c)) return kNone;
                if (auto t = iso_to_unix(q.t(c).substr(0, 10))) return unix_to_delphi_ms(*t);
                return kNone;
            };
            lo_t.row({++id, unit_cb[q.i(0)], int64_t{q.i(6) == 1 ? 1 : 0}, borrower_cb[q.i(1)], day(2), day(3), day(4),
                      q.t(5), kNone, now, std::string()},
                     [&] { return std::pair<std::string, std::string>(tr("Préstamos"), "Préstamo"); });
            ++rep.loans;
        }
    }

    // v.dat: versión del formato; sin datos de registro.
    TableWriter v_t({{"Vmj", kStr, 2}, {"C", kI32, 4}, {"Rn", kStr, 101}, {"Rc", kStr, 101}}, rep);
    v_t.row({std::string("2"), int64_t{0}, std::string(), std::string()});

    std::vector<std::pair<std::string, std::string>> parts;
    parts.emplace_back("v.dat", v_t.take());
    parts.emplace_back("cd.dat", cd_t.take());
    parts.emplace_back("group.dat", gr_t.take());
    parts.emplace_back("borrower.dat", bo_t.take());
    parts.emplace_back("loans.dat", lo_t.take());
    parts.emplace_back("location.dat", loc_t.take());
    parts.emplace_back("specimen.dat", spec_t.take());
    parts.emplace_back("ag.dat", ag_t.take());
    for (auto& p : disk_parts) parts.push_back(std::move(p));
    write_archive(out_path, parts);
    return rep;
}

}  // namespace totalteca
