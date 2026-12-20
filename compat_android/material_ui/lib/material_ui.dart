// Sustituto de package:material_ui para Flutter 3.32 (Android 5). Exporta el Material que trae Flutter y añade,
// con el mismo aspecto de uso, lo que la app toma de las versiones nuevas: RadioGroup (y Radio/RadioListTile sin
// groupValue ni onChanged), DropdownButtonFormField con initialValue, SnackBar con persist y ReorderableListView
// con onReorderItem. Así el código de las pantallas es el mismo en Windows (Flutter 3.50) y en Android.
library;

export 'package:flutter/material.dart'
    hide Radio, RadioListTile, DropdownButtonFormField, SnackBar, ReorderableListView;
export 'package:flutter_localizations/flutter_localizations.dart' show GlobalMaterialLocalizations;

export 'src/compat.dart';
