#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <flutter/encodable_value.h>

#include <memory>

#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Canal con la aplicación para preguntar antes de cerrar (cambios sin guardar).
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> canal_ventana_;

  // La aplicación ya ha dado permiso para cerrar.
  bool cerrar_permitido_ = false;

  // Hay una pregunta de cierre en curso (no se repite si se pulsa otra vez la X).
  bool preguntando_cierre_ = false;

  // Peticiones que la aplicación hace a la ventana («texto»: leer el texto de una foto en otro hilo).
  void AtenderPeticion(const flutter::MethodCall<flutter::EncodableValue>& llamada,
                       std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> resultado);
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
