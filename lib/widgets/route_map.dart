import 'package:flutter/material.dart';
import '../data/models.dart';
import '../theme.dart';

/// Original stylised map. A real map SDK replaces the background later.
class RouteMap extends StatelessWidget {
  final TripSim sim;
  final double height;
  final bool darkMode;
  const RouteMap({super.key, required this.sim, this.height = 280, this.darkMode = false});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: rLg,
      child: SizedBox(
        height: height,
        child: ListenableBuilder(
          listenable: sim,
          builder: (_, __) => CustomPaint(painter: _MapPainter(sim, darkMode), size: Size.infinite),
        ),
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  final TripSim sim;
  final bool dark;
  _MapPainter(this.sim, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    Offset o(Offset n) => Offset(n.dx * size.width, n.dy * size.height);
    final bg = dark ? C.night2 : const Color(0xFFEFE7D7);
    canvas.drawRect(Offset.zero & size, Paint()..color = bg);

    // blocks
    final block = Paint()..color = dark ? C.night : const Color(0xFFE6DCC8);
    for (var i = 0; i < 6; i++) {
      for (var j = 0; j < 4; j++) {
        final r = RRect.fromRectAndRadius(
          Rect.fromLTWH(size.width * (.04 + i * .165), size.height * (.04 + j * .25), size.width * .13, size.height * .19),
          const Radius.circular(10),
        );
        canvas.drawRRect(r, block);
      }
    }
    // park
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(size.width * .56, size.height * .72, size.width * .3, size.height * .2), const Radius.circular(14)),
      Paint()..color = (dark ? C.mint.withValues(alpha: .25) : const Color(0xFFCFE3C9)),
    );

    final path = Path()..moveTo(o(routePoints.first).dx, o(routePoints.first).dy);
    for (final p in routePoints.skip(1)) {
      path.lineTo(o(p).dx, o(p).dy);
    }
    final casing = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white.withValues(alpha: dark ? .12 : .9);
    canvas.drawPath(path, casing);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = dark ? C.sun.withValues(alpha: .35) : C.night.withValues(alpha: .22),
    );

    // travelled part
    final metrics = path.computeMetrics().first;
    final done = metrics.extractPath(0, metrics.length * sim.progress);
    canvas.drawPath(
      done,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = dark ? C.sun : C.night,
    );

    // stops
    for (final s in sim.stops) {
      final c = o(s.pos);
      final st = sim.stateOf(s);
      final isSchool = s == sim.stops.last;
      final col = st == StopState.done ? C.mint : (st == StopState.current ? C.sun : (dark ? Colors.white54 : Colors.white));
      canvas.drawCircle(c, isSchool ? 13 : 9, Paint()..color = Colors.white);
      canvas.drawCircle(c, isSchool ? 10 : 6, Paint()..color = isSchool ? C.coral : col);
      if (st == StopState.current && !isSchool) {
        canvas.drawCircle(c, 15, Paint()..color = C.sun.withValues(alpha: .25));
      }
    }

    // bus
    final b = o(sim.busPos);
    canvas.drawCircle(b, 22, Paint()..color = C.sun.withValues(alpha: .25));
    canvas.drawCircle(b, 15, Paint()..color = Colors.white);
    canvas.drawCircle(b, 12, Paint()..color = C.sun);
    final tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(Icons.directions_bus_rounded.codePoint),
        style: TextStyle(fontFamily: Icons.directions_bus_rounded.fontFamily, package: Icons.directions_bus_rounded.fontPackage, fontSize: 15, color: C.night),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, b - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _MapPainter old) => true;
}
