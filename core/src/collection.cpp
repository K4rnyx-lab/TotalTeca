// TotalTeca 2026 – ubicaciones, préstamos, plantillas y nombres alternativos.
#include "totalteca/collection.hpp"
#include "totalteca/idioma.hpp"

#include <sqlite3.h>

#include <cstdio>
#include <ctime>
#include <initializer_list>
#include <stdexcept>

namespace totalteca {

namespace {

struct Stmt {
    sqlite3_stmt* s = nullptr;
    Stmt(sqlite3* db, const char* sql) {
        if (sqlite3_prepare_v2(db, sql, -1, &s, nullptr) != SQLITE_OK)
            throw std::runtime_error(std::string("SQL: ") + sqlite3_errmsg(db) + " — " + sql);
    }
    ~Stmt() { sqlite3_finalize(s); }
    Stmt(const Stmt&) = delete;
    Stmt& operator=(const Stmt&) = delete;
    void text(int i, const std::string& v) { sqlite3_bind_text(s, i, v.c_str(), static_cast<int>(v.size()), SQLITE_TRANSIENT); }
    void i64(int i, int64_t v) { sqlite3_bind_int64(s, i, v); }
    void null(int i) { sqlite3_bind_null(s, i); }
    bool step() {
        int rc = sqlite3_step(s);
        if (rc == SQLITE_ROW) return true;
        if (rc == SQLITE_DONE) return false;
        throw std::runtime_error(std::string("SQL: ") + sqlite3_errmsg(sqlite3_db_handle(s)));
    }
    std::string col_text(int i) {
        auto p = sqlite3_column_text(s, i);
        return p ? reinterpret_cast<const char*>(p) : "";
    }
    int64_t col_i64(int i) { return sqlite3_column_int64(s, i); }
    bool col_null(int i) { return sqlite3_column_type(s, i) == SQLITE_NULL; }
};

void exec(sqlite3* db, const char* sql) {
    char* err = nullptr;
    if (sqlite3_exec(db, sql, nullptr, nullptr, &err) != SQLITE_OK) {
        std::string msg = err ? err : "error";
        sqlite3_free(err);
        throw std::runtime_error("SQL: " + msg);
    }
}

// Punto de guardado: funciona tanto dentro de una transacción abierta con
// Catalog::begin() (modo de guardado manual) como fuera de ella. Si no se
// llama a done(), deshace todos los cambios hechos desde su creación.
class Savepoint {
public:
    explicit Savepoint(sqlite3* db) : db_(db) { exec(db_, "SAVEPOINT tt_coleccion"); }
    ~Savepoint() {
        if (!done_) sqlite3_exec(db_, "ROLLBACK TO tt_coleccion; RELEASE tt_coleccion", nullptr, nullptr, nullptr);
    }
    Savepoint(const Savepoint&) = delete;
    Savepoint& operator=(const Savepoint&) = delete;
    void done() {
        exec(db_, "RELEASE tt_coleccion");
        done_ = true;
    }

private:
    sqlite3* db_;
    bool done_ = false;
};

bool exists(sqlite3* db, const char* sql, int64_t id) {
    Stmt s(db, sql);
    s.i64(1, id);
    return s.step();
}

void require_unit(sqlite3* db, int64_t unit_id) {
    if (!exists(db, "SELECT 1 FROM units WHERE id=?", unit_id))
        throw std::runtime_error(tr("No existe la unidad ") + std::to_string(unit_id) + tr(" en el catálogo."));
}

std::string trim(const std::string& s) {
    auto a = s.find_first_not_of(" \t\r\n");
    if (a == std::string::npos) return "";
    auto b = s.find_last_not_of(" \t\r\n");
    return s.substr(a, b - a + 1);
}

// ---- Fechas (calendario gregoriano, sin depender de la zona horaria) ----

// Días desde el 01/01/1970 (algoritmo de Howard Hinnant).
int64_t days_from_civil(int64_t y, unsigned m, unsigned d) {
    y -= m <= 2;
    const int64_t era = (y >= 0 ? y : y - 399) / 400;
    const unsigned yoe = static_cast<unsigned>(y - era * 400);
    const unsigned doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1;
    const unsigned doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    return era * 146097 + static_cast<int64_t>(doe) - 719468;
}

void civil_from_days(int64_t z, int64_t& y, unsigned& m, unsigned& d) {
    z += 719468;
    const int64_t era = (z >= 0 ? z : z - 146096) / 146097;
    const unsigned doe = static_cast<unsigned>(z - era * 146097);
    const unsigned yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
    y = static_cast<int64_t>(yoe) + era * 400;
    const unsigned doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    const unsigned mp = (5 * doy + 2) / 153;
    d = doy - (153 * mp + 2) / 5 + 1;
    m = mp < 10 ? mp + 3 : mp - 9;
    y += m <= 2;
}

bool is_leap(int64_t y) { return (y % 4 == 0 && y % 100 != 0) || y % 400 == 0; }

// Lee "aaaa-mm-dd" (lo que siga, p. ej. "T10:00:00", se ignora).
bool parse_date(const std::string& s, int& y, int& m, int& d) {
    if (s.size() < 10 || s[4] != '-' || s[7] != '-') return false;
    for (int i : {0, 1, 2, 3, 5, 6, 8, 9})
        if (s[i] < '0' || s[i] > '9') return false;
    if (s.size() > 10 && s[10] != 'T' && s[10] != ' ') return false;
    y = std::stoi(s.substr(0, 4));
    m = std::stoi(s.substr(5, 2));
    d = std::stoi(s.substr(8, 2));
    static const int kDays[] = {31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31};
    if (m < 1 || m > 12 || d < 1) return false;
    int maxd = kDays[m - 1] + (m == 2 && is_leap(y) ? 1 : 0);
    return d <= maxd;
}

std::string checked_date(const std::string& s, const char* what) {
    int y, m, d;
    if (!parse_date(s, y, m, d))
        throw std::runtime_error(trf("Fecha no válida ({0}): «{1}». Usa el formato aaaa-mm-dd.", {tr(what), s}));
    return s;
}

// "2026-12-07..." -> "07/12/2026"; si no es una fecha, "".
std::string to_ddmmyyyy(const std::string& iso) {
    int y, m, d;
    if (!parse_date(iso, y, m, d)) return "";
    char buf[16];
    std::snprintf(buf, sizeof buf, "%02d/%02d/%04d", d, m, y);
    return buf;
}

Loan read_loan(Stmt& s) {
    Loan l;
    l.id = s.col_i64(0);
    l.unit_id = s.col_i64(1);
    l.borrower_id = s.col_i64(2);
    l.lent_at = s.col_text(3);
    l.due_at = s.col_text(4);
    if (!s.col_null(5)) l.returned_at = s.col_text(5);
    l.notes = s.col_text(6);
    l.unit_name = s.col_text(7);
    l.borrower_name = s.col_text(8);
    l.direction = static_cast<int>(s.col_i64(9));
    return l;
}

const char* kLoanSelect =
    "SELECT l.id,l.unit_id,l.borrower_id,l.lent_at,l.due_at,l.returned_at,l.notes,u.name,b.name,l.direction "
    "FROM loans l JOIN units u ON u.id=l.unit_id JOIN borrowers b ON b.id=l.borrower_id ";

std::vector<Loan> query_loans(sqlite3* db, const std::string& where_order,
                              const std::optional<std::string>& text_param, std::optional<int64_t> id_param) {
    std::string sql = std::string(kLoanSelect) + where_order;
    Stmt s(db, sql.c_str());
    if (text_param) s.text(1, *text_param);
    if (id_param) s.i64(1, *id_param);
    std::vector<Loan> out;
    while (s.step()) out.push_back(read_loan(s));
    return out;
}

}  // namespace

// ================================================================ Ubicaciones

int64_t add_location(Catalog& cat, const Location& loc) {
    if (trim(loc.name).empty()) throw std::runtime_error(tr("La ubicación necesita un nombre."));
    Stmt s(cat.handle(), "INSERT INTO locations(name,description) VALUES(?,?)");
    s.text(1, loc.name);
    s.text(2, loc.description);
    s.step();
    return sqlite3_last_insert_rowid(cat.handle());
}

void update_location(Catalog& cat, const Location& loc) {
    if (trim(loc.name).empty()) throw std::runtime_error(tr("La ubicación necesita un nombre."));
    sqlite3* db = cat.handle();
    if (!exists(db, "SELECT 1 FROM locations WHERE id=?", loc.id))
        throw std::runtime_error(tr("No existe la ubicación ") + std::to_string(loc.id) + ".");
    Savepoint sp(db);
    Stmt s(db, "UPDATE locations SET name=?,description=? WHERE id=?");
    s.text(1, loc.name);
    s.text(2, loc.description);
    s.i64(3, loc.id);
    s.step();
    Stmt u(db, "UPDATE units SET location=? WHERE location_id=?");
    u.text(1, loc.name);
    u.i64(2, loc.id);
    u.step();
    sp.done();
}

void delete_location(Catalog& cat, int64_t location_id) {
    sqlite3* db = cat.handle();
    Savepoint sp(db);
    // El texto mostrado también se borra; location_id se pondría a NULL solo
    // por la clave ajena, pero se hace explícito por si están desactivadas.
    Stmt u(db, "UPDATE units SET location='',location_id=NULL WHERE location_id=?");
    u.i64(1, location_id);
    u.step();
    Stmt s(db, "DELETE FROM locations WHERE id=?");
    s.i64(1, location_id);
    s.step();
    sp.done();
}

std::optional<Location> location(Catalog& cat, int64_t location_id) {
    Stmt s(cat.handle(), "SELECT id,name,description FROM locations WHERE id=?");
    s.i64(1, location_id);
    if (!s.step()) return std::nullopt;
    return Location{s.col_i64(0), s.col_text(1), s.col_text(2)};
}

std::vector<Location> locations(Catalog& cat) {
    std::vector<Location> out;
    Stmt s(cat.handle(), "SELECT id,name,description FROM locations ORDER BY name COLLATE TTNATURAL, id");
    while (s.step()) out.push_back(Location{s.col_i64(0), s.col_text(1), s.col_text(2)});
    return out;
}

void set_unit_location(Catalog& cat, int64_t unit_id, std::optional<int64_t> location_id) {
    sqlite3* db = cat.handle();
    require_unit(db, unit_id);
    std::string name;
    if (location_id) {
        auto loc = location(cat, *location_id);
        if (!loc) throw std::runtime_error(tr("No existe la ubicación ") + std::to_string(*location_id) + ".");
        name = loc->name;
    }
    Stmt s(db, "UPDATE units SET location_id=?,location=? WHERE id=?");
    if (location_id) s.i64(1, *location_id); else s.null(1);
    s.text(2, name);
    s.i64(3, unit_id);
    s.step();
}

std::vector<int64_t> units_at_location(Catalog& cat, int64_t location_id) {
    std::vector<int64_t> out;
    Stmt s(cat.handle(), "SELECT id FROM units WHERE location_id=? ORDER BY name COLLATE TTNATURAL");
    s.i64(1, location_id);
    while (s.step()) out.push_back(s.col_i64(0));
    return out;
}

// ================================================================ Préstamos

std::string today_iso() {
    std::time_t t = std::time(nullptr);
    std::tm tm{};
#ifdef _WIN32
    gmtime_s(&tm, &t);
#else
    gmtime_r(&t, &tm);
#endif
    char buf[16];
    std::strftime(buf, sizeof buf, "%Y-%m-%d", &tm);
    return buf;
}

std::string add_days(const std::string& iso_date, int days) {
    int y, m, d;
    if (!parse_date(iso_date, y, m, d))
        throw std::runtime_error(trf("Fecha no válida: «{0}». Usa el formato aaaa-mm-dd.", {iso_date}));
    int64_t z = days_from_civil(y, static_cast<unsigned>(m), static_cast<unsigned>(d)) + days;
    int64_t ny;
    unsigned nm, nd;
    civil_from_days(z, ny, nm, nd);
    char buf[24];
    std::snprintf(buf, sizeof buf, "%04lld-%02u-%02u", static_cast<long long>(ny), nm, nd);
    return buf;
}

int64_t add_borrower(Catalog& cat, const Borrower& b) {
    if (trim(b.name).empty()) throw std::runtime_error(tr("La persona necesita un nombre."));
    Stmt s(cat.handle(), "INSERT INTO borrowers(name,contact,notes) VALUES(?,?,?)");
    s.text(1, b.name);
    s.text(2, b.contact);
    s.text(3, b.notes);
    s.step();
    return sqlite3_last_insert_rowid(cat.handle());
}

void update_borrower(Catalog& cat, const Borrower& b) {
    if (trim(b.name).empty()) throw std::runtime_error(tr("La persona necesita un nombre."));
    if (!exists(cat.handle(), "SELECT 1 FROM borrowers WHERE id=?", b.id))
        throw std::runtime_error(tr("No existe la persona ") + std::to_string(b.id) + ".");
    Stmt s(cat.handle(), "UPDATE borrowers SET name=?,contact=?,notes=? WHERE id=?");
    s.text(1, b.name);
    s.text(2, b.contact);
    s.text(3, b.notes);
    s.i64(4, b.id);
    s.step();
}

void delete_borrower(Catalog& cat, int64_t borrower_id) {
    if (exists(cat.handle(), "SELECT 1 FROM loans WHERE borrower_id=?", borrower_id))
        throw std::runtime_error(tr("No se puede borrar: esta persona tiene préstamos registrados."));
    Stmt s(cat.handle(), "DELETE FROM borrowers WHERE id=?");
    s.i64(1, borrower_id);
    s.step();
}

std::vector<Borrower> borrowers(Catalog& cat) {
    std::vector<Borrower> out;
    Stmt s(cat.handle(), "SELECT id,name,contact,notes FROM borrowers ORDER BY name COLLATE TTNATURAL, id");
    while (s.step()) out.push_back(Borrower{s.col_i64(0), s.col_text(1), s.col_text(2), s.col_text(3)});
    return out;
}

int64_t lend_unit(Catalog& cat, int64_t unit_id, int64_t borrower_id, const std::string& lent_at, int days,
                  const std::string& notes) {
    sqlite3* db = cat.handle();
    if (days < 0) throw std::runtime_error(tr("El plazo del préstamo no puede ser negativo."));
    std::string when = lent_at.empty() ? today_iso() : checked_date(lent_at, tr("préstamo"));
    std::string due = add_days(when, days);
    Savepoint sp(db);
    require_unit(db, unit_id);
    if (!exists(db, "SELECT 1 FROM borrowers WHERE id=?", borrower_id))
        throw std::runtime_error(tr("No existe la persona ") + std::to_string(borrower_id) + ".");
    if (exists(db, "SELECT 1 FROM loans WHERE unit_id=? AND returned_at IS NULL", unit_id))
        throw std::runtime_error(tr("Esta unidad ya está prestada; registra antes su devolución."));
    Stmt s(db, "INSERT INTO loans(unit_id,borrower_id,lent_at,due_at,notes) VALUES(?,?,?,?,?)");
    s.i64(1, unit_id);
    s.i64(2, borrower_id);
    s.text(3, when);
    s.text(4, due);
    s.text(5, notes);
    s.step();
    int64_t id = sqlite3_last_insert_rowid(db);
    sp.done();
    return id;
}

void return_loan(Catalog& cat, int64_t loan_id, const std::string& returned_at) {
    sqlite3* db = cat.handle();
    std::string when = returned_at.empty() ? today_iso() : checked_date(returned_at, tr("devolución"));
    Stmt q(db, "SELECT lent_at, returned_at FROM loans WHERE id=?");
    q.i64(1, loan_id);
    if (!q.step()) throw std::runtime_error(tr("No existe el préstamo ") + std::to_string(loan_id) + ".");
    if (!q.col_null(1)) throw std::runtime_error(tr("Este préstamo ya estaba devuelto."));
    if (when.substr(0, 10) < q.col_text(0).substr(0, 10))
        throw std::runtime_error(tr("La fecha de devolución es anterior a la del préstamo."));
    Stmt s(db, "UPDATE loans SET returned_at=? WHERE id=?");
    s.text(1, when);
    s.i64(2, loan_id);
    s.step();
}

std::vector<Loan> active_loans(Catalog& cat) {
    return query_loans(cat.handle(), "WHERE l.returned_at IS NULL ORDER BY l.due_at, l.id", std::nullopt,
                       std::nullopt);
}

std::vector<Loan> overdue_loans(Catalog& cat, const std::string& as_of) {
    std::string day = checked_date(as_of, tr("consulta")).substr(0, 10);
    return query_loans(cat.handle(),
                       "WHERE l.returned_at IS NULL AND substr(l.due_at,1,10) < ?1 ORDER BY l.due_at, l.id", day,
                       std::nullopt);
}

std::vector<Loan> unit_loan_history(Catalog& cat, int64_t unit_id) {
    return query_loans(cat.handle(), "WHERE l.unit_id=?1 ORDER BY l.lent_at DESC, l.id DESC", std::nullopt,
                       unit_id);
}

std::optional<Loan> active_loan_of_unit(Catalog& cat, int64_t unit_id) {
    auto v = query_loans(cat.handle(), "WHERE l.unit_id=?1 AND l.returned_at IS NULL", std::nullopt, unit_id);
    if (v.empty()) return std::nullopt;
    return v.front();
}

std::vector<Loan> all_loans(Catalog& cat) {
    return query_loans(cat.handle(), "ORDER BY l.lent_at DESC, l.id DESC", std::nullopt, std::nullopt);
}

void update_loan(Catalog& cat, int64_t loan_id, const std::string& due_at, const std::string& notes) {
    sqlite3* db = cat.handle();
    std::string due = checked_date(due_at, tr("devolución prevista"));
    Stmt q(db, "SELECT lent_at FROM loans WHERE id=?");
    q.i64(1, loan_id);
    if (!q.step()) throw std::runtime_error(tr("No existe el préstamo ") + std::to_string(loan_id) + ".");
    if (due.substr(0, 10) < q.col_text(0).substr(0, 10))
        throw std::runtime_error(tr("La fecha de devolución es anterior a la del préstamo."));
    Stmt s(db, "UPDATE loans SET due_at=?,notes=? WHERE id=?");
    s.text(1, due);
    s.text(2, notes);
    s.i64(3, loan_id);
    s.step();
}

void set_loan_direction(Catalog& cat, int64_t loan_id, int direction) {
    if (direction != 0 && direction != 1) throw std::runtime_error(tr("Tipo de préstamo desconocido."));
    Stmt s(cat.handle(), "UPDATE loans SET direction=? WHERE id=?");
    s.i64(1, direction);
    s.i64(2, loan_id);
    s.step();
    if (sqlite3_changes(cat.handle()) == 0)
        throw std::runtime_error(tr("No existe el préstamo ") + std::to_string(loan_id) + ".");
}

void delete_loan(Catalog& cat, int64_t loan_id) {
    Stmt s(cat.handle(), "DELETE FROM loans WHERE id=?");
    s.i64(1, loan_id);
    s.step();
    if (sqlite3_changes(cat.handle()) == 0)
        throw std::runtime_error(tr("No existe el préstamo ") + std::to_string(loan_id) + ".");
}

// ================================================================ Plantillas

std::string expand_template(const std::string& tpl, const std::map<std::string, std::string>& vars) {
    std::string out;
    out.reserve(tpl.size() + 32);
    for (size_t i = 0; i < tpl.size(); ++i) {
        char c = tpl[i];
        if (c == '{' && i + 1 < tpl.size() && tpl[i + 1] == '{') {
            out += '{';
            ++i;
            continue;
        }
        if (c == '}' && i + 1 < tpl.size() && tpl[i + 1] == '}') {
            out += '}';
            ++i;
            continue;
        }
        if (c != '{') {
            out += c;
            continue;
        }
        auto close = tpl.find('}', i + 1);
        if (close == std::string::npos) {  // llave sin cerrar: se copia tal cual
            out += tpl.substr(i);
            break;
        }
        std::string inner = tpl.substr(i + 1, close - i - 1);
        std::string key = inner, fmt;
        auto colon = inner.find(':');
        if (colon != std::string::npos) {
            key = inner.substr(0, colon);
            fmt = inner.substr(colon + 1);
        }
        auto it = vars.find(key);
        bool zeros = !fmt.empty() && fmt.find_first_not_of('0') == std::string::npos;
        if (it == vars.end() || (!fmt.empty() && !zeros)) {
            out += tpl.substr(i, close - i + 1);  // variable o formato desconocido
        } else {
            std::string v = it->second;
            if (zeros && v.size() < fmt.size()) {
                // Los negativos conservan el signo delante: -7 con 000 -> -07.
                bool neg = !v.empty() && v[0] == '-';
                std::string digits = neg ? v.substr(1) : v;
                size_t width = fmt.size() - (neg ? 1 : 0);
                if (digits.size() < width) digits.insert(0, width - digits.size(), '0');
                v = (neg ? "-" : "") + digits;
            }
            out += v;
        }
        i = close;
    }
    return out;
}

UnitTemplateResult render_unit_template(const UnitTemplate& t, std::map<std::string, std::string> vars) {
    UnitTemplateResult r;
    r.name = expand_template(t.name, vars);
    if (t.underscores_to_spaces)
        for (auto& ch : r.name)
            if (ch == '_') ch = ' ';
    // Sin grupo, "{grupo} {etiqueta}" dejaría un espacio delante.
    r.name = trim(r.name);
    while (r.name.find("  ") != std::string::npos) r.name.erase(r.name.find("  "), 1);
    vars["nombre"] = r.name;
    r.code = expand_template(t.code, vars);
    r.description = expand_template(t.description, vars);
    return r;
}

UnitTemplateResult apply_unit_template(Catalog& cat, int64_t unit_id, const UnitTemplate& t) {
    sqlite3* db = cat.handle();
    Stmt q(db, "SELECT label, cataloged_at, name FROM units WHERE id=?");
    q.i64(1, unit_id);
    if (!q.step()) throw std::runtime_error(tr("No existe la unidad ") + std::to_string(unit_id) + tr(" en el catálogo."));
    std::map<std::string, std::string> vars;
    vars["etiqueta"] = q.col_text(0).empty() ? q.col_text(2) : q.col_text(0);
    std::string fecha = to_ddmmyyyy(q.col_text(1));
    vars["fecha"] = fecha.empty() ? to_ddmmyyyy(today_iso()) : fecha;
    vars["numero"] = std::to_string(unit_id);
    Stmt g(db,
           "SELECT g.name FROM unit_groups ug JOIN groups g ON g.id=ug.group_id WHERE ug.unit_id=? "
           "ORDER BY g.name COLLATE TTNATURAL LIMIT 1");
    g.i64(1, unit_id);
    vars["grupo"] = g.step() ? g.col_text(0) : "";

    UnitTemplateResult r = render_unit_template(t, vars);
    Stmt u(db, "UPDATE units SET name=?,code=?,description=? WHERE id=?");
    u.text(1, r.name);
    u.text(2, r.code);
    u.text(3, r.description);
    u.i64(4, unit_id);
    u.step();
    return r;
}

// ================================================================ Alias

void add_alias(Catalog& cat, int64_t entry_id, const std::string& alias) {
    std::string a = trim(alias);
    if (a.empty()) throw std::runtime_error(tr("El nombre alternativo no puede estar vacío."));
    sqlite3* db = cat.handle();
    if (!exists(db, "SELECT 1 FROM entries WHERE id=?", entry_id))
        throw std::runtime_error(tr("No existe la carpeta o archivo ") + std::to_string(entry_id) + ".");
    // El índice de búsqueda se actualiza con los disparadores de la tabla.
    Stmt s(db, "INSERT OR IGNORE INTO aliases(entry_id,alias) VALUES(?,?)");
    s.i64(1, entry_id);
    s.text(2, a);
    s.step();
}

void remove_alias(Catalog& cat, int64_t entry_id, const std::string& alias) {
    Stmt s(cat.handle(), "DELETE FROM aliases WHERE entry_id=? AND alias=?");
    s.i64(1, entry_id);
    s.text(2, trim(alias));
    s.step();
}

std::vector<std::string> aliases_of(Catalog& cat, int64_t entry_id) {
    std::vector<std::string> out;
    Stmt s(cat.handle(), "SELECT alias FROM aliases WHERE entry_id=? ORDER BY alias COLLATE TTNATURAL");
    s.i64(1, entry_id);
    while (s.step()) out.push_back(s.col_text(0));
    return out;
}

void set_unit_alias(Catalog& cat, int64_t unit_id, const std::string& alias) {
    require_unit(cat.handle(), unit_id);
    Stmt s(cat.handle(), "UPDATE units SET alias=? WHERE id=?");
    s.text(1, trim(alias));
    s.i64(2, unit_id);
    s.step();
}

}  // namespace totalteca
