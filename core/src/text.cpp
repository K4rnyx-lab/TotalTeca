// TotalTeca 2026 – utilidades de texto, tamaños y fechas.
#include "totalteca/text.hpp"

#include <sqlite3.h>

#include <cctype>
#include <cmath>
#include <cstdio>

namespace totalteca {

namespace {
// Windows-1252, posiciones 0x80–0x9F (el resto coincide con Latin-1). Las cinco que Windows-1252 no usa
// (0x81, 0x8D, 0x8F, 0x90 y 0x9D) pasan a U+0081… como hace Windows, y no a «�»: así no se pierde el dato y
// «Reparar nombres mal leídos» puede arreglar los nombres de CD Bank que eran UTF-8 (usuario, 18/12/2026).
const char32_t kCp1252High[32] = {
    0x20AC, 0x0081, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021,
    0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0x008D, 0x017D, 0x008F,
    0x0090, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
    0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0x009D, 0x017E, 0x0178};

void append_utf8(std::string& out, char32_t cp) {
    if (cp < 0x80) {
        out += static_cast<char>(cp);
    } else if (cp < 0x800) {
        out += static_cast<char>(0xC0 | (cp >> 6));
        out += static_cast<char>(0x80 | (cp & 0x3F));
    } else {
        out += static_cast<char>(0xE0 | (cp >> 12));
        out += static_cast<char>(0x80 | ((cp >> 6) & 0x3F));
        out += static_cast<char>(0x80 | (cp & 0x3F));
    }
}
}  // namespace

std::string cp1252_to_utf8(const std::string& in) {
    std::string out;
    out.reserve(in.size() + in.size() / 8);
    for (unsigned char c : in) {
        if (c < 0x80) out += static_cast<char>(c);
        else if (c < 0xA0) append_utf8(out, kCp1252High[c - 0x80]);
        else append_utf8(out, c);
    }
    return out;
}

std::string utf8_to_cp1252(const std::string& in, int* unmapped) {
    std::string out;
    out.reserve(in.size());
    size_t i = 0;
    while (i < in.size()) {
        unsigned char c = static_cast<unsigned char>(in[i]);
        char32_t cp;
        int n;
        if (c < 0x80) { cp = c; n = 1; }
        else if ((c >> 5) == 0x6) { cp = c & 0x1F; n = 2; }
        else if ((c >> 4) == 0xE) { cp = c & 0x0F; n = 3; }
        else if ((c >> 3) == 0x1E) { cp = c & 0x07; n = 4; }
        else { cp = 0xFFFD; n = 1; }
        if (i + n > in.size()) { cp = 0xFFFD; n = 1; }
        for (int k = 1; k < n && cp != 0xFFFD; ++k) {
            unsigned char cc = static_cast<unsigned char>(in[i + k]);
            if ((cc >> 6) != 0x2) { cp = 0xFFFD; n = 1; break; }
            cp = (cp << 6) | (cc & 0x3F);
        }
        i += n;
        if (cp < 0x80 || (cp >= 0xA0 && cp <= 0xFF)) { out += static_cast<char>(cp); continue; }
        int found = -1;
        for (int k = 0; k < 32; ++k)
            if (kCp1252High[k] == cp) found = k;
        if (found >= 0) { out += static_cast<char>(0x80 + found); continue; }
        out += '?';
        if (unmapped) ++*unmapped;
    }
    return out;
}

std::string extension_of(const std::string& name) {
    auto dot = name.find_last_of('.');
    if (dot == std::string::npos || dot == 0 || dot + 1 == name.size()) return {};
    std::string ext = name.substr(dot + 1);
    if (ext.size() > 12) return {};  // no es una extensión real ("Archivo.v2 final de 2020")
    for (auto& ch : ext) ch = static_cast<char>(std::tolower(static_cast<unsigned char>(ch)));
    return ext;
}

std::string group_thousands(int64_t n, const NumberFormat& nf) {
    bool neg = n < 0;
    std::string digits = std::to_string(neg ? -n : n);
    std::string out;
    int count = 0;
    for (auto it = digits.rbegin(); it != digits.rend(); ++it) {
        if (count && count % 3 == 0) out.insert(out.begin(), nf.thousands_sep);
        out.insert(out.begin(), *it);
        ++count;
    }
    return neg ? "-" + out : out;
}

std::string human_size(int64_t bytes, SizeBase base, const NumberFormat& nf) {
    static const char* kUnits[] = {"B", "KB", "MB", "GB", "TB", "PB"};
    const double step = base == SizeBase::Decimal ? 1000.0 : 1024.0;
    double v = static_cast<double>(bytes);
    int u = 0;
    while (std::fabs(v) >= step && u < 5) {
        v /= step;
        ++u;
    }
    if (u == 0) return group_thousands(bytes, nf) + " B";
    // 3 cifras significativas: 1,09 TB · 57,6 GB · 512 MB
    int decimals = std::fabs(v) < 10 ? 2 : (std::fabs(v) < 100 ? 1 : 0);
    char buf[32];
    std::snprintf(buf, sizeof buf, "%.*f", decimals, v);
    std::string s = buf;
    for (auto& ch : s)
        if (ch == '.') ch = nf.decimal_sep;
    return s + " " + kUnits[u];
}

int natural_compare(std::string_view a, std::string_view b) {
    auto digit = [](char c) { return c >= '0' && c <= '9'; };
    auto low = [](char c) { return (c >= 'A' && c <= 'Z') ? static_cast<char>(c - 'A' + 'a') : c; };
    size_t i = 0, j = 0;
    while (i < a.size() && j < b.size()) {
        if (digit(a[i]) && digit(b[j])) {
            // Números: sin los ceros de delante, el más largo es mayor; si igual de largos, cifra a cifra.
            size_t ia = i, jb = j;
            while (ia < a.size() && a[ia] == '0') ++ia;
            while (jb < b.size() && b[jb] == '0') ++jb;
            size_t ea = ia, eb = jb;
            while (ea < a.size() && digit(a[ea])) ++ea;
            while (eb < b.size() && digit(b[eb])) ++eb;
            if (ea - ia != eb - jb) return ea - ia < eb - jb ? -1 : 1;
            for (size_t k = 0; k < ea - ia; ++k)
                if (a[ia + k] != b[jb + k]) return a[ia + k] < b[jb + k] ? -1 : 1;
            i = ea;
            j = eb;
            continue;
        }
        const unsigned char ca = static_cast<unsigned char>(low(a[i])), cb = static_cast<unsigned char>(low(b[j]));
        if (ca != cb) return ca < cb ? -1 : 1;
        ++i;
        ++j;
    }
    if (i < a.size()) return 1;
    if (j < b.size()) return -1;
    const int r = a.compare(b);
    return r < 0 ? -1 : (r > 0 ? 1 : 0);
}

void register_natural_collation(void* db) {
    sqlite3_create_collation(
        static_cast<sqlite3*>(db), "TTNATURAL", SQLITE_UTF8, nullptr,
        [](void*, int na, const void* pa, int nb, const void* pb) {
            return natural_compare(std::string_view(static_cast<const char*>(pa), static_cast<size_t>(na)),
                                   std::string_view(static_cast<const char*>(pb), static_cast<size_t>(nb)));
        });
}

}  // namespace totalteca
