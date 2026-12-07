// TotalTeca 2026 – herramientas de etiquetado y renombrado (fase 2).
//
// Lógica sin interfaz, al estilo de Tag&Rename pero mejor: nombre de archivo
// desde etiquetas, etiquetas desde el nombre, reglas de limpieza, numeración
// automática, buscar y reemplazar, vista previa de cambios y deshacer/rehacer.
//
// Todavía no lee ni escribe audio: trabaja con TagSet (campo → lista de valores)
// y con rutas en texto. La interfaz aplicará en disco los lotes de cambios que
// devuelve la vista previa. Todo el texto es UTF-8 (tildes, ñ y diéresis incluidas)
// y ningún error se lanza como excepción: se devuelve un mensaje en castellano.
#pragma once

#include <cstddef>
#include <map>
#include <optional>
#include <string>
#include <vector>

#include "totalteca/report.hpp"

namespace totalteca {

// --- Etiquetas --------------------------------------------------------------

// Campo → valores (los campos admiten varios valores: «artista» = {"A", "B"}).
using TagSet = std::map<std::string, std::vector<std::string>>;

// Nombres canónicos de campo (en minúsculas y sin tildes).
namespace campo {
constexpr const char* artista = "artista";
constexpr const char* titulo = "titulo";
constexpr const char* album = "album";
constexpr const char* artista_album = "artista_album";
constexpr const char* pista = "pista";
constexpr const char* total_pistas = "total_pistas";
constexpr const char* disco = "disco";
constexpr const char* total_discos = "total_discos";
constexpr const char* anio = "anio";
constexpr const char* genero = "genero";
constexpr const char* comentario = "comentario";
constexpr const char* compositor = "compositor";
}  // namespace campo

// Los doce campos canónicos, en el orden en que se muestran.
const std::vector<std::string>& canonical_fields();

// Nombre canónico de un campo escrito por el usuario o por otro programa:
// «Año» → "anio", «Título» → "titulo", «TRACKNUMBER» → "pista",
// «Album Artist» → "artista_album". Los desconocidos se devuelven en minúsculas,
// sin tildes y con '_' en lugar de espacios ("Mi campo" → "mi_campo").
std::string canonical_field(const std::string& name);

// Campos numéricos (pista, total_pistas, disco, total_discos, anio).
bool is_numeric_field(const std::string& field);

// Valores unidos con el separador ("" si el campo no existe o está vacío).
std::string tag_join(const TagSet& tags, const std::string& field, const std::string& sep = "; ");
// Primer valor ("" si no hay).
std::string tag_first(const TagSet& tags, const std::string& field);
// Pone un único valor; si es vacío borra el campo.
void tag_put(TagSet& tags, const std::string& field, const std::string& value);

// --- 1. Nombre de archivo desde etiquetas -----------------------------------

enum class EmptyField {
    RemoveSeparator,  // quita el campo y el texto fijo que lo une al resto («03 - Título»)
    Placeholder       // pone empty_text («03 - Desconocido - Título»)
};

struct NameOptions {
    std::string replacement = "_";          // sustituye a \ / : * ? " < > | y caracteres de control
    EmptyField empty_mode = EmptyField::RemoveSeparator;
    std::string empty_text = "Desconocido";
    std::string multi_separator = ", ";     // para campos con varios valores
    CaseMode case_mode = CaseMode::Original;
    AccentMode accents = AccentMode::Original;
    EnyeAs enye = EnyeAs::N;
    size_t max_component_chars = 255;       // límite de cada carpeta o nombre (0 = sin límite)
};

struct NameResult {
    bool ok = false;
    std::string name;   // ruta relativa con '/' y sin extensión ("Artista/2001 - Álbum/03 - Título")
    std::string error;  // en castellano si !ok
};

// Plantilla: %campo% (artista, titulo, album, artista_album, pista, total_pistas,
// disco, total_discos, anio, genero, comentario, compositor o cualquier otro),
// %campo:00% para rellenar con ceros (tantos como ceros) y '/' (o '\') para crear
// subcarpetas. Ejemplo: "%artista%/%anio% - %album%/%pista:00% - %titulo%".
// Si todas las partes de una carpeta quedan vacías, esa carpeta se omite.
NameResult name_from_tags(const TagSet& tags, const std::string& pattern, const NameOptions& opt = {});

// Limpia una sola parte (carpeta o nombre) para Windows: sustituye caracteres
// prohibidos, quita espacios y puntos finales, evita CON, PRN, AUX, NUL,
// COM1–COM9 y LPT1–LPT9 (añade '_') y recorta a max_component_chars.
std::string sanitize_component(const std::string& text, const NameOptions& opt = {});

// Separa "Carpeta/03 - Título.flac" en ("Carpeta/03 - Título", "flac"). Solo
// se considera extensión un final de 1 a 5 letras o cifras, con al menos una
// letra y sin espacios («Vol. 2» y «Op. 9 No.2» no tienen extensión).
std::pair<std::string, std::string> split_extension(const std::string& name);

// --- 2. Etiquetas desde el nombre de archivo --------------------------------

struct ParseOptions {
    bool has_extension = true;           // quitar la extensión antes de analizar
    bool underscores_to_spaces = true;   // "01_Mi_canción" → "01 Mi canción"
    bool keep_leading_zeros = false;     // "03" → "3" en campos numéricos
    bool ignore_case = true;             // el texto fijo de la plantilla no distingue mayúsculas
};

struct ParseResult {
    bool ok = false;
    TagSet tags;
    std::string error;
};

// La misma sintaxis al revés: "%pista% - %artista% - %titulo%". Si la plantilla
// tiene '/', se usan tantas carpetas superiores de la ruta como haga falta
// ("%artista%/%album%/%pista% - %titulo%"). %ignorar% (o %*%) descarta un trozo.
// Los campos numéricos solo aceptan cifras; %anio% exactamente cuatro.
ParseResult tags_from_name(const std::string& path, const std::string& pattern, const ParseOptions& opt = {});

// --- 3. Reglas de limpieza --------------------------------------------------

enum class TitleLang { Spanish, English };

struct TitleCaseOptions {
    TitleLang lang = TitleLang::Spanish;
    bool keep_acronyms = true;  // respeta "BBC", "AC/DC", "III" salvo si todo el texto está en mayúsculas
    std::vector<std::string> extra_lower_words;  // palabras que también van en minúscula
};

// Mayúsculas tipo título. Español: «de, del, la, las, el, los, y, o, en, a, con,
// por, para» en minúscula salvo al principio. Inglés: «a, an, the, and, or, of,
// in, on, at, to, for, by» en minúscula salvo al principio y al final. Cada
// paréntesis, corchete o parte tras « - » o ':' cuenta como un principio nuevo.
// «feat.» y «vs.» siempre en minúscula (salvo al principio).
std::string title_case(const std::string& text, const TitleCaseOptions& opt = {});

// Quita basura: direcciones (www.algo.com, http://...), y paréntesis o corchetes
// como [320kbps], (Official Video), (Video Oficial), [MP3], (HD), (Letra)...
std::string remove_junk(const std::string& text);
// «ft.», «Ft», «Feat», «FEAT.», «featuring» → «feat.».
std::string unify_featuring(const std::string& text);
// Une espacios repetidos (y tabuladores o espacios duros) y recorta los extremos.
std::string collapse_spaces(const std::string& text);

struct CleanupRules {
    bool underscores_to_spaces = true;
    bool remove_junk = true;
    bool unify_featuring = true;
    bool trim_spaces = true;
    std::optional<TitleCaseOptions> title_case;  // vacío = no cambiar mayúsculas
    std::vector<std::string> fields;             // vacío = todos los campos de texto (no los numéricos)
};

// Aplica las reglas en orden: '_' → espacio, basura, feat., espacios, mayúsculas.
std::string clean_text(const std::string& text, const CleanupRules& rules);
TagSet clean_tags(const TagSet& tags, const CleanupRules& rules);

// --- 4. Numeración automática -----------------------------------------------

struct NumberingOptions {
    int start = 1;
    bool write_total = true;         // total_pistas
    bool restart_per_disc = false;   // vuelve a empezar en cada valor distinto de «disco»
    bool write_total_discs = false;  // total_discos = nº de discos distintos (solo con restart_per_disc)
    int zero_pad = 0;                // 2 → "03" (0 = sin ceros)
};

// Numera en el orden recibido: pista = 1, 2, 3...; total_pistas = nº de
// elementos (o del disco, si se reinicia por disco).
void number_tracks(std::vector<TagSet>& items, const NumberingOptions& opt = {});

// --- 5. Buscar y reemplazar -------------------------------------------------

struct ReplaceOptions {
    std::string find;
    std::string replace;              // con expresiones regulares admite $1, $2, $&...
    bool regex = false;               // std::regex (sintaxis ECMAScript)
    bool case_sensitive = false;
    std::vector<std::string> fields;  // vacío = todos los campos
};

struct ReplaceResult {
    bool ok = false;
    std::string error;
    TagSet tags;
    int count = 0;  // nº de sustituciones hechas
};

// Comprueba la expresión regular: "" si es válida o el error en castellano.
std::string check_regex(const std::string& pattern, bool case_sensitive = false);

// Reemplazo en un texto suelto (también sirve para nombres de archivo).
ReplaceResult replace_in_text(const std::string& text, const ReplaceOptions& opt, std::string& out);
ReplaceResult find_replace(const TagSet& tags, const ReplaceOptions& opt);

// --- 6. Vista previa y deshacer ---------------------------------------------

struct BatchItem {
    std::string path;  // ruta completa del archivo
    TagSet tags;
};

struct FieldChange {
    std::string field;
    std::vector<std::string> before, after;  // after vacío = el campo se borra
};

struct ItemChange {
    size_t index = 0;  // posición en el lote
    std::string path_before, path_after;
    std::vector<FieldChange> fields;
    bool renames() const { return path_before != path_after; }
    bool changes() const { return renames() || !fields.empty(); }
};

struct ChangeBatch {
    std::string description;        // «Renombrar desde etiquetas», «Deshacer: ...»
    std::vector<ItemChange> items;  // solo los elementos que cambian
};

struct ItemProblem {
    size_t index = 0;
    std::string path;
    std::string message;
};

struct Preview {
    bool ok = false;       // false = la operación entera no es válida (error)
    std::string error;
    ChangeBatch batch;
    std::vector<ItemProblem> problems;  // elementos que no encajan, destinos repetidos...
};

struct Operation {
    enum class Kind { RenameFromTags, TagsFromName, Cleanup, Numbering, Replace, SetField };
    Kind kind = Kind::Cleanup;

    std::string pattern;      // RenameFromTags y TagsFromName
    NameOptions name;
    std::string base_folder;  // RenameFromTags: carpeta destino (vacío = la del archivo)
    ParseOptions parse;
    CleanupRules cleanup;
    NumberingOptions numbering;
    ReplaceOptions replace;
    bool replace_in_file_name = false;  // Replace: actúa sobre el nombre (sin extensión), no sobre las etiquetas
    std::string field;                  // SetField
    std::vector<std::string> values;    // SetField (vacío = borrar el campo)
};

// Calcula los cambios (antes → después por campo y por nombre de archivo) sin
// aplicar nada. Los elementos que no cambian no aparecen en el lote.
Preview preview(const std::vector<BatchItem>& items, const Operation& op);

// Lote inverso (después → antes), para deshacer en disco.
ChangeBatch invert(const ChangeBatch& batch);

// Aplica un lote a los elementos en memoria. Primero comprueba que cada
// elemento sigue como «antes» (ruta y campos); si alguno no coincide no cambia
// nada, devuelve false y explica el motivo en *error.
bool apply_changes(std::vector<BatchItem>& items, const ChangeBatch& batch, std::string* error = nullptr);

// Pila de deshacer/rehacer en memoria para lotes de cambios.
class UndoStack {
public:
    explicit UndoStack(size_t max_levels = 100) : max_levels_(max_levels) {}

    // Guarda un lote ya aplicado. Vacía la pila de rehacer.
    void push(ChangeBatch batch);

    bool can_undo() const { return !undo_.empty(); }
    bool can_redo() const { return !redo_.empty(); }
    std::string undo_description() const;  // "" si no hay nada
    std::string redo_description() const;
    size_t undo_size() const { return undo_.size(); }
    size_t redo_size() const { return redo_.size(); }
    void clear();

    // Deshace el último lote sobre los elementos en memoria y devuelve el lote
    // que se ha aplicado (el inverso), para que la interfaz lo repita en disco.
    // Sin nada que deshacer, o si los elementos ya no coinciden, devuelve nullopt.
    std::optional<ChangeBatch> undo(std::vector<BatchItem>& items, std::string* error = nullptr);
    std::optional<ChangeBatch> redo(std::vector<BatchItem>& items, std::string* error = nullptr);

private:
    size_t max_levels_;
    std::vector<ChangeBatch> undo_, redo_;
};

}  // namespace totalteca
