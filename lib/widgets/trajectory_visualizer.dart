import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/dead_reckoning_service.dart';
import '../services/slam_service.dart';
import '../models/position.dart';

class TrajectoryVisualizer extends StatelessWidget {
  final bool showDeadReckoning;
  final bool showSLAM;

  const TrajectoryVisualizer({
    super.key,
    this.showDeadReckoning = true,
    this.showSLAM = true,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.all(8.0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: CustomPaint(
          painter: TrajectoryPainter(
            drPositions: showDeadReckoning
                ? context.watch<DeadReckoningService>().trajectory.positions
                : [],
            slamPositions: showSLAM
                ? context.watch<SLAMService>().trajectory.positions
                : [],
          ),
          child: Container(),
        ),
      ),
    );
  }
}

class TrajectoryPainter extends CustomPainter {
  final List<Position> drPositions;
  final List<Position> slamPositions;

  TrajectoryPainter({
    required this.drPositions,
    required this.slamPositions,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Draw grid
    _drawGrid(canvas, size, center);

    // Draw axes
    _drawAxes(canvas, size, center);

    // Calculate bounds for scaling
    final bounds = _calculateBounds();
    final scale = _calculateScale(size, bounds);

    // Draw trajectories
    if (drPositions.isNotEmpty) {
      _drawTrajectory(
        canvas,
        drPositions,
        center,
        scale,
        Colors.red,
        'DR',
      );
    }

    if (slamPositions.isNotEmpty) {
      _drawTrajectory(
        canvas,
        slamPositions,
        center,
        scale,
        Colors.blue,
        'SLAM',
      );
    }

    // Draw legend
    _drawLegend(canvas, size);
  }

  void _drawGrid(Canvas canvas, Size size, Offset center) {
    final paint = Paint()
      ..color = Colors.grey.withOpacity(0.2)
      ..strokeWidth = 1;

    const gridSpacing = 50.0;
    
    // Vertical lines
    for (double x = 0; x < size.width; x += gridSpacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    // Horizontal lines
    for (double y = 0; y < size.height; y += gridSpacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  void _drawAxes(Canvas canvas, Size size, Offset center) {
    final paint = Paint()
      ..color = Colors.black.withOpacity(0.5)
      ..strokeWidth = 2;

    // X-axis
    canvas.drawLine(Offset(0, center.dy), Offset(size.width, center.dy), paint);
    
    // Y-axis
    canvas.drawLine(Offset(center.dx, 0), Offset(center.dx, size.height), paint);

    // Labels
    final textPainter = TextPainter(
      textDirection: TextDirection.ltr,
    );

    // X label
    textPainter.text = const TextSpan(
      text: 'X',
      style: TextStyle(color: Colors.black, fontSize: 14, fontWeight: FontWeight.bold),
    );
    textPainter.layout();
    textPainter.paint(canvas, Offset(size.width - 30, center.dy + 10));

    // Y label
    textPainter.text = const TextSpan(
      text: 'Y',
      style: TextStyle(color: Colors.black, fontSize: 14, fontWeight: FontWeight.bold),
    );
    textPainter.layout();
    textPainter.paint(canvas, Offset(center.dx + 10, 10));
  }

  void _drawTrajectory(
    Canvas canvas,
    List<Position> positions,
    Offset center,
    double scale,
    Color color,
    String label,
  ) {
    if (positions.isEmpty) return;

    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final path = Path();
    
    for (int i = 0; i < positions.length; i++) {
      final pos = positions[i];
      final x = center.dx + (pos.x * scale);
      final y = center.dy - (pos.y * scale); // Invert Y for screen coordinates

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(path, paint);

    // Draw start point
    final startPaint = Paint()
      ..color = Colors.green
      ..style = PaintingStyle.fill;
    final startX = center.dx + (positions.first.x * scale);
    final startY = center.dy - (positions.first.y * scale);
    canvas.drawCircle(Offset(startX, startY), 6, startPaint);

    // Draw end point
    final endPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final endX = center.dx + (positions.last.x * scale);
    final endY = center.dy - (positions.last.y * scale);
    canvas.drawCircle(Offset(endX, endY), 6, endPaint);
  }

  void _drawLegend(Canvas canvas, Size size) {
    final legendX = size.width - 120;
    final legendY = 20.0;

    // Background
    final bgPaint = Paint()
      ..color = Colors.white.withOpacity(0.9)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(legendX - 10, legendY - 10, 110, 80),
        const Radius.circular(8),
      ),
      bgPaint,
    );

    // Dead Reckoning
    final drPaint = Paint()
      ..color = Colors.red
      ..strokeWidth = 3;
    canvas.drawLine(
      Offset(legendX, legendY),
      Offset(legendX + 30, legendY),
      drPaint,
    );
    _drawText(canvas, 'DR', Offset(legendX + 35, legendY - 8), Colors.black);

    // SLAM
    final slamPaint = Paint()
      ..color = Colors.blue
      ..strokeWidth = 3;
    canvas.drawLine(
      Offset(legendX, legendY + 25),
      Offset(legendX + 30, legendY + 25),
      slamPaint,
    );
    _drawText(canvas, 'SLAM', Offset(legendX + 35, legendY + 17), Colors.black);

    // Start
    final startPaint = Paint()
      ..color = Colors.green
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(legendX + 15, legendY + 50), 5, startPaint);
    _drawText(canvas, 'Start', Offset(legendX + 35, legendY + 42), Colors.black);
  }

  void _drawText(Canvas canvas, String text, Offset offset, Color color) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: 12),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(canvas, offset);
  }

  Map<String, double> _calculateBounds() {
    double minX = 0, maxX = 0, minY = 0, maxY = 0;

    for (final pos in [...drPositions, ...slamPositions]) {
      if (pos.x < minX) minX = pos.x;
      if (pos.x > maxX) maxX = pos.x;
      if (pos.y < minY) minY = pos.y;
      if (pos.y > maxY) maxY = pos.y;
    }

    return {
      'minX': minX,
      'maxX': maxX,
      'minY': minY,
      'maxY': maxY,
    };
  }

  double _calculateScale(Size size, Map<String, double> bounds) {
    final rangeX = bounds['maxX']! - bounds['minX']!;
    final rangeY = bounds['maxY']! - bounds['minY']!;

    if (rangeX == 0 && rangeY == 0) return 50.0; // Default scale

    final scaleX = rangeX > 0 ? (size.width * 0.8) / rangeX : 50.0;
    final scaleY = rangeY > 0 ? (size.height * 0.8) / rangeY : 50.0;

    return scaleX < scaleY ? scaleX : scaleY;
  }

  @override
  bool shouldRepaint(TrajectoryPainter oldDelegate) {
    return oldDelegate.drPositions.length != drPositions.length ||
           oldDelegate.slamPositions.length != slamPositions.length;
  }
}
