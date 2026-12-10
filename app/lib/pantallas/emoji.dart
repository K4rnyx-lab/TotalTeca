// TotalTeca 2026 – iconos de colores: Fluent Emoji de Microsoft (licencia MIT), uno de Icons8
// Flat Color Icons (MIT; consola.svg) y algunos propios (pendrive, disco_duro, dos_hojas); ver
// assets/emoji/LICENSE. [Icono] sustituye a Icon en todo el programa: si el icono
// tiene un dibujo de color se pinta ese dibujo y, si no (flechas, cerrar, casillas…),
// el icono de siempre.
import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Dibujo de color de un icono: el archivo, un giro de color opcional (en grados, para
/// distinguir el Blu-ray del DVD) y una insignia pequeña opcional en la esquina.
class Dibujo {
  const Dibujo(this.archivo, {this.giro = 0, this.insignia});
  final String archivo;
  final double giro;
  final String? insignia;
}

/// Icono de Material → dibujo de color. Los que no están se pintan como siempre.
final Map<IconData, Dibujo> dibujos = {
  // Catálogo, grupos, carpetas y archivos.
  Icons.library_books_outlined: const Dibujo('books'),
  Icons.library_add_outlined: const Dibujo('books', insignia: 'plus'),
  Icons.inventory_2_outlined: const Dibujo('package'),
  Icons.folder_off_outlined: const Dibujo('package'),
  Icons.folder_special_outlined: const Dibujo('file_cabinet'),
  Icons.collections_bookmark_outlined: const Dibujo('card_index_dividers'),
  Icons.library_add_check_outlined: const Dibujo('card_index_dividers', insignia: 'floppy_disk'),
  Icons.account_tree_outlined: const Dibujo('card_file_box'),
  Icons.folder: const Dibujo('file_folder'),
  Icons.folder_outlined: const Dibujo('file_folder'),
  Icons.folder_copy_outlined: const Dibujo('file_folder'),
  Icons.folder_open_outlined: const Dibujo('open_file_folder'),
  Icons.create_new_folder_outlined: const Dibujo('file_cabinet', insignia: 'plus'),
  Icons.note_add_outlined: const Dibujo('books', insignia: 'plus'),
  Icons.insert_drive_file_outlined: const Dibujo('page_facing_up'),
  Icons.copy_all_outlined: const Dibujo('dos_hojas'),
  Icons.file_copy_outlined: const Dibujo('dos_hojas'),
  Icons.content_copy_outlined: const Dibujo('dos_hojas'),
  Icons.content_cut: const Dibujo('scissors'),
  Icons.content_paste: const Dibujo('clipboard'),
  // Soportes.
  Icons.album_outlined: const Dibujo('optical_disk'),
  Icons.album: const Dibujo('dvd'),
  Icons.adjust: const Dibujo('dvd', giro: 175), // Blu-ray: el DVD en azul
  Icons.library_music_outlined: const Dibujo('optical_disk', insignia: 'musical_note'),
  Icons.perm_media_outlined: const Dibujo('optical_disk', insignia: 'page_facing_up'),
  Icons.usb: const Dibujo('pendrive'),
  Icons.usb_outlined: const Dibujo('pendrive'),
  Icons.storage: const Dibujo('disco_duro'),
  Icons.storage_outlined: const Dibujo('disco_duro'),
  Icons.device_unknown_outlined: const Dibujo('white_question_mark'),
  // Tipos de archivo.
  Icons.description: const Dibujo('blue_book'),
  Icons.picture_as_pdf: const Dibujo('closed_book'),
  Icons.table_chart: const Dibujo('green_book'),
  Icons.slideshow: const Dibujo('orange_book'),
  Icons.menu_book: const Dibujo('open_book'),
  Icons.audio_file: const Dibujo('musical_note'),
  Icons.queue_music: const Dibujo('musical_notes'),
  Icons.movie: const Dibujo('clapper_board'),
  Icons.movie_outlined: const Dibujo('clapper_board'),
  Icons.subtitles: const Dibujo('speech_balloon'),
  Icons.image: const Dibujo('framed_picture'),
  Icons.folder_zip: const Dibujo('clamp'),
  Icons.sports_esports: const Dibujo('video_game'),
  Icons.sports_esports_outlined: const Dibujo('video_game'),
  Icons.terminal: const Dibujo('window'),
  Icons.code: const Dibujo('consola'),
  Icons.font_download: const Dibujo('input_latin_uppercase'),
  Icons.article: const Dibujo('memo'),
  Icons.notes_outlined: const Dibujo('memo'),
  Icons.graphic_eq: const Dibujo('headphone'),
  Icons.video_settings_outlined: const Dibujo('movie_camera'),
  // Acciones.
  Icons.search: const Dibujo('magnifying_glass_tilted_left'),
  Icons.find_replace: const Dibujo('magnifying_glass_tilted_left'),
  Icons.summarize_outlined: const Dibujo('bookmark_tabs'),
  Icons.delete_outline: const Dibujo('wastebasket'),
  Icons.delete_sweep_outlined: const Dibujo('wastebasket'),
  Icons.delete_forever_outlined: const Dibujo('wastebasket'),
  Icons.edit_outlined: const Dibujo('pencil'),
  Icons.add_to_drive_outlined: const Dibujo('disco_duro', insignia: 'plus'),
  Icons.download_outlined: const Dibujo('inbox_tray'),
  Icons.assignment_return_outlined: const Dibujo('inbox_tray'),
  Icons.upload_outlined: const Dibujo('outbox_tray'),
  Icons.upload_file_outlined: const Dibujo('outbox_tray'),
  Icons.sync: const Dibujo('counterclockwise_arrows_button'),
  Icons.refresh: const Dibujo('counterclockwise_arrows_button'),
  Icons.undo: const Dibujo('deshacer'),
  Icons.redo: const Dibujo('rehacer'),
  Icons.update: const Dibujo('counterclockwise_arrows_button'),
  Icons.change_circle_outlined: const Dibujo('counterclockwise_arrows_button'),
  Icons.drive_file_move_outline: const Dibujo('delivery_truck'),
  Icons.move_up_outlined: const Dibujo('delivery_truck'),
  Icons.merge_type: const Dibujo('puzzle_piece'),
  Icons.compare_arrows: const Dibujo('balance_scale'),
  Icons.history: const Dibujo('mantelpiece_clock'),
  Icons.schedule: const Dibujo('mantelpiece_clock'),
  Icons.edit_calendar_outlined: const Dibujo('calendar'),
  Icons.calendar_month_outlined: const Dibujo('spiral_calendar'),
  Icons.place_outlined: const Dibujo('round_pushpin'),
  Icons.add_location_alt_outlined: const Dibujo('round_pushpin', insignia: 'plus'),
  Icons.not_listed_location_outlined: const Dibujo('round_pushpin'),
  Icons.handshake_outlined: const Dibujo('handshake'),
  Icons.person_outline: const Dibujo('bust_in_silhouette'),
  Icons.person_add_alt_outlined: const Dibujo('bust_in_silhouette', insignia: 'plus'),
  Icons.checklist: const Dibujo('check_mark_button'),
  Icons.check_circle_outline: const Dibujo('check_mark_button'),
  Icons.playlist_add_check: const Dibujo('check_mark_button'),
  Icons.list_alt_outlined: const Dibujo('spiral_notepad'),
  Icons.view_list_outlined: const Dibujo('spiral_notepad'),
  Icons.save_outlined: const Dibujo('floppy_disk'),
  Icons.save_as_outlined: const Dibujo('floppy_disk', insignia: 'pencil'),
  Icons.help_outline: const Dibujo('red_question_mark'),
  Icons.info_outline: const Dibujo('information'),
  Icons.eject_outlined: const Dibujo('eject_button'),
  Icons.warning_amber: const Dibujo('warning'),
  Icons.warning_amber_rounded: const Dibujo('warning'),
  Icons.error_outline: const Dibujo('red_exclamation_mark'),
  Icons.stop_circle_outlined: const Dibujo('stop_sign'),
  Icons.star: const Dibujo('star'),
  Icons.new_label_outlined: const Dibujo('label', insignia: 'plus'),
  Icons.label_outline: const Dibujo('label'),
  Icons.sell_outlined: const Dibujo('label'),
  Icons.lock_outline: const Dibujo('locked'),
  Icons.lock_open: const Dibujo('unlocked'),
  Icons.data_usage: const Dibujo('bar_chart'),
  Icons.pie_chart_outline: const Dibujo('bar_chart'),
  Icons.bar_chart: const Dibujo('bar_chart'),
  Icons.cleaning_services_outlined: const Dibujo('broom'),
  Icons.visibility_outlined: const Dibujo('eyes'),
  Icons.settings_outlined: const Dibujo('gear'),
  Icons.numbers: const Dibujo('input_numbers'),
  Icons.local_fire_department_outlined: const Dibujo('fire'),
  Icons.home_outlined: const Dibujo('house'),
  Icons.brightness_6_outlined: const Dibujo('artist_palette'),
  Icons.bookmarks_outlined: const Dibujo('magnifying_glass_tilted_left', insignia: 'star'),
  Icons.bookmark_outline: const Dibujo('magnifying_glass_tilted_left', insignia: 'star'),
  Icons.bookmark_add_outlined: const Dibujo('magnifying_glass_tilted_left', insignia: 'plus'),
};

/// Todos los archivos de dibujo que usa el programa (para las pruebas).
Set<String> get archivosDeDibujos => {
  for (final d in dibujos.values) ...[d.archivo, ?d.insignia],
};

/// Estilo de los iconos elegido en el menú del tema: de colores (por defecto) o los clásicos
/// de una sola tinta. Va encima de toda la ventana; los [Icono] se repintan al cambiarlo.
class EstiloIconos extends InheritedWidget {
  const EstiloIconos({super.key, required this.colores, required super.child});
  final bool colores;

  static bool deColores(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<EstiloIconos>()?.colores ?? true;

  @override
  bool updateShouldNotify(EstiloIconos old) => old.colores != colores;
}

/// Icono del programa: el dibujo de color si lo hay; si no, el [Icon] de siempre.
/// Acepta lo mismo que [Icon]; los dibujos no se tiñen con [color], pero si el color
/// es muy transparente (botón desactivado) el dibujo sale en gris y apagado.
class Icono extends StatelessWidget {
  const Icono(this.icon, {super.key, this.size, this.color, this.semanticLabel});
  final IconData? icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final d = icon == null || !EstiloIconos.deColores(context) ? null : dibujos[icon];
    if (d == null) return Icon(icon, size: size, color: color, semanticLabel: semanticLabel);
    final tema = IconTheme.of(context);
    final lado = size ?? tema.size ?? 24;
    final c = color ?? tema.color;
    final apagado = c != null && c.a < 0.6;
    // Los dibujos llenan más su cuadro que los iconos de Material: un poco más pequeños.
    final dentro = lado * 0.88;
    Widget w = _svg(d.archivo, dentro);
    if (d.giro != 0) w = ColorFiltered(colorFilter: ColorFilter.matrix(_giroDeColor(d.giro)), child: w);
    if (d.insignia != null) {
      w = Stack(
        clipBehavior: Clip.none,
        children: [
          w,
          Positioned(right: -lado * 0.08, bottom: -lado * 0.08, child: _svg(d.insignia!, dentro * 0.55)),
        ],
      );
    }
    if (apagado) {
      w = Opacity(
        opacity: 0.45,
        child: ColorFiltered(colorFilter: const ColorFilter.matrix(_gris), child: w),
      );
    }
    return Semantics(
      label: semanticLabel,
      child: SizedBox(
        width: lado,
        height: lado,
        child: Center(child: w),
      ),
    );
  }

  static Widget _svg(String archivo, double lado) =>
      SvgPicture.asset('assets/emoji/$archivo.svg', width: lado, height: lado, excludeFromSemantics: true);
}

const _gris = <double>[
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0, 0, 0, 1, 0,
];

/// Matriz que gira el tono de los colores [grados] (conserva el brillo).
List<double> _giroDeColor(double grados) {
  final a = grados * math.pi / 180, c = math.cos(a), s = math.sin(a);
  return [
    0.213 + c * 0.787 - s * 0.213, 0.715 - c * 0.715 - s * 0.715, 0.072 - c * 0.072 + s * 0.928, 0, 0, //
    0.213 - c * 0.213 + s * 0.143, 0.715 + c * 0.285 + s * 0.140, 0.072 - c * 0.072 - s * 0.283, 0, 0,
    0.213 - c * 0.213 - s * 0.787, 0.715 - c * 0.715 + s * 0.715, 0.072 + c * 0.928 + s * 0.072, 0, 0,
    0, 0, 0, 1, 0,
  ];
}
