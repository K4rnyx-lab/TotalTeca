// TotalTeca 2026 – Catalogador Y Gestor Multimedia.
// Creado por KnX & Claude (Anthropic).
import 'package:material_ui/material_ui.dart';

import 'estado.dart';
import 'idioma/idioma.dart';
import 'nucleo/catalogo.dart';
import 'pantallas/logo.dart';
import 'pantallas/ventana.dart';
import 'pantallas/emoji.dart';

void main(List<String> args) {
  WidgetsFlutterBinding.ensureInitialized();
  // Si una sesión rápida se quedó atrás (p. ej. se fue la luz), se borra: no deja rastro.
  Catalogo.borrarRapidasViejas();
  final ajustes = Ajustes.cargar();
  idiomaActual = ajustes.idioma;
  Catalogo.idioma = ajustes.idioma;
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
      debugShowCheckedModeBanner: false,
      theme: tema(Brightness.light),
      darkTheme: tema(Brightness.dark),
      themeMode: estado.ajustes.tema,
      locale: Locale(estado.ajustes.idioma.codigo, estado.ajustes.idioma.pais),
      supportedLocales: [for (final i in Idioma.values) Locale(i.codigo, i.pais)],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(estado.ajustes.escalaTexto)),
        child: EstiloIconos(colores: estado.ajustes.iconosColores, child: child!),
      ),
      home: VentanaPrincipal(estado: estado, abrirAlEmpezar: abrirAlEmpezar),
    ),
  );
}
