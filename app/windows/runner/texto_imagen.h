// TotalTeca 2026 – leer el texto de una foto con el lector de texto de Windows (ver texto_imagen.cpp).
#ifndef RUNNER_TEXTO_IMAGEN_H_
#define RUNNER_TEXTO_IMAGEN_H_

#include <string>

// Lee el texto de la imagen [ruta] y lo devuelve en JSON ({"ancho","alto","lineas":[{texto,x,y,ancho,alto,bloque}]}).
// Bloquea: hay que llamarla desde un hilo aparte. Si falla, devuelve "" y deja el motivo en [error]
// ("sin_idioma" = Windows no tiene el lector de texto de ningún idioma instalado).
std::string LeerTextoImagen(const std::wstring& ruta, std::string* error);

#endif  // RUNNER_TEXTO_IMAGEN_H_
