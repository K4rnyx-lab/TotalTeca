// TotalTeca 2026 – idioma de los textos del núcleo.
#include "totalteca/idioma.hpp"

#include <atomic>
#include <cstring>
#include <unordered_map>

namespace totalteca {
namespace {

std::atomic<int> g_idioma{0};

struct Igual {
    bool operator()(const char* a, const char* b) const { return std::strcmp(a, b) == 0; }
};
struct Hash {
    size_t operator()(const char* s) const {
        size_t h = 1469598103934665603ull;
        for (; *s; ++s) h = (h ^ static_cast<unsigned char>(*s)) * 1099511628211ull;
        return h;
    }
};

const std::unordered_map<const char*, const char*, Hash, Igual>& mapa() {
    static const auto m = [] {
        std::unordered_map<const char*, const char*, Hash, Igual> r;
        for (auto& p : tabla_ingles()) r.emplace(p.first, p.second);
        return r;
    }();
    return m;
}

}  // namespace

const std::vector<std::pair<const char*, const char*>>& tabla_ingles() {
    static const std::vector<std::pair<const char*, const char*>> t = {
#include "idioma_en.inc"
    };
    return t;
}

void set_language(Idioma idioma) { g_idioma = static_cast<int>(idioma); }
Idioma language() { return static_cast<Idioma>(g_idioma.load()); }

const char* tr(const char* es) {
    if (!in_english() || !es) return es;
    auto it = mapa().find(es);
    return it == mapa().end() ? es : it->second;
}

std::string trf(const char* es, std::initializer_list<std::string> datos) {
    const std::string plantilla = tr(es);
    std::string out;
    out.reserve(plantilla.size() + 32);
    for (size_t i = 0; i < plantilla.size(); ++i) {
        if (plantilla[i] == '{' && i + 2 < plantilla.size() && plantilla[i + 2] == '}' && plantilla[i + 1] >= '0' &&
            plantilla[i + 1] <= '9') {
            size_t k = static_cast<size_t>(plantilla[i + 1] - '0');
            if (k < datos.size()) out += *(datos.begin() + k);
            i += 2;
        } else {
            out += plantilla[i];
        }
    }
    return out;
}

std::string comillas(const std::string& texto) {
    return in_english() ? "\xE2\x80\x9C" + texto + "\xE2\x80\x9D" : "\xC2\xAB" + texto + "\xC2\xBB";
}

const char* plural(long long n, const char* singular, const char* plural_) { return tr(n == 1 ? singular : plural_); }

}  // namespace totalteca
