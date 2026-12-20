# Compatibilidad con Android 5 (Flutter 3.32.8)

Windows se compila con el Flutter estable actual (3.50) y `package:material_ui`. Android se compila con **Flutter
3.32.8**, la última versión que admite Android 5.0 (API 21; comprobado el 20/12/2026: la 3.35 ya exige API 24), para
las tabletas Galaxy Note 10.1 2014 con Android 5.1.1.

El código de las pantallas es el mismo para los dos. Para Android:

1. `compat_android/preparar.sh` copia `pubspec_overrides.yaml` a `app/`: cambia `material_ui` por el sustituto de
   `compat_android/material_ui` y fija versiones de paquetes que aún funcionan con Flutter 3.32.
2. El sustituto exporta el Material de Flutter 3.32 y añade lo que la app usa de las versiones nuevas: `RadioGroup`,
   `Radio`/`RadioListTile` sin `groupValue`, `DropdownButtonFormField(initialValue:)`, `SnackBar(persist:)` y
   `ReorderableListView(onReorderItem:)`.

Reglas para que siga compilando en los dos:
- `app/pubspec.yaml` pide `sdk: ^3.8.0`: no se pueden usar novedades del lenguaje posteriores a Dart 3.8.
- Si una pantalla usa algo de Flutter posterior a la 3.32, añadirlo al sustituto (o evitarlo) y comprobar con
  `flutter analyze` en las dos versiones.

Compilar la APK (Flutter 3.32.8, SDK de Android con NDK 28.2.13676358 y CMake 3.31.6):

    compat_android/preparar.sh
    cd app && flutter build apk --release
