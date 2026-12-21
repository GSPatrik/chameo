// Logo Chameo kreslené vektorovo, aby bolo ostré v každej veľkosti.
// Zámok, v ktorom je namiesto kľúčovej dierky stočený chvost chameleóna.
// Geometria zodpovedá assets/branding/*.svg (jednotky 1024 pre ikonu,
// násobky veľkosti písma F pre zámok namiesto „o“ vo wordmarku).

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// Ikona aplikácie: dlaždica s gradientom aktuálnej palety a bielym zámkom.
class ChameoMark extends StatelessWidget {
  const ChameoMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Chameo',
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _MarkPainter(context.colors.gradient)),
      ),
    );
  }
}

/// Nápis „chame“ + zámok namiesto „o“.
class ChameoWordmark extends StatelessWidget {
  const ChameoWordmark({super.key, this.fontSize = 26, this.color});

  final double fontSize;

  /// Farba písmen; predvolene farba textu témy.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final f = fontSize;
    return Semantics(
      label: 'Chameo',
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: 'chame'),
            WidgetSpan(
              alignment: PlaceholderAlignment.aboveBaseline,
              baseline: TextBaseline.alphabetic,
              child: Padding(
                padding: EdgeInsets.only(left: 0.02 * f),
                child: SizedBox(
                  width: 0.58 * f,
                  height: 0.80 * f,
                  child: CustomPaint(painter: _LockOPainter(context.colors.gradient)),
                ),
              ),
            ),
          ],
        ),
        style: TextStyle(
          fontFamily: kFont,
          fontWeight: FontWeight.w800,
          fontSize: f,
          height: 1.1,
          letterSpacing: -0.02 * f,
          color: color ?? context.colors.text,
        ),
      ),
    );
  }
}

/// Ikona + nápis vedľa seba.
class ChameoLockup extends StatelessWidget {
  const ChameoLockup({super.key, this.markSize = 38, this.fontSize = 24});

  final double markSize;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ChameoMark(size: markSize),
        SizedBox(width: markSize * 0.3),
        ChameoWordmark(fontSize: fontSize),
      ],
    );
  }
}

/// Archimedova špirála: od polomeru [r0] k [r1] cez [turns] otáčok.
Path _spiral(Offset center, double r0, double r1, double turns, double startAngle) {
  const steps = 160;
  final path = Path();
  for (var i = 0; i <= steps; i++) {
    final f = i / steps;
    final a = startAngle + turns * 2 * math.pi * f;
    final r = r0 + (r1 - r0) * f;
    final p = Offset(center.dx + r * math.cos(a), center.dy + r * math.sin(a));
    if (i == 0) {
      path.moveTo(p.dx, p.dy);
    } else {
      path.lineTo(p.dx, p.dy);
    }
  }
  return path;
}

void _paintPadlock(Canvas canvas, LinearGradient gradient) {
  final white = Paint()..color = Colors.white;
  final shackle = Path()
    ..moveTo(404, 520)
    ..lineTo(404, 360)
    ..arcToPoint(const Offset(620, 360), radius: const Radius.circular(108))
    ..lineTo(620, 520);
  canvas.drawPath(
    shackle,
    Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 84
      ..strokeCap = StrokeCap.round,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(272, 450, 480, 380),
      const Radius.circular(88),
    ),
    white,
  );

  // Chvost chameleóna namiesto kľúčovej dierky.
  const center = Offset(512, 640);
  final shader = gradient.createShader(Rect.fromCircle(center: center, radius: 110));
  canvas.drawPath(
    _spiral(center, 100, 10, 2.0, 0.85 * math.pi),
    Paint()
      ..shader = shader
      ..style = PaintingStyle.stroke
      ..strokeWidth = 34
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );
  canvas.drawCircle(center, 20, Paint()..shader = shader);
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.gradient);

  final LinearGradient gradient;

  @override
  void paint(Canvas canvas, Size size) {
    const full = Rect.fromLTWH(0, 0, 1024, 1024);
    final tile = RRect.fromRectAndRadius(
      const Rect.fromLTWH(40, 40, 944, 944),
      const Radius.circular(216),
    );
    canvas.save();
    canvas.scale(size.width / 1024);
    canvas.drawRRect(tile, Paint()..shader = gradient.createShader(full));
    canvas.drawRRect(
      tile,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.5, -0.7),
          radius: 0.75,
          colors: [Color(0x40FFFFFF), Color(0x00FFFFFF)],
        ).createShader(full),
    );
    const scale = 0.78;
    canvas.translate(512 * (1 - scale), 512 * (1 - scale));
    canvas.scale(scale);
    _paintPadlock(canvas, gradient);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => oldDelegate.gradient != gradient;
}

class _LockOPainter extends CustomPainter {
  const _LockOPainter(this.gradient);

  final LinearGradient gradient;

  @override
  void paint(Canvas canvas, Size size) {
    final f = size.height / 0.80;
    final shader = gradient.createShader(Offset.zero & size);

    final shackle = Path()
      ..moveTo(0.19 * f, 0.36 * f)
      ..lineTo(0.19 * f, 0.17 * f)
      ..arcToPoint(Offset(0.39 * f, 0.17 * f), radius: Radius.circular(0.10 * f))
      ..lineTo(0.39 * f, 0.36 * f);
    canvas.drawPath(
      shackle,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.07 * f
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0.04 * f, 0.28 * f, 0.50 * f, 0.52 * f),
        Radius.circular(0.11 * f),
      ),
      Paint()..shader = shader,
    );
    final center = Offset(0.29 * f, 0.545 * f);
    canvas.drawPath(
      _spiral(center, 0.13 * f, 0.015 * f, 1.75, 0.85 * math.pi),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.042 * f
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(center, 0.03 * f, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_LockOPainter oldDelegate) => oldDelegate.gradient != gradient;
}
