// TotalTeca 2026 – crea el manual en PDF con el mismo texto y las mismas capturas que la ayuda
// del programa (assets/ayuda; en inglés, assets/ayuda/en). Desde la carpeta app:
//   dart run tool/manual_pdf.dart ["Manual de TotalTeca 2026.pdf"]
//   dart run tool/manual_pdf.dart --en ["TotalTeca 2026 Manual.pdf"]
//   dart run tool/manual_pdf.dart --android [--en]   (textos del dedo y capturas de Android, ver texto_ayuda.dart)
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:totalteca/ayuda/texto_ayuda.dart';

const programa = 'TotalTeca 2026';
const verde = PdfColor.fromInt(0xFF0F766E);
const ambar = PdfColor.fromInt(0xFFF59E0B);
const gris = PdfColor.fromInt(0xFF5F6B6A);
const fondoTabla = PdfColor.fromInt(0xFFE6F2F1);

/// Textos propios del manual en el idioma elegido.
late final bool _en;
late final String _base;
late final bool _android;
String _t(String es, String en) => _en ? en : es;

Future<void> main(List<String> argumentos) async {
  _en = argumentos.contains('--en');
  _android = argumentos.contains('--android');
  final args = argumentos.where((a) => a != '--en' && a != '--android').toList();
  final salida = args.isNotEmpty
      ? args.first
      : _android
      ? _t('Manual de $programa para Android.pdf', '$programa Manual for Android.pdf')
      : _t('Manual de $programa.pdf', '$programa Manual.pdf');
  final base = _en ? p.join('assets', 'ayuda', 'en') : p.join('assets', 'ayuda');
  _base = base;
  final carpeta = Directory(base);
  if (!carpeta.existsSync()) {
    stderr.writeln('Ejecútalo desde la carpeta app (no encuentro assets/ayuda).');
    exit(1);
  }
  final temas = [
    for (final f in carpeta.listSync().whereType<File>().where((f) => f.path.endsWith('.md')))
      if (TemaAyuda.esDelSistema(f.readAsStringSync(), tactil: _android))
        TemaAyuda.desdeArchivo(p.basename(f.path), f.readAsStringSync(), tactil: _android),
  ]..sort((a, b) => a.orden.compareTo(b.orden));
  final titulos = {for (final t in temas) t.id: t.titulo};
  final version =
      RegExp(
        r'^version:\s*(\S+)',
        multiLine: true,
      ).firstMatch(File('pubspec.yaml').readAsStringSync())?.group(1)?.split('+').first ??
      '';

  // Roboto, la misma letra del programa (viene con Flutter); los símbolos (▸, ⠿, →) de otra fuente.
  final flutter =
      Platform.environment['FLUTTER_ROOT'] ??
      p.dirname(p.dirname(p.dirname(p.dirname(p.dirname(Platform.resolvedExecutable)))));
  final fuentes = p.join(flutter, 'bin', 'cache', 'artifacts', 'material_fonts');
  pw.Font fuente(String n) => pw.Font.ttf(File(p.join(fuentes, 'Roboto-$n.ttf')).readAsBytesSync().buffer.asByteData());
  final simbolos = [
    '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
    r'C:\Windows\Fonts\seguisym.ttf',
  ].where((r) => File(r).existsSync()).map((r) => pw.Font.ttf(File(r).readAsBytesSync().buffer.asByteData()));
  final tema = pw.ThemeData.withFont(
    base: fuente('Regular'),
    bold: fuente('Bold'),
    italic: fuente('Italic'),
    boldItalic: fuente('Bold'),
    fontFallback: simbolos.toList(),
  ).copyWith(defaultTextStyle: const pw.TextStyle(fontSize: 10.5, lineSpacing: 2));

  // pageMode: el lector abre el panel de marcadores (índice lateral) al abrir el manual.
  final doc = pw.Document(
    title: _t('Manual de $programa', '$programa Manual'),
    author: 'KnX',
    creator: programa,
    subject: _android
        ? _t('Manual de uso para Android', 'User manual for Android')
        : _t('Manual de uso', 'User manual'),
    pageMode: PdfPageMode.outlines,
  );

  // Portada.
  doc.addPage(
    pw.Page(
      theme: tema,
      pageFormat: PdfPageFormat.a4,
      build: (c) => pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          _icono(),
          pw.SizedBox(height: 28),
          pw.Text(
            programa,
            style: pw.TextStyle(fontSize: 34, fontWeight: pw.FontWeight.bold, color: verde),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            _t('Catalogador Y Gestor Multimedia', 'Cataloger And Multimedia Manager'),
            style: const pw.TextStyle(fontSize: 15, color: gris),
          ),
          pw.SizedBox(height: 40),
          pw.Text(
            _android ? _t('Manual de uso para Android', 'User manual for Android') : _t('Manual de uso', 'User manual'),
            style: const pw.TextStyle(fontSize: 22),
          ),
          pw.SizedBox(height: 8),
          pw.Text(_t('Versión $version', 'Version $version'), style: const pw.TextStyle(fontSize: 12, color: gris)),
          pw.Spacer(),
          pw.Text(
            _t('Creado por KnX & Claude (Anthropic)', 'Created by KnX & Claude (Anthropic)'),
            style: const pw.TextStyle(color: gris),
          ),
          pw.SizedBox(height: 4),
          pw.Text(_t('Programa gratuito', 'Free software'), style: const pw.TextStyle(color: gris)),
        ],
      ),
    ),
  );

  // Índice.
  doc.addPage(
    pw.MultiPage(
      theme: tema,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(56, 56, 56, 48),
      footer: _pie,
      build: (c) => [
        _marcador(
          0,
          _t('Índice', 'Contents'),
          pw.Text(
            _t('Índice', 'Contents'),
            style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: verde),
          ),
        ),
        pw.SizedBox(height: 16),
        // (el índice automático del paquete pdf sale vacío con un capítulo por página: se hace a mano)
        for (final (n, t) in temas.indexed)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 6),
            child: pw.Link(
              destination: t.id,
              child: pw.Text('${n + 1}.  ${t.titulo}', style: const pw.TextStyle(fontSize: 12.5, color: verde)),
            ),
          ),
      ],
    ),
  );

  // Un capítulo por tema, empezando en página nueva.
  for (final (n, t) in temas.indexed) {
    doc.addPage(
      pw.MultiPage(
        theme: tema,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(56, 56, 56, 48),
        header: (c) => c.pageNumber == 1
            ? pw.SizedBox()
            : pw.Container(
                alignment: pw.Alignment.centerRight,
                margin: const pw.EdgeInsets.only(bottom: 12),
                child: pw.Text('${n + 1}. ${t.titulo}', style: const pw.TextStyle(fontSize: 9, color: gris)),
              ),
        footer: _pie,
        build: (c) => [
          pw.Anchor(name: t.id, child: pw.SizedBox()),
          for (final b in t.bloques) ..._bloque(b, n + 1, titulos),
        ],
      ),
    );
  }

  final archivo = File(salida);
  await archivo.writeAsBytes(await doc.save());
  stdout.writeln('Creado «${archivo.path}» (${temas.length} temas, ${(archivo.lengthSync() / 1000).round()} KB).');
}

pw.Widget _pie(pw.Context c) => pw.Container(
  alignment: pw.Alignment.center,
  margin: const pw.EdgeInsets.only(top: 12),
  child: pw.Text(
    '$programa · ${_t('página', 'page')} ${c.pageNumber}',
    style: const pw.TextStyle(fontSize: 9, color: gris),
  ),
);

/// El icono del programa (el mismo que el del .exe: assets/totalteca.png, hecho de assets/totalteca.svg).
pw.Widget _icono() => pw.Image(pw.MemoryImage(File('assets/totalteca.png').readAsBytesSync()), width: 120, height: 120);

pw.TextSpan _trozos(List<Trozo> trozos, Map<String, String> titulos, {pw.TextStyle? estilo}) => pw.TextSpan(
  style: estilo,
  children: [
    for (final t in trozos)
      if (t.enlace != null && titulos.containsKey(t.enlace))
        pw.TextSpan(
          text: t.texto,
          annotation: pw.AnnotationLink(t.enlace!),
          style: pw.TextStyle(
            color: verde,
            decoration: pw.TextDecoration.underline,
            fontWeight: t.negrita ? pw.FontWeight.bold : null,
          ),
        )
      else
        pw.TextSpan(
          text: t.texto,
          style: t.negrita ? pw.TextStyle(fontWeight: pw.FontWeight.bold) : null,
        ),
  ],
);

/// Marcadores del PDF (índice lateral del lector). Cada uno necesita un nombre propio: con pw.Header
/// y un hijo todos se llamaban igual y llevaban a la misma página.
var _marcadores = 0;
pw.Widget _marcador(int nivel, String titulo, pw.Widget hijo) =>
    pw.Outline(name: 'm${_marcadores++}', title: titulo, level: nivel, child: hijo);

List<pw.Widget> _bloque(Bloque b, int capitulo, Map<String, String> titulos) {
  switch (b) {
    case Titulo(:final nivel, :final trozos):
      final texto = trozos.map((t) => t.texto).join();
      if (nivel == 1) {
        return [
          _marcador(
            0,
            '$capitulo. $texto',
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Text(
                '$capitulo. $texto',
                style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: verde),
              ),
            ),
          ),
          pw.Divider(color: verde, thickness: 1.2),
          pw.SizedBox(height: 6),
        ];
      }
      return [
        _marcador(
          nivel - 1,
          texto,
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 10, bottom: 4),
            child: pw.Text(
              texto,
              style: pw.TextStyle(fontSize: nivel == 2 ? 15 : 12.5, fontWeight: pw.FontWeight.bold, color: verde),
            ),
          ),
        ),
      ];
    case Parrafo(:final trozos):
      return [
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 7),
          child: pw.RichText(text: _trozos(trozos, titulos)),
        ),
      ];
    case Lista(:final elementos):
      return [
        for (final e in elementos)
          pw.Padding(
            padding: pw.EdgeInsets.only(left: 10.0 + 16 * e.nivel, bottom: 4),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.SizedBox(width: 16, child: pw.Text(e.numero == null ? (e.nivel == 0 ? '•' : '–') : '${e.numero}.')),
                pw.Expanded(child: pw.RichText(text: _trozos(e.trozos, titulos))),
              ],
            ),
          ),
        pw.SizedBox(height: 4),
      ];
    case Tabla(:final filas):
      return [
        pw.Table(
          border: pw.TableBorder.all(color: const PdfColor.fromInt(0xFFB8C7C5), width: 0.6),
          children: [
            for (final (i, f) in filas.indexed)
              pw.TableRow(
                decoration: i == 0 ? const pw.BoxDecoration(color: fondoTabla) : null,
                repeat: i == 0,
                children: [
                  for (final celda in f)
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                      child: pw.RichText(
                        text: _trozos(
                          celda,
                          titulos,
                          estilo: i == 0
                              ? pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9.5)
                              : const pw.TextStyle(fontSize: 9.5),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
        pw.SizedBox(height: 10),
      ];
    case Imagen(:final ruta, :final pie):
      // Si falta la captura en inglés, la de castellano.
      var f = File(p.join(_base, ruta));
      if (!f.existsSync()) f = File(p.join('assets', 'ayuda', ruta));
      if (!f.existsSync()) return [];
      // Las capturas del móvil en vertical, más estrechas (si no, una ocuparía más de una página).
      final bytes = f.readAsBytesSync();
      final imagen = pw.MemoryImage(bytes);
      final vertical = (imagen.height ?? 0) > (imagen.width ?? 1);
      return [
        pw.Center(
          child: pw.Container(
            margin: const pw.EdgeInsets.only(top: 4, bottom: 4),
            decoration: pw.BoxDecoration(border: pw.Border.all(color: const PdfColor.fromInt(0xFFB8C7C5), width: 0.6)),
            child: pw.Image(imagen, width: vertical ? 220 : 440),
          ),
        ),
        pw.Center(
          child: pw.Text(pie, style: const pw.TextStyle(fontSize: 9, color: gris)),
        ),
        pw.SizedBox(height: 10),
      ];
  }
}
