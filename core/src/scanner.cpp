// TotalTeca 2026 – lectura de unidades y carpetas (espejo).
#include "totalteca/scanner.hpp"
#include "totalteca/idioma.hpp"
#include "totalteca/media.hpp"

#include <algorithm>
#include <cctype>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <functional>
#include <ctime>
#include <filesystem>
#include <map>
#include <memory>
#include <mutex>
#include <unordered_map>

#include "totalteca/collection.hpp"
#include "totalteca/optical.hpp"
#include "totalteca/text.hpp"

#include <sqlite3.h>

#ifdef _WIN32
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <winioctl.h>
#else
#include <sys/stat.h>
#include <sys/statvfs.h>
#endif

namespace fs = std::filesystem;

namespace totalteca {

namespace {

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
    std::strftime(buf, sizeof buf, "%Y-%m-%dT%H:%M:%SZ", &tm);
    return buf;
}

std::string join_rel(const std::string& parent, const std::string& name) {
    return parent.empty() ? name : parent + "/" + name;
}

// Ruta relativa de cada entrada del catálogo, para comparar con un escaneo.
std::unordered_map<std::string, Entry> catalog_by_path(Catalog& cat, int64_t unit_id,
                                                        std::optional<int64_t> under = std::nullopt) {
    auto entries = cat.unit_entries(unit_id);
    std::unordered_map<int64_t, const Entry*> by_id;
    for (auto& e : entries) by_id[e.id] = &e;
    std::unordered_map<int64_t, std::string> path_cache;
    std::function<std::string(const Entry&)> rel = [&](const Entry& e) -> std::string {
        auto it = path_cache.find(e.id);
        if (it != path_cache.end()) return it->second;
        std::string p;
        if (e.parent_id && *e.parent_id != under.value_or(-1) && by_id.count(*e.parent_id))
            p = join_rel(rel(*by_id[*e.parent_id]), e.name);
        else
            p = e.name;
        return path_cache[e.id] = p;
    };
    std::unordered_map<std::string, Entry> out;
    if (under) {
        auto ids = cat.subtree_ids(*under);
        for (int64_t id : ids)
            if (id != *under && by_id.count(id)) out[rel(*by_id[id])] = *by_id[id];
    } else {
        for (auto& e : entries) out[rel(e)] = e;
    }
    return out;
}

// Inserta las entradas de un escaneo colgando de parent_root (nullopt = raíz de la unidad).
void insert_scan(Catalog& cat, int64_t unit_id, const ScanResult& scan, std::optional<int64_t> parent_root) {
    int64_t next = cat.next_entry_id();
    const int64_t first = next;
    std::unordered_map<std::string, int64_t> dir_ids;
    for (const auto& se : scan.entries) {
        Entry e;
        e.id = next++;
        e.unit_id = unit_id;
        auto slash = se.rel_path.find_last_of('/');
        std::string parent_rel = slash == std::string::npos ? "" : se.rel_path.substr(0, slash);
        e.name = slash == std::string::npos ? se.rel_path : se.rel_path.substr(slash + 1);
        if (parent_rel.empty()) e.parent_id = parent_root;
        else {
            auto it = dir_ids.find(parent_rel);
            e.parent_id = it != dir_ids.end() ? std::optional<int64_t>(it->second) : parent_root;
        }
        e.is_dir = se.is_dir;
        e.ext = se.is_dir ? "" : (se.ext.empty() ? extension_of(e.name) : se.ext);
        e.size = se.size;
        e.mtime = se.mtime;
        e.attr = se.attr;
        e.duration_ms = se.duration_ms;
        e.media = se.media;
        cat.add_entry(e);
        if (se.is_dir) dir_ids[se.rel_path] = e.id;
    }
    cat.index_entries_from(first);
}

// Los alias de carpetas y archivos se guardan por ruta antes de actualizar y se
// vuelven a poner después, porque las entradas se recrean con ids nuevos.
using AliasMap = std::unordered_map<std::string, std::vector<std::string>>;

AliasMap save_aliases(Catalog& cat, int64_t unit_id, std::optional<int64_t> under) {
    AliasMap out;
    std::unordered_map<int64_t, std::vector<std::string>> by_id;
    sqlite3_stmt* st = nullptr;
    sqlite3_prepare_v2(cat.handle(),
                       "SELECT a.entry_id, a.alias FROM aliases a JOIN entries e ON e.id=a.entry_id WHERE e.unit_id=?",
                       -1, &st, nullptr);
    sqlite3_bind_int64(st, 1, unit_id);
    while (sqlite3_step(st) == SQLITE_ROW)
        by_id[sqlite3_column_int64(st, 0)].push_back(reinterpret_cast<const char*>(sqlite3_column_text(st, 1)));
    sqlite3_finalize(st);
    if (by_id.empty()) return out;
    for (auto& [path, e] : catalog_by_path(cat, unit_id, under))
        if (by_id.count(e.id)) out[path] = by_id[e.id];
    return out;
}

void restore_aliases(Catalog& cat, int64_t unit_id, std::optional<int64_t> under, const AliasMap& saved) {
    if (saved.empty()) return;
    for (auto& [path, e] : catalog_by_path(cat, unit_id, under)) {
        auto it = saved.find(path);
        if (it == saved.end()) continue;
        for (auto& a : it->second) add_alias(cat, e.id, a);
    }
}

// Las huellas guardadas (integridad de copias) también se trasladan por ruta,
// solo si el archivo no ha cambiado de tamaño ni de fecha.
struct SavedHash {
    std::string crc32, md5, sha1, computed_at;
    int64_t size = 0, mtime = 0;
};
using HashMap = std::unordered_map<std::string, SavedHash>;

bool table_exists(Catalog& cat, const char* name) {
    sqlite3_stmt* st = nullptr;
    sqlite3_prepare_v2(cat.handle(), "SELECT 1 FROM sqlite_master WHERE type='table' AND name=?", -1, &st, nullptr);
    sqlite3_bind_text(st, 1, name, -1, SQLITE_STATIC);
    bool ok = sqlite3_step(st) == SQLITE_ROW;
    sqlite3_finalize(st);
    return ok;
}

std::string col(sqlite3_stmt* st, int i) {
    auto p = sqlite3_column_text(st, i);
    return p ? reinterpret_cast<const char*>(p) : "";
}

HashMap save_hashes(Catalog& cat, int64_t unit_id, std::optional<int64_t> under) {
    HashMap out;
    if (!table_exists(cat, "file_hashes")) return out;
    std::unordered_map<int64_t, SavedHash> by_id;
    sqlite3_stmt* st = nullptr;
    sqlite3_prepare_v2(cat.handle(),
                       "SELECT h.entry_id,h.crc32,h.md5,h.sha1,h.size,h.mtime,h.computed_at FROM file_hashes h "
                       "JOIN entries e ON e.id=h.entry_id WHERE e.unit_id=?",
                       -1, &st, nullptr);
    sqlite3_bind_int64(st, 1, unit_id);
    while (sqlite3_step(st) == SQLITE_ROW)
        by_id[sqlite3_column_int64(st, 0)] = {col(st, 1), col(st, 2), col(st, 3), col(st, 6),
                                              sqlite3_column_int64(st, 4), sqlite3_column_int64(st, 5)};
    sqlite3_finalize(st);
    if (by_id.empty()) return out;
    for (auto& [path, e] : catalog_by_path(cat, unit_id, under))
        if (by_id.count(e.id)) out[path] = by_id[e.id];
    return out;
}

void restore_hashes(Catalog& cat, int64_t unit_id, std::optional<int64_t> under, const HashMap& saved) {
    if (saved.empty()) return;
    sqlite3_stmt* st = nullptr;
    sqlite3_prepare_v2(cat.handle(),
                       "INSERT OR REPLACE INTO file_hashes(entry_id,crc32,md5,sha1,size,mtime,computed_at) "
                       "VALUES(?,?,?,?,?,?,?)",
                       -1, &st, nullptr);
    for (auto& [path, e] : catalog_by_path(cat, unit_id, under)) {
        auto it = saved.find(path);
        if (it == saved.end() || e.is_dir || it->second.size != e.size || std::llabs(it->second.mtime - e.mtime) > 2) continue;
        const auto& h = it->second;
        sqlite3_bind_int64(st, 1, e.id);
        sqlite3_bind_text(st, 2, h.crc32.c_str(), -1, SQLITE_TRANSIENT);
        sqlite3_bind_text(st, 3, h.md5.c_str(), -1, SQLITE_TRANSIENT);
        sqlite3_bind_text(st, 4, h.sha1.c_str(), -1, SQLITE_TRANSIENT);
        sqlite3_bind_int64(st, 5, h.size);
        sqlite3_bind_int64(st, 6, h.mtime);
        sqlite3_bind_text(st, 7, h.computed_at.c_str(), -1, SQLITE_TRANSIENT);
        sqlite3_step(st);
        sqlite3_reset(st);
    }
    sqlite3_finalize(st);
}

// Lo que pone el usuario a cada carpeta o archivo (comentario, valoración y etiquetas)
// también se traslada por ruta al volver a leer la unidad.
struct SavedMarks {
    std::string comment;
    int rating = 0;
    std::vector<int64_t> tags;
};
using MarksMap = std::unordered_map<std::string, SavedMarks>;

MarksMap save_marks(Catalog& cat, int64_t unit_id, std::optional<int64_t> under) {
    MarksMap out;
    auto tags = cat.entry_tags_of_unit(unit_id);
    for (auto& [path, e] : catalog_by_path(cat, unit_id, under)) {
        auto it = tags.find(e.id);
        if (e.comment.empty() && e.rating == 0 && it == tags.end()) continue;
        SavedMarks m;
        m.comment = e.comment;
        m.rating = e.rating;
        if (it != tags.end()) m.tags = it->second;
        out[path] = std::move(m);
    }
    return out;
}

void restore_marks(Catalog& cat, int64_t unit_id, std::optional<int64_t> under, const MarksMap& saved) {
    if (saved.empty()) return;
    sqlite3_stmt* up = nullptr;
    sqlite3_prepare_v2(cat.handle(), "UPDATE entries SET comment=?,rating=? WHERE id=?", -1, &up, nullptr);
    sqlite3_stmt* tg = nullptr;
    sqlite3_prepare_v2(cat.handle(), "INSERT OR IGNORE INTO entry_tags(entry_id,tag_id) VALUES(?,?)", -1, &tg, nullptr);
    for (auto& [path, e] : catalog_by_path(cat, unit_id, under)) {
        auto it = saved.find(path);
        if (it == saved.end()) continue;
        const auto& m = it->second;
        sqlite3_bind_text(up, 1, m.comment.c_str(), -1, SQLITE_TRANSIENT);
        sqlite3_bind_int(up, 2, m.rating);
        sqlite3_bind_int64(up, 3, e.id);
        sqlite3_step(up);
        sqlite3_reset(up);
        for (int64_t t : m.tags) {
            sqlite3_bind_int64(tg, 1, e.id);
            sqlite3_bind_int64(tg, 2, t);
            sqlite3_step(tg);
            sqlite3_reset(tg);
        }
    }
    sqlite3_finalize(up);
    sqlite3_finalize(tg);
}

int64_t total_bytes(const ScanResult& s) {
    int64_t t = 0;
    for (auto& e : s.entries)
        if (!e.is_dir) t += e.size;
    return t;
}

}  // namespace

#ifdef _WIN32
// ¿Está conectada por USB, FireWire o un lector de tarjetas? (Los discos internos no.)
static bool es_externa(const std::string& raiz) {
    std::wstring dispositivo = L"\\\\.\\";
    dispositivo += static_cast<wchar_t>(raiz.empty() ? L'C' : raiz[0]);
    dispositivo += L':';
    HANDLE h = CreateFileW(dispositivo.c_str(), 0, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_EXISTING, 0,
                           nullptr);
    if (h == INVALID_HANDLE_VALUE) return false;
    bool externa = false;
    STORAGE_PROPERTY_QUERY q{};
    q.PropertyId = StorageDeviceProperty;
    q.QueryType = PropertyStandardQuery;
    unsigned char buf[1024] = {};
    DWORD n = 0;
    if (DeviceIoControl(h, IOCTL_STORAGE_QUERY_PROPERTY, &q, sizeof q, buf, sizeof buf, &n, nullptr)) {
        auto* d = reinterpret_cast<STORAGE_DEVICE_DESCRIPTOR*>(buf);
        externa = d->RemovableMedia || d->BusType == BusTypeUsb || d->BusType == BusType1394 ||
                  d->BusType == BusTypeSd || d->BusType == BusTypeMmc;
    }
    if (!externa) {
        STORAGE_HOTPLUG_INFO hp{};
        if (DeviceIoControl(h, IOCTL_STORAGE_GET_HOTPLUG_INFO, nullptr, 0, &hp, sizeof hp, &n, nullptr))
            externa = hp.DeviceHotplug || hp.MediaRemovable;
    }
    CloseHandle(h);
    return externa;
}
#endif

namespace {
std::mutex g_pistas_mutex;
std::vector<VolumeInfo> g_pistas;

struct DiscoVirtual {
    VolumeInfo volumen;
    mutable std::vector<ScannedEntry> entradas;
    VirtualLoader cargar;  // vacío = ya están
    mutable std::mutex m;
    mutable bool cargado = false;
    std::string arranque;  // primer sector de datos del disco (consolas: «SEGA SEGASATURN»…); vacío si no se leyó
    // Las entradas (leyéndolas si hace falta); nullptr si no se han podido leer o se ha cancelado.
    const std::vector<ScannedEntry>* lista(const std::function<bool(int64_t)>& progreso = {}) const {
        if (!cargar) return &entradas;
        std::lock_guard<std::mutex> lock(m);
        if (!cargado) {
            std::vector<ScannedEntry> v;
            if (!cargar(v, progreso)) return nullptr;
            entradas = std::move(v);
            cargado = true;
        }
        return &entradas;
    }
};
std::mutex g_virtuales_mutex;
std::map<std::string, std::shared_ptr<const DiscoVirtual>> g_virtuales;

// Disco virtual que contiene la ruta (y la ruta relativa dentro de él).
std::shared_ptr<const DiscoVirtual> disco_virtual(const std::string& path, std::string* rel = nullptr) {
    std::lock_guard<std::mutex> lock(g_virtuales_mutex);
    for (auto& [raiz, d] : g_virtuales) {
        if (path.compare(0, raiz.size(), raiz) != 0) continue;
        if (path.size() > raiz.size() && path[raiz.size()] != '/' && raiz.back() != '/') continue;
        if (rel) {
            std::string r = path.substr(raiz.size());
            while (!r.empty() && r.front() == '/') r.erase(r.begin());
            while (!r.empty() && r.back() == '/') r.pop_back();
            *rel = r;
        }
        return d;
    }
    return nullptr;
}
}  // namespace

namespace {
std::string tipo_carpeta_video(const std::string& nombre) {
    std::string n;
    for (char ch : nombre) n += static_cast<char>(std::toupper(static_cast<unsigned char>(ch)));
    if (n == "VIDEO_TS") return "dvd";
    if (n == "BDMV") return "bluray";
    if (n == "HVDVD_TS") return "hddvd";
    if (n == "MPEGAV" || n == "MPEG2" || n == "SVCD" || n == "VCD") return "vcd";
    return {};
}

bool es_archivo_video(const std::string& nombre) {
    static const char* ext[] = {"mkv", "avi", "mp4", "m4v", "mov", "wmv", "mpg", "mpeg", "vob", "ts", "m2ts", "mts",
                                "divx", "xvid", "ogm", "webm", "flv", "3gp", "rmvb", "asf"};
    const auto p = nombre.rfind('.');
    if (p == std::string::npos) return false;
    std::string e;
    for (char ch : nombre.substr(p + 1)) e += static_cast<char>(std::tolower(static_cast<unsigned char>(ch)));
    for (auto* x : ext)
        if (e == x) return true;
    return false;
}
}  // namespace

std::string video_disc_kind(const std::string& path) {
    std::string rel;
    bool archivos = false;
    if (auto d = disco_virtual(path, &rel)) {
        const std::string prefijo = rel.empty() ? "" : rel + "/";
        const auto* lista = d->lista();
        if (!lista) return "";
        for (auto& e : *lista) {
            if (e.rel_path.compare(0, prefijo.size(), prefijo) != 0) continue;
            const std::string r = e.rel_path.substr(prefijo.size());
            const auto barras = std::count(r.begin(), r.end(), '/');
            if (e.is_dir && barras == 0) {
                const auto t = tipo_carpeta_video(r);
                if (!t.empty()) return t;
            }
            if (!e.is_dir && barras <= 1 && es_archivo_video(r)) archivos = true;
        }
        return archivos ? "files" : "";
    }
    std::error_code ec;
    int vistos = 0;
    for (fs::recursive_directory_iterator it(from_utf8(path), fs::directory_options::skip_permission_denied, ec), fin;
         !ec && it != fin && vistos < 5000; it.increment(ec), ++vistos) {
        std::error_code e2;
        const std::string n = to_utf8(it->path().filename());
        if (it->is_directory(e2)) {
            if (it.depth() == 0) {
                const auto t = tipo_carpeta_video(n);
                if (!t.empty()) return t;
            }
            if (it.depth() >= 1) it.disable_recursion_pending();
        } else if (es_archivo_video(n)) {
            archivos = true;
        }
    }
    return archivos ? "files" : "";
}

void set_virtual_disc(const std::string& root, const VolumeInfo& volume, const std::vector<ScannedEntry>& entries,
                      const std::string& boot) {
    auto d = std::make_shared<DiscoVirtual>();
    d->arranque = boot;
    d->volumen = volume;
    d->volumen.root = root;
    d->entradas = entries;
    std::lock_guard<std::mutex> lock(g_virtuales_mutex);
    g_virtuales[root] = std::move(d);
}

void set_virtual_disc_lazy(const std::string& root, const VolumeInfo& volume, VirtualLoader load) {
    auto d = std::make_shared<DiscoVirtual>();
    d->volumen = volume;
    d->volumen.root = root;
    d->cargar = std::move(load);
    std::lock_guard<std::mutex> lock(g_virtuales_mutex);
    g_virtuales[root] = std::move(d);
}

bool list_virtual_dir(const std::string& path, std::vector<ScannedEntry>& out) {
    std::string rel;
    auto d = disco_virtual(path, &rel);
    if (!d) return false;
    out.clear();
    const auto* lista = d->lista();
    if (!lista) return true;
    const std::string prefijo = rel.empty() ? "" : rel + "/";
    for (auto& e : *lista) {
        if (e.rel_path.compare(0, prefijo.size(), prefijo) != 0) continue;
        const std::string r = e.rel_path.substr(prefijo.size());
        if (r.empty() || r.find('/') != std::string::npos) continue;
        ScannedEntry x = e;
        x.rel_path = r;
        out.push_back(std::move(x));
    }
    return true;
}

namespace {
std::string mayus(std::string s) {
    for (auto& c : s) c = static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
    return s;
}

// «SLES_012.34» (archivo de arranque de PlayStation 1 y 2) → «SLES-01234»; "" si no lo parece.
std::string serie_playstation(const std::string& nombre) {
    const std::string n = mayus(nombre);
    if (n.size() != 11 || n[4] != '_' || n[8] != '.') return {};
    for (int i = 0; i < 4; ++i)
        if (n[i] < 'A' || n[i] > 'Z') return {};
    for (int i : {5, 6, 7, 9, 10})
        if (n[i] < '0' || n[i] > '9') return {};
    return n.substr(0, 4) + "-" + n.substr(5, 3) + n.substr(9, 2);
}

std::string texto_sector(const std::string& s, size_t ini, size_t n) {
    if (s.size() < ini + n) return {};
    std::string r = s.substr(ini, n);
    for (auto& c : r)
        if (static_cast<unsigned char>(c) < 32 || static_cast<unsigned char>(c) > 126) c = ' ';
    while (!r.empty() && r.back() == ' ') r.pop_back();
    while (!r.empty() && r.front() == ' ') r.erase(r.begin());
    return r;
}

// Por el primer sector (las consolas de Sega, 3DO, GameCube y Wii lo marcan ahí): "Plataforma|serie" o "".
std::string juego_por_arranque(const std::string& s) {
    auto empieza = [&](const char* m) { return s.compare(0, std::strlen(m), m) == 0; };
    if (empieza("SEGA SEGASATURN")) return "Saturn|" + texto_sector(s, 0x20, 10);
    if (empieza("SEGADISCSYSTEM") || empieza("SEGABOOTDISC")) return "Mega-CD|" + texto_sector(s, 0x180, 14);
    if (empieza("SEGA SEGAKATANA")) return "Dreamcast|" + texto_sector(s, 0x40, 10);
    if (s.size() >= 7 && static_cast<unsigned char>(s[0]) == 1 && s.compare(1, 5, "ZZZZZ") == 0 &&
        static_cast<unsigned char>(s[6]) == 1)
        return "3DO|";
    auto be32 = [&](size_t i) {
        return s.size() < i + 4 ? 0u
                                : (static_cast<uint32_t>(static_cast<unsigned char>(s[i])) << 24) |
                                      (static_cast<uint32_t>(static_cast<unsigned char>(s[i + 1])) << 16) |
                                      (static_cast<uint32_t>(static_cast<unsigned char>(s[i + 2])) << 8) |
                                      static_cast<unsigned char>(s[i + 3]);
    };
    if (be32(0x1C) == 0xC2339F3Du) return "GameCube|" + texto_sector(s, 0, 6);
    if (be32(0x18) == 0x5D1C9EA3u) return "Wii|" + texto_sector(s, 0, 6);
    return {};
}
}  // namespace

std::string game_disc_kind(const std::string& path) {
    // Nombres del primer nivel (y si hay archivos .IRX en cualquier sitio: módulos de PlayStation 2).
    std::vector<std::string> raiz;
    bool irx = false, dvd = false, exe = false, optico = false;
    std::string arranque;
    std::string rel;
    if (auto d = disco_virtual(path, &rel)) {
        if (rel.empty()) arranque = d->arranque;
        dvd = d->volumen.media_type == 2 || d->volumen.media_type == 7;
        optico = d->volumen.media_type == 1 || dvd;
        const std::string prefijo = rel.empty() ? "" : rel + "/";
        const auto* lista = d->lista();
        if (lista) {
            for (auto& e : *lista) {
                if (e.rel_path.compare(0, prefijo.size(), prefijo) != 0) continue;
                const std::string r = e.rel_path.substr(prefijo.size());
                if (r.find('/') == std::string::npos) raiz.push_back(mayus(r));
                if (!e.is_dir && r.size() > 4 && mayus(r.substr(r.size() - 4)) == ".IRX") irx = true;
                if (!e.is_dir && r.size() > 4 && mayus(r.substr(r.size() - 4)) == ".EXE" &&
                    std::count(r.begin(), r.end(), '/') <= 2)
                    exe = true;
            }
        }
    } else {
        std::error_code ec;
        const auto v = volume_of(path);
        dvd = v.media_type == 2 || v.media_type == 7;
        optico = v.media_type == 1 || dvd;
        int vistos = 0;
        for (fs::recursive_directory_iterator it(from_utf8(path), fs::directory_options::skip_permission_denied, ec),
             fin;
             !ec && it != fin && vistos < 3000; it.increment(ec), ++vistos) {
            const std::string n = mayus(to_utf8(it->path().filename()));
            if (it.depth() == 0) raiz.push_back(n);
            if (n.size() > 4 && n.substr(n.size() - 4) == ".IRX") irx = true;
            if (n.size() > 4 && n.substr(n.size() - 4) == ".EXE" && it.depth() <= 2) exe = true;
            std::error_code e2;
            if (it.depth() >= 2 && it->is_directory(e2)) it.disable_recursion_pending();
        }
    }
    if (!arranque.empty()) {
        const std::string r = juego_por_arranque(arranque);
        if (!r.empty()) return r;
    }
    auto hay = [&](const char* n) { return std::find(raiz.begin(), raiz.end(), n) != raiz.end(); };
    if (hay("PS3_GAME") || hay("PS3_DISC.SFB")) return "PlayStation 3|";
    if (hay("PSP_GAME") || hay("UMD_DATA.BIN")) return "PSP|";
    if (hay("SYSTEM.CNF")) {
        std::string serie;
        for (auto& n : raiz)
            if (serie.empty()) serie = serie_playstation(n);
        return std::string(dvd || irx ? "PlayStation 2" : "PlayStation") + "|" + serie;
    }
    if (hay("IPL.TXT")) return "Neo Geo|";
    // CD o DVD de datos con programas (.exe en los tres primeros niveles) y sin película: juego de PC (pedido por el
    // usuario el 26/12/2026; un disco de programas también cae aquí, y se puede cambiar de grupo al añadirlo).
    if (optico && exe && !hay("VIDEO_TS") && !hay("BDMV")) return "PC|";
    return {};
}

void remove_virtual_disc(const std::string& root) {
    std::lock_guard<std::mutex> lock(g_virtuales_mutex);
    g_virtuales.erase(root);
}

void replace_volume_hints(const std::vector<VolumeInfo>& hints) {
    std::lock_guard<std::mutex> lock(g_pistas_mutex);
    g_pistas = hints;
}

VolumeInfo volume_of(const std::string& path) {
    if (auto d = disco_virtual(path)) return d->volumen;
#ifndef _WIN32
    {
        // Lo que dio el sistema (Android) manda sobre lo que se pueda adivinar aquí.
        std::lock_guard<std::mutex> lock(g_pistas_mutex);
        const VolumeInfo* mejor = nullptr;
        for (const auto& h : g_pistas) {
            const std::string& r = h.root;
            if (r.empty() || path.compare(0, r.size(), r) != 0) continue;
            if (path.size() > r.size() && path[r.size()] != '/' && r.back() != '/') continue;
            if (!mejor || r.size() > mejor->root.size()) mejor = &h;
        }
        if (mejor) {
            VolumeInfo v = *mejor;
            struct statvfs sv {};
            if (::statvfs(v.root.c_str(), &sv) == 0) {
                if (v.capacity == 0) v.capacity = static_cast<int64_t>(sv.f_blocks) * static_cast<int64_t>(sv.f_frsize);
                if (v.free_space == 0)
                    v.free_space = static_cast<int64_t>(sv.f_bavail) * static_cast<int64_t>(sv.f_frsize);
                if (v.serial.empty()) {
                    char buf[24];
                    std::snprintf(buf, sizeof buf, "%016llX", static_cast<unsigned long long>(sv.f_fsid));
                    v.serial = buf;
                }
            }
            return v;
        }
    }
#endif
    VolumeInfo v;
    fs::path p = from_utf8(path);
    std::error_code ec;
    p = fs::absolute(p, ec);
#ifdef _WIN32
    // Un lector vacío no debe abrir la ventana «No hay ningún disco en la unidad».
    DWORD modo_anterior = 0;
    SetThreadErrorMode(SEM_FAILCRITICALERRORS | SEM_NOOPENFILEERRORBOX, &modo_anterior);
    struct Restaurar {
        DWORD m;
        ~Restaurar() { SetThreadErrorMode(m, nullptr); }
    } restaurar{modo_anterior};
    std::wstring wp = p.wstring();
    wchar_t root[MAX_PATH] = {};
    if (GetVolumePathNameW(wp.c_str(), root, MAX_PATH)) {
        v.root = to_utf8(fs::path(root));
        wchar_t label[MAX_PATH + 1] = {}, fsname[MAX_PATH + 1] = {};
        DWORD serial = 0, maxlen = 0, flags = 0;
        if (GetVolumeInformationW(root, label, MAX_PATH, &serial, &maxlen, &flags, fsname, MAX_PATH)) {
            v.label = to_utf8(fs::path(label));
            v.filesystem = to_utf8(fs::path(fsname));
            char buf[16];
            std::snprintf(buf, sizeof buf, "%08X", static_cast<unsigned>(serial));
            v.serial = buf;
        }
        ULARGE_INTEGER avail{}, total{}, freeb{};
        if (GetDiskFreeSpaceExW(root, &avail, &total, &freeb)) {
            v.capacity = static_cast<int64_t>(total.QuadPart);
            v.free_space = static_cast<int64_t>(freeb.QuadPart);
        }
        switch (GetDriveTypeW(root)) {
            case DRIVE_CDROM: {
                v.media_type = v.capacity > 900000000 ? 2 : 1;  // más de 900 MB: DVD
                // Audio CD o CD mixto: según las pistas de su tabla de contenidos.
                auto toc = read_toc(v.root);
                bool audio = false, datos = false;
                for (auto& t : toc)
                    if (t.track != 0xAA) (t.data ? datos : audio) = true;
                if (audio) v.media_type = datos ? 6 : 5;
                break;
            }
            case DRIVE_REMOVABLE: v.media_type = 3; break;
            case DRIVE_FIXED: v.media_type = 4; break;  // también los discos USB externos
            default: break;
        }
        if (v.media_type == 3 || v.media_type == 4) v.external = es_externa(v.root);
    }
#else
    // Raíz = punto de montaje: subir mientras no cambie el dispositivo.
    fs::path cur = p;
    struct stat st0 {};
    if (::stat(cur.c_str(), &st0) == 0) {
        while (cur.has_parent_path() && cur.parent_path() != cur) {
            struct stat stp {};
            if (::stat(cur.parent_path().c_str(), &stp) != 0 || stp.st_dev != st0.st_dev) break;
            cur = cur.parent_path();
        }
    }
    v.root = to_utf8(cur);
    v.label = cur.has_filename() ? to_utf8(cur.filename()) : "/";
    {
        // Lo montado por el escritorio (/media, /run/media) suele ser extraíble.
        const std::string r = to_utf8(cur);
        v.media_type = (r.rfind("/media/", 0) == 0 || r.rfind("/run/media/", 0) == 0) ? 3 : 4;
        v.external = v.media_type == 3;
    }
    struct statvfs sv {};
    if (::statvfs(cur.c_str(), &sv) == 0) {
        v.capacity = static_cast<int64_t>(sv.f_blocks) * static_cast<int64_t>(sv.f_frsize);
        v.free_space = static_cast<int64_t>(sv.f_bavail) * static_cast<int64_t>(sv.f_frsize);
        char buf[24];
        std::snprintf(buf, sizeof buf, "%016llX", static_cast<unsigned long long>(sv.f_fsid));
        v.serial = buf;
    }
#endif
    return v;
}

namespace {

std::string lower_ascii(std::string s) {
    for (auto& c : s) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
    return s;
}

}  // namespace

bool is_system_folder(const std::string& name) {
    static const char* names[] = {"system volume information", "$recycle.bin", "recycler", "recycled",
                                  "$windows.~bt", "$windows.~ws", "$sysreset", "$winreagent",
                                  ".trashes", ".spotlight-v100", ".fseventsd", ".temporaryitems", "lost.dir"};
    const auto n = lower_ascii(name);
    for (auto* x : names)
        if (n == x) return true;
    return false;
}

// La carpeta está entre las elegidas a mano (o es parte del camino a una de ellas).
static bool chosen_by_name(const std::vector<std::string>& only, const std::string& name) {
    const auto n = lower_ascii(name);
    for (auto o : only) {
        for (auto& ch : o)
            if (ch == '\\') ch = '/';
        while (!o.empty() && o.front() == '/') o.erase(o.begin());
        o = lower_ascii(o);
        if (o == n || o.rfind(n + "/", 0) == 0) return true;
    }
    return false;
}

// Pistas de un CD de audio (o la parte de audio de un CD mixto) según su TOC, en lugar de los .cda de Windows.
static std::vector<ScannedEntry> pistas_de_audio(const ScanResult& r, const ScanOptions& opt) {
    std::vector<ScannedEntry> pistas;
    if (!((r.volume.media_type == 5 || r.volume.media_type == 6) && r.source_path.empty())) return pistas;
    char nombre[32], windows[32];
    // Pistas elegidas: Windows las muestra como «Track01.cda»; en el catálogo son «Pista 01».
    auto elegida = [&](int n) {
        if (opt.only.empty()) return true;
        std::snprintf(nombre, sizeof nombre, "pista %02d", n);
        std::snprintf(windows, sizeof windows, "track%02d.cda", n);
        for (auto o : opt.only) {
            for (auto& ch : o) ch = static_cast<char>(std::tolower(static_cast<unsigned char>(ch)));
            while (!o.empty() && (o.front() == '/' || o.front() == '\\')) o.erase(o.begin());
            if (o == nombre || o == windows || o == "pistas de audio") return true;
        }
        return false;
    };
    for (auto& a : audio_tracks_from_toc(read_toc(r.volume.root))) {
        if (!elegida(a.number)) continue;
        ScannedEntry se;
        std::snprintf(nombre, sizeof nombre, "Pista %02d", a.number);
        se.rel_path = nombre;
        se.size = a.bytes();
        se.duration_ms = a.duration_ms();
        se.ext = "cda";
        pistas.push_back(std::move(se));
    }
    return pistas;
}

// Carpetas antes que su contenido (orden estable para insertar).
static void carpetas_primero(std::vector<ScannedEntry>& v) {
    std::stable_sort(v.begin(), v.end(), [](const ScannedEntry& a, const ScannedEntry& b) {
        auto da = std::count(a.rel_path.begin(), a.rel_path.end(), '/');
        auto db = std::count(b.rel_path.begin(), b.rel_path.end(), '/');
        return da < db;
    });
}

static void anadir_pistas(ScanResult& r, std::vector<ScannedEntry>& pistas) {
    if (pistas.empty()) return;
    ScannedEntry carpeta;
    carpeta.rel_path = "Pistas de audio";
    carpeta.is_dir = true;
    carpeta.attr = 16;
    r.entries.push_back(carpeta);
    for (auto& p : pistas) {
        p.rel_path = carpeta.rel_path + "/" + p.rel_path;
        r.entries.push_back(std::move(p));
    }
}

static std::vector<std::string> carpetas_elegidas(const ScanOptions& opt, ScanResult& r) {
    std::vector<std::string> only;
    for (auto o : opt.only) {
        for (auto& ch : o)
            if (ch == '\\') ch = '/';
        while (!o.empty() && o.back() == '/') o.pop_back();
        while (!o.empty() && o.front() == '/') o.erase(o.begin());
        if (!o.empty()) only.push_back(o);
    }
    std::sort(only.begin(), only.end());
    only.erase(std::unique(only.begin(), only.end()), only.end());
    for (auto& o : only) r.only_paths += (r.only_paths.empty() ? "" : "\n") + o;
    return only;
}

// Disco leído por otro camino (lector USB en Android): se copia de lo ya leído, con las mismas reglas que scan.
static ScanResult scan_virtual(const DiscoVirtual& d, ScanResult& r, const ScanOptions& opt) {
    std::vector<ScannedEntry> pistas = pistas_de_audio(r, opt);
    if (r.volume.media_type == 5) {
        r.entries = std::move(pistas);
        for (auto o : opt.only) r.only_paths += (r.only_paths.empty() ? "" : "\n") + o;
        return r;
    }
    const std::vector<std::string> only = carpetas_elegidas(opt, r);
    const std::string prefijo = r.source_path.empty() ? "" : r.source_path + "/";
    int64_t count = 0;
    const auto* lista = d.lista([&](int64_t n) { return !opt.progress || opt.progress(n, ""); });
    if (!lista) throw std::runtime_error(opt.progress ? "Lectura cancelada." : tr("No se ha podido leer la unidad."));
    for (const auto& e : *lista) {
        if (!prefijo.empty() && e.rel_path.compare(0, prefijo.size(), prefijo) != 0) continue;
        ScannedEntry se = e;
        se.rel_path = e.rel_path.substr(prefijo.size());
        if (se.rel_path.empty()) continue;
        const auto barra = se.rel_path.find('/');
        const std::string primero = se.rel_path.substr(0, barra);
        if (!opt.include_system && is_system_folder(primero) && !chosen_by_name(opt.only, primero) &&
            (barra != std::string::npos || se.is_dir))
            continue;
        if (opt.folders_only && !se.is_dir) continue;
        if (!only.empty()) {
            bool inside = false, ancestor = false;
            for (auto& o : only) {
                if (se.rel_path == o || se.rel_path.rfind(o + "/", 0) == 0) inside = true;
                else if (o.rfind(se.rel_path + "/", 0) == 0) ancestor = true;
            }
            if (!inside && !(ancestor && se.is_dir)) continue;
        }
        r.entries.push_back(std::move(se));
        if (opt.progress && (++count % 100 == 0) && !opt.progress(count, r.entries.back().rel_path)) break;
    }
    anadir_pistas(r, pistas);
    carpetas_primero(r.entries);
    return r;
}

// La unidad se desconectó durante la lectura (lector USB sin bastante corriente, cable…) o el disco tiene zonas que
// no se leen: lo leído está incompleto y no debe pasar al catálogo (portable n276, punto 28: un CD de juego leído en
// Windows con 200 de sus 357 archivos y luego, al actualizar, con 135).
static void comprobar_lectura_completa(const ScanResult& r, const fs::path& base) {
    const int t = r.volume.media_type;
    const bool optico = t == 1 || t == 2 || t == 5 || t == 6 || t == 7;
    if (r.errors == 0 && !optico) return;
    std::error_code ec;
    const VolumeInfo ahora = volume_of(r.volume.root);
    const bool sigue = fs::exists(base, ec) && !ec && ahora.serial == r.volume.serial;
    if (!sigue)
        throw std::runtime_error(
            tr("La unidad se ha desconectado durante la lectura (si es un lector o un disco por USB, seguramente le "
               "falta corriente). No se ha cambiado el catálogo. Conéctala a un hub USB con alimentación propia o con "
               "un cable en Y y vuelve a intentarlo."));
    if (optico && r.errors > 0)
        throw std::runtime_error(
            trf("No se ha podido leer todo el disco ({0} errores de lectura). No se ha cambiado el catálogo. Limpia "
                "el disco y vuelve a intentarlo.",
                {std::to_string(r.errors)}));
}

ScanResult scan(const std::string& path, const ScanOptions& opt) {
    ScanResult r;
    r.volume = volume_of(path);
    std::string rel_virtual;
    auto virtual_ = disco_virtual(path, &rel_virtual);
    if (virtual_) {
        r.source_path = rel_virtual;
        return scan_virtual(*virtual_, r, opt);
    }
    fs::path base = fs::absolute(from_utf8(path));
    fs::path root = from_utf8(r.volume.root);
    std::error_code ec;
    fs::path rel = fs::relative(base, root, ec);
    r.source_path = (ec || rel == ".") ? "" : to_utf8(rel);
    if (!r.source_path.empty()) {
        for (auto& ch : r.source_path)
            if (ch == '\\') ch = '/';
    }

    // Audio CD (o la parte de audio de un CD mixto): las pistas, con su duración, en vez de los
    // archivos .cda que muestra Windows (accesos de 44 bytes que no dicen nada).
    std::vector<ScannedEntry> pistas;
    if ((r.volume.media_type == 5 || r.volume.media_type == 6) && r.source_path.empty()) {
        char nombre[32], windows[32];
        // Pistas elegidas: Windows las muestra como «Track01.cda»; en el catálogo son «Pista 01».
        auto elegida = [&](int n) {
            if (opt.only.empty()) return true;
            std::snprintf(nombre, sizeof nombre, "pista %02d", n);
            std::snprintf(windows, sizeof windows, "track%02d.cda", n);
            for (auto o : opt.only) {
                for (auto& ch : o) ch = static_cast<char>(std::tolower(static_cast<unsigned char>(ch)));
                while (!o.empty() && (o.front() == '/' || o.front() == '\\')) o.erase(o.begin());
                if (o == nombre || o == windows || o == "pistas de audio") return true;
            }
            return false;
        };
        for (auto& a : audio_tracks_from_toc(read_toc(r.volume.root))) {
            if (!elegida(a.number)) continue;
            ScannedEntry se;
            std::snprintf(nombre, sizeof nombre, "Pista %02d", a.number);
            se.rel_path = nombre;
            se.size = a.bytes();
            se.duration_ms = a.duration_ms();
            se.ext = "cda";
            pistas.push_back(std::move(se));
        }
    }
    if (r.volume.media_type == 5) {
        r.entries = std::move(pistas);
        for (auto o : opt.only) r.only_paths += (r.only_paths.empty() ? "" : "\n") + o;
        if (!r.entries.empty() || !opt.only.empty()) return r;
    }

    auto it = fs::recursive_directory_iterator(base, fs::directory_options::skip_permission_denied, ec);
    if (ec) {
        ++r.errors;
        return r;
    }
    // Carpetas elegidas, normalizadas ("A/B", sin barras al principio ni al final).
    std::vector<std::string> only;
    for (auto o : opt.only) {
        for (auto& ch : o)
            if (ch == '\\') ch = '/';
        while (!o.empty() && o.back() == '/') o.pop_back();
        while (!o.empty() && o.front() == '/') o.erase(o.begin());
        if (!o.empty()) only.push_back(o);
    }
    std::sort(only.begin(), only.end());
    only.erase(std::unique(only.begin(), only.end()), only.end());
    for (auto& o : only) r.only_paths += (r.only_paths.empty() ? "" : "\n") + o;

    int64_t count = 0;
    bool cancelada = false;
    for (auto end = fs::recursive_directory_iterator(); it != end; it.increment(ec)) {
        if (ec) {
            ++r.errors;
            ec.clear();
            continue;
        }
        const auto& de = *it;
        std::error_code e2;
        bool is_dir = de.is_directory(e2);
        if (de.is_symlink(e2)) {
            if (is_dir) it.disable_recursion_pending();
            continue;  // no seguir enlaces: evita bucles y duplicados
        }
        if (is_dir && !opt.include_system && it.depth() == 0 && is_system_folder(to_utf8(de.path().filename())) &&
            !chosen_by_name(opt.only, to_utf8(de.path().filename()))) {
            it.disable_recursion_pending();
            continue;
        }
        if (opt.folders_only && !is_dir) continue;
        ScannedEntry se;
        se.rel_path = to_utf8(fs::relative(de.path(), base, e2));
        if (e2 || se.rel_path.empty()) se.rel_path = to_utf8(de.path().filename());
        for (auto& ch : se.rel_path)
            if (ch == '\\') ch = '/';
        if (!only.empty()) {
            bool inside = false, ancestor = false;
            for (auto& o : only) {
                if (se.rel_path == o || se.rel_path.rfind(o + "/", 0) == 0) inside = true;
                else if (o.rfind(se.rel_path + "/", 0) == 0) ancestor = true;
            }
            if (!inside && !(ancestor && is_dir)) {
                if (is_dir) it.disable_recursion_pending();
                continue;
            }
        }
        se.is_dir = is_dir;
        if (!is_dir) {
            auto sz = de.file_size(e2);
            se.size = e2 ? 0 : static_cast<int64_t>(sz);
            if (e2) ++r.errors;
            if (opt.media) {
                auto ext = extension_of(to_utf8(de.path().filename()));
                if (is_media_ext(ext)) {
                    auto m = read_media(de.path(), ext, se.size, opt.media);
                    se.duration_ms = m.duration_ms;
                    se.media = media_to_string(m);
                }
            }
        }
        auto t = de.last_write_time(e2);
        se.mtime = e2 ? 0 : to_unix(t);
        if (!se.rel_path.empty() && se.rel_path.find("/.") != std::string::npos) se.attr |= 2;  // oculto (Unix)
        if (!se.rel_path.empty() && se.rel_path[0] == '.') se.attr |= 2;
        if (is_dir) se.attr |= 16;
        r.entries.push_back(std::move(se));
        if (opt.progress && (++count % 100 == 0) && !opt.progress(count, r.entries.back().rel_path)) {
            cancelada = true;
            break;
        }
    }
    // Un fallo al pasar a la siguiente carpeta deja el recorrido terminado (sin pasar por el bucle).
    if (ec) ++r.errors;
    if (!cancelada) comprobar_lectura_completa(r, base);
    // CD mixto: las pistas de audio en una carpeta aparte.
    if (!pistas.empty()) {
        ScannedEntry carpeta;
        carpeta.rel_path = "Pistas de audio";
        carpeta.is_dir = true;
        carpeta.attr = 16;
        r.entries.push_back(carpeta);
        for (auto& p : pistas) {
            p.rel_path = carpeta.rel_path + "/" + p.rel_path;
            r.entries.push_back(std::move(p));
        }
    }
    // Carpetas antes que su contenido (orden estable para insertar).
    std::stable_sort(r.entries.begin(), r.entries.end(), [](const ScannedEntry& a, const ScannedEntry& b) {
        auto da = std::count(a.rel_path.begin(), a.rel_path.end(), '/');
        auto db = std::count(b.rel_path.begin(), b.rel_path.end(), '/');
        return da < db;
    });
    return r;
}

int64_t find_matching_unit(Catalog& cat, const ScanResult& s) {
    if (s.volume.serial.empty()) return 0;
    for (auto& u : cat.units())
        if (u.serial == s.volume.serial && u.source_path == s.source_path && u.only_paths == s.only_paths) return u.id;
    return 0;
}

std::vector<Unit> units_on_same_volume(Catalog& cat, const ScanResult& s) {
    std::vector<Unit> out;
    if (s.volume.serial.empty()) return out;
    for (auto& u : cat.units())
        if (u.serial == s.volume.serial && u.source_path != s.source_path) out.push_back(u);
    return out;
}

int64_t add_scan_as_unit(Catalog& cat, const ScanResult& s, const std::string& name,
                         std::optional<int64_t> group_id, const std::string& description) {
    cat.begin();
    try {
        Unit u;
        u.name = name;
        u.label = s.volume.label;
        u.serial = s.volume.serial;
        u.filesystem = s.volume.filesystem;
        u.media_type = s.volume.media_type;
        u.source_path = s.source_path;
        u.only_paths = s.only_paths;
        u.capacity = s.volume.capacity;
        u.free_space = s.volume.free_space;
        u.used = total_bytes(s);
        u.cataloged_at = u.modified_at = now_iso();
        u.description = description;
        int64_t id = cat.add_unit(u);
        if (group_id) cat.add_unit_to_group(id, *group_id);
        insert_scan(cat, id, s, std::nullopt);
        cat.commit();
        return id;
    } catch (...) {
        cat.rollback();
        throw;
    }
}

UpdatePlan plan_update(Catalog& cat, int64_t unit_id, const ScanResult& s) {
    UpdatePlan plan;
    plan.unit_id = unit_id;
    auto existing = catalog_by_path(cat, unit_id);
    plan.before_total = static_cast<int64_t>(existing.size());
    plan.after_total = static_cast<int64_t>(s.entries.size());
    std::unordered_map<std::string, const ScannedEntry*> now;
    for (auto& e : s.entries) now[e.rel_path] = &e;
    for (auto& [p, se] : now) {
        auto it = existing.find(p);
        if (it == existing.end()) ++plan.added;
        else if (!se->is_dir && (it->second.size != se->size || std::llabs(it->second.mtime - se->mtime) > 2)) ++plan.modified;
        else ++plan.unchanged;
    }
    for (auto& [p, e] : existing)
        if (!now.count(p)) ++plan.removed;

    auto u = cat.unit(unit_id);
    if (u && u->source_path != s.source_path) {
        plan.scope_mismatch = true;
        plan.warning = trf("La entrada «{0}» se catalogó desde «{1}», pero ahora se ha leído «{2}».",
                           {u->name, u->source_path.empty() ? std::string(tr("la unidad completa")) : u->source_path,
                            s.source_path.empty() ? std::string(tr("la unidad completa")) : s.source_path});
    }
    // Aviso de sustitución desproporcionada (el fallo típico de CD Bank).
    if (plan.before_total > 0 && plan.removed > plan.before_total / 2) {
        if (!plan.warning.empty()) plan.warning += " ";
        plan.warning += trf("Vas a sustituir {0} elementos por {1}. ¿Seguro?",
                            {group_thousands(plan.before_total), group_thousands(plan.after_total)});
    }
    return plan;
}

UnitComparison compare_with_catalog(Catalog& cat, int64_t unit_id, const ScanResult& s) {
    auto u = cat.unit(unit_id);
    if (!u) throw std::runtime_error(tr("La unidad no existe en el catálogo."));
    UnitComparison r;
    auto existing = catalog_by_path(cat, unit_id);
    std::unordered_map<std::string, const ScannedEntry*> now;
    for (auto& e : s.entries) now[e.rel_path] = &e;
    for (auto& [p, se] : now) {
        auto it = existing.find(p);
        ComparedItem c;
        c.path = p;
        c.is_dir = se->is_dir;
        c.size_now = se->size;
        c.mtime_now = se->mtime;
        if (it == existing.end()) {
            r.added.push_back(std::move(c));
            continue;
        }
        const Entry& e = it->second;
        c.size_before = e.size;
        c.mtime_before = e.mtime;
        const int64_t dt = e.mtime > se->mtime ? e.mtime - se->mtime : se->mtime - e.mtime;
        if (!se->is_dir && !e.is_dir && (e.size != se->size || dt > 2)) {
            r.changed.push_back(std::move(c));
        } else if (se->is_dir != e.is_dir) {
            // Donde había una carpeta ahora hay un archivo (o al revés): se quitó uno y se puso otro.
            ComparedItem antes = c;
            antes.is_dir = e.is_dir;
            antes.size_now = antes.mtime_now = 0;
            r.removed.push_back(std::move(antes));
            c.size_before = c.mtime_before = 0;
            r.added.push_back(std::move(c));
        } else {
            ++r.unchanged;
            if (!e.is_dir) r.unchanged_bytes += e.size;
            r.same.push_back(std::move(c));
        }
    }
    for (auto& [p, e] : existing) {
        if (now.count(p)) continue;
        ComparedItem c;
        c.path = p;
        c.is_dir = e.is_dir;
        c.size_before = e.size;
        c.mtime_before = e.mtime;
        r.removed.push_back(std::move(c));
    }
    auto by_path = [](const ComparedItem& a, const ComparedItem& b) { return a.path < b.path; };
    std::sort(r.added.begin(), r.added.end(), by_path);
    std::sort(r.removed.begin(), r.removed.end(), by_path);
    std::sort(r.changed.begin(), r.changed.end(), by_path);
    std::sort(r.same.begin(), r.same.end(), by_path);
    if (u->source_path != s.source_path) {
        r.scope_mismatch = true;
        r.warning = trf("La unidad «{0}» se catalogó desde «{1}», pero ahora se ha leído «{2}».",
                        {u->name, u->source_path.empty() ? std::string(tr("la unidad completa")) : u->source_path,
                         s.source_path.empty() ? std::string(tr("la unidad completa")) : s.source_path});
    }
    return r;
}

void apply_update(Catalog& cat, int64_t unit_id, const ScanResult& s) {
    cat.begin();
    try {
        auto aliases = save_aliases(cat, unit_id, std::nullopt);
        auto hashes = save_hashes(cat, unit_id, std::nullopt);
        auto marks = save_marks(cat, unit_id, std::nullopt);
        std::vector<int64_t> ids;
        for (auto& e : cat.unit_entries(unit_id)) ids.push_back(e.id);
        cat.delete_entries(ids);
        insert_scan(cat, unit_id, s, std::nullopt);
        restore_aliases(cat, unit_id, std::nullopt, aliases);
        restore_hashes(cat, unit_id, std::nullopt, hashes);
        restore_marks(cat, unit_id, std::nullopt, marks);
        cat.update_unit_space(unit_id, total_bytes(s), s.volume.free_space, s.volume.capacity, now_iso());
        cat.set_media_type_if_unknown(unit_id, s.volume.media_type);
        cat.commit();
    } catch (...) {
        cat.rollback();
        throw;
    }
}

void update_subfolder(Catalog& cat, int64_t unit_id, int64_t folder_entry_id, const ScanResult& s) {
    cat.begin();
    try {
        auto aliases = save_aliases(cat, unit_id, folder_entry_id);
        auto hashes = save_hashes(cat, unit_id, folder_entry_id);
        auto marks = save_marks(cat, unit_id, folder_entry_id);
        auto ids = cat.subtree_ids(folder_entry_id);
        ids.erase(std::remove(ids.begin(), ids.end(), folder_entry_id), ids.end());  // la carpeta se conserva
        cat.delete_entries(ids);
        insert_scan(cat, unit_id, s, folder_entry_id);
        restore_aliases(cat, unit_id, folder_entry_id, aliases);
        restore_hashes(cat, unit_id, folder_entry_id, hashes);
        restore_marks(cat, unit_id, folder_entry_id, marks);
        int64_t used = 0;
        for (auto& e : cat.unit_entries(unit_id))
            if (!e.is_dir) used += e.size;
        cat.update_unit_space(unit_id, used, s.volume.free_space, s.volume.capacity, now_iso());
        cat.set_media_type_if_unknown(unit_id, s.volume.media_type);
        cat.commit();
    } catch (...) {
        cat.rollback();
        throw;
    }
}

}  // namespace totalteca
