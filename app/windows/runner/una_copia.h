#ifndef RUNNER_UNA_COPIA_H_
#define RUNNER_UNA_COPIA_H_

#include <windows.h>

// Una sola copia de TotalTeca por carpeta del programa (como Word): si ya está abierto y se
// vuelve a arrancar (p. ej. con doble clic en un .tteca), el archivo se pasa a la ventana
// que ya está abierta, que pasa al frente, y la copia nueva se cierra. Una portable y la
// versión instalada (carpetas distintas) pueden estar abiertas a la vez.

// Identifica el mensaje WM_COPYDATA que lleva la ruta del archivo que hay que abrir.
constexpr ULONG_PTR kCopiaAbrirArchivo = 0x54544341;  // "TTCA"

class UnaCopia {
 public:
  UnaCopia();
  ~UnaCopia();

  // Si ya hay otra copia abierta desde esta misma carpeta, le pasa el archivo (si lo hay),
  // la trae al frente y devuelve true: entonces esta copia debe terminar.
  bool PasarALaAbierta();

  // Anota la ventana de esta copia para que las siguientes la encuentren.
  void AnotarVentana(HWND ventana);

 private:
  HANDLE senal_ = nullptr;          // Para el instalador (AppMutex «TotalTeca2026»).
  HANDLE senal_global_ = nullptr;   // Lo mismo, visible desde otras sesiones de Windows.
  HANDLE copia_ = nullptr;          // Una por carpeta del programa.
  HANDLE ventana_ = nullptr;        // Memoria compartida con la ventana de la primera copia.
  bool primera_ = true;
  wchar_t sufijo_[32] = {};
};

#endif  // RUNNER_UNA_COPIA_H_
