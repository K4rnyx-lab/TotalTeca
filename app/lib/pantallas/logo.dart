// TotalTeca 2026 – icono (elegido por el usuario el 11/12/2026): cuadrado redondeado verde azulado
// con degradado, disco claro con brillo, «T» ámbar con relieve y, abajo a la derecha, un círculo rojo teja
// con aro claro y el triángulo de reproducir en blanco. Original: assets/totalteca.svg.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const colorMarca = Color(0xFF0F766E);
const colorAmbar = Color(0xFFF59E0B);
const colorTeja = Color(0xFFB5574E);

class LogoTotalTeca extends StatelessWidget {
  const LogoTotalTeca({super.key, this.tamano = 48});
  final double tamano;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'TotalTeca',
    image: true,
    child: CustomPaint(size: Size.square(tamano), painter: _PintorLogo()),
  );
}

class _PintorLogo extends CustomPainter {
  // Mismo dibujo que assets/totalteca.svg (cuadro de 256 × 256).
  @override
  void paint(Canvas canvas, Size s) {
    final k = s.width / 256;
    canvas.save();
    canvas.scale(k);
    const caja = Rect.fromLTWH(0, 0, 256, 256);
    // Fondo verde azulado con degradado (más claro arriba).
    canvas.drawRRect(
      RRect.fromRectAndRadius(caja, const Radius.circular(56)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF14928A), Color(0xFF0B5D57)],
        ).createShader(caja),
    );
    // Disco claro con dos aros y el brillo.
    const c = Offset(120, 120);
    const r = 90.0;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFFE6F4F1));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = const Color(0xFFB8DDD7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );
    canvas.drawCircle(
      c,
      r * 0.66,
      Paint()
        ..color = const Color(0xFFCFE8E3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    void brillo(double desde, double hasta, double opacidad) => canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      desde * math.pi / 180,
      (hasta - desde) * math.pi / 180,
      true,
      Paint()..color = Colors.white.withValues(alpha: opacidad),
    );
    brillo(200, 245, 0.6);
    brillo(20, 65, 0.35);
    // «T» ámbar con relieve.
    void te(double dx, double dy, Color color) {
      final p = Paint()..color = color;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(74 + dx, 70 + dy, 92, 27), const Radius.circular(7)), p);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(105.5 + dx, 70 + dy, 29, 104), const Radius.circular(7)),
        p,
      );
    }

    te(3, 5, const Color(0xFFC2780A));
    te(0, 0, colorAmbar);
    // Insignia de reproducir: círculo rojo teja con aro claro y triángulo blanco.
    const ci = Offset(194, 194);
    const ri = 42.0;
    canvas.drawCircle(
      ci,
      ri,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFC96A60), Color(0xFF9E4840)],
        ).createShader(Rect.fromCircle(center: ci, radius: ri)),
    );
    canvas.drawCircle(
      ci,
      ri,
      Paint()
        ..color = const Color(0xFFE6F4F1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7,
    );
    const m = ri * 0.5;
    final triangulo = Path()
      ..moveTo(ci.dx - m * 0.62, ci.dy - m)
      ..lineTo(ci.dx - m * 0.62, ci.dy + m)
      ..lineTo(ci.dx + m, ci.dy)
      ..close();
    canvas.drawPath(triangulo, Paint()..color = Colors.white);
    canvas.drawPath(
      triangulo,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(189, 173), width: 44, height: 18),
      Paint()..color = Colors.white.withValues(alpha: 0.22),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
