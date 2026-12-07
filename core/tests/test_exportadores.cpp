// TotalTeca 2026 – pruebas de los informes en Excel, Word y LibreOffice
// (.xlsx, .docx, .ods y .odt) y del escritor ZIP.
#include <cstdint>
#include <cstdio>
#include <fstream>
#include <iostream>
#include <iterator>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

#include <zlib.h>

#include "totalteca/report.hpp"
#include "totalteca/zipwriter.hpp"

using namespace totalteca;

static int failures = 0;

#define CHECK(cond)                                                              \
    do {                                                                         \
        if (!(cond)) {                                                           \
            ++failures;                                                          \
            std::cerr << "FALLO " << __FILE__ << ":" << __LINE__ << "  " #cond "\n"; \
        }                                                                        \
    } while (0)

namespace {

uint32_t rd16(const std::string& s, size_t p) {
    return static_cast<unsigned char>(s[p]) | (static_cast<unsigned char>(s[p + 1]) << 8);
}
uint32_t rd32(const std::string& s, size_t p) { return rd16(s, p) | (rd16(s, p + 2) << 16); }

std::string inflate_raw(const std::string& in, size_t usize) {
    std::string out(usize, '\0');
    if (usize == 0) return out;
    z_stream zs{};
    if (inflateInit2(&zs, -15) != Z_OK) throw std::runtime_error("inflateInit2");
    zs.next_in = reinterpret_cast<Bytef*>(const_cast<char*>(in.data()));
    zs.avail_in = static_cast<uInt>(in.size());
    zs.next_out = reinterpret_cast<Bytef*>(&out[0]);
    zs.avail_out = static_cast<uInt>(out.size());
    int r = inflate(&zs, Z_FINISH);
    inflateEnd(&zs);
    if (r != Z_STREAM_END) throw std::runtime_error("inflate");
    return out;
}

struct ZipEntry {
    uint16_t method;
    std::string data;
};

// Lector mínimo: recorre las cabeceras locales, descomprime y comprueba el CRC.
// Devuelve las entradas en orden (nombre, entrada).
std::vector<std::pair<std::string, ZipEntry>> read_zip(const std::string& z) {
    std::vector<std::pair<std::string, ZipEntry>> out;
    size_t p = 0;
    while (p + 30 <= z.size() && rd32(z, p) == 0x04034b50) {
        uint16_t flags = static_cast<uint16_t>(rd16(z, p + 6));
        uint16_t method = static_cast<uint16_t>(rd16(z, p + 8));
        uint32_t crc = rd32(z, p + 14), csize = rd32(z, p + 18), usize = rd32(z, p + 22);
        uint32_t nlen = rd16(z, p + 26), elen = rd16(z, p + 28);
        if (!(flags & 0x0800)) throw std::runtime_error("falta el indicador UTF-8");
        std::string name = z.substr(p + 30, nlen);
        std::string raw = z.substr(p + 30 + nlen + elen, csize);
        std::string data = method == 0 ? raw : inflate_raw(raw, usize);
        if (data.size() != usize) throw std::runtime_error("tamaño incorrecto en " + name);
        uLong c = crc32(crc32(0L, Z_NULL, 0), reinterpret_cast<const Bytef*>(data.data()), static_cast<uInt>(data.size()));
        if (c != crc) throw std::runtime_error("CRC incorrecto en " + name);
        out.push_back({name, ZipEntry{method, data}});
        p += 30 + nlen + elen + csize;
    }
    if (p + 4 > z.size() || rd32(z, p) != 0x02014b50) throw std::runtime_error("falta el directorio central");
    // Fin del directorio central: el número de entradas debe coincidir.
    size_t eocd = z.size() - 22;
    if (rd32(z, eocd) != 0x06054b50) throw std::runtime_error("falta el fin del directorio central");
    if (rd16(z, eocd + 10) != out.size()) throw std::runtime_error("número de entradas incorrecto");
    if (rd32(z, eocd + 16) != p) throw std::runtime_error("posición del directorio central incorrecta");
    return out;
}

std::string all_text(const std::vector<std::pair<std::string, ZipEntry>>& entries) {
    std::string s;
    for (auto& e : entries) s += e.second.data;
    return s;
}

bool has_entry(const std::vector<std::pair<std::string, ZipEntry>>& entries, const std::string& name) {
    for (auto& e : entries)
        if (e.first == name) return true;
    return false;
}

ReportTable sample() {
    ReportTable t;
    t.title = "Informe de prueba: España & Peñíscola";
    t.subtitle = "Generado el 07/12/2026 por TotalTeca 2026";
    t.headers = {"Nombre", "Tamaño", "Tipo"};
    t.right_align = {false, true, false};
    t.rows = {{"Canción <1>.flac", "34,5 MB", "Audio FLAC"},
              {"Año \"2026\"  con  espacios", "1,2 GB", "Vídeo MKV"},
              {"Ñandú", "", ""}};
    t.totals = {"Total: 3 archivos", "1,2 GB", ""};
    t.notes = {"Tamaños en unidades decimales (1 GB = 1.000.000.000 bytes)."};
    return t;
}

}  // namespace

static void test_zipwriter() {
    ZipWriter z(1796601600);  // 07/12/2026
    z.add("mimetype", "application/test", false);
    z.add("carpeta/ñandú.txt", std::string(5000, 'a') + "ñ");
    z.add("vacío.txt", "");
    std::string zip = z.finish();
    CHECK(zip.compare(0, 4, "PK\x03\x04") == 0);
    auto e = read_zip(zip);
    CHECK(e.size() == 3);
    CHECK(e[0].first == "mimetype" && e[0].second.method == 0 && e[0].second.data == "application/test");
    CHECK(e[1].first == "carpeta/ñandú.txt" && e[1].second.method == 8);
    CHECK(e[1].second.data.size() == 5002);
    CHECK(e[2].first == "vacío.txt" && e[2].second.data.empty());
}

static void test_formato(ReportFormat f, const char* nombre, const char* mimetype,
                         std::initializer_list<const char*> partes) {
    std::string zip = render_report(sample(), f);
    CHECK(zip.size() > 22);
    CHECK(zip.compare(0, 4, "PK\x03\x04") == 0);
    std::vector<std::pair<std::string, ZipEntry>> e;
    try {
        e = read_zip(zip);
    } catch (const std::exception& ex) {
        ++failures;
        std::cerr << "FALLO " << nombre << ": " << ex.what() << "\n";
        return;
    }
    for (const char* p : partes)
        if (!has_entry(e, p)) {
            ++failures;
            std::cerr << "FALLO " << nombre << ": falta " << p << "\n";
        }
    if (mimetype) {
        // OpenDocument: «mimetype» primero, sin comprimir y legible en la posición 38.
        CHECK(!e.empty() && e[0].first == "mimetype" && e[0].second.method == 0 && e[0].second.data == mimetype);
        CHECK(zip.compare(30, 8, "mimetype") == 0);
        CHECK(zip.compare(38, std::string(mimetype).size(), mimetype) == 0);
    }
    std::string text = all_text(e);
    CHECK(text.find("Peñíscola") != std::string::npos);
    CHECK(text.find("Ñandú") != std::string::npos);
    CHECK(text.find("&amp;") != std::string::npos);
    CHECK(text.find("&lt;1&gt;") != std::string::npos);
    CHECK(text.find("&quot;2026&quot;") != std::string::npos);
    CHECK(text.find("Canción <1>") == std::string::npos);  // nunca sin escapar
}

int main() {
    test_zipwriter();
    test_formato(ReportFormat::Xlsx, "xlsx", nullptr,
                 {"[Content_Types].xml", "_rels/.rels", "xl/workbook.xml", "xl/_rels/workbook.xml.rels",
                  "xl/worksheets/sheet1.xml", "xl/styles.xml"});
    test_formato(ReportFormat::Docx, "docx", nullptr, {"[Content_Types].xml", "_rels/.rels", "word/document.xml"});
    test_formato(ReportFormat::Ods, "ods", "application/vnd.oasis.opendocument.spreadsheet",
                 {"META-INF/manifest.xml", "content.xml", "styles.xml"});
    test_formato(ReportFormat::Odt, "odt", "application/vnd.oasis.opendocument.text",
                 {"META-INF/manifest.xml", "content.xml", "styles.xml"});

    // save_report escribe los bytes tal cual (en binario).
    const std::string path = "tt_prueba_exportadores.xlsx";
    save_report(sample(), ReportFormat::Xlsx, path);
    {
        std::ifstream in(path, std::ios::binary);
        CHECK(static_cast<bool>(in));
        std::string buf((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
        in.close();
        CHECK(buf.compare(0, 4, "PK\x03\x04") == 0);
        CHECK(!read_zip(buf).empty());
        std::remove(path.c_str());
    }

    if (failures) {
        std::cerr << failures << " pruebas fallidas\n";
        return 1;
    }
    std::cout << "Exportadores: todas las pruebas correctas\n";
    return 0;
}
