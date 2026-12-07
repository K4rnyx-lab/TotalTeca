// TotalTeca 2026 – pruebas de huellas (CRC32, MD5, SHA-1), integridad de copias,
// listados de ROMs (DAT Logiqx y ClrMamePro), cabecera ZIP y verificación de ROMs.
#include <filesystem>
#include <fstream>
#include <iostream>
#include <random>
#include <stdexcept>
#include <string>

#include "totalteca/catalog.hpp"
#include "totalteca/hashing.hpp"
#include "totalteca/romdat.hpp"
#include "totalteca/scanner.hpp"
#include "totalteca/zipwriter.hpp"

using namespace totalteca;
namespace fs = std::filesystem;

static int failures = 0;

#define CHECK(cond)                                                              \
    do {                                                                         \
        if (!(cond)) {                                                           \
            ++failures;                                                          \
            std::cerr << "FALLO " << __FILE__ << ":" << __LINE__ << "  " #cond "\n"; \
        }                                                                        \
    } while (0)

#define CHECK_EQ(a, b)                                                                      \
    do {                                                                                    \
        auto va = (a);                                                                      \
        auto vb = (b);                                                                      \
        if (!(va == vb)) {                                                                  \
            ++failures;                                                                     \
            std::cerr << "FALLO " << __FILE__ << ":" << __LINE__ << "  " #a " = [" << va    \
                      << "] esperado [" << vb << "]\n";                                     \
        }                                                                                   \
    } while (0)

#define CHECK_THROWS(expr)                     \
    do {                                       \
        bool threw_ = false;                   \
        try {                                  \
            (void)(expr);                      \
        } catch (const std::runtime_error&) {  \
            threw_ = true;                     \
        }                                      \
        if (!threw_) {                         \
            ++failures;                        \
            std::cerr << "FALLO " << __FILE__ << ":" << __LINE__ << "  no lanzó: " #expr "\n"; \
        }                                      \
    } while (0)

static std::string u8(const fs::path& p) {
#if defined(__cpp_char8_t)
    auto s = p.u8string();
    return std::string(s.begin(), s.end());
#else
    return p.u8string();
#endif
}

// Ruta desde texto UTF-8 (en Windows, un const char* se leería con la página ANSI).
static fs::path P(const std::string& s) {
#if defined(__cpp_char8_t)
    return fs::path(std::u8string(s.begin(), s.end()));
#else
    return fs::u8path(s);
#endif
}

static void write_file(const fs::path& p, const std::string& data) {
    fs::create_directories(p.parent_path());
    std::ofstream out(p, std::ios::binary | std::ios::trunc);
    out.write(data.data(), static_cast<std::streamsize>(data.size()));
}

static bool contains(const std::vector<std::string>& v, const std::string& s) {
    for (auto& x : v)
        if (x == s) return true;
    return false;
}

// Carpeta temporal propia que se borra al terminar.
struct TempDir {
    fs::path path;
    TempDir() {
        path = fs::temp_directory_path() / ("tt_hashing_" + std::to_string(std::random_device{}()));
        fs::remove_all(path);
        fs::create_directories(path);
    }
    ~TempDir() {
        std::error_code ec;
        fs::remove_all(path, ec);
    }
};

// ---------------------------------------------------------------------------

static void test_vectores() {
    auto e = hash_string("");
    CHECK_EQ(e.crc32, std::string("00000000"));
    CHECK_EQ(e.md5, std::string("d41d8cd98f00b204e9800998ecf8427e"));
    CHECK_EQ(e.sha1, std::string("da39a3ee5e6b4b0d3255bfef95601890afd80709"));
    CHECK_EQ(e.size, int64_t(0));

    auto a = hash_string("abc");
    CHECK_EQ(a.crc32, std::string("352441c2"));
    CHECK_EQ(a.md5, std::string("900150983cd24fb0d6963f7d28e17f72"));
    CHECK_EQ(a.sha1, std::string("a9993e364706816aba3e25717850c26c9cd0d89d"));

    auto f = hash_string("The quick brown fox jumps over the lazy dog");
    CHECK_EQ(f.crc32, std::string("414fa339"));
    CHECK_EQ(f.md5, std::string("9e107d9d372bb6826bd81d3542a419d6"));
    CHECK_EQ(f.sha1, std::string("2fd4e1c67a2d28fced849ee1bb76e7391b93eb12"));

    // FIPS 180: mensaje de 448 bits (relleno en dos bloques).
    auto b = hash_string("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq");
    CHECK_EQ(b.sha1, std::string("84983e441c3bd26ebaae4aa1f95129e5e54670f1"));
    CHECK_EQ(b.md5, std::string("8215ef0796a20bcaaae116d3876c664a"));

    // Un millón de 'a', dado en trozos de tamaño irregular.
    std::string chunk(997, 'a');
    MultiHasher mh;
    size_t left = 1000000;
    while (left) {
        size_t n = std::min(left, chunk.size());
        mh.update(chunk.data(), n);
        left -= n;
    }
    auto m = mh.finish();
    CHECK_EQ(m.sha1, std::string("34aa973cd4c4daa4f61eeb2bdbad27316534016f"));
    CHECK_EQ(m.md5, std::string("7707d6ae4e027c70eea2a935c2296f21"));
    CHECK_EQ(m.size, int64_t(1000000));
    CHECK_EQ(hash_string(std::string(1000000, 'a')).sha1, m.sha1);

    CHECK_EQ(normalize_hash(" 1A2b "), std::string("1a2b"));
    CHECK_EQ(normalize_hash("ABC", 8), std::string("00000abc"));
    CHECK_EQ(normalize_hash("0x414FA339", 8), std::string("414fa339"));
    CHECK_EQ(crc32_hex(0x0000beefu), std::string("0000beef"));
}

static void test_archivo(const TempDir& tmp) {
    // 3,5 MB: varios bloques de 1 MB y uno parcial.
    std::string data;
    data.reserve(3670016);
    for (size_t i = 0; i < 3670016; ++i) data += static_cast<char>((i * 7919) & 0xFF);
    fs::path p = tmp.path / "grande.bin";
    write_file(p, data);
    int calls = 0;
    int64_t last = 0, total = 0;
    auto h = hash_file(u8(p), [&](int64_t done, int64_t t) {
        ++calls;
        last = done;
        total = t;
        return true;
    });
    CHECK(h.has_value());
    if (h) {
        auto ref = hash_string(data);
        CHECK_EQ(h->sha1, ref.sha1);
        CHECK_EQ(h->md5, ref.md5);
        CHECK_EQ(h->crc32, ref.crc32);
        CHECK_EQ(h->size, int64_t(data.size()));
    }
    CHECK_EQ(calls, 5);  // inicio + 4 bloques
    CHECK_EQ(last, int64_t(data.size()));
    CHECK_EQ(total, int64_t(data.size()));

    // Cancelar tras el primer bloque.
    auto c = hash_file(u8(p), [](int64_t done, int64_t) { return done < (1 << 20); });
    CHECK(!c.has_value());

    CHECK_THROWS(hash_file(u8(tmp.path / "no_existe.bin")));
}

// ---------------------------------------------------------------------------

static const char* kXmlDat = R"DAT(<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE datafile PUBLIC "-//Logiqx//DTD ROM Management Datafile//EN" "http://www.logiqx.com/Dats/datafile.dtd">
<!-- Listado de prueba > con signos raros -->
<datafile>
	<header>
		<name>Nintendo - Prueba</name>
		<description>Nintendo - Prueba (20261207) &amp; más</description>
		<version>20261207-000000</version>
		<author>Probador &lt;TT&gt;</author>
		<homepage><![CDATA[No-Intro & <amigos>]]></homepage>
	</header>
	<game name="Juego Uno (Europe) (En,Es)">
		<description>Juego Uno (Europe) (En,Es)</description>
		<rom sha1="a9993e364706816aba3e25717850c26c9cd0d89d" crc="352441C2" size="3" name="Juego Uno (Europe) (En,Es).gb" md5="900150983cd24fb0d6963f7d28e17f72"/>
	</game>
	<game name="Tom &amp; Jerry (USA)" cloneof="Tom &amp; Jerry (Europe)">
		<description>Tom &amp; Jerry &#233;&#x00F1; (USA)</description>
		<rom name="Tom &amp; Jerry (USA).gb" size='43' crc="414fa339" md5="9e107d9d372bb6826bd81d3542a419d6"
		     sha1="2fd4e1c67a2d28fced849ee1bb76e7391b93eb12" status="verified" />
	</game>
	<game name="Solo CRC (Japan)">
		<description>Solo CRC</description>
		<rom name="Solo CRC (Japan).gb" size="5" crc="12345"/>
	</game>
	<game name="Dos Partes (World)">
		<description>Dos Partes</description>
		<rom name="Dos Partes (World) (Track 1).bin" size="1" crc="e8b7be43" sha1="86f7e437faa5a7fce15d1ddcb9eaeaea377667b8"/>
		<rom name="Dos Partes (World) (Track 2).bin" size="1" crc="71beeff9" sha1="e9d71f5ee7c92d6dc9e92ffdad17b8bd49418f98"/>
	</game>
	<game name="Sin Volcar (USA)">
		<description>Sin Volcar</description>
		<rom name="Sin Volcar (USA).gb" size="1024" status="nodump"/>
	</game>
</datafile>
)DAT";

static const char* kCmpDat = R"DAT(clrmamepro (
	name "Sega - Prueba"
	description "Sega - Prueba (20261207)"
	version 20261207
	author "Probador"
)

game (
	name "Juego Uno (Europe) (En,Es)"
	description "Juego Uno (Europe) (En,Es)"
	rom ( name "Juego Uno (Europe) (En,Es).md" size 3 crc 352441C2 md5 900150983CD24FB0D6963F7D28E17F72 sha1 A9993E364706816ABA3E25717850C26C9CD0D89D )
)

game (
	name "Carpeta (USA)"
	description "Carpeta (USA)"
	cloneof "Carpeta (Europe)"
	rom ( name "Carpeta (USA)\Disco 1.bin" size 43 crc 414fa339 flags verified )
	rom ( name Sencillo.bin size 1 crc e8b7be43 )
)
)DAT";

static void test_dat_xml() {
    DatFile d = parse_dat(kXmlDat);
    CHECK_EQ(d.format, std::string("logiqx"));
    CHECK_EQ(d.name, std::string("Nintendo - Prueba"));
    CHECK_EQ(d.description, std::string("Nintendo - Prueba (20261207) & más"));
    CHECK_EQ(d.version, std::string("20261207-000000"));
    CHECK_EQ(d.author, std::string("Probador <TT>"));
    CHECK_EQ(d.homepage, std::string("No-Intro & <amigos>"));
    CHECK_EQ(d.games.size(), size_t(5));
    if (d.games.size() == 5) {
        const auto& g0 = d.games[0];
        CHECK_EQ(g0.roms.size(), size_t(1));
        CHECK_EQ(g0.roms[0].name, std::string("Juego Uno (Europe) (En,Es).gb"));
        CHECK_EQ(g0.roms[0].crc, std::string("352441c2"));
        CHECK_EQ(g0.roms[0].size, int64_t(3));
        const auto& g1 = d.games[1];
        CHECK_EQ(g1.name, std::string("Tom & Jerry (USA)"));
        CHECK_EQ(g1.cloneof, std::string("Tom & Jerry (Europe)"));
        CHECK_EQ(g1.description, std::string("Tom & Jerry \xC3\xA9\xC3\xB1 (USA)"));
        CHECK_EQ(g1.roms[0].name, std::string("Tom & Jerry (USA).gb"));
        CHECK_EQ(g1.roms[0].size, int64_t(43));
        CHECK_EQ(g1.roms[0].status, std::string("verified"));
        CHECK_EQ(d.games[2].roms[0].crc, std::string("00012345"));
        CHECK_EQ(d.games[3].roms.size(), size_t(2));
        CHECK_EQ(d.games[4].roms[0].status, std::string("nodump"));
    }

    // Codificación ISO-8859-1 declarada: se convierte a UTF-8.
    std::string latin = "<?xml version=\"1.0\" encoding=\"ISO-8859-1\"?><datafile><header><name>Espa\xF1"
                        "a</name></header><game name=\"Ni\xF1o\"><rom name=\"a\" size=\"1\" crc=\"1\"/></game></datafile>";
    DatFile l = parse_logiqx_xml(latin);
    CHECK_EQ(l.name, std::string("Espa\xC3\xB1" "a"));
    CHECK_EQ(l.games.size(), size_t(1));
    if (!l.games.empty()) CHECK_EQ(l.games[0].name, std::string("Ni\xC3\xB1o"));

    CHECK_EQ(xml_unescape("a &amp; b &lt;c&gt; &quot;d&quot; &apos;e&apos; &#65;&#x42; &raro; & suelto"),
             std::string("a & b <c> \"d\" 'e' AB &raro; & suelto"));

    CHECK_THROWS(parse_logiqx_xml("<otro><game name=\"x\"/></otro>"));
    CHECK_THROWS(parse_logiqx_xml("<datafile><game name=\"x"));

    // Archivo grande: 60.000 juegos (unos 10 MB).
    std::string big = "<?xml version=\"1.0\"?>\n<datafile><header><name>Grande</name></header>\n";
    for (int i = 0; i < 60000; ++i) {
        std::string n = "Juego " + std::to_string(i) + " (World)";
        big += "\t<game name=\"" + n + "\">\n\t\t<description>" + n + "</description>\n\t\t<rom name=\"" + n +
               ".bin\" size=\"" + std::to_string(i) + "\" crc=\"" + crc32_hex(static_cast<uint32_t>(i)) +
               "\" sha1=\"" + std::string(40, 'a') + "\"/>\n\t</game>\n";
    }
    big += "</datafile>\n";
    DatFile g = parse_dat(big);
    CHECK_EQ(g.games.size(), size_t(60000));
    if (g.games.size() == 60000) {
        CHECK_EQ(g.games[59999].roms[0].size, int64_t(59999));
        CHECK_EQ(g.games[59999].description, std::string("Juego 59999 (World)"));
    }
}

static void test_dat_cmp() {
    DatFile d = parse_dat(kCmpDat);
    CHECK_EQ(d.format, std::string("clrmamepro"));
    CHECK_EQ(d.name, std::string("Sega - Prueba"));
    CHECK_EQ(d.version, std::string("20261207"));
    CHECK_EQ(d.games.size(), size_t(2));
    if (d.games.size() == 2) {
        CHECK_EQ(d.games[0].roms[0].md5, std::string("900150983cd24fb0d6963f7d28e17f72"));
        CHECK_EQ(d.games[0].roms[0].sha1, std::string("a9993e364706816aba3e25717850c26c9cd0d89d"));
        CHECK_EQ(d.games[1].cloneof, std::string("Carpeta (Europe)"));
        CHECK_EQ(d.games[1].roms.size(), size_t(2));
        CHECK_EQ(d.games[1].roms[0].name, std::string("Carpeta (USA)\\Disco 1.bin"));
        CHECK_EQ(d.games[1].roms[0].status, std::string("verified"));
        CHECK_EQ(d.games[1].roms[1].name, std::string("Sencillo.bin"));
        CHECK_EQ(d.games[1].roms[1].size, int64_t(1));
    }
    CHECK_THROWS(parse_clrmamepro("game ( name \"x\" "));
    CHECK_THROWS(parse_clrmamepro("nada que ver"));
}

// ---------------------------------------------------------------------------

static void test_zip_y_verificacion(const TempDir& tmp) {
    // ZIP sin comprimir y ZIP comprimido, con una ROM; y otro con dos.
    {
        ZipWriter z;
        z.add("Tom & Jerry (USA).gb", "The quick brown fox jumps over the lazy dog", false);
        write_file(tmp.path / "Tom & Jerry (USA).zip", z.finish());
    }
    {
        ZipWriter z;
        z.add("otro nombre.gb", "abc", true);
        write_file(tmp.path / "juego1.zip", z.finish());
    }
    {
        ZipWriter z;
        z.add("carpeta/", "", false);
        z.add("carpeta/a.bin", "a", false);
        z.add("b.bin", "b", false);
        write_file(tmp.path / "varios.zip", z.finish());
    }

    auto members = zip_members(u8(tmp.path / "Tom & Jerry (USA).zip"));
    CHECK_EQ(members.size(), size_t(1));
    if (!members.empty()) {
        CHECK_EQ(members[0].name, std::string("Tom & Jerry (USA).gb"));
        CHECK_EQ(crc32_hex(members[0].crc32), std::string("414fa339"));
        CHECK_EQ(members[0].size, int64_t(43));
        CHECK_EQ(members[0].method, uint16_t(0));
    }
    auto many = zip_members(u8(tmp.path / "varios.zip"));
    CHECK_EQ(many.size(), size_t(3));
    if (many.size() == 3) CHECK(many[0].is_dir);
    CHECK_THROWS(zip_members_from_memory("esto no es un zip, aunque sea largo de sobra"));

    // ZIP escrito a mano (STORED), con comentario al final para obligar a buscar.
    {
        auto put16 = [](std::string& o, uint16_t v) { o += char(v & 0xFF), o += char(v >> 8); };
        auto put32 = [](std::string& o, uint32_t v) {
            for (int i = 0; i < 4; ++i) o += char((v >> (8 * i)) & 0xFF);
        };
        std::string name = "Juego Uno (Europe) (En,Es).gb", body = "abc", z;
        put32(z, 0x04034b50); put16(z, 10); put16(z, 0); put16(z, 0); put16(z, 0); put16(z, 0);
        put32(z, 0x352441c2); put32(z, 3); put32(z, 3); put16(z, uint16_t(name.size())); put16(z, 0);
        z += name + body;
        uint32_t cd = uint32_t(z.size());
        put32(z, 0x02014b50); put16(z, 20); put16(z, 10); put16(z, 0); put16(z, 0); put16(z, 0); put16(z, 0);
        put32(z, 0x352441c2); put32(z, 3); put32(z, 3); put16(z, uint16_t(name.size())); put16(z, 0); put16(z, 0);
        put16(z, 0); put16(z, 0); put32(z, 0); put32(z, 0);
        z += name;
        uint32_t cd_size = uint32_t(z.size()) - cd;
        std::string comment = "comentario PK\x05\x06 falso";
        put32(z, 0x06054b50); put16(z, 0); put16(z, 0); put16(z, 1); put16(z, 1);
        put32(z, cd_size); put32(z, cd); put16(z, uint16_t(comment.size()));
        z += comment;
        auto m = zip_members_from_memory(z);
        CHECK_EQ(m.size(), size_t(1));
        if (!m.empty()) {
            CHECK_EQ(m[0].name, name);
            CHECK_EQ(m[0].crc32, 0x352441c2u);
        }
        write_file(tmp.path / "Juego Uno (Europe) (En,Es).zip", z);
    }

    // Archivos sueltos.
    write_file(tmp.path / "Juego Uno (Europe) (En,Es).gb", "abc");
    write_file(tmp.path / "tomyjerry.gb", "The quick brown fox jumps over the lazy dog");
    write_file(tmp.path / "Dos Partes (World) (Track 1).bin", "a");
    write_file(tmp.path / "casero.gb", "esto no está en ningún listado");

    DatFile dat = parse_dat(kXmlDat);
    std::vector<RomCandidate> cands;
    for (const char* n : {"Juego Uno (Europe) (En,Es).gb", "tomyjerry.gb", "Dos Partes (World) (Track 1).bin",
                          "casero.gb", "Tom & Jerry (USA).zip", "juego1.zip", "Juego Uno (Europe) (En,Es).zip"}) {
        auto c = make_rom_candidate(u8(tmp.path / n));
        CHECK(c.has_value());
        if (c) cands.push_back(*c);
    }
    // Un candidato con solo MD5 (por ejemplo, de una lista externa).
    RomCandidate solo_md5;
    solo_md5.path = "otra/carpeta/x.gb";
    solo_md5.md5 = "9E107D9D372BB6826BD81D3542A419D6";
    cands.push_back(solo_md5);
    // CRC correcto pero tamaño distinto: desconocido.
    RomCandidate crc_mal;
    crc_mal.path = "y.gb";
    crc_mal.crc32 = "414fa339";
    crc_mal.size = 44;
    cands.push_back(crc_mal);

    CHECK(cands.size() == 9);
    if (cands.size() == 9) {
        CHECK(!cands[0].from_zip_header);
        CHECK(cands[4].from_zip_header);
        CHECK_EQ(cands[4].crc32, std::string("414fa339"));
        CHECK_EQ(cands[4].inner_name, std::string("Tom & Jerry (USA).gb"));
        CHECK(cands[4].sha1.empty());
    }

    auto rep = verify_roms(dat, cands);
    CHECK_EQ(rep.files.size(), cands.size());
    if (rep.files.size() == 9) {
        CHECK(rep.files[0].status == RomStatus::Correct);
        CHECK_EQ(rep.files[0].matched_by, std::string("sha1"));
        CHECK_EQ(rep.files[0].game, std::string("Juego Uno (Europe) (En,Es)"));

        CHECK(rep.files[1].status == RomStatus::WrongName);
        CHECK_EQ(rep.files[1].proposed_name, std::string("Tom & Jerry (USA).gb"));

        CHECK(rep.files[2].status == RomStatus::Correct);
        CHECK(rep.files[3].status == RomStatus::Unknown);

        CHECK(rep.files[4].status == RomStatus::Correct);  // .zip con el nombre del juego
        CHECK_EQ(rep.files[4].matched_by, std::string("crc32"));

        CHECK(rep.files[5].status == RomStatus::WrongName);  // juego1.zip
        CHECK_EQ(rep.files[5].proposed_name, std::string("Juego Uno (Europe) (En,Es).zip"));
        CHECK_EQ(rep.files[5].rom, std::string("Juego Uno (Europe) (En,Es).gb"));

        CHECK(rep.files[6].status == RomStatus::Correct);  // ZIP escrito a mano

        CHECK(rep.files[7].status == RomStatus::WrongName);
        CHECK_EQ(rep.files[7].matched_by, std::string("md5"));
        CHECK_EQ(rep.files[7].proposed_name, std::string("Tom & Jerry (USA).gb"));

        CHECK(rep.files[8].status == RomStatus::Unknown);
    }
    CHECK_EQ(rep.correct, int64_t(4));
    CHECK_EQ(rep.wrong_name, int64_t(3));
    CHECK_EQ(rep.unknown, int64_t(2));
    // Falta «Solo CRC»; «Dos Partes» está incompleto; «Sin Volcar» no cuenta (nodump).
    CHECK_EQ(rep.missing_games.size(), size_t(1));
    CHECK(contains(rep.missing_games, "Solo CRC (Japan)"));
    CHECK_EQ(rep.incomplete_games.size(), size_t(1));
    CHECK(contains(rep.incomplete_games, "Dos Partes (World)"));

    // Sin usar la cabecera ZIP: se hashea el .zip entero y no coincide con nada.
    auto entero = make_rom_candidate(u8(tmp.path / "Tom & Jerry (USA).zip"), false);
    CHECK(entero.has_value());
    if (entero) {
        CHECK(!entero->from_zip_header);
        CHECK_EQ(entero->sha1.size(), size_t(40));
        CHECK(verify_roms(dat, {*entero}).files[0].status == RomStatus::Unknown);
    }

    // Contra el DAT de ClrMamePro: nombre con carpeta (se compara solo el nombre).
    DatFile cmp = parse_dat(kCmpDat);
    RomCandidate disco;
    disco.path = u8(tmp.path / "Disco 1.bin");
    disco.crc32 = "414FA339";
    disco.size = 43;
    auto r2 = verify_roms(cmp, {disco});
    CHECK(r2.files[0].status == RomStatus::Correct);
    CHECK_EQ(r2.files[0].game, std::string("Carpeta (USA)"));
    CHECK(contains(r2.missing_games, "Juego Uno (Europe) (En,Es)"));
    CHECK(contains(r2.incomplete_games, "Carpeta (USA)"));
}

// ---------------------------------------------------------------------------

static void test_integridad(const TempDir& tmp) {
    fs::path disco = tmp.path / "copia";
    write_file(disco / "fotos" / "verano.jpg", "foto de verano");
    write_file(disco / "fotos" / "2026" / "nieve.jpg", "foto de nieve");
    write_file(disco / "documentos" / "carta.txt", "Querido amigo:");
    write_file(disco / "documentos" / "factura.pdf", "factura 123");
    write_file(disco / P("léeme ñ.txt"), "texto con tildes");
    write_file(disco / P("música") / P("canción.flac"), std::string(2500000, 'x'));  // varios bloques

    fs::path db = tmp.path / "catalogo.ttc";
    Catalog cat(u8(db));
    ensure_hash_schema(cat);
    ensure_hash_schema(cat);  // dos veces no falla

    ScanResult sr = scan(u8(disco));
    int64_t unit = add_scan_as_unit(cat, sr, "Copia de prueba");
    CHECK(unit > 0);

    auto paths = unit_file_paths(cat, unit);
    CHECK_EQ(paths.size(), size_t(6));
    bool found_deep = false;
    for (auto& [id, rel] : paths)
        if (rel == "fotos/2026/nieve.jpg") found_deep = true;
    CHECK(found_deep);

    // Calcular con progreso; luego otra vez con only_missing (nada que hacer).
    int64_t last_files = -1, last_bytes = -1;
    HashRunOptions opt;
    opt.progress = [&](int64_t fd, int64_t, int64_t bd, int64_t, const std::string&) {
        last_files = fd;
        last_bytes = bd;
        return true;
    };
    auto run = compute_unit_hashes(cat, unit, u8(disco), opt);
    CHECK_EQ(run.hashed, int64_t(6));
    CHECK(run.missing.empty());
    CHECK(run.errors.empty());
    CHECK(!run.cancelled);
    CHECK_EQ(last_files, int64_t(6));
    CHECK(last_bytes > 2500000);

    HashRunOptions again;
    again.only_missing = true;
    auto run2 = compute_unit_hashes(cat, unit, u8(disco), again);
    CHECK_EQ(run2.hashed, int64_t(0));
    CHECK_EQ(run2.skipped, int64_t(6));

    for (auto& [id, rel] : paths) {
        if (rel != "documentos/carta.txt") continue;
        auto h = stored_hashes(cat, id);
        CHECK(h.has_value());
        if (h) {
            CHECK_EQ(h->hashes.sha1, hash_string("Querido amigo:").sha1);
            CHECK_EQ(h->hashes.size, int64_t(14));
            CHECK(!h->computed_at.empty());
        }
    }

    // Todo correcto.
    auto v0 = verify_unit(cat, unit, u8(disco));
    CHECK_EQ(v0.ok.size(), size_t(6));
    CHECK(v0.modified.empty() && v0.missing.empty() && v0.added.empty() && v0.not_hashed.empty());

    std::error_code tec;
    auto carta_time = fs::last_write_time(disco / "documentos" / "carta.txt", tec);
    // Modificar uno (mismo tamaño), otro (distinto tamaño), borrar otro y añadir uno nuevo.
    write_file(disco / "documentos" / "carta.txt", "Querida amiga:");
    write_file(disco / "fotos" / "verano.jpg", "foto de verano retocada");
    fs::remove(disco / "documentos" / "factura.pdf");
    write_file(disco / "fotos" / "2026" / "nueva.jpg", "foto nueva");

    auto v = verify_unit(cat, unit, u8(disco));
    CHECK_EQ(v.ok.size(), size_t(3));
    CHECK(contains(v.ok, "léeme ñ.txt"));
    CHECK(contains(v.ok, "música/canción.flac"));
    CHECK_EQ(v.modified.size(), size_t(2));
    CHECK(contains(v.modified, "documentos/carta.txt"));
    CHECK(contains(v.modified, "fotos/verano.jpg"));
    CHECK_EQ(v.missing.size(), size_t(1));
    CHECK(contains(v.missing, "documentos/factura.pdf"));
    CHECK_EQ(v.added.size(), size_t(1));
    CHECK(contains(v.added, "fotos/2026/nueva.jpg"));
    CHECK(v.errors.empty());
    CHECK(!v.cancelled);

    // Comprobación rápida: con el mismo tamaño y la misma fecha que cuando se
    // calculó la huella, el archivo no se lee y se da por correcto. Devolvemos a
    // carta.txt su fecha antigua: quick no ve el cambio; la verificación completa sí.
    {
        std::error_code ec;
        fs::last_write_time(disco / "documentos" / "carta.txt", carta_time, ec);
        CHECK(!ec);
        HashRunOptions q;
        q.quick = true;
        auto vq = verify_unit(cat, unit, u8(disco), q);
        CHECK(contains(vq.ok, "documentos/carta.txt"));
        CHECK(contains(vq.modified, "fotos/verano.jpg"));  // el tamaño distinto se ve siempre
        CHECK(contains(verify_unit(cat, unit, u8(disco)).modified, "documentos/carta.txt"));
    }

    // Cancelar la verificación.
    HashRunOptions cancel;
    cancel.progress = [](int64_t, int64_t, int64_t, int64_t, const std::string&) { return false; };
    auto vc = verify_unit(cat, unit, u8(disco), cancel);
    CHECK(vc.cancelled);

    // Desde otra raíz que no existe: todo falta.
    auto vm = verify_unit(cat, unit, u8(tmp.path / "no_existe"));
    CHECK_EQ(vm.missing.size(), size_t(6));

    // Al borrar entradas del catálogo se borran sus huellas (ON DELETE CASCADE).
    int64_t some_id = paths.front().first;
    cat.delete_entries({some_id});
    CHECK(!stored_hashes(cat, some_id).has_value());

    // Archivo catalogado sin huella.
    write_file(disco / "otra.txt", "otra");
    ScanResult sr2 = scan(u8(disco));
    int64_t unit2 = add_scan_as_unit(cat, sr2, "Sin huellas");
    auto vn = verify_unit(cat, unit2, u8(disco));
    CHECK_EQ(vn.not_hashed.size(), size_t(7));
    CHECK(vn.ok.empty());

    // Dentro de una transacción abierta (modo de guardado manual) también funciona.
    cat.begin();
    auto run3 = compute_unit_hashes(cat, unit2, u8(disco));
    CHECK_EQ(run3.hashed, int64_t(7));
    cat.rollback();
    CHECK_EQ(verify_unit(cat, unit2, u8(disco)).not_hashed.size(), size_t(7));
}

int main() {
    try {
        TempDir tmp;
        test_vectores();
        test_archivo(tmp);
        test_dat_xml();
        test_dat_cmp();
        test_zip_y_verificacion(tmp);
        test_integridad(tmp);
    } catch (const std::exception& e) {
        std::cerr << "EXCEPCIÓN: " << e.what() << "\n";
        return 1;
    }
    if (failures) {
        std::cerr << failures << " comprobaciones fallidas\n";
        return 1;
    }
    std::cout << "test_hashing: todo correcto\n";
    return 0;
}
