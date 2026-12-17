// TotalTeca 2026 – gestión de la colección (funciones de CD Bank Cataloguer):
// ubicaciones, préstamos, plantillas para unidades nuevas y nombres alternativos.
// Creado por KnX & Claude (Anthropic).
#pragma once

#include <cstdint>
#include <map>
#include <optional>
#include <string>
#include <vector>

#include "totalteca/catalog.hpp"

namespace totalteca {

// ---------------------------------------------------------------- Ubicaciones

// Dónde está guardado el disco: "Estantería 2", "Caja azul", "Casa de Ana"...
struct Location {
    int64_t id = 0;
    std::string name;
    std::string description;
};

int64_t add_location(Catalog& cat, const Location& loc);
// Cambia nombre y descripción; actualiza el texto mostrado de sus unidades.
void update_location(Catalog& cat, const Location& loc);
// Borra la ubicación y la quita de las unidades que la tenían.
void delete_location(Catalog& cat, int64_t location_id);
std::optional<Location> location(Catalog& cat, int64_t location_id);
std::vector<Location> locations(Catalog& cat);  // por nombre
// Asigna (o quita, con nullopt) la ubicación de una unidad. Mantiene
// units.location con el nombre de la ubicación.
void set_unit_location(Catalog& cat, int64_t unit_id, std::optional<int64_t> location_id);
std::vector<int64_t> units_at_location(Catalog& cat, int64_t location_id);

// ---------------------------------------------------------------- Préstamos

struct Borrower {
    int64_t id = 0;
    std::string name;
    std::string contact;
    std::string notes;
};

// Fechas en ISO 8601: "aaaa-mm-dd" (se admite también "aaaa-mm-ddThh:mm:ss").
struct Loan {
    int64_t id = 0;
    int64_t unit_id = 0;
    int64_t borrower_id = 0;
    std::string lent_at;
    std::string due_at;                      // "aaaa-mm-dd"
    std::optional<std::string> returned_at;  // vacío = sigue prestado
    std::string notes;
    int direction = 0;                       // 0 = lo presté yo; 1 = me lo prestaron
    std::string unit_name;                   // de consulta, para mostrar
    std::string borrower_name;
};

int64_t add_borrower(Catalog& cat, const Borrower& b);
void update_borrower(Catalog& cat, const Borrower& b);
// Falla si la persona tiene préstamos (activos o en el historial).
void delete_borrower(Catalog& cat, int64_t borrower_id);
std::vector<Borrower> borrowers(Catalog& cat);  // por nombre

// Presta una unidad. lent_at vacío = hoy. Falla si la unidad ya está prestada.
int64_t lend_unit(Catalog& cat, int64_t unit_id, int64_t borrower_id, const std::string& lent_at = "",
                  int days = 30, const std::string& notes = "");
// Marca el préstamo como devuelto. returned_at vacío = hoy.
void return_loan(Catalog& cat, int64_t loan_id, const std::string& returned_at = "");
std::vector<Loan> active_loans(Catalog& cat);                     // por fecha de devolución
std::vector<Loan> overdue_loans(Catalog& cat, const std::string& as_of);  // activos con plazo vencido
std::vector<Loan> unit_loan_history(Catalog& cat, int64_t unit_id);       // del más reciente al más antiguo
std::optional<Loan> active_loan_of_unit(Catalog& cat, int64_t unit_id);
std::vector<Loan> all_loans(Catalog& cat);                        // todos, del más reciente al más antiguo
// Cambia la fecha de devolución prevista ("aaaa-mm-dd") y las notas de un préstamo.
void update_loan(Catalog& cat, int64_t loan_id, const std::string& due_at, const std::string& notes);
// Tipo de préstamo: 0 = lo presté yo (a la persona); 1 = me lo prestó la persona.
void set_loan_direction(Catalog& cat, int64_t loan_id, int direction);
// Borra un préstamo (también del historial).
void delete_loan(Catalog& cat, int64_t loan_id);

// Fecha ISO "aaaa-mm-dd" + días (calendario gregoriano). Falla si la fecha no es válida.
std::string add_days(const std::string& iso_date, int days);
std::string today_iso();  // "aaaa-mm-dd" (UTC)

// ---------------------------------------------------------------- Plantillas

// Sustituye {variable} por su valor. {variable:00000} rellena con ceros a la
// izquierda hasta tantas cifras como ceros. Las variables desconocidas se
// dejan tal cual; "{{" y "}}" escriben una llave.
std::string expand_template(const std::string& tpl, const std::map<std::string, std::string>& vars);

// Plantilla para rellenar los datos de una unidad nueva (como en CD Bank).
// Variables: {etiqueta}, {grupo}, {nombre} (el nombre ya generado),
// {fecha} (dd/mm/aaaa) y {numero} (id de la unidad).
struct UnitTemplate {
    std::string name = "{grupo} {etiqueta}";
    std::string code = "#{numero:00000}";
    std::string description = "disco {nombre}\r\n cargado en el catálogo el {fecha}\r\n-------";
    bool underscores_to_spaces = false;  // "Mis_Fotos" -> "Mis Fotos" en el nombre
};

struct UnitTemplateResult {
    std::string name, code, description;
};

// Rellena la plantilla con las variables dadas ({nombre} se calcula aquí).
UnitTemplateResult render_unit_template(const UnitTemplate& t, std::map<std::string, std::string> vars);
// Aplica la plantilla a una unidad del catálogo: etiqueta del volumen, primer
// grupo de la unidad, fecha de catalogación (o hoy) e id como número.
UnitTemplateResult apply_unit_template(Catalog& cat, int64_t unit_id, const UnitTemplate& t = {});

// ---------------------------------------------------------------- Alias

// Nombres alternativos de carpetas y archivos: Catalog::search los encuentra.
void add_alias(Catalog& cat, int64_t entry_id, const std::string& alias);
void remove_alias(Catalog& cat, int64_t entry_id, const std::string& alias);
std::vector<std::string> aliases_of(Catalog& cat, int64_t entry_id);
// Nombre alternativo de una unidad (units.alias).
void set_unit_alias(Catalog& cat, int64_t unit_id, const std::string& alias);

}  // namespace totalteca
