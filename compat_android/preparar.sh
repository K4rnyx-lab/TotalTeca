#!/bin/sh
# Prepara app/ para compilar con Flutter 3.32.8 (Android 5.0 en adelante). Deshacer: quitar app/pubspec_overrides.yaml
# y volver a hacer «flutter pub get» con el Flutter de Windows.
set -e
cd "$(dirname "$0")/../app"
cp ../compat_android/pubspec_overrides.yaml pubspec_overrides.yaml
flutter pub get
