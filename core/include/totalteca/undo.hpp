// TotalTeca 2026 – deshacer y rehacer cambios del catálogo (Ctrl+Z / Ctrl+Y).
// Creado por KnX & Claude (Anthropic).
//
// Unos disparadores temporales anotan, por cada fila que cambia, la orden SQL que la
// devuelve a como estaba. Las anotaciones van a un archivo aparte, junto a la copia de
// trabajo (no se guarda con el catálogo), agrupadas en pasos: cada paso es una acción
// del usuario («Eliminar «Fotos»», «Cambiar nombre»…). Así deshacer solo ocupa lo que
// cambió, no una copia entera del catálogo por cada paso.
#pragma once

#include <cstdint>
#include <optional>
#include <string>

struct sqlite3;

namespace totalteca {

class UndoLog {
public:
    // Empieza a anotar los cambios de [db] en el archivo [log_path] (se vacía si ya
    // existía). Guarda como mucho [max_steps] pasos.
    UndoLog(sqlite3* db, const std::string& log_path, int max_steps);
    ~UndoLog();
    UndoLog(const UndoLog&) = delete;
    UndoLog& operator=(const UndoLog&) = delete;

    // Empieza un paso nuevo: los cambios siguientes, hasta el próximo begin(), se deshacen
    // juntos. Borra lo que se podía rehacer.
    void begin(const std::string& label);
    // Deja de anotar hasta el próximo begin() (lo que cambie no se podrá deshacer).
    void pause();

    // Deshace el último paso; devuelve su nombre, o nada si no hay ninguno.
    std::optional<std::string> undo();
    // Rehace lo último deshecho; devuelve su nombre, o nada si no hay ninguno.
    std::optional<std::string> redo();

    // Si lo último deshecho o rehecho cambió archivos o carpetas (tabla entries).
    bool toco_entradas() const { return toco_entradas_; }

    // Nombre del paso que se desharía y del que se reharía ("" = ninguno).
    std::string next_undo();
    std::string next_redo();
    // Cuántos pasos se pueden deshacer y rehacer.
    int undo_count();
    int redo_count();

private:
    std::optional<std::string> replay(int from_kind, int to_kind);
    void drop_empty();
    sqlite3* db_;
    std::string path_;
    int max_steps_;
    bool toco_entradas_ = true;
};

}  // namespace totalteca
