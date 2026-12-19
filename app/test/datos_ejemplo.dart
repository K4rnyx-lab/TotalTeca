// Datos inventados de ejemplo (nunca catálogos reales) para las capturas de la ayuda y el catálogo de la
// visita guiada, en castellano y en inglés.

/// Nombres de ejemplo en un idioma.
class Ejemplo {
  const Ejemplo(this.en);
  final bool en;

  String _x(String es, String en) => this.en ? en : es;

  String get fotos => _x('Fotos y vídeos 2024', 'Photos and videos 2024');
  String get musica => _x('Música', 'Music');
  String get copia => _x('Copia de seguridad', 'Backup');
  String get peliculas => _x('Películas', 'Movies');

  /// Disco que no se añade al catálogo de las capturas (para la captura de «Añadir unidad»).
  String get nuevo => _x('Documentales nuevos', 'New documentaries');
  String get discosDuros => _x('Discos duros', 'Hard disks');
  String get pendrives => _x('Pendrives', 'USB drives');
  String get cdDvd => _x('CD y DVD', 'CDs and DVDs');
  String get pendrivesTarjetas => _x('Pendrives y tarjetas', 'USB drives and cards');
  String get familia => _x('Familia', 'Family');
  String get trabajo => _x('Trabajo', 'Work');
  String get notas =>
      _x('Disco externo de 2 TB, en el cajón del salón.', '2 TB external drive, in the living room drawer.');
  String get carpetaDatos => _x('/Discos de ejemplo', '/Sample disks');
  String get misDiscos => _x('Mis discos', 'My disks');
  String get catalogoEjemplo => _x('Catálogo de ejemplo', 'Sample catalog');
  List<String> get recientes => en
      ? [r'D:\Catalogs\CD collection.tteca', r'D:\Catalogs\Work.tteca']
      : [r'D:\Catálogos\Colección de CD.tteca', r'D:\Catálogos\Trabajo.tteca'];
  String get buscar => _x('vacaciones', 'holiday');

  /// Archivos de ejemplo de cada «disco»: ruta relativa → tamaño en MB (se crean vacíos, sin ocupar disco).
  Map<String, Map<String, double>> get discos => en
      ? {
          fotos: {
            'Photos/2024-07 Beach holiday/IMG_0001.jpg': 4.2,
            'Photos/2024-07 Beach holiday/IMG_0002.jpg': 3.9,
            'Photos/2024-07 Beach holiday/IMG_0003.jpg': 4.4,
            'Photos/2024-12 Christmas/IMG_0450.jpg': 5.1,
            'Photos/2024-12 Christmas/IMG_0451.jpg': 4.8,
            'Videos/Beach holiday.mp4': 850,
            'Videos/Birthday.mp4': 420,
            'Documents/Packing list.docx': 0.03,
          },
          musica: {
            'Classical/Vivaldi - The Four Seasons/01 - Spring.flac': 32,
            'Classical/Vivaldi - The Four Seasons/02 - Summer.flac': 35,
            'Classical/Vivaldi - The Four Seasons/03 - Autumn.flac': 33,
            'Classical/Vivaldi - The Four Seasons/04 - Winter.flac': 30,
            'Jazz/Live recordings/01 - Opening.mp3': 8.1,
            'Jazz/Live recordings/02 - Ballad.mp3': 9.4,
            'Playlists/Favorites.m3u': 0.01,
          },
          copia: {
            'Documents/Invoices 2024.xlsx': 0.2,
            'Documents/Packing list.docx': 0.03,
            'Documents/Washing machine manual.pdf': 2.4,
            'Photos/IMG_0001.jpg': 4.2,
            'Photos/IMG_0002.jpg': 3.9,
            'Programs/Setup.exe': 95,
            'Programs/Utilities.zip': 38,
          },
          nuevo: {
            'Nature/Migratory birds.mkv': 3200,
            'Nature/Northern forests.mkv': 2900,
            'History/The first cities.mp4': 1800,
          },
          peliculas: {
            'Documentaries/The ocean.mkv': 4100,
            'Documentaries/Volcanoes.mkv': 3700,
            'Short films/The first rain.mp4': 650,
            'Short films/Subtitles/The first rain.srt': 0.05,
          },
        }
      : {
          fotos: {
            'Fotos/2024-07 Vacaciones en la playa/IMG_0001.jpg': 4.2,
            'Fotos/2024-07 Vacaciones en la playa/IMG_0002.jpg': 3.9,
            'Fotos/2024-07 Vacaciones en la playa/IMG_0003.jpg': 4.4,
            'Fotos/2024-12 Navidad/IMG_0450.jpg': 5.1,
            'Fotos/2024-12 Navidad/IMG_0451.jpg': 4.8,
            'Vídeos/Vacaciones en la playa.mp4': 850,
            'Vídeos/Cumpleaños.mp4': 420,
            'Documentos/Lista de viaje.docx': 0.03,
          },
          musica: {
            'Clásica/Vivaldi - Las cuatro estaciones/01 - Primavera.flac': 32,
            'Clásica/Vivaldi - Las cuatro estaciones/02 - Verano.flac': 35,
            'Clásica/Vivaldi - Las cuatro estaciones/03 - Otoño.flac': 33,
            'Clásica/Vivaldi - Las cuatro estaciones/04 - Invierno.flac': 30,
            'Jazz/Grabaciones en directo/01 - Apertura.mp3': 8.1,
            'Jazz/Grabaciones en directo/02 - Balada.mp3': 9.4,
            'Listas/Favoritas.m3u': 0.01,
          },
          copia: {
            'Documentos/Facturas 2024.xlsx': 0.2,
            'Documentos/Lista de viaje.docx': 0.03,
            'Documentos/Manual de la lavadora.pdf': 2.4,
            'Fotos/IMG_0001.jpg': 4.2,
            'Fotos/IMG_0002.jpg': 3.9,
            'Programas/Instalador.exe': 95,
            'Programas/Utilidades.zip': 38,
          },
          nuevo: {
            'Naturaleza/Las aves migratorias.mkv': 3200,
            'Naturaleza/Los bosques del norte.mkv': 2900,
            'Historia/Las primeras ciudades.mp4': 1800,
          },
          peliculas: {
            'Documentales/El océano.mkv': 4100,
            'Documentales/Los volcanes.mkv': 3700,
            'Cortometrajes/La primera lluvia.mp4': 650,
            'Cortometrajes/Subtítulos/La primera lluvia.srt': 0.05,
          },
        };
}
