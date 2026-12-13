// TotalTeca 2026 – Catalogador Y Gestor Multimedia.
// Creado por KnX & Claude (Anthropic).
import 'package:material_ui/material_ui.dart';

import 'estado.dart';
import 'nucleo/catalogo.dart';
import 'pantallas/logo.dart';
import 'pantallas/ventana.dart';
import 'pantallas/emoji.dart';

void main(List<String> args) {
  WidgetsFlutterBinding.ensureInitialized();
  // Si una sesión rápida se quedó atrás (p. ej. se fue la luz), se borra: no deja rastro.
  Catalogo.borrarRapidasViejas();
  final estado = EstadoApp(Ajustes.cargar());
  runApp(TotalTecaApp(estado: estado, abrirAlEmpezar: args.isNotEmpty ? args.first : null));
}

ThemeData tema(Brightness brillo) {
  final esquema = ColorScheme.fromSeed(
    seedColor: colorMarca,
    brightness: brillo,
    secondary: colorAmbar,
    tertiary: colorTeja,
  );
  return ThemeData(
    colorScheme: esquema,
    useMaterial3: true,
    visualDensity: VisualDensity.compact,
    // Símbolos que la fuente normal no tiene (★ de la valoración).
    fontFamilyFallback: const ['Segoe UI Symbol', 'DejaVu Sans'],
    tooltipTheme: const TooltipThemeData(waitDuration: Duration(milliseconds: 500)),
    dividerTheme: const DividerThemeData(space: 1, thickness: 1),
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
      locale: const Locale('es', 'ES'),
      supportedLocales: const [Locale('es', 'ES')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(estado.ajustes.escalaTexto)),
        child: EstiloIconos(colores: estado.ajustes.iconosColores, child: child!),
      ),
      home: VentanaPrincipal(estado: estado, abrirAlEmpezar: abrirAlEmpezar),
    ),
  );
}
