#include "flutter_window.h"

#include <flutter/method_result_functions.h>
#include <flutter/standard_method_codec.h>

#include <optional>
#include <string>
#include <thread>

#include "flutter/generated_plugin_registrant.h"
#include "texto_imagen.h"
#include "una_copia.h"
#include "utils.h"

namespace {

// Mensaje propio: ha terminado de leerse el texto de una foto (lparam = RespuestaTexto*). La respuesta a la aplicación
// tiene que darse en el hilo de la ventana.
constexpr UINT kTextoLeido = WM_APP + 41;

struct RespuestaTexto {
  std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> resultado;
  std::string json, error;
};

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  canal_ventana_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "totalteca/ventana",
      &flutter::StandardMethodCodec::GetInstance());
  canal_ventana_->SetMethodCallHandler([this](const auto& llamada, auto resultado) {
    AtenderPeticion(llamada, std::move(resultado));
  });
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::AtenderPeticion(const flutter::MethodCall<flutter::EncodableValue>& llamada,
                                    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> resultado) {
  if (llamada.method_name() != "texto") {
    resultado->NotImplemented();
    return;
  }
  const auto* ruta = std::get_if<std::string>(llamada.arguments());
  if (ruta == nullptr) {
    resultado->Error("sin_ruta");
    return;
  }
  std::wstring ancha;
  const int n = MultiByteToWideChar(CP_UTF8, 0, ruta->c_str(), -1, nullptr, 0);
  if (n > 0) {
    ancha.resize(n - 1);
    MultiByteToWideChar(CP_UTF8, 0, ruta->c_str(), -1, ancha.data(), n);
  }
  auto* respuesta = new RespuestaTexto{std::move(resultado), {}, {}};
  HWND ventana = GetHandle();
  std::thread([ancha, respuesta, ventana]() {
    respuesta->json = LeerTextoImagen(ancha, &respuesta->error);
    if (!PostMessage(ventana, kTextoLeido, 0, reinterpret_cast<LPARAM>(respuesta))) delete respuesta;
  }).detach();
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Al cerrar la ventana (X, Alt+F4…), TotalTeca pregunta primero si hay cambios sin
  // guardar; solo se cierra si la aplicación responde que sí (o si no puede responder).
  if (message == WM_CLOSE && !cerrar_permitido_ && canal_ventana_) {
    if (preguntando_cierre_) return 0;
    preguntando_cierre_ = true;
    auto cerrar = [this, hwnd](bool si) {
      preguntando_cierre_ = false;
      if (!si) return;
      cerrar_permitido_ = true;
      PostMessage(hwnd, WM_CLOSE, 0, 0);
    };
    canal_ventana_->InvokeMethod(
        "cerrar", nullptr,
        std::make_unique<flutter::MethodResultFunctions<flutter::EncodableValue>>(
            [cerrar](const flutter::EncodableValue* r) {
              const bool* si = r ? std::get_if<bool>(r) : nullptr;
              cerrar(si == nullptr || *si);
            },
            [cerrar](const std::string&, const std::string&, const flutter::EncodableValue*) { cerrar(true); },
            [cerrar]() { cerrar(true); }));
    return 0;
  }
  // Otra copia de TotalTeca (doble clic en un .tteca con el programa ya abierto) pasa el archivo.
  if (message == WM_COPYDATA && canal_ventana_) {
    const auto* datos = reinterpret_cast<const COPYDATASTRUCT*>(lparam);
    if (datos != nullptr && datos->dwData == kCopiaAbrirArchivo && datos->lpData != nullptr &&
        datos->cbData >= sizeof(wchar_t)) {
      std::wstring ruta(static_cast<const wchar_t*>(datos->lpData), datos->cbData / sizeof(wchar_t));
      while (!ruta.empty() && ruta.back() == L'\0') ruta.pop_back();
      canal_ventana_->InvokeMethod("abrir", std::make_unique<flutter::EncodableValue>(Utf8FromUtf16(ruta.c_str())));
      return TRUE;
    }
  }
  if (message == kTextoLeido) {
    std::unique_ptr<RespuestaTexto> r(reinterpret_cast<RespuestaTexto*>(lparam));
    if (r->error.empty()) r->resultado->Success(flutter::EncodableValue(r->json));
    else r->resultado->Error("sin_texto", r->error);
    return 0;
  }
  if (message == WM_CLOSE && cerrar_permitido_) {
    // Ya se preguntó: se cierra sin volver a pasar por Flutter.
    return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
  }

  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
