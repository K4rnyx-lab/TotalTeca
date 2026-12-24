// TotalTeca 2026 – análisis del catálogo: duplicados, comparación de unidades,
// álbumes incompletos, planificador de copias y espacio libre.
#include "totalteca/analysis.hpp"
#include "totalteca/idioma.hpp"

#include <sqlite3.h>

#include <algorithm>
#include <cctype>
#include <cmath>
#include <cstdint>
#include <iterator>
#include <map>
#include <stdexcept>
#include <tuple>
#include <unordered_map>
#include <unordered_set>
#include <utility>

namespace totalteca {

namespace {

struct Stmt {
    sqlite3_stmt* s = nullptr;
    Stmt(sqlite3* db, const std::string& sql) {
        if (sqlite3_prepare_v2(db, sql.c_str(), -1, &s, nullptr) != SQLITE_OK)
            throw std::runtime_error(std::string("SQL: ") + sqlite3_errmsg(db) + " — " + sql);
    }
    ~Stmt() { sqlite3_finalize(s); }
    Stmt(const Stmt&) = delete;
    Stmt& operator=(const Stmt&) = delete;
    void text(int i, const std::string& v) { sqlite3_bind_text(s, i, v.c_str(), static_cast<int>(v.size()), SQLITE_TRANSIENT); }
    void i64(int i, int64_t v) { sqlite3_bind_int64(s, i, v); }
    bool step() {
        int rc = sqlite3_step(s);
        if (rc == SQLITE_ROW) return true;
        if (rc == SQLITE_DONE) return false;
        throw std::runtime_error(std::string("SQL: ") + sqlite3_errmsg(sqlite3_db_handle(s)));
    }
    void reset() { sqlite3_reset(s); }
    std::string col_text(int i) {
        auto p = sqlite3_column_text(s, i);
        return p ? reinterpret_cast<const char*>(p) : "";
    }
    int64_t col_i64(int i) { return sqlite3_column_int64(s, i); }
    bool col_null(int i) { return sqlite3_column_type(s, i) == SQLITE_NULL; }
};

// ---- Plegado de texto (minúsculas / sin tildes) ----------------------------

// Letra base de U+00C0..U+00FF; '*' = se conserva.
const char kLatin1Base[] =
    "aaaaaaaceeeeiiii"   // C0  À Á Â Ã Ä Å Æ Ç È É Ê Ë Ì Í Î Ï
    "dnooooo*ouuuuy**"   // D0  Ð Ñ Ò Ó Ô Õ Ö × Ø Ù Ú Û Ü Ý Þ ß
    "aaaaaaaceeeeiiii"   // E0
    "dnooooo*ouuuuy*y";  // F0
// Letra base de U+0100..U+017F (Latin Extended-A).
const char kLatinExtBase[] =
    "aaaaaaccccccccdd"
    "ddeeeeeeeeeegggg"
    "gggghhhhiiiiiiii"
    "iiiijjkkklllllll"
    "lllnnnnnnnnnoooo"
    "oooorrrrrrssssss"
    "sstttttttuuuuuuu"
    "uuuuwwyyyzzzzzzs";

uint32_t lower_cp(uint32_t c) {
    if (c < 0x80) return (c >= 'A' && c <= 'Z') ? c + 32 : c;
    if (c >= 0xC0 && c <= 0xDE && c != 0xD7) return c + 0x20;
    if (c >= 0x100 && c <= 0x137) return (c % 2 == 0) ? c + 1 : c;
    if (c >= 0x139 && c <= 0x148) return (c % 2 == 1) ? c + 1 : c;
    if (c >= 0x14A && c <= 0x177) return (c % 2 == 0) ? c + 1 : c;
    if (c == 0x178) return 0xFF;
    if (c >= 0x179 && c <= 0x17E) return (c % 2 == 1) ? c + 1 : c;
    if (c >= 0x391 && c <= 0x3AB && c != 0x3A2) return c + 0x20;  // griego
    if (c >= 0x410 && c <= 0x42F) return c + 0x20;                // cirílico
    if (c >= 0x400 && c <= 0x40F) return c + 0x50;
    return c;
}

void append_utf8(std::string& out, uint32_t c) {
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

// Decodifica un carácter UTF-8; los bytes no válidos se toman tal cual.
uint32_t next_cp(const std::string& s, size_t& i) {
    unsigned char b = static_cast<unsigned char>(s[i]);
    int len = b < 0x80 ? 1 : (b >> 5) == 6 ? 2 : (b >> 4) == 14 ? 3 : (b >> 3) == 30 ? 4 : 0;
    if (len <= 1 || i + static_cast<size_t>(len) > s.size()) {
        ++i;
        return b;
    }
    uint32_t c = b & (0x7F >> len);
    for (int k = 1; k < len; ++k) {
        unsigned char cb = static_cast<unsigned char>(s[i + static_cast<size_t>(k)]);
        if ((cb & 0xC0) != 0x80) {
            ++i;
            return b;
        }
        c = (c << 6) | (cb & 0x3F);
    }
    i += static_cast<size_t>(len);
    return c;
}

// ---- Filtros comunes ------------------------------------------------------

std::string clean_ext(const std::string& e) {
    std::string r = e;
    while (!r.empty() && r[0] == '.') r.erase(0, 1);
    for (auto& ch : r) ch = static_cast<char>(std::tolower(static_cast<unsigned char>(ch)));
    return r;
}

std::string unit_filter(const std::vector<int64_t>& ids, const char* col = "unit_id") {
    if (ids.empty()) return "";
    std::string s = std::string(" AND ") + col + " IN (";
    for (size_t i = 0; i < ids.size(); ++i) s += (i ? "," : "") + std::to_string(ids[i]);
    return s + ")";
}

// Condición de extensiones excluidas con literales escapados (las extensiones
// las escribe el usuario).
std::string ext_filter(const std::vector<std::string>& excluded) {
    if (excluded.empty()) return "";
    std::string s = " AND ext NOT IN (";
    bool first = true;
    for (auto& raw : excluded) {
        std::string e = clean_ext(raw);
        std::string q;
        for (char ch : e) {
            q += ch;
            if (ch == '\'') q += '\'';
        }
        s += (first ? "'" : ",'") + q + "'";
        first = false;
    }
    return s + ")";
}

// ---- Árbol de carpetas en memoria (solo carpetas, no archivos) ------------

class FolderTree {
public:
    struct Node {
        int64_t id = 0;
        int64_t parent = 0;  // 0 = raíz de la unidad
        int64_t unit_id = 0;
        std::string name;
    };

    explicit FolderTree(sqlite3* db) {
        Stmt u(db, "SELECT id,name FROM units");
        while (u.step()) unit_names_[u.col_i64(0)] = u.col_text(1);
        Stmt s(db, "SELECT id,parent_id,unit_id,name FROM entries WHERE is_dir=1");
        while (s.step()) {
            Node n;
            n.id = s.col_i64(0);
            n.parent = s.col_null(1) ? 0 : s.col_i64(1);
            n.unit_id = s.col_i64(2);
            n.name = s.col_text(3);
            index_[n.id] = nodes_.size();
            nodes_.push_back(std::move(n));
        }
    }

    std::vector<Node>& nodes() { return nodes_; }
    const Node* find(int64_t id) const {
        auto it = index_.find(id);
        return it == index_.end() ? nullptr : &nodes_[it->second];
    }
    size_t index_of(int64_t id) const {
        auto it = index_.find(id);
        return it == index_.end() ? SIZE_MAX : it->second;
    }

    std::string unit_prefix(int64_t unit_id) {
        auto it = unit_names_.find(unit_id);
        return (it == unit_names_.end() ? std::string() : it->second) + ":";
    }

    // "Unidad:\a\b" (igual que Catalog::path_of).
    std::string folder_path(int64_t id) {
        auto c = cache_.find(id);
        if (c != cache_.end()) return c->second;
        std::vector<const Node*> chain;
        std::string base;
        int64_t cur = id;
        int64_t unit = 0;
        while (cur) {
            auto cc = cache_.find(cur);
            if (cc != cache_.end()) {
                base = cc->second;
                break;
            }
            const Node* n = find(cur);
            if (!n) break;
            chain.push_back(n);
            unit = n->unit_id;
            cur = n->parent;
        }
        if (base.empty()) base = unit_prefix(unit);
        for (auto it = chain.rbegin(); it != chain.rend(); ++it) {
            base += '\\';
            base += (*it)->name;
            cache_[(*it)->id] = base;
        }
        return base;
    }

    std::string file_path(int64_t parent, int64_t unit_id, const std::string& name) {
        return (parent ? folder_path(parent) : unit_prefix(unit_id)) + "\\" + name;
    }

private:
    std::vector<Node> nodes_;
    std::unordered_map<int64_t, size_t> index_;
    std::unordered_map<int64_t, std::string> unit_names_;
    std::unordered_map<int64_t, std::string> cache_;
};

// ---- Duplicados de carpetas -----------------------------------------------

struct FolderGroupRaw {
    std::vector<size_t> members;  // índices en FolderTree::nodes()
    int64_t files = 0, bytes = 0;
};

std::vector<FolderGroupRaw> folder_duplicates(sqlite3* db, FolderTree& tree, const DuplicateOptions& opt) {
    auto& nodes = tree.nodes();
    const size_t n = nodes.size();
    std::vector<int64_t> files(n, 0), bytes(n, 0);
    {
        // Archivos directos de cada carpeta (una sola pasada por la tabla).
        Stmt s(db, "SELECT parent_id, COUNT(*), SUM(size) FROM entries WHERE is_dir=0 AND parent_id IS NOT NULL" +
                       unit_filter(opt.unit_ids) + " GROUP BY parent_id");
        while (s.step()) {
            size_t i = tree.index_of(s.col_i64(0));
            if (i == SIZE_MAX) continue;
            files[i] = s.col_i64(1);
            bytes[i] = s.col_i64(2);
        }
    }
    // Profundidad de cada carpeta para sumar de abajo arriba.
    std::vector<int> depth(n, -1);
    std::vector<size_t> parent_idx(n, SIZE_MAX);
    for (size_t i = 0; i < n; ++i)
        if (nodes[i].parent) parent_idx[i] = tree.index_of(nodes[i].parent);
    for (size_t i = 0; i < n; ++i) {
        if (depth[i] >= 0) continue;
        std::vector<size_t> chain;
        size_t cur = i;
        while (cur != SIZE_MAX && depth[cur] < 0) {
            chain.push_back(cur);
            cur = parent_idx[cur];
            if (chain.size() > n) break;  // ciclo (catálogo dañado)
        }
        int d = cur == SIZE_MAX ? 0 : depth[cur] + 1;
        for (auto it = chain.rbegin(); it != chain.rend(); ++it) depth[*it] = d++;
    }
    std::vector<size_t> order(n);
    for (size_t i = 0; i < n; ++i) order[i] = i;
    std::sort(order.begin(), order.end(), [&](size_t a, size_t b) { return depth[a] > depth[b]; });
    for (size_t i : order) {
        size_t p = parent_idx[i];
        if (p == SIZE_MAX) continue;
        files[p] += files[i];
        bytes[p] += bytes[i];
    }

    std::unordered_set<int64_t> units(opt.unit_ids.begin(), opt.unit_ids.end());
    std::vector<size_t> cand;
    std::vector<std::string> key(n);
    for (size_t i = 0; i < n; ++i) {
        if (files[i] < std::max<int64_t>(1, opt.folder_min_files) || bytes[i] < std::max<int64_t>(1, opt.folder_min_bytes))
            continue;
        if (!units.empty() && !units.count(nodes[i].unit_id)) continue;
        if (opt.folders_same_name) key[i] = fold_name(nodes[i].name);
        cand.push_back(i);
    }
    std::sort(cand.begin(), cand.end(), [&](size_t a, size_t b) {
        return std::tie(bytes[a], files[a], key[a]) < std::tie(bytes[b], files[b], key[b]);
    });

    std::vector<FolderGroupRaw> groups;
    for (size_t i = 0; i < cand.size();) {
        size_t j = i + 1;
        while (j < cand.size() && bytes[cand[j]] == bytes[cand[i]] && files[cand[j]] == files[cand[i]] &&
               key[cand[j]] == key[cand[i]])
            ++j;
        if (j - i >= 2) {
            // Dentro del grupo, quitar las carpetas contenidas en otra del grupo
            // (una carpeta con una única subcarpeta tiene los mismos totales).
            std::unordered_set<size_t> in(cand.begin() + static_cast<std::ptrdiff_t>(i),
                                          cand.begin() + static_cast<std::ptrdiff_t>(j));
            FolderGroupRaw g;
            g.files = files[cand[i]];
            g.bytes = bytes[cand[i]];
            for (size_t k = i; k < j; ++k) {
                bool nested = false;
                for (size_t p = parent_idx[cand[k]]; p != SIZE_MAX; p = parent_idx[p])
                    if (in.count(p)) {
                        nested = true;
                        break;
                    }
                if (!nested) g.members.push_back(cand[k]);
            }
            if (g.members.size() >= 2) groups.push_back(std::move(g));
        }
        i = j;
    }

    // Si dos carpetas están duplicadas, sus subcarpetas también: quitar los
    // grupos cuyas carpetas cuelgan todas de las de un mismo grupo.
    std::unordered_map<size_t, size_t> group_of;
    for (size_t g = 0; g < groups.size(); ++g)
        for (size_t m : groups[g].members) group_of[m] = g;
    std::vector<FolderGroupRaw> out;
    for (size_t g = 0; g < groups.size(); ++g) {
        size_t common = SIZE_MAX;
        bool redundant = true;
        for (size_t m : groups[g].members) {
            auto it = parent_idx[m] == SIZE_MAX ? group_of.end() : group_of.find(parent_idx[m]);
            if (it == group_of.end() || it->second == g || (common != SIZE_MAX && it->second != common)) {
                redundant = false;
                break;
            }
            common = it->second;
        }
        if (!redundant) out.push_back(std::move(groups[g]));
    }
    return out;
}

// ---- Duplicados de archivos -----------------------------------------------

// Un archivo candidato. Del nombre solo se guarda su huella plegada (sin mayúsculas ni tildes): con millones de
// archivos, guardar cada nombre costaba más que leerlos (en tabletas antiguas, y con poca memoria). Los nombres de
// verdad se leen al final, solo de los grupos que se devuelven.
struct FileRow {
    int64_t id, parent, unit_id, size, mtime;
    uint64_t hash;
};

// Huella del nombre plegado (igual para «Canción.MP3» y «cancion.mp3»).
uint64_t folded_hash(const unsigned char* p, int n) {
    uint64_t h = 1469598103934665603ULL;
    bool ascii = true;
    for (int i = 0; i < n; ++i)
        if (p[i] >= 0x80) {
            ascii = false;
            break;
        }
    if (ascii) {
        for (int i = 0; i < n; ++i) {
            unsigned char c = p[i];
            if (c >= 'A' && c <= 'Z') c = static_cast<unsigned char>(c + 32);
            h ^= c;
            h *= 1099511628211ULL;
        }
        return h;
    }
    for (unsigned char c : fold_name(std::string(reinterpret_cast<const char*>(p), static_cast<size_t>(n)))) {
        h ^= c;
        h *= 1099511628211ULL;
    }
    return h;
}

// Grupos de archivos con el mismo tamaño (y, si by_name, el mismo nombre
// plegado). Para que sea rápido con millones de archivos (también en tabletas antiguas) no se ordena en SQL:
//  1. una pasada guarda solo (tamaño, id), sin leer nombres: 16 bytes por archivo;
//  2. se ordena en memoria y se quedan los ids con un tamaño repetido (dos archivos de distinto tamaño nunca son
//     duplicados, y en un catálogo real la mayoría de los tamaños no se repiten);
//  3. otra pasada, en orden de id (el de la tabla), lee los datos de esos ids; los nombres se comparan después.
// Llama a on_run con cada grupo, de mayor a menor tamaño.
template <typename RunFn>
void same_size_groups(sqlite3* db, int64_t min_size, const std::string& filters, bool by_name, RunFn on_run) {
    struct Key {
        int64_t size;
        int64_t id;
    };
    const std::string where = " FROM entries WHERE is_dir=0 AND size>=?1" + filters;
    std::vector<Key> keys;
    {
        Stmt s(db, "SELECT id,size" + where);
        s.i64(1, std::max<int64_t>(1, min_size));
        while (s.step()) keys.push_back({s.col_i64(1), s.col_i64(0)});
    }
    std::sort(keys.begin(), keys.end(), [](const Key& a, const Key& b) {
        if (a.size != b.size) return a.size > b.size;
        return a.id < b.id;
    });
    std::vector<std::pair<int64_t, size_t>> wanted;  // (id, grupo)
    size_t ngroups = 0;
    for (size_t i = 0; i < keys.size();) {
        size_t j = i + 1;
        while (j < keys.size() && keys[j].size == keys[i].size) ++j;
        if (j - i >= 2) {
            for (size_t k = i; k < j; ++k) wanted.push_back({keys[k].id, ngroups});
            ++ngroups;
        }
        i = j;
    }
    std::vector<Key>().swap(keys);  // liberar memoria
    if (wanted.empty()) return;
    std::sort(wanted.begin(), wanted.end());

    std::vector<std::vector<FileRow>> groups(ngroups);
    {
        // Cada grupo con su sitio reservado: sin recolocar millones de filas mientras crecen.
        std::vector<uint32_t> count(ngroups, 0);
        for (auto& w : wanted) ++count[w.second];
        for (size_t g = 0; g < ngroups; ++g) groups[g].reserve(count[g]);
    }
    {
        Stmt s(db, "SELECT id,parent_id,unit_id,size,mtime,name" + where + " AND id>=?2 ORDER BY id");
        s.i64(1, std::max<int64_t>(1, min_size));
        s.i64(2, wanted.front().first);
        size_t w = 0;
        while (w < wanted.size() && s.step()) {
            int64_t id = s.col_i64(0);
            while (w < wanted.size() && wanted[w].first < id) ++w;
            if (w == wanted.size() || wanted[w].first != id) continue;
            const unsigned char* nombre = sqlite3_column_text(s.s, 5);
            const int largo = sqlite3_column_bytes(s.s, 5);
            groups[wanted[w].second].push_back(FileRow{id, s.col_null(1) ? 0 : s.col_i64(1), s.col_i64(2),
                                                       s.col_i64(3), s.col_i64(4),
                                                       by_name ? folded_hash(nombre, largo) : 0});
            ++w;
        }
    }
    std::vector<std::pair<int64_t, size_t>>().swap(wanted);

    for (auto& g : groups) {
        if (g.size() < 2) continue;
        if (!by_name) {
            on_run(g);
            continue;
        }
        // La huella podría coincidir con nombres distintos: se comprueba el nombre
        // real (lo normal es que todos coincidan con el primero).
        bool all_same = true;
        for (size_t i = 1; i < g.size() && all_same; ++i) all_same = g[i].hash == g[0].hash;
        if (all_same) {
            on_run(g);
        } else {
            std::stable_sort(g.begin(), g.end(), [](const FileRow& a, const FileRow& b) { return a.hash < b.hash; });
            for (size_t i = 0; i < g.size();) {
                size_t j = i + 1;
                while (j < g.size() && g[j].hash == g[i].hash) ++j;
                if (j - i >= 2) on_run(std::vector<FileRow>(g.begin() + static_cast<std::ptrdiff_t>(i),
                                                            g.begin() + static_cast<std::ptrdiff_t>(j)));
                i = j;
            }
        }
        std::vector<FileRow>().swap(g);
    }
}

}  // namespace

std::string fold_name(const std::string& utf8, bool strip_accents) {
    std::string out;
    // Lo normal: solo ASCII (más rápido sin decodificar; en tabletas antiguas se nota con millones de nombres).
    bool ascii = true;
    for (unsigned char ch : utf8)
        if (ch >= 0x80) {
            ascii = false;
            break;
        }
    if (ascii) {
        out = utf8;
        for (auto& ch : out)
            if (ch >= 'A' && ch <= 'Z') ch = static_cast<char>(ch + 32);
        return out;
    }
    out.reserve(utf8.size());
    for (size_t i = 0; i < utf8.size();) {
        uint32_t c = next_cp(utf8, i);
        if (strip_accents) {
            if (c >= 0x300 && c <= 0x36F) continue;  // marcas combinadas (NFD)
            if (c >= 0xC0 && c <= 0xFF && kLatin1Base[c - 0xC0] != '*') {
                out += kLatin1Base[c - 0xC0];
                continue;
            }
            if (c >= 0x100 && c <= 0x17F) {
                out += kLatinExtBase[c - 0x100];
                continue;
            }
        }
        append_utf8(out, lower_cp(c));
    }
    return out;
}

DuplicateReport find_duplicates(Catalog& cat, const DuplicateOptions& opt) {
    sqlite3* db = cat.handle();
    FolderTree tree(db);
    const std::string filters =
        unit_filter(opt.unit_ids) + ext_filter(opt.excluded_extensions) + opt.name_filter.sql("name", "ext", "is_dir", false);

    std::vector<DuplicateGroup> groups;

    // Carpetas duplicadas primero: sirven para no repetir los archivos que contienen.
    std::unordered_set<int64_t> dup_folders;
    if (opt.folders) {
        for (auto& g : folder_duplicates(db, tree, opt)) {
            DuplicateGroup dg;
            dg.kind = DuplicateKind::Folder;
            dg.size = g.bytes;
            dg.files = g.files;
            dg.wasted = g.bytes * static_cast<int64_t>(g.members.size() - 1);
            for (size_t m : g.members) {
                auto& node = tree.nodes()[m];
                DuplicateItem it;
                it.entry_id = node.id;
                it.unit_id = node.unit_id;
                it.size = g.bytes;
                it.files = g.files;
                dg.items.push_back(it);
                dup_folders.insert(node.id);
            }
            dg.name = tree.nodes()[g.members[0]].name;
            groups.push_back(std::move(dg));
        }
    }
    const bool hide = opt.folders && opt.hide_files_in_duplicate_folders && !dup_folders.empty();
    std::unordered_map<int64_t, bool> inside_cache;
    auto inside_dup_folder = [&](int64_t folder) {
        std::vector<int64_t> visited;
        bool result = false;
        for (int64_t cur = folder; cur;) {
            auto c = inside_cache.find(cur);
            if (c != inside_cache.end()) {
                result = c->second;
                break;
            }
            visited.push_back(cur);
            if (dup_folders.count(cur)) {
                result = true;
                break;
            }
            const auto* n = tree.find(cur);
            cur = n ? n->parent : 0;
        }
        for (int64_t v : visited) inside_cache[v] = result;
        return result;
    };
    // Con límite de grupos solo se preparan los que pueden quedar entre los que más espacio liberan: cuando hay
    // muchos de sobra se recortan y los que liberan menos que el último que queda ya no se preparan.
    size_t found = groups.size();  // las carpetas ya están
    int64_t threshold = -1;
    std::vector<size_t> seq;  // orden de llegada de cada grupo (para desempatar igual que stable_sort)
    for (size_t i = 0; i < groups.size(); ++i) seq.push_back(i);
    size_t next_seq = groups.size();
    auto trim = [&](size_t keep) {
        std::vector<size_t> idx(groups.size());
        for (size_t i = 0; i < idx.size(); ++i) idx[i] = i;
        auto better = [&](size_t a, size_t b) {
            return groups[a].wasted != groups[b].wasted ? groups[a].wasted > groups[b].wasted : seq[a] < seq[b];
        };
        std::nth_element(idx.begin(), idx.begin() + static_cast<std::ptrdiff_t>(keep - 1), idx.end(), better);
        idx.resize(keep);
        std::sort(idx.begin(), idx.end());
        std::vector<DuplicateGroup> g2;
        std::vector<size_t> s2;
        g2.reserve(keep * 2 + 16);
        for (size_t i : idx) {
            g2.push_back(std::move(groups[i]));
            s2.push_back(seq[i]);
        }
        groups.swap(g2);
        seq.swap(s2);
        threshold = groups.empty() ? -1 : groups[0].wasted;
        for (auto& g : groups) threshold = std::min(threshold, g.wasted);
    };
    auto make_group = [&](DuplicateKind kind, const std::vector<FileRow>& rows) {
        const int64_t wasted = rows[0].size * static_cast<int64_t>(rows.size() - 1);
        if (hide) {
            bool all_inside = true;
            for (auto& r : rows)
                if (!r.parent || !inside_dup_folder(r.parent)) {
                    all_inside = false;
                    break;
                }
            if (all_inside) return;
        }
        ++found;
        const size_t my_seq = next_seq++;
        // Ya hay de sobra con más espacio liberable (un empate tampoco entra: llegó después).
        if (threshold >= 0 && wasted <= threshold) return;
        DuplicateGroup g;
        g.kind = kind;
        g.size = rows[0].size;
        g.files = 1;
        g.wasted = wasted;
        for (auto& r : rows) {
            DuplicateItem it;
            it.entry_id = r.id;
            it.unit_id = r.unit_id;
            it.size = r.size;
            it.mtime = r.mtime;
            it.files = r.parent;  // provisional: la carpeta, para la ruta completa (abajo)
            g.items.push_back(std::move(it));
        }
        groups.push_back(std::move(g));
        seq.push_back(my_seq);
        if (opt.max_groups && groups.size() >= opt.max_groups * 4 + 1024) trim(opt.max_groups);
    };

    if (opt.by_name_and_size) {
        same_size_groups(db, opt.min_file_size, filters, true,
                         [&](const std::vector<FileRow>& rows) { make_group(DuplicateKind::NameAndSize, rows); });
    }
    if (opt.by_size_only) {
        same_size_groups(
            db, std::max(opt.min_file_size, opt.size_only_min_bytes), filters, false,
            [&](const std::vector<FileRow>& rows) {
                if (opt.by_name_and_size) {
                    // Ya se ha informado como «mismo nombre y tamaño» si todos se llaman igual.
                    bool all_same = true;
                    {
                        // En esta pasada no hay huellas de nombre: se miran los nombres (pocos grupos: ≥ 100 MB).
                        Stmt nm(db, "SELECT name FROM entries WHERE id=?1");
                        std::string first;
                        for (size_t i = 0; i < rows.size() && all_same; ++i) {
                            nm.reset();
                            nm.i64(1, rows[i].id);
                            std::string f = nm.step() ? fold_name(nm.col_text(0)) : std::string();
                            if (i == 0) first = f;
                            else all_same = f == first;
                        }
                    }
                    if (all_same) return;
                }
                make_group(DuplicateKind::SizeOnly, rows);
            });
    }

    std::stable_sort(groups.begin(), groups.end(), [](const DuplicateGroup& a, const DuplicateGroup& b) {
        return a.wasted > b.wasted;
    });
    DuplicateReport rep;
    rep.groups_found = found;
    if (opt.max_groups && groups.size() > opt.max_groups) groups.resize(opt.max_groups);
    // Los nombres de los archivos de los grupos que se devuelven (en el orden de la tabla, de una vez).
    {
        std::vector<std::pair<int64_t, std::string*>> pedir;
        for (auto& g : groups)
            if (g.kind != DuplicateKind::Folder)
                for (auto& it : g.items) pedir.push_back({it.entry_id, &it.path});
        std::sort(pedir.begin(), pedir.end());
        Stmt nm(db, "SELECT name FROM entries WHERE id=?1");
        for (auto& [id, destino] : pedir) {
            nm.reset();
            nm.i64(1, id);
            if (nm.step()) *destino = nm.col_text(0);
        }
        for (auto& g : groups)
            if (g.kind != DuplicateKind::Folder && !g.items.empty()) g.name = g.items[0].path;
    }
    for (auto& g : groups) {
        rep.total_wasted += g.wasted;
        rep.duplicate_items += static_cast<int64_t>(g.items.size()) - 1;
        for (auto& it : g.items) {
            if (g.kind == DuplicateKind::Folder) {
                it.path = tree.folder_path(it.entry_id);
            } else {
                it.path = tree.file_path(it.files, it.unit_id, it.path);
                it.files = 1;
            }
        }
        std::sort(g.items.begin(), g.items.end(),
                  [](const DuplicateItem& a, const DuplicateItem& b) { return a.path < b.path; });
    }
    rep.groups = std::move(groups);
    return rep;
}

// ---------------------------------------------------------------------------
// Comparar
// ---------------------------------------------------------------------------

namespace {

struct SideEntry {
    Entry e;
    std::string rel;  // con '\'
};

// Contenido de una unidad o carpeta con su ruta relativa, indexado por la ruta
// plegada (el separador se cambia por \x01 para que una carpeta vaya justo antes
// de su contenido al ordenar).
std::map<std::string, SideEntry> load_side(sqlite3* db, const CompareSide& side) {
    std::string start = side.folder_id ? "parent_id=?1" : "unit_id=?1 AND parent_id IS NULL";
    Stmt s(db,
           "WITH RECURSIVE t(id,unit_id,parent_id,is_dir,name,ext,size,mtime,attr,rel) AS ("
           " SELECT id,unit_id,parent_id,is_dir,name,ext,size,mtime,attr,name FROM entries WHERE " + start +
           " UNION ALL SELECT e.id,e.unit_id,e.parent_id,e.is_dir,e.name,e.ext,e.size,e.mtime,e.attr,"
           " t.rel||'\\'||e.name FROM entries e JOIN t ON e.parent_id=t.id WHERE t.is_dir=1)"
           " SELECT id,unit_id,parent_id,is_dir,name,ext,size,mtime,attr,rel FROM t");
    s.i64(1, side.folder_id ? *side.folder_id : side.unit_id);
    std::map<std::string, SideEntry> out;
    while (s.step()) {
        SideEntry se;
        se.e.id = s.col_i64(0);
        se.e.unit_id = s.col_i64(1);
        if (!s.col_null(2)) se.e.parent_id = s.col_i64(2);
        se.e.is_dir = s.col_i64(3) != 0;
        se.e.name = s.col_text(4);
        se.e.ext = s.col_text(5);
        se.e.size = s.col_i64(6);
        se.e.mtime = s.col_i64(7);
        se.e.attr = static_cast<int32_t>(s.col_i64(8));
        se.rel = s.col_text(9);
        std::string key = fold_name(se.rel, false);
        std::replace(key.begin(), key.end(), '\\', '\x01');
        out.emplace(std::move(key), std::move(se));
    }
    return out;
}

}  // namespace

CompareResult compare_entries(Catalog& cat, const CompareSide& first, const CompareSide& second,
                              const CompareOptions& opt) {
    sqlite3* db = cat.handle();
    auto a = load_side(db, first);
    auto b = load_side(db, second);
    CompareResult res;
    auto& sum = res.summary;

    // Carpetas que solo están en un lado (para colapsar su contenido).
    std::unordered_map<std::string, size_t> collapsed;  // clave -> posición en items
    auto collapsed_ancestor = [&](const std::string& key) -> CompareItem* {
        if (!opt.collapse_folders) return nullptr;
        for (size_t p = key.find('\x01'); p != std::string::npos; p = key.find('\x01', p + 1)) {
            auto it = collapsed.find(key.substr(0, p));
            if (it != collapsed.end()) return &res.items[it->second];
        }
        return nullptr;
    };
    auto one_side = [&](const std::string& key, const SideEntry& se, bool is_first) {
        const Entry& e = se.e;
        if (e.is_dir) {
            (is_first ? sum.only_first_folders : sum.only_second_folders)++;
        } else {
            (is_first ? sum.only_first_files : sum.only_second_files)++;
            (is_first ? sum.only_first_bytes : sum.only_second_bytes) += e.size;
        }
        if (CompareItem* parent = collapsed_ancestor(key)) {
            if (!e.is_dir) {
                parent->bytes += e.size;
                parent->files++;
            }
            return;
        }
        CompareItem it;
        it.relative_path = se.rel;
        it.is_dir = e.is_dir;
        it.status = is_first ? CompareStatus::OnlyFirst : CompareStatus::OnlySecond;
        (is_first ? it.first : it.second) = e;
        it.bytes = e.is_dir ? 0 : e.size;
        it.files = e.is_dir ? 0 : 1;
        res.items.push_back(std::move(it));
        if (e.is_dir && opt.collapse_folders) collapsed[key] = res.items.size() - 1;
    };

    auto ia = a.begin();
    auto ib = b.begin();
    while (ia != a.end() || ib != b.end()) {
        if (ib == b.end() || (ia != a.end() && ia->first < ib->first)) {
            one_side(ia->first, ia->second, true);
            ++ia;
            continue;
        }
        if (ia == a.end() || ib->first < ia->first) {
            one_side(ib->first, ib->second, false);
            ++ib;
            continue;
        }
        const Entry& ea = ia->second.e;
        const Entry& eb = ib->second.e;
        CompareItem it;
        it.relative_path = ia->second.rel;
        it.is_dir = ea.is_dir;
        it.first = ea;
        it.second = eb;
        it.bytes = ea.is_dir ? 0 : ea.size;
        it.files = ea.is_dir ? 0 : 1;
        it.type_differs = ea.is_dir != eb.is_dir;
        if (!ea.is_dir && !eb.is_dir) {
            it.size_differs = ea.size != eb.size;
            if (opt.compare_mtime) {
                int64_t d = ea.mtime > eb.mtime ? ea.mtime - eb.mtime : eb.mtime - ea.mtime;
                bool same = d <= opt.mtime_tolerance ||
                            (opt.ignore_hour_shift && (d >= 3600 - opt.mtime_tolerance && d <= 3600 + opt.mtime_tolerance));
                it.mtime_differs = !same;
            }
        }
        bool different = it.type_differs || it.size_differs || it.mtime_differs;
        it.status = different ? CompareStatus::Different : CompareStatus::Equal;
        if (different) {
            sum.different_files++;
            res.items.push_back(std::move(it));
        } else {
            if (!ea.is_dir) {
                sum.equal_files++;
                sum.equal_bytes += ea.size;
            }
            if (opt.include_equal) res.items.push_back(std::move(it));
        }
        ++ia;
        ++ib;
    }
    return res;
}

// ---------------------------------------------------------------------------
// Álbumes incompletos
// ---------------------------------------------------------------------------

std::optional<TrackNumber> parse_track_number(const std::string& file_name) {
    std::string stem = file_name;
    auto dot = stem.rfind('.');
    if (dot != std::string::npos && dot > 0) stem.resize(dot);
    size_t i = 0;
    while (i < stem.size() && stem[i] == ' ') ++i;
    auto is_digit = [&](size_t k) { return k < stem.size() && stem[k] >= '0' && stem[k] <= '9'; };
    auto is_sep = [&](size_t k) {
        if (k >= stem.size()) return true;  // "07.flac"
        char c = stem[k];
        return c == ' ' || c == '-' || c == '_' || c == '.' || c == ')' || c == ']';
    };
    auto read_num = [&](size_t& k, int& digits) {
        int v = 0;
        digits = 0;
        while (is_digit(k)) {
            v = v * 10 + (stem[k] - '0');
            ++k;
            if (++digits > 3) return -1;
        }
        return v;
    };
    int digits = 0;
    int n = read_num(i, digits);
    if (digits == 0 || n < 0) return std::nullopt;
    TrackNumber t;
    // "1-03 Tema": disco 1, pista 3.
    if (digits <= 2 && i < stem.size() && stem[i] == '-' && is_digit(i + 1)) {
        size_t k = i + 1;
        int d2 = 0;
        int n2 = read_num(k, d2);
        if (n2 > 0 && d2 <= 3 && is_sep(k) && n > 0) {
            t.disc = n;
            t.track = n2;
            return t;
        }
    }
    if (!is_sep(i)) return std::nullopt;
    if (digits == 3 && n >= 100) {
        t.disc = n / 100;
        t.track = n % 100;
    } else {
        t.track = n;
    }
    if (t.track <= 0) return std::nullopt;
    return t;
}

std::vector<IncompleteAlbum> find_incomplete_albums(Catalog& cat, const IncompleteAlbumOptions& opt) {
    static const char* kDefaultAudio[] = {"mp3", "flac", "ogg", "oga", "m4a", "mp4a", "aac", "wav", "wma",
                                          "ape", "opus", "aiff", "aif", "wv", "mpc", "alac", "dsf", "dff",
                                          "mka", "tta", "ac3", "dts", "mp2"};
    std::vector<std::string> exts;
    if (opt.audio_extensions.empty())
        exts.assign(std::begin(kDefaultAudio), std::end(kDefaultAudio));
    else
        for (auto& e : opt.audio_extensions) exts.push_back(clean_ext(e));
    std::string in;
    for (auto& e : exts) {
        std::string q;
        for (char ch : e) {
            q += ch;
            if (ch == '\'') q += '\'';
        }
        in += (in.empty() ? "'" : ",'") + q + "'";
    }
    sqlite3* db = cat.handle();
    Stmt s(db, "SELECT parent_id,unit_id,name FROM entries WHERE is_dir=0 AND parent_id IS NOT NULL AND ext IN (" +
                   in + ")" + unit_filter(opt.unit_ids) + " ORDER BY parent_id");

    std::vector<IncompleteAlbum> out;
    int64_t cur = 0, cur_unit = 0;
    int files = 0;
    std::map<int, std::vector<int>> by_disc;
    auto flush = [&]() {
        for (auto& [disc, tracks] : by_disc) {
            std::sort(tracks.begin(), tracks.end());
            tracks.erase(std::unique(tracks.begin(), tracks.end()), tracks.end());
            if (static_cast<int>(tracks.size()) < opt.min_tracks) continue;
            std::vector<int> missing;
            int from = opt.missing_at_start ? 1 : tracks.front();
            size_t k = 0;
            for (int t = from; t <= tracks.back(); ++t) {
                while (k < tracks.size() && tracks[k] < t) ++k;
                if (k < tracks.size() && tracks[k] == t) continue;
                missing.push_back(t);
                if (static_cast<int>(missing.size()) > opt.max_missing) break;
            }
            if (missing.empty() || static_cast<int>(missing.size()) > opt.max_missing ||
                missing.size() > tracks.size())
                continue;
            IncompleteAlbum a;
            a.folder_id = cur;
            a.unit_id = cur_unit;
            a.disc = disc;
            a.audio_files = files;
            a.present = tracks;
            a.missing = std::move(missing);
            out.push_back(std::move(a));
        }
        by_disc.clear();
        files = 0;
    };
    while (s.step()) {
        int64_t parent = s.col_i64(0);
        if (parent != cur) {
            flush();
            cur = parent;
            cur_unit = s.col_i64(1);
        }
        ++files;
        if (auto t = parse_track_number(s.col_text(2))) by_disc[t->disc].push_back(t->track);
    }
    flush();
    if (!out.empty()) {
        FolderTree tree(db);
        for (auto& a : out) a.path = tree.folder_path(a.folder_id);
        std::sort(out.begin(), out.end(), [](const IncompleteAlbum& x, const IncompleteAlbum& y) {
            return std::tie(x.path, x.disc) < std::tie(y.path, y.disc);
        });
    }
    return out;
}

// ---------------------------------------------------------------------------
// Planificador de copias
// ---------------------------------------------------------------------------

int64_t media_capacity(MediaKind kind) {
    switch (kind) {
        case MediaKind::CD700: return 737'280'000LL;        // 360.000 sectores
        case MediaKind::DVD5: return 4'700'372'992LL;       // 2.295.104 sectores
        case MediaKind::DVD9: return 8'543'666'176LL;       // 4.171.712 sectores
        case MediaKind::BD25: return 25'025'314'816LL;      // 12.219.392 sectores
        case MediaKind::BD50: return 50'050'629'632LL;      // 24.438.784 sectores
        case MediaKind::Custom: return 0;
    }
    return 0;
}

std::string media_name(MediaKind kind) {
    switch (kind) {
        case MediaKind::CD700: return "CD 700 MB";
        case MediaKind::DVD5: return "DVD-5 (4,7 GB)";
        case MediaKind::DVD9: return "DVD-9 (8,5 GB)";
        case MediaKind::BD25: return "BD-25 (25 GB)";
        case MediaKind::BD50: return "BD-50 (50 GB)";
        case MediaKind::Custom: return "Personalizado";
    }
    return "";
}

namespace {

int64_t usable_capacity(const BackupPlanOptions& opt, int64_t* capacity) {
    int64_t cap = opt.media == MediaKind::Custom ? opt.custom_capacity : media_capacity(opt.media);
    if (cap <= 0) throw std::invalid_argument(tr("Capacidad del soporte no válida"));
    double margin = std::min(std::max(opt.safety_margin, 0.0), 0.9);
    if (capacity) *capacity = cap;
    return static_cast<int64_t>(std::floor(static_cast<double>(cap) * (1.0 - margin)));
}

// Espacio que ocupa una entrada (y todo su contenido) en el disco.
int64_t occupied_size(sqlite3* db, int64_t entry_id, int64_t sector) {
    Stmt s(db,
           "WITH RECURSIVE sub(id,is_dir,size) AS (SELECT id,is_dir,size FROM entries WHERE id=?1"
           " UNION ALL SELECT e.id,e.is_dir,e.size FROM entries e JOIN sub ON e.parent_id=sub.id WHERE sub.is_dir=1)"
           " SELECT COALESCE(SUM(CASE WHEN is_dir THEN 0 WHEN ?2>0 THEN ((size+?2-1)/?2)*?2 ELSE size END),0) FROM sub");
    s.i64(1, entry_id);
    s.i64(2, sector);
    s.step();
    return s.col_i64(0);
}

}  // namespace

BackupPlan pack_items(std::vector<PlanItem> items, const BackupPlanOptions& opt) {
    BackupPlan plan;
    plan.usable = usable_capacity(opt, &plan.capacity);
    std::stable_sort(items.begin(), items.end(), [](const PlanItem& a, const PlanItem& b) { return a.size > b.size; });
    for (auto& it : items) {
        plan.total_bytes += it.size;
        if (it.size > plan.usable) {
            plan.too_large.push_back(std::move(it));
            continue;
        }
        PlannedDisc* target = nullptr;
        for (auto& d : plan.discs)
            if (d.free >= it.size) {
                target = &d;
                break;
            }
        if (!target) {
            PlannedDisc d;
            d.number = static_cast<int>(plan.discs.size()) + 1;
            d.free = plan.usable;
            plan.discs.push_back(std::move(d));
            target = &plan.discs.back();
        }
        target->used += it.size;
        target->free -= it.size;
        target->items.push_back(std::move(it));
    }
    return plan;
}

BackupPlan plan_backup(Catalog& cat, const std::vector<int64_t>& entry_ids, const BackupPlanOptions& opt) {
    sqlite3* db = cat.handle();
    const int64_t usable = usable_capacity(opt, nullptr);
    const int64_t sector = std::max<int64_t>(0, opt.sector_size);
    std::vector<PlanItem> items;
    Stmt info(db, "SELECT is_dir FROM entries WHERE id=?1");
    Stmt children(db, "SELECT id FROM entries WHERE parent_id=?1 ORDER BY is_dir DESC, name COLLATE TTNATURAL");
    // Pila de pendientes: (entrada, viene de partir una carpeta).
    std::vector<std::pair<int64_t, bool>> pending;
    for (auto it = entry_ids.rbegin(); it != entry_ids.rend(); ++it) pending.push_back({*it, false});
    while (!pending.empty()) {
        auto [id, partial] = pending.back();
        pending.pop_back();
        info.reset();
        info.i64(1, id);
        if (!info.step()) continue;  // ya no existe
        bool is_dir = info.col_i64(0) != 0;
        info.reset();
        PlanItem pi;
        pi.entry_id = id;
        pi.is_dir = is_dir;
        pi.partial = partial;
        pi.size = occupied_size(db, id, sector);
        if (is_dir && pi.size > usable) {
            // No cabe en ningún disco: bajar al nivel de su contenido.
            std::vector<int64_t> kids;
            children.reset();
            children.i64(1, id);
            while (children.step()) kids.push_back(children.col_i64(0));
            children.reset();
            for (auto k = kids.rbegin(); k != kids.rend(); ++k) pending.push_back({*k, true});
            continue;
        }
        pi.path = cat.path_of(id);
        items.push_back(std::move(pi));
    }
    return pack_items(std::move(items), opt);
}

// ---------------------------------------------------------------------------
// Espacio libre
// ---------------------------------------------------------------------------

FreeSpaceSummary free_space_summary(Catalog& cat) {
    FreeSpaceSummary s;
    for (auto& u : cat.units()) {
        s.total_capacity += u.capacity;
        if (u.free_space <= 0) continue;
        s.total_free += u.free_space;
        s.units_with_free_space++;
        s.units.push_back(u);
    }
    std::stable_sort(s.units.begin(), s.units.end(),
                     [](const Unit& a, const Unit& b) { return a.free_space > b.free_space; });
    return s;
}

std::vector<Unit> units_with_space_for(Catalog& cat, int64_t bytes) {
    std::vector<Unit> out;
    for (auto& u : free_space_summary(cat).units)
        if (u.free_space >= bytes && u.free_space > 0) out.push_back(u);
    return out;
}

}  // namespace totalteca
