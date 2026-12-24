// TotalTeca 2026 – leer el texto de una foto (parte trasera o portada de un disco) con el lector de texto que trae
// Windows 10/11 (Windows.Media.Ocr): no añade nada al programa ni necesita conexión. Usa el idioma del usuario (o
// el inglés) y devuelve, en JSON, cada línea con su recuadro, para saber qué letras son grandes (título, artista).
#include "texto_imagen.h"

#include <windows.h>

#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Globalization.h>
#include <winrt/Windows.Graphics.Imaging.h>
#include <winrt/Windows.Media.Ocr.h>
#include <winrt/Windows.Storage.Streams.h>
#include <winrt/Windows.Storage.h>

#include <algorithm>
#include <cstdio>
#include <string>

using namespace winrt;
using namespace winrt::Windows::Graphics::Imaging;
using namespace winrt::Windows::Media::Ocr;
using namespace winrt::Windows::Storage;
using namespace winrt::Windows::Storage::Streams;

namespace {

std::string Json(const std::string& s) {
  std::string o = "\"";
  for (unsigned char c : s) {
    if (c == '"') o += "\\\"";
    else if (c == '\\') o += "\\\\";
    else if (c < 0x20) {
      char b[8];
      std::snprintf(b, sizeof b, "\\u%04x", c);
      o += b;
    } else o += static_cast<char>(c);
  }
  return o + "\"";
}

std::string Num(double v) { return std::to_string(static_cast<long long>(v + 0.5)); }

}  // namespace

std::string LeerTextoImagen(const std::wstring& ruta, std::string* error) {
  try {
    // Hilo propio (no el de la ventana): aquí se puede esperar con get().
    winrt::init_apartment(winrt::apartment_type::multi_threaded);
    OcrEngine motor = OcrEngine::TryCreateFromUserProfileLanguages();
    if (!motor) motor = OcrEngine::TryCreateFromLanguage(winrt::Windows::Globalization::Language(L"en-US"));
    if (!motor) {
      *error = "sin_idioma";
      return {};
    }
    StorageFile archivo = StorageFile::GetFileFromPathAsync(hstring(ruta)).get();
    IRandomAccessStream flujo = archivo.OpenAsync(FileAccessMode::Read).get();
    BitmapDecoder decodificador = BitmapDecoder::CreateAsync(flujo).get();
    // El lector tiene un tamaño máximo de imagen: si es más grande, se reduce.
    const double maximo = static_cast<double>(OcrEngine::MaxImageDimension());
    const double ancho = decodificador.OrientedPixelWidth(), alto = decodificador.OrientedPixelHeight();
    const double escala = std::min(1.0, maximo / std::max(ancho, alto));
    BitmapTransform transformacion;
    transformacion.ScaledWidth(static_cast<uint32_t>(decodificador.PixelWidth() * escala));
    transformacion.ScaledHeight(static_cast<uint32_t>(decodificador.PixelHeight() * escala));
    SoftwareBitmap imagen = decodificador
                                .GetSoftwareBitmapAsync(BitmapPixelFormat::Bgra8, BitmapAlphaMode::Premultiplied,
                                                        transformacion, ExifOrientationMode::RespectExifOrientation,
                                                        ColorManagementMode::DoNotColorManage)
                                .get();
    OcrResult resultado = motor.RecognizeAsync(imagen).get();
    std::string o = "{\"ancho\":" + std::to_string(imagen.PixelWidth()) +
                    ",\"alto\":" + std::to_string(imagen.PixelHeight()) + ",\"lineas\":[";
    bool primera = true;
    int bloque = 0;
    for (const OcrLine& linea : resultado.Lines()) {
      double x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
      for (const OcrWord& palabra : linea.Words()) {
        const auto r = palabra.BoundingRect();
        x0 = std::min<double>(x0, r.X);
        y0 = std::min<double>(y0, r.Y);
        x1 = std::max<double>(x1, r.X + r.Width);
        y1 = std::max<double>(y1, r.Y + r.Height);
      }
      if (x1 < x0) continue;
      o += std::string(primera ? "" : ",") + "{\"texto\":" + Json(winrt::to_string(linea.Text())) +
           ",\"x\":" + Num(x0) + ",\"y\":" + Num(y0) + ",\"ancho\":" + Num(x1 - x0) + ",\"alto\":" + Num(y1 - y0) +
           ",\"bloque\":" + std::to_string(bloque++) + "}";
      primera = false;
    }
    return o + "]}";
  } catch (const winrt::hresult_error& e) {
    *error = winrt::to_string(e.message());
  } catch (...) {
    *error = "error";
  }
  return {};
}
