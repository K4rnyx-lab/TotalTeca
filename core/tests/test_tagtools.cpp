// TotalTeca 2026 – pruebas de las herramientas de etiquetado y renombrado:
// nombre desde etiquetas, etiquetas desde el nombre, limpieza, numeración,
// buscar y reemplazar, vista previa y deshacer/rehacer.
#include <iostream>
#include <string>
#include <vector>

#include "totalteca/tagtools.hpp"

using namespace totalteca;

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

static bool contains(const std::string& s, const std::string& part) { return s.find(part) != std::string::npos; }

static std::string join(const std::vector<std::string>& v) {
    std::string s;
    for (const auto& x : v) s += (s.empty() ? "" : "|") + x;
    return s;
}

static TagSet sabina() {
    TagSet t;
    t["artista"] = {"Joaquín Sabina"};
    t["anio"] = {"1992"};
    t["album"] = {"Física y Química"};
    t["pista"] = {"3/12"};
    t["titulo"] = {"¿Quién me ha robado el mes de abril?"};
    return t;
}

// --- Campos -----------------------------------------------------------------

static void test_campos() {
    CHECK_EQ(canonical_fields().size(), size_t(12));
    CHECK_EQ(canonical_field("Año"), std::string("anio"));
    CHECK_EQ(canonical_field("Título"), std::string("titulo"));
    CHECK_EQ(canonical_field("TRACKNUMBER"), std::string("pista"));
    CHECK_EQ(canonical_field("Album Artist"), std::string("artista_album"));
    CHECK_EQ(canonical_field("Género"), std::string("genero"));
    CHECK_EQ(canonical_field("Mi campo"), std::string("mi_campo"));
    CHECK(is_numeric_field("pista"));
    CHECK(!is_numeric_field("titulo"));

    TagSet t;
    t["artista"] = {"Shakira", "", "Alejandro Sanz"};
    CHECK_EQ(tag_join(t, "artista"), std::string("Shakira; Alejandro Sanz"));
    CHECK_EQ(tag_first(t, "artista"), std::string("Shakira"));
    CHECK_EQ(tag_first(t, "titulo"), std::string(""));
    tag_put(t, "titulo", "La tortura");
    CHECK_EQ(tag_first(t, "titulo"), std::string("La tortura"));
    tag_put(t, "titulo", "");
    CHECK(t.count("titulo") == 0);
}

// --- 1. Nombre desde etiquetas ----------------------------------------------

static std::string nombre(const TagSet& t, const std::string& pat, const NameOptions& o = {}) {
    NameResult r = name_from_tags(t, pat, o);
    return r.ok ? r.name : "ERROR: " + r.error;
}

static void test_nombre_desde_etiquetas() {
    TagSet t = sabina();
    CHECK_EQ(nombre(t, "%artista%/%anio% - %album%/%pista:00% - %titulo%"),
             std::string("Joaquín Sabina/1992 - Física y Química/03 - ¿Quién me ha robado el mes de abril_"));
    CHECK_EQ(nombre(t, "%pista:000%"), std::string("003"));
    CHECK_EQ(nombre(t, "%pista%"), std::string("3"));
    CHECK_EQ(nombre(t, "%Año% - %ÁLBUM%"), std::string("1992 - Física y Química"));  // alias y mayúsculas
    CHECK_EQ(nombre(t, "%artista%\\%album%"), std::string("Joaquín Sabina/Física y Química"));
    CHECK_EQ(nombre(t, "100%% %artista%"), std::string("100% Joaquín Sabina"));

    // Caracteres prohibidos en Windows y carácter de sustitución configurable.
    TagSet ac;
    ac["artista"] = {"AC/DC"};
    ac["titulo"] = {"What's Next: \"Live\" <1979> | *Edit*"};
    CHECK_EQ(nombre(ac, "%artista% - %titulo%"), std::string("AC_DC - What's Next_ _Live_ _1979_ _ _Edit_"));
    NameOptions guion;
    guion.replacement = "-";
    CHECK_EQ(nombre(ac, "%artista%", guion), std::string("AC-DC"));
    NameOptions nada;
    nada.replacement = "";
    CHECK_EQ(nombre(ac, "%artista%", nada), std::string("ACDC"));
    NameOptions mala;
    mala.replacement = "/";
    CHECK(contains(nombre(ac, "%artista%", mala), "sustitución"));

    // Sin espacios ni puntos al final, y nombres reservados de Windows.
    TagSet raro;
    raro["titulo"] = {"Hola... "};
    raro["album"] = {"CON"};
    raro["artista"] = {"aux"};
    raro["genero"] = {"Com1.txt"};
    CHECK_EQ(nombre(raro, "%titulo%"), std::string("Hola"));
    CHECK_EQ(nombre(raro, "%album%"), std::string("CON_"));
    CHECK_EQ(nombre(raro, "%artista%/%album%"), std::string("aux_/CON_"));
    CHECK_EQ(nombre(raro, "%genero%"), std::string("Com1_.txt"));
    CHECK_EQ(nombre(raro, "%album%s"), std::string("CONs"));  // «CONs» no está reservado
    CHECK_EQ(sanitize_component("  NUL .mp3"), std::string("NUL_ .mp3"));
    CHECK_EQ(sanitize_component("  hola. . "), std::string("hola"));
    CHECK_EQ(sanitize_component("LPT1"), std::string("LPT1_"));
    CHECK_EQ(sanitize_component("Niño: ñandú"), std::string("Niño_ ñandú"));

    // Campos vacíos: se quita el separador sobrante...
    TagSet v;
    v["pista"] = {"3"};
    v["titulo"] = {"Título"};
    v["album"] = {"Álbum"};
    CHECK_EQ(nombre(v, "%pista:00% - %artista% - %titulo%"), std::string("03 - Título"));
    CHECK_EQ(nombre(v, "%artista% - %pista:00% - %titulo%"), std::string("03 - Título"));
    CHECK_EQ(nombre(v, "%pista:00% - %titulo% - %artista%"), std::string("03 - Título"));
    CHECK_EQ(nombre(v, "%anio% - %artista% - %titulo%"), std::string("Título"));
    CHECK_EQ(nombre(v, "%album% (%anio%)"), std::string("Álbum"));
    CHECK_EQ(nombre(v, "[%anio%] %album%"), std::string("Álbum"));
    CHECK_EQ(nombre(v, "%album% - Disco %disco%"), std::string("Álbum"));
    CHECK_EQ(nombre(v, "%genero%/%album%/%titulo%"), std::string("Álbum/Título"));  // carpeta vacía omitida
    // ... o se pone un texto.
    NameOptions ph;
    ph.empty_mode = EmptyField::Placeholder;
    CHECK_EQ(nombre(v, "%pista:00% - %artista% - %titulo%", ph), std::string("03 - Desconocido - Título"));
    ph.empty_text = "Sin artista";
    CHECK_EQ(nombre(v, "%artista%/%titulo%", ph), std::string("Sin artista/Título"));
    // Nombre vacío: error claro.
    TagSet sin_titulo;
    sin_titulo["artista"] = {"Queen"};
    NameResult r = name_from_tags(sin_titulo, "%titulo%");
    CHECK(!r.ok);
    CHECK(contains(r.error, "%titulo%"));

    // Varios valores.
    TagSet duo;
    duo["artista"] = {"Shakira", "Alejandro Sanz"};
    duo["titulo"] = {"La tortura"};
    CHECK_EQ(nombre(duo, "%artista% - %titulo%"), std::string("Shakira, Alejandro Sanz - La tortura"));
    NameOptions amp;
    amp.multi_separator = " & ";
    CHECK_EQ(nombre(duo, "%artista%", amp), std::string("Shakira & Alejandro Sanz"));

    // Mayúsculas, tildes y longitud.
    NameOptions up;
    up.case_mode = CaseMode::Upper;
    CHECK_EQ(nombre(t, "%artista%", up), std::string("JOAQUÍN SABINA"));
    NameOptions sin;
    sin.accents = AccentMode::NoAccents;
    TagSet nino;
    nino["titulo"] = {"El niño de la pingüina"};
    CHECK_EQ(nombre(nino, "%titulo%", sin), std::string("El niño de la pinguina"));
    sin.accents = AccentMode::NoMarks;
    sin.enye = EnyeAs::NY;
    CHECK_EQ(nombre(nino, "%titulo%", sin), std::string("El ninyo de la pinguina"));
    NameOptions corto;
    corto.max_component_chars = 5;
    CHECK_EQ(nombre(t, "%artista%", corto), std::string("Joaqu"));
    TagSet hm;
    hm["titulo"] = {"Hola mundo"};
    CHECK_EQ(nombre(hm, "%titulo%", corto), std::string("Hola"));  // sin espacio final tras recortar

    // Errores de plantilla.
    CHECK(contains(nombre(t, "%titulo"), "cierre"));
    CHECK(contains(nombre(t, "%pista:xx%"), "Formato desconocido"));
    CHECK(contains(nombre(t, "%artista%//%titulo%"), "carpeta vacía"));
    CHECK(contains(nombre(t, "/%titulo%"), "carpeta vacía"));
    CHECK(contains(nombre(t, ""), "vacía"));
    CHECK(contains(nombre(t, "%%%"), "cierre"));
    CHECK(contains(nombre(t, "%:00%"), "sin nombre"));

    // Extensiones.
    CHECK_EQ(split_extension("03 - Título.flac").first, std::string("03 - Título"));
    CHECK_EQ(split_extension("03 - Título.flac").second, std::string("flac"));
    CHECK_EQ(split_extension("Vol. 2").second, std::string(""));
    CHECK_EQ(split_extension("Op. 9 No.2").second, std::string(""));
    CHECK_EQ(split_extension("Carpeta.v2/archivo").second, std::string(""));
    CHECK_EQ(split_extension(".flac").second, std::string(""));
    CHECK_EQ(split_extension("disco.m4a").second, std::string("m4a"));
}

// --- 2. Etiquetas desde el nombre -------------------------------------------

static void test_etiquetas_desde_nombre() {
    ParseResult r = tags_from_name(
        "C:\\Música\\Héroes del Silencio\\Senderos de traición\\01 - Entre dos tierras.flac",
        "%artista%/%album%/%pista% - %titulo%");
    CHECK(r.ok);
    CHECK_EQ(tag_first(r.tags, "artista"), std::string("Héroes del Silencio"));
    CHECK_EQ(tag_first(r.tags, "album"), std::string("Senderos de traición"));
    CHECK_EQ(tag_first(r.tags, "pista"), std::string("1"));
    CHECK_EQ(tag_first(r.tags, "titulo"), std::string("Entre dos tierras"));

    r = tags_from_name("03 - Joaquín Sabina - 19 días y 500 noches.mp3", "%pista% - %artista% - %titulo%");
    CHECK(r.ok);
    CHECK_EQ(tag_first(r.tags, "pista"), std::string("3"));
    CHECK_EQ(tag_first(r.tags, "artista"), std::string("Joaquín Sabina"));
    CHECK_EQ(tag_first(r.tags, "titulo"), std::string("19 días y 500 noches"));
    CHECK_EQ(r.tags.size(), size_t(3));

    r = tags_from_name("/home/k/Queen - 1975 - A Night at the Opera - 11 - Bohemian Rhapsody.mp3",
                       "%artista% - %anio% - %album% - %pista% - %titulo%");
    CHECK(r.ok);
    CHECK_EQ(tag_first(r.tags, "artista"), std::string("Queen"));
    CHECK_EQ(tag_first(r.tags, "anio"), std::string("1975"));
    CHECK_EQ(tag_first(r.tags, "album"), std::string("A Night at the Opera"));
    CHECK_EQ(tag_first(r.tags, "pista"), std::string("11"));
    CHECK_EQ(tag_first(r.tags, "titulo"), std::string("Bohemian Rhapsody"));

    // Guiones dentro de los valores: el resto va al último campo.
    r = tags_from_name("AC-DC - Back in Black - Live.mp3", "%artista% - %titulo%");
    CHECK(r.ok);
    CHECK_EQ(tag_first(r.tags, "artista"), std::string("AC-DC"));
    CHECK_EQ(tag_first(r.tags, "titulo"), std::string("Back in Black - Live"));

    // Sin separador entre número y título.
    r = tags_from_name("07Mediterráneo.ogg", "%pista%%titulo%");
    CHECK(r.ok);
    CHECK_EQ(tag_first(r.tags, "pista"), std::string("7"));
    CHECK_EQ(tag_first(r.tags, "titulo"), std::string("Mediterráneo"));

    // Guiones bajos como espacios y ceros a la izquierda.
    r = tags_from_name("01_Mi_canción_favorita.ogg", "%pista% %titulo%");
    CHECK(r.ok);
    CHECK_EQ(tag_first(r.tags, "titulo"), std::string("Mi canción favorita"));
    ParseOptions ceros;
    ceros.keep_leading_zeros = true;
    r = tags_from_name("01 - Intro.mp3", "%pista% - %titulo%", ceros);
    CHECK_EQ(tag_first(r.tags, "pista"), std::string("01"));
    r = tags_from_name("00 - Hidden.mp3", "%pista% - %titulo%");
    CHECK_EQ(tag_first(r.tags, "pista"), std::string("0"));

    // %ignorar% / %*% y texto fijo sin distinguir mayúsculas.
    r = tags_from_name("[MP3] 05 - Song.mp3", "[%*%] %pista% - %titulo%");
    CHECK(r.ok);
    CHECK_EQ(tag_first(r.tags, "pista"), std::string("5"));
    CHECK_EQ(tag_first(r.tags, "titulo"), std::string("Song"));
    CHECK(r.tags.count("ignorar") == 0);
    r = tags_from_name("DISCO 2 - 05.flac", "Disco %disco% - %pista%");
    CHECK(r.ok);
    CHECK_EQ(tag_first(r.tags, "disco"), std::string("2"));
    ParseOptions exacto;
    exacto.ignore_case = false;
    CHECK(!tags_from_name("DISCO 2 - 05.flac", "Disco %disco% - %pista%", exacto).ok);
    // Literal con tilde sin distinguir mayúsculas.
    r = tags_from_name("CANCIÓN 4.mp3", "Canción %pista%");
    CHECK(r.ok);
    CHECK_EQ(tag_first(r.tags, "pista"), std::string("4"));

    // Sin extensión: «Vol. 2» no se toma como extensión.
    r = tags_from_name("Grandes éxitos Vol. 2", "%album%");
    CHECK_EQ(tag_first(r.tags, "album"), std::string("Grandes éxitos Vol. 2"));
    ParseOptions sin_ext;
    sin_ext.has_extension = false;
    r = tags_from_name("Artista - Tema.mp3", "%artista% - %titulo%", sin_ext);
    CHECK_EQ(tag_first(r.tags, "titulo"), std::string("Tema.mp3"));

    // Errores claros.
    r = tags_from_name("Canción suelta.mp3", "%pista% - %titulo%");
    CHECK(!r.ok);
    CHECK(contains(r.error, "no encaja"));
    CHECK(contains(r.error, "un número para %pista%"));
    CHECK(contains(r.error, "al principio"));
    r = tags_from_name("01 Intro.mp3", "%pista% - %titulo%");
    CHECK(!r.ok);
    CHECK(contains(r.error, "« - »"));
    CHECK(contains(r.error, "tras «01»"));
    r = tags_from_name("01 - Intro.mp3", "%pista% - %artista% - %titulo%");
    CHECK(!r.ok);
    CHECK(contains(r.error, "« - »"));
    r = tags_from_name("99 - Álbum.mp3", "%anio% - %album%");
    CHECK(!r.ok);
    CHECK(contains(r.error, "cuatro cifras"));
    r = tags_from_name("tema.mp3", "%artista%/%titulo%");
    CHECK(!r.ok);
    CHECK(contains(r.error, "niveles"));
    r = tags_from_name("Album/01 - x.mp3", "%titulo");
    CHECK(!r.ok);
    CHECK(contains(r.error, "cierre"));

    // Ida y vuelta: nombre desde etiquetas → etiquetas desde el nombre.
    TagSet t = sabina();
    const std::string pat = "%artista%/%anio% - %album%/%pista:00% - %titulo%";
    NameResult n = name_from_tags(t, pat);
    CHECK(n.ok);
    r = tags_from_name("D:/Música/" + n.name + ".mp3", pat);
    CHECK(r.ok);
    CHECK_EQ(tag_first(r.tags, "artista"), std::string("Joaquín Sabina"));
    CHECK_EQ(tag_first(r.tags, "album"), std::string("Física y Química"));
    CHECK_EQ(tag_first(r.tags, "pista"), std::string("3"));
    CHECK_EQ(tag_first(r.tags, "anio"), std::string("1992"));
}

// --- 3. Limpieza ------------------------------------------------------------

static void test_limpieza() {
    TitleCaseOptions es;
    TitleCaseOptions en;
    en.lang = TitleLang::English;

    CHECK_EQ(title_case("LA CANCIÓN DEL VERANO Y LOS AMIGOS", es), std::string("La Canción del Verano y los Amigos"));
    CHECK_EQ(title_case("el niño de la calle", es), std::string("El Niño de la Calle"));
    CHECK_EQ(title_case("entre dos tierras (en directo)", es), std::string("Entre Dos Tierras (En Directo)"));
    CHECK_EQ(title_case("canción para ti", es), std::string("Canción para Ti"));
    CHECK_EQ(title_case("ÁRBOL ÑANDÚ ÜBER", es), std::string("Árbol Ñandú Über"));
    CHECK_EQ(title_case("¿quién me ha robado el mes de abril?", es),
             std::string("¿Quién Me Ha Robado el Mes de Abril?"));
    CHECK_EQ(title_case("a la orilla del mar", es), std::string("A la Orilla del Mar"));
    CHECK_EQ(title_case("vivir así es morir de amor: en directo", es),
             std::string("Vivir Así Es Morir de Amor: En Directo"));
    CHECK_EQ(title_case("canción feat. otro artista", es), std::string("Canción feat. Otro Artista"));

    CHECK_EQ(title_case("the lord of the rings", en), std::string("The Lord of the Rings"));
    CHECK_EQ(title_case("what are you waiting for", en), std::string("What Are You Waiting For"));
    CHECK_EQ(title_case("live at the BBC", en), std::string("Live at the BBC"));
    CHECK_EQ(title_case("AC/DC - highway to hell", en), std::string("AC/DC - Highway to Hell"));
    CHECK_EQ(title_case("back in black - live in rome", en), std::string("Back in Black - Live in Rome"));
    CHECK_EQ(title_case("don't stop me now", en), std::string("Don't Stop Me Now"));
    CHECK_EQ(title_case("hip-hop hooray", en), std::string("Hip-Hop Hooray"));
    CHECK_EQ(title_case("rocky II and the 4th of july", en), std::string("Rocky II and the 4th of July"));
    CHECK_EQ(title_case("song (feat. someone)", en), std::string("Song (feat. Someone)"));
    CHECK_EQ(title_case("STAIRWAY TO HEAVEN", en), std::string("Stairway to Heaven"));
    TitleCaseOptions sin_siglas = en;
    sin_siglas.keep_acronyms = false;
    CHECK_EQ(title_case("live at the BBC", sin_siglas), std::string("Live at the Bbc"));
    TitleCaseOptions extra = es;
    extra.extra_lower_words = {"al"};
    CHECK_EQ(title_case("vuelta al mundo", extra), std::string("Vuelta al Mundo"));

    CHECK_EQ(remove_junk("Despacito (Official Video)"), std::string("Despacito"));
    CHECK_EQ(remove_junk("Song [320kbps]"), std::string("Song"));
    CHECK_EQ(remove_junk("Song [320 Kbps MP3]"), std::string("Song"));
    CHECK_EQ(remove_junk("Canción (Video Oficial) www.musica.com"), std::string("Canción"));
    CHECK_EQ(remove_junk("Track (Live) [HQ]"), std::string("Track (Live)"));
    CHECK_EQ(remove_junk("Bohemian Rhapsody - www.example.net"), std::string("Bohemian Rhapsody"));
    CHECK_EQ(remove_junk("Tema [www.descargas.org] Bueno"), std::string("Tema Bueno"));
    CHECK_EQ(remove_junk("Tema (https://x.y/z?a=1)"), std::string("Tema"));
    CHECK_EQ(remove_junk("Mi canción (Letra)"), std::string("Mi canción"));
    CHECK_EQ(remove_junk("Mi canción (con letra)"), std::string("Mi canción"));
    CHECK_EQ(remove_junk("Mi canción (Vídeo Oficial)"), std::string("Mi canción"));
    CHECK_EQ(remove_junk("Song (Official Music Video)"), std::string("Song"));
    CHECK_EQ(remove_junk("Song (Lyric Video)"), std::string("Song"));
    CHECK_EQ(remove_junk("Song descargas.com"), std::string("Song"));
    CHECK_EQ(remove_junk("Hola (Remastered 2011)"), std::string("Hola (Remastered 2011)"));
    CHECK_EQ(remove_junk("Will.i.am - Scream & Shout"), std::string("Will.i.am - Scream & Shout"));
    CHECK_EQ(remove_junk("Sin basura - y  espacios"), std::string("Sin basura - y  espacios"));

    CHECK_EQ(unify_featuring("Song ft. Drake"), std::string("Song feat. Drake"));
    CHECK_EQ(unify_featuring("Song (Ft Drake)"), std::string("Song (feat. Drake)"));
    CHECK_EQ(unify_featuring("Song FEATURING Drake"), std::string("Song feat. Drake"));
    CHECK_EQ(unify_featuring("Song Feat. Drake"), std::string("Song feat. Drake"));
    CHECK_EQ(unify_featuring("Song feat. Drake"), std::string("Song feat. Drake"));
    CHECK_EQ(unify_featuring("Feat of Clay"), std::string("Feat of Clay"));
    CHECK_EQ(unify_featuring("Daft Punk"), std::string("Daft Punk"));
    CHECK_EQ(unify_featuring("Canción ft. Niña Pastori"), std::string("Canción feat. Niña Pastori"));

    CHECK_EQ(collapse_spaces("  a   b\t c  "), std::string("a b c"));
    CHECK_EQ(collapse_spaces("año\xC2\xA0\xC2\xA0nuevo"), std::string("año nuevo"));
    CHECK_EQ(collapse_spaces("   "), std::string(""));

    CleanupRules rules;
    rules.title_case = es;
    CHECK_EQ(clean_text("despacito__ft_daddy_yankee_(official_video)", rules),
             std::string("Despacito feat. Daddy Yankee"));
    CleanupRules solo_espacios;
    solo_espacios.underscores_to_spaces = false;
    solo_espacios.remove_junk = false;
    solo_espacios.unify_featuring = false;
    CHECK_EQ(clean_text("  mi_tema   ft. x ", solo_espacios), std::string("mi_tema ft. x"));

    TagSet t;
    t["artista"] = {"  rosalía  ", "j_balvin"};
    t["titulo"] = {"con altura (official video)"};
    t["pista"] = {" 03 "};
    t["comentario"] = {"[www.musica.com]"};
    TagSet c = clean_tags(t, rules);
    CHECK_EQ(join(c["artista"]), std::string("Rosalía|J Balvin"));
    CHECK_EQ(tag_first(c, "titulo"), std::string("Con Altura"));
    CHECK_EQ(tag_first(c, "pista"), std::string(" 03 "));  // los numéricos no se tocan
    CHECK(c.count("comentario") == 0);                      // queda vacío: se borra
    CleanupRules solo_titulo = rules;
    solo_titulo.fields = {"Título"};
    c = clean_tags(t, solo_titulo);
    CHECK_EQ(tag_first(c, "titulo"), std::string("Con Altura"));
    CHECK_EQ(tag_first(c, "artista"), std::string("  rosalía  "));
}

// --- 4. Numeración ----------------------------------------------------------

static std::vector<TagSet> dos_discos() {
    std::vector<TagSet> v(5);
    for (size_t i = 0; i < v.size(); ++i) v[i]["disco"] = {i < 3 ? "1/2" : "2/2"};
    return v;
}

static void test_numeracion() {
    auto v = dos_discos();
    number_tracks(v);
    CHECK_EQ(tag_first(v[0], "pista"), std::string("1"));
    CHECK_EQ(tag_first(v[4], "pista"), std::string("5"));
    CHECK_EQ(tag_first(v[2], "total_pistas"), std::string("5"));
    CHECK(v[0].count("total_discos") == 0);

    v = dos_discos();
    NumberingOptions o;
    o.restart_per_disc = true;
    o.write_total_discs = true;
    o.zero_pad = 2;
    number_tracks(v, o);
    std::vector<std::string> pistas, totales;
    for (const auto& t : v) {
        pistas.push_back(tag_first(t, "pista"));
        totales.push_back(tag_first(t, "total_pistas"));
    }
    CHECK_EQ(join(pistas), std::string("01|02|03|01|02"));
    CHECK_EQ(join(totales), std::string("3|3|3|2|2"));
    CHECK_EQ(tag_first(v[4], "total_discos"), std::string("2"));

    std::vector<TagSet> w(3);
    w[1]["total_pistas"] = {"99"};
    NumberingOptions sin_total;
    sin_total.write_total = false;
    sin_total.start = 10;
    number_tracks(w, sin_total);
    CHECK_EQ(tag_first(w[2], "pista"), std::string("12"));
    CHECK_EQ(tag_first(w[1], "total_pistas"), std::string("99"));
    CHECK(w[0].count("total_pistas") == 0);
}

// --- 5. Buscar y reemplazar -------------------------------------------------

static void test_reemplazar() {
    TagSet t;
    t["album"] = {"Mi ÁLBUM favorito"};
    t["titulo"] = {"01 - Intro", "02 - Álbum"};
    t["artista"] = {"Mercury, Freddie"};

    ReplaceOptions o;
    o.find = "álbum";
    o.replace = "disco";
    ReplaceResult r = find_replace(t, o);
    CHECK(r.ok);
    CHECK_EQ(r.count, 2);
    CHECK_EQ(tag_first(r.tags, "album"), std::string("Mi disco favorito"));
    CHECK_EQ(join(r.tags["titulo"]), std::string("01 - Intro|02 - disco"));

    o.case_sensitive = true;
    r = find_replace(t, o);
    CHECK(r.ok);
    CHECK_EQ(r.count, 0);

    o.case_sensitive = false;
    o.fields = {"Álbum"};
    r = find_replace(t, o);
    CHECK_EQ(r.count, 1);
    CHECK_EQ(join(r.tags["titulo"]), std::string("01 - Intro|02 - Álbum"));

    ReplaceOptions re;
    re.regex = true;
    re.find = "^\\d+\\s*-\\s*";
    re.replace = "";
    re.fields = {"titulo"};
    r = find_replace(t, re);
    CHECK(r.ok);
    CHECK_EQ(r.count, 2);
    CHECK_EQ(join(r.tags["titulo"]), std::string("Intro|Álbum"));

    re.find = "(\\w+), (\\w+)";
    re.replace = "$2 $1";
    re.fields = {"artista"};
    r = find_replace(t, re);
    CHECK_EQ(tag_first(r.tags, "artista"), std::string("Freddie Mercury"));

    // Un valor que queda vacío se quita del campo.
    ReplaceOptions todo;
    todo.find = "Mercury, Freddie";
    r = find_replace(t, todo);
    CHECK(r.tags.count("artista") == 0);

    // Errores en castellano, sin excepciones.
    ReplaceOptions mal;
    mal.regex = true;
    mal.find = "([a-z";
    r = find_replace(t, mal);
    CHECK(!r.ok);
    CHECK(contains(r.error, "no es válida"));
    CHECK(!check_regex("*abc").empty());
    CHECK(contains(check_regex("(abc"), "paréntesis"));
    CHECK(check_regex("^(\\d+) - (.*)$").empty());
    ReplaceOptions vacio;
    r = find_replace(t, vacio);
    CHECK(!r.ok);
    CHECK(contains(r.error, "buscar"));

    std::string out;
    ReplaceOptions guion;
    guion.find = "_";
    guion.replace = " ";
    r = replace_in_text("mi_tema_ñu", guion, out);
    CHECK(r.ok);
    CHECK_EQ(out, std::string("mi tema ñu"));
    CHECK_EQ(r.count, 2);
}

// --- 6. Vista previa y deshacer ---------------------------------------------

static std::vector<BatchItem> lote() {
    std::vector<BatchItem> v(3);
    v[0].path = "C:\\Música\\Pista1.mp3";
    v[0].tags["pista"] = {"1"};
    v[0].tags["titulo"] = {"Entre dos tierras"};
    v[1].path = "C:\\Música\\Pista2.mp3";
    v[1].tags["pista"] = {"2"};
    v[1].tags["titulo"] = {"Maldito duende"};
    v[2].path = "C:\\Música\\Pista3.mp3";
    v[2].tags["pista"] = {"3"};
    return v;
}

static void test_vista_previa() {
    auto items = lote();
    Operation op;
    op.kind = Operation::Kind::RenameFromTags;
    op.pattern = "%pista:00% - %titulo%";
    Preview pv = preview(items, op);
    CHECK(pv.ok);
    CHECK_EQ(pv.batch.items.size(), size_t(3));
    CHECK_EQ(pv.batch.items[0].path_after, std::string("C:\\Música\\01 - Entre dos tierras.mp3"));
    CHECK_EQ(pv.batch.items[1].path_after, std::string("C:\\Música\\02 - Maldito duende.mp3"));
    CHECK_EQ(pv.batch.items[2].path_after, std::string("C:\\Música\\03.mp3"));  // sin título ni « - »
    CHECK(pv.batch.items[0].fields.empty());
    CHECK(pv.problems.empty());
    op.pattern = "%titulo%";
    pv = preview(items, op);
    CHECK_EQ(pv.batch.items.size(), size_t(2));
    CHECK_EQ(pv.problems.size(), size_t(1));  // la pista 3 no tiene título
    CHECK_EQ(pv.problems[0].index, size_t(2));
    CHECK(contains(pv.problems[0].message, "%titulo%"));
    CHECK_EQ(items[0].path, std::string("C:\\Música\\Pista1.mp3"));  // no se aplica nada

    // Subcarpetas y carpeta destino.
    op.pattern = "Disco/%pista:00% - %titulo%";
    op.base_folder = "D:/Ordenado";
    pv = preview(items, op);
    CHECK_EQ(pv.batch.items[0].path_after, std::string("D:/Ordenado/Disco/01 - Entre dos tierras.mp3"));
    op.base_folder.clear();

    // Destinos repetidos (sin distinguir mayúsculas, como Windows).
    auto rep = lote();
    rep[1].tags = rep[0].tags;
    rep[1].tags["titulo"] = {"ENTRE DOS TIERRAS"};
    op.pattern = "%pista:00% - %titulo%";
    rep[1].tags["pista"] = {"1"};
    pv = preview(rep, op);
    CHECK_EQ(pv.batch.items.size(), size_t(2));
    bool coincide = false;
    for (const auto& p : pv.problems)
        if (p.index == 1 && contains(p.message, "coincide")) coincide = true;
    CHECK(coincide);
    // Destino igual a otro archivo del lote que no cambia.
    auto pisa = lote();
    pisa[2].path = "C:\\Música\\01 - Entre dos tierras.mp3";
    pisa[2].tags.clear();  // no se puede renombrar: se queda donde está
    pv = preview(pisa, op);
    CHECK_EQ(pv.batch.items.size(), size_t(1));
    CHECK_EQ(pv.batch.items[0].index, size_t(1));

    // Plantilla mal escrita: error de la operación entera.
    op.pattern = "%pista";
    pv = preview(items, op);
    CHECK(!pv.ok);
    CHECK(contains(pv.error, "cierre"));

    // Etiquetas desde el nombre: antes → después por campo.
    std::vector<BatchItem> nombres(2);
    nombres[0].path = "/música/05 - Mecano - Hijo de la luna.flac";
    nombres[0].tags["titulo"] = {"hijo de la luna"};
    nombres[0].tags["genero"] = {"Pop"};
    nombres[1].path = "/música/sin numero.flac";
    Operation tn;
    tn.kind = Operation::Kind::TagsFromName;
    tn.pattern = "%pista% - %artista% - %titulo%";
    pv = preview(nombres, tn);
    CHECK(pv.ok);
    CHECK_EQ(pv.batch.items.size(), size_t(1));
    CHECK_EQ(pv.problems.size(), size_t(1));
    const ItemChange& ch = pv.batch.items[0];
    CHECK(!ch.renames());
    CHECK_EQ(ch.fields.size(), size_t(3));  // artista, pista, titulo (el género no cambia)
    for (const auto& f : ch.fields) {
        if (f.field == "titulo") {
            CHECK_EQ(join(f.before), std::string("hijo de la luna"));
            CHECK_EQ(join(f.after), std::string("Hijo de la luna"));
        }
        if (f.field == "artista") {
            CHECK(f.before.empty());
            CHECK_EQ(join(f.after), std::string("Mecano"));
        }
    }

    // Limpieza, numeración, reemplazo y campo fijo.
    Operation cl;
    cl.kind = Operation::Kind::Cleanup;
    cl.cleanup.title_case = TitleCaseOptions{};
    pv = preview(items, cl);
    CHECK_EQ(pv.batch.items.size(), size_t(2));  // la pista 3 no tiene texto que limpiar
    Operation nu;
    nu.kind = Operation::Kind::Numbering;
    pv = preview(items, nu);
    CHECK_EQ(pv.batch.items.size(), size_t(3));  // se añade total_pistas = 3
    CHECK_EQ(pv.batch.items[0].fields.size(), size_t(1));
    CHECK_EQ(pv.batch.items[0].fields[0].field, std::string("total_pistas"));
    Operation sf;
    sf.kind = Operation::Kind::SetField;
    sf.field = "Género";
    sf.values = {"Rock español"};
    pv = preview(items, sf);
    CHECK_EQ(pv.batch.items.size(), size_t(3));
    CHECK_EQ(pv.batch.items[2].fields[0].field, std::string("genero"));
    sf.field = "";
    CHECK(!preview(items, sf).ok);

    Operation rn;
    rn.kind = Operation::Kind::Replace;
    rn.replace_in_file_name = true;
    rn.replace.find = "pista";
    rn.replace.replace = "Tema ";
    pv = preview(items, rn);
    CHECK_EQ(pv.batch.items.size(), size_t(3));
    CHECK_EQ(pv.batch.items[0].path_after, std::string("C:\\Música\\Tema 1.mp3"));
    rn.replace.regex = true;
    rn.replace.find = "[";
    pv = preview(items, rn);
    CHECK(!pv.ok);
    CHECK(contains(pv.error, "no es válida"));
}

static void test_deshacer() {
    auto items = lote();
    UndoStack stack;
    CHECK(!stack.can_undo());
    CHECK(!stack.can_redo());
    std::string err;
    CHECK(!stack.undo(items, &err));
    CHECK(contains(err, "deshacer"));

    // Lote 1: renombrar.
    Operation op;
    op.kind = Operation::Kind::RenameFromTags;
    op.pattern = "%pista:00% - %titulo%";
    Preview pv = preview(items, op);
    CHECK(apply_changes(items, pv.batch, &err));
    stack.push(pv.batch);
    CHECK_EQ(items[0].path, std::string("C:\\Música\\01 - Entre dos tierras.mp3"));

    // Lote 2: género.
    Operation sf;
    sf.kind = Operation::Kind::SetField;
    sf.field = "genero";
    sf.values = {"Rock"};
    pv = preview(items, sf);
    CHECK(apply_changes(items, pv.batch, &err));
    stack.push(pv.batch);
    CHECK_EQ(stack.undo_size(), size_t(2));
    CHECK(contains(stack.undo_description(), "genero"));

    // Deshacer el género.
    auto inv = stack.undo(items, &err);
    CHECK(inv.has_value());
    CHECK(inv && contains(inv->description, "Deshacer"));
    CHECK(items[0].tags.count("genero") == 0);
    CHECK(stack.can_redo());
    // Deshacer el renombrado: el lote devuelto sirve para renombrar en disco.
    inv = stack.undo(items, &err);
    CHECK(inv.has_value());
    CHECK_EQ(items[0].path, std::string("C:\\Música\\Pista1.mp3"));
    CHECK(inv && inv->items[0].path_before == "C:\\Música\\01 - Entre dos tierras.mp3");
    CHECK(inv && inv->items[0].path_after == "C:\\Música\\Pista1.mp3");
    CHECK(!stack.can_undo());
    CHECK_EQ(stack.redo_size(), size_t(2));

    // Rehacer los dos.
    CHECK(stack.redo(items, &err).has_value());
    CHECK_EQ(items[1].path, std::string("C:\\Música\\02 - Maldito duende.mp3"));
    CHECK(stack.redo(items, &err).has_value());
    CHECK_EQ(tag_first(items[2].tags, "genero"), std::string("Rock"));
    CHECK(!stack.redo(items, &err).has_value());

    // Si alguien cambia el elemento entre medias, no se deshace nada.
    items[1].tags["genero"] = {"Pop"};
    auto copia = items;
    CHECK(!stack.undo(items, &err).has_value());
    CHECK(contains(err, "genero"));
    CHECK(contains(err, "n.º 2"));
    CHECK_EQ(tag_first(items[0].tags, "genero"), std::string("Rock"));  // nada a medias
    CHECK_EQ(items.size(), copia.size());
    CHECK(stack.can_undo());

    // Un lote nuevo vacía la pila de rehacer; límite de niveles.
    UndoStack corta(2);
    for (int i = 0; i < 3; ++i) {
        ChangeBatch b;
        b.description = "Lote " + std::to_string(i);
        corta.push(b);
    }
    CHECK_EQ(corta.undo_size(), size_t(2));
    CHECK_EQ(corta.undo_description(), std::string("Lote 2"));
    std::vector<BatchItem> nada;
    CHECK(corta.undo(nada).has_value());
    CHECK(corta.can_redo());
    corta.push(ChangeBatch{});
    CHECK(!corta.can_redo());
    corta.clear();
    CHECK(!corta.can_undo());

    // Elemento que ya no existe.
    ChangeBatch fuera;
    ItemChange ic;
    ic.index = 50;
    fuera.items.push_back(ic);
    CHECK(!apply_changes(items, fuera, &err));
    CHECK(contains(err, "ya no está"));
}

int main() {
    test_campos();
    test_nombre_desde_etiquetas();
    test_etiquetas_desde_nombre();
    test_limpieza();
    test_numeracion();
    test_reemplazar();
    test_vista_previa();
    test_deshacer();
    if (failures) {
        std::cerr << failures << " comprobaciones fallidas\n";
        return 1;
    }
    std::cout << "Pruebas de etiquetado: todo correcto\n";
    return 0;
}
