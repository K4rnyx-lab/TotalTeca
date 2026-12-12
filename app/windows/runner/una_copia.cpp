#include "una_copia.h"

#include <shellapi.h>
#include <wchar.h>

#include <cstdint>
#include <initializer_list>
#include <string>

namespace {

// Huella FNV-1a de la ruta del programa (en minúsculas): da un nombre distinto por carpeta.
uint64_t Huella(const std::wstring& texto) {
  uint64_t h = 1469598103934665603ULL;
  for (wchar_t c : texto) {
    h ^= static_cast<uint64_t>(towlower(c));
    h *= 1099511628211ULL;
  }
  return h;
}

std::wstring RutaPrograma() {
  std::wstring ruta(MAX_PATH, L'\0');
  for (;;) {
    DWORD n = GetModuleFileNameW(nullptr, ruta.data(), static_cast<DWORD>(ruta.size()));
    if (n == 0) return L"";
    if (n < ruta.size()) {
      ruta.resize(n);
      return ruta;
    }
    ruta.resize(ruta.size() * 2);
  }
}

// Primer argumento de la línea de órdenes (el archivo que hay que abrir), como ruta completa.
std::wstring ArchivoPedido() {
  int n = 0;
  wchar_t** args = CommandLineToArgvW(GetCommandLineW(), &n);
  if (args == nullptr) return L"";
  std::wstring archivo;
  if (n > 1 && args[1][0] != L'\0') {
    wchar_t completa[4096];
    DWORD m = GetFullPathNameW(args[1], 4096, completa, nullptr);
    archivo = (m > 0 && m < 4096) ? std::wstring(completa, m) : std::wstring(args[1]);
  }
  LocalFree(args);
  return archivo;
}

}  // namespace

UnaCopia::UnaCopia() {
  senal_ = CreateMutexW(nullptr, FALSE, L"TotalTeca2026");
  senal_global_ = CreateMutexW(nullptr, FALSE, L"Global\\TotalTeca2026");
  swprintf(sufijo_, 32, L"%016llx", static_cast<unsigned long long>(Huella(RutaPrograma())));
  std::wstring nombre = std::wstring(L"Local\\TotalTeca2026-copia-") + sufijo_;
  copia_ = CreateMutexW(nullptr, FALSE, nombre.c_str());
  primera_ = !(copia_ != nullptr && GetLastError() == ERROR_ALREADY_EXISTS);
}

UnaCopia::~UnaCopia() {
  for (HANDLE h : {ventana_, copia_, senal_global_, senal_}) {
    if (h != nullptr) CloseHandle(h);
  }
}

bool UnaCopia::PasarALaAbierta() {
  if (primera_) return false;
  // La otra copia puede estar aún arrancando: se espera a que anote su ventana (hasta 15 s).
  std::wstring nombre = std::wstring(L"Local\\TotalTeca2026-ventana-") + sufijo_;
  HWND otra = nullptr;
  for (int i = 0; i < 150 && otra == nullptr; i++) {
    HANDLE mapa = OpenFileMappingW(FILE_MAP_READ, FALSE, nombre.c_str());
    if (mapa != nullptr) {
      auto* dato = static_cast<const uint64_t*>(MapViewOfFile(mapa, FILE_MAP_READ, 0, 0, sizeof(uint64_t)));
      if (dato != nullptr) {
        HWND h = reinterpret_cast<HWND>(static_cast<uintptr_t>(*dato));
        if (h != nullptr && IsWindow(h)) otra = h;
        UnmapViewOfFile(dato);
      }
      CloseHandle(mapa);
    }
    if (otra == nullptr) Sleep(100);
  }
  // Si no responde, esta copia arranca como siempre (mejor dos ventanas que ninguna).
  if (otra == nullptr) return false;

  std::wstring archivo = ArchivoPedido();
  if (!archivo.empty()) {
    COPYDATASTRUCT datos{};
    datos.dwData = kCopiaAbrirArchivo;
    datos.cbData = static_cast<DWORD>((archivo.size() + 1) * sizeof(wchar_t));
    datos.lpData = archivo.data();
    DWORD_PTR respuesta = 0;
    SendMessageTimeoutW(otra, WM_COPYDATA, 0, reinterpret_cast<LPARAM>(&datos), SMTO_ABORTIFHUNG, 10000,
                        &respuesta);
  }
  if (IsIconic(otra)) ShowWindow(otra, SW_RESTORE);
  SetForegroundWindow(otra);
  return true;
}

void UnaCopia::AnotarVentana(HWND ventana) {
  if (!primera_ || ventana_ != nullptr) return;
  std::wstring nombre = std::wstring(L"Local\\TotalTeca2026-ventana-") + sufijo_;
  ventana_ = CreateFileMappingW(INVALID_HANDLE_VALUE, nullptr, PAGE_READWRITE, 0, sizeof(uint64_t), nombre.c_str());
  if (ventana_ == nullptr) return;
  auto* dato = static_cast<uint64_t*>(MapViewOfFile(ventana_, FILE_MAP_WRITE, 0, 0, sizeof(uint64_t)));
  if (dato == nullptr) return;
  *dato = static_cast<uint64_t>(reinterpret_cast<uintptr_t>(ventana));
  UnmapViewOfFile(dato);
}
