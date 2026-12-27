// TotalTeca 2026 – Catalogador Y Gestor Multimedia.
// Creado por KnX & Claude (Anthropic).
import 'util/tactil.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'estado.dart';
import 'idioma/idioma.dart';
import 'nucleo/catalogo.dart';
import 'pantallas/logo.dart';
import 'pantallas/ventana.dart';
import 'nucleo/ffi.dart' show ErrorNucleo;
import 'pantallas/emoji.dart';
import 'util/elegir_archivo.dart';
import 'util/red.dart';
import 'util/unidades_android.dart' show leerBarraNavegacion, volverAlConectarAndroid;

void main(List<String> args) {
  WidgetsFlutterBinding.ensureInitialized();
  vigilarToques();
  // Si una sesión rápida se quedó atrás (p. ej. se fue la luz), se borra: no deja rastro.
  Catalogo.borrarRapidasViejas();
  final ajustes = Ajustes.cargar();
  idiomaActual = ajustes.idioma;
  Catalogo.idioma = ajustes.idioma;
  // La carpeta de los DAT de juegos, a la vista desde el principio (en Android, cuando se usa: pide permiso).
  if (!Platform.isAndroid) ajustes.prepararCarpetaDats();
  if (Platform.isAndroid) {
    // Guardar = también en su original (memoria, microSD o nube: Drive, OneDrive, Dropbox…).
    Catalogo.despuesDeEscribir = (ruta) async {
      try {
        await devolverAlOriginal(ruta);
      } on PlatformException catch (e) {
        throw ErrorNucleo(
          tr(
            'Se guardó en el aparato, pero no se pudo escribir en su sitio original ({motivo}). '
            'Prueba «Guardar como…» y elige otro sitio.',
            {'motivo': e.message ?? e.code},
          ),
        );
      }
    };
    limpiarCopiasLocales(ajustes);
    unawaited(volverAlConectarAndroid(ajustes.volverAlConectar));
    unawaited(leerBarraNavegacion());
    // Certificados raíz propios para MusicBrainz, TMDb y las carátulas (Android 5 no trae los recientes).
    unawaited(prepararRed());
  }
  final estado = EstadoApp(ajustes);
  runApp(TotalTecaApp(estado: estado, abrirAlEmpezar: args.isNotEmpty ? args.first : null));
}

ThemeData tema(Brightness brillo) {
  final esquema = ColorScheme.fromSeed(
    seedColor: colorMarca,
    brightness: brillo,
    secondary: colorAmbar,
    tertiary: colorTeja,
  );
  final base = ThemeData(
    colorScheme: esquema,
    useMaterial3: true,
    visualDensity: VisualDensity.compact,
    // Símbolos que la fuente normal no tiene (★ de la valoración).
    fontFamilyFallback: ['Segoe UI Symbol', 'DejaVu Sans'],
    tooltipTheme: const TooltipThemeData(waitDuration: Duration(milliseconds: 500)),
    dividerTheme: const DividerThemeData(space: 1, thickness: 1),
  );
  // Menús compactos: letra un punto más pequeña (pedido por el usuario el 18/12/2026, para ver todo el menú
  // del botón derecho de un vistazo). Con la misma fuente que el resto del programa.
  final letraMenu = base.textTheme.labelLarge!.copyWith(fontSize: 13);
  return base.copyWith(
    popupMenuTheme: PopupMenuThemeData(
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => letraMenu.copyWith(
          color: s.contains(WidgetState.disabled) ? esquema.onSurface.withValues(alpha: 0.38) : esquema.onSurface,
        ),
      ),
    ),
  );
}

class TotalTecaApp extends StatelessWidget {
  const TotalTecaApp({super.key, required this.estado, this.abrirAlEmpezar});
  final EstadoApp estado;

  /// Catálogo que se pasa al programa (doble clic en un .tteca).
  final String? abrirAlEmpezar;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: estado,
    builder: (context, _) => MaterialApp(
      title: nombrePrograma,
      scaffoldMessengerKey: avisosGlobales,
      debugShowCheckedModeBanner: false,
      scrollBehavior: const ComportamientoDesplazamiento(),
      theme: tema(Brightness.light),
      darkTheme: tema(Brightness.dark),
      themeMode: estado.ajustes.tema,
      locale: Locale(estado.ajustes.idioma.codigo, estado.ajustes.idioma.pais),
      supportedLocales: [for (final i in Idioma.values) Locale(i.codigo, i.pais)],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) {
        Widget c = EstiloIconos(colores: estado.ajustes.iconosColores, child: child!);
        // defaultTargetPlatform y no Platform: así las pruebas que hacen de Android también llevan el SafeArea.
        if (defaultTargetPlatform == TargetPlatform.android) {
          aplicarBarrasSistema(estado.ajustes.barrasSistema);
          // Nada debajo de las barras del sistema ni de la cámara de la pantalla (con pantalla completa, solo la
          // cámara: las barras escondidas no ocupan sitio y, al deslizar, salen un momento por encima).
          c = SafeArea(child: c);
          // Tocar fuera de un campo de texto lo deja y esconde el teclado, como en las demás apps (en Android,
          // Flutter solo lo hace con el ratón; el teclado se quedaba tapando la pantalla).
          c = Actions(
            actions: {
              EditableTextTapOutsideIntent: CallbackAction<EditableTextTapOutsideIntent>(
                onInvoke: (i) {
                  i.focusNode.unfocus();
                  return null;
                },
              ),
            },
            child: c,
          );
        }
        return MediaQuery(
          // En Windows, la letra la marcan Ctrl + más / Ctrl + menos. En Android, el tamaño de fuente de los
          // ajustes del aparato (como dice la ayuda), hasta 1,3: las pantallas están probadas hasta ahí.
          data: MediaQuery.of(context).copyWith(
            textScaler: Platform.isAndroid
                ? MediaQuery.textScalerOf(context).clamp(minScaleFactor: 0.8, maxScaleFactor: 1.3)
                : TextScaler.linear(estado.ajustes.escalaTexto),
          ),
          child: c,
        );
      },
      home: VentanaPrincipal(estado: estado, abrirAlEmpezar: abrirAlEmpezar),
    ),
  );
}

int? _barrasPuestas;

/// Android: esconde las barras del sistema (salen un momento al deslizar desde el borde), deja solo la de
/// navegación o las dos a la vista ([Ajustes.barrasSistema]). Las que se ven no tapan nada: el SafeArea del
/// programa le deja su sitio.
void aplicarBarrasSistema(int modo) {
  if (_barrasPuestas == modo) return;
  _barrasPuestas = modo;
  switch (modo) {
    case 1:
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: [SystemUiOverlay.bottom]);
    case 2:
      // Las dos barras a la vista. No «edgeToEdge»: es de Android 10 en adelante y en las tabletas con Android 5
      // no hacía nada.
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    default:
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }
}

/// Android: borra las copias locales de archivos abiertos (files/abiertos y, de la APK 4, cache/abiertos) que
/// ya no están entre los recientes ni los abiertos. Las de hoy se dejan.
void limpiarCopiasLocales(Ajustes ajustes) {
  final usadas = [...ajustes.recientes, ...ajustes.abiertos, ...ajustes.coleccionesRecientes];
  final ayer = DateTime.now().subtract(const Duration(days: 1));
  final app = Directory.systemTemp.parent.path;
  for (final base in ['$app/files/abiertos', '${Directory.systemTemp.path}/abiertos']) {
    try {
      for (final d in Directory(base).listSync().whereType<Directory>()) {
        if (usadas.any((r) => r.startsWith('${d.path}/'))) continue;
        if (d.statSync().modified.isAfter(ayer)) continue;
        d.deleteSync(recursive: true);
      }
    } catch (_) {}
  }
}

/// Desplazamiento: en Android, toda zona que se desplaza enseña su barra mientras se desliza con el dedo (y se puede
/// arrastrar), como en Windows (pedido por el usuario el 21/12/2026). El contenido sigue al dedo (lo normal).
class ComportamientoDesplazamiento extends MaterialScrollBehavior {
  const ComportamientoDesplazamiento();

  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) {
    if (Theme.of(context).platform != TargetPlatform.android) return super.buildScrollbar(context, child, details);
    // Sin arrastrar la barra: algunas listas comparten el controlador (columnas que se desplazan juntas) y la
    // barra que se arrastra solo admite uno. Se ve mientras se desliza y el contenido sigue al dedo.
    return Scrollbar(controller: details.controller, interactive: false, thickness: 6, child: child);
  }
}
