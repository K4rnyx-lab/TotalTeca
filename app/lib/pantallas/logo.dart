// TotalTeca 2026 – icono: cuadrado redondeado verde azulado, disco claro,
// «T» ámbar en el centro y triángulo de reproducción rojo teja.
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
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(w * 0.22)), Paint()..color = colorMarca);
    final centro = Offset(w / 2, w / 2);
    canvas.drawCircle(centro, w * 0.36, Paint()..color = const Color(0xFFE6F4F1));
    canvas.drawCircle(
      centro,
      w * 0.36,
      Paint()
        ..color = const Color(0xFFB8DDD7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.02,
    );
    canvas.drawCircle(
      centro,
      w * 0.24,
      Paint()
        ..color = const Color(0xFFCFE8E3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.012,
    );
    // «T» ámbar
    final ambar = Paint()..color = colorAmbar;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.33, w * 0.30, w * 0.34, w * 0.09), Radius.circular(w * 0.02)),
      ambar,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.455, w * 0.30, w * 0.09, w * 0.40), Radius.circular(w * 0.02)),
      ambar,
    );
    // triángulo de reproducción
    final t = Path()
      ..moveTo(w * 0.70, w * 0.62)
      ..lineTo(w * 0.70, w * 0.86)
      ..lineTo(w * 0.90, w * 0.74)
      ..close();
    canvas.drawPath(t, Paint()..color = colorTeja);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
