import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/dead_reckoning_service.dart';
import '../services/slam_service.dart';
import '../models/position.dart';

class TrajectoryVisualizer extends StatefulWidget {
  final bool showDeadReckoning;
  final bool showSLAM;

  const TrajectoryVisualizer({
    super.key,
    this.showDeadReckoning = true,
    this.showSLAM = true,
  });

  @override
  State<TrajectoryVisualizer> createState() => _TrajectoryVisualizerState();
}

class _TrajectoryVisualizerState extends State<TrajectoryVisualizer> {
  double _rotationX = -0.5; // Tilt for 3D view
  double _rotationZ = 0.0;
  double _zoom = 1.0;
  Offset _pan = Offset.zero;
  
  bool _show3D = true;
  ViewMode _viewMode = ViewMode.perspective;

  @override
  Widget build(BuildContext context) {
    final drService = context.watch<DeadReckoningService>();
    
    return Card(
      margin: const EdgeInsets.all(8.0),
      elevation: 4,
      child: Column(
        children: [
          _buildToolbar(drService),
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
              child: GestureDetector(
                onScaleStart: _onScaleStart,
                onScaleUpdate: _onScaleUpdate,
                child: CustomPaint(
                  painter: TrajectoryPainter(
                    drPositions: widget.showDeadReckoning ? drService.trajectory.positions : [],
                    slamPositions: widget.showSLAM
                        ? context.watch<SLAMService>().trajectory.positions
                        : [],
                    rotationX: _rotationX,
                    rotationZ: _rotationZ,
                    zoom: _zoom,
                    pan: _pan,
                    show3D: _show3D,
                    viewMode: _viewMode,
                  ),
                  child: Container(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar(DeadReckoningService drService) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.blue.shade50,
            Colors.purple.shade50,
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        border: Border(
          bottom: BorderSide(color: Colors.blue.withOpacity(0.2), width: 2),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.scatter_plot_rounded, color: Colors.blue.shade700, size: 22),
          const SizedBox(width: 10),
          Text(
            '3D Trajectory View',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(width: 16),
          if (drService.isTracking && !drService.isCalibrated)
            Expanded(
              child: Container(
                height: 8,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  color: Colors.grey.shade300,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: drService.calibrationProgress,
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.blue.shade600),
                  ),
                ),
              ),
            )
          else
            const Spacer(),
          const SizedBox(width: 12),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: PopupMenuButton<ViewMode>(
              icon: Icon(Icons.view_in_ar_rounded, color: Colors.blue.shade700, size: 20),
              tooltip: 'View Mode',
              onSelected: (mode) => setState(() => _viewMode = mode),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: ViewMode.perspective,
                  child: Row(
                    children: [
                      Icon(Icons.view_in_ar_rounded, size: 18, color: _viewMode == ViewMode.perspective ? Colors.blue : Colors.grey),
                      const SizedBox(width: 8),
                      const Text('Perspective'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: ViewMode.topDown,
                  child: Row(
                    children: [
                      Icon(Icons.grid_view_rounded, size: 18, color: _viewMode == ViewMode.topDown ? Colors.blue : Colors.grey),
                      const SizedBox(width: 8),
                      const Text('Top-Down'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: ViewMode.side,
                  child: Row(
                    children: [
                      Icon(Icons.view_agenda_rounded, size: 18, color: _viewMode == ViewMode.side ? Colors.blue : Colors.grey),
                      const SizedBox(width: 8),
                      const Text('Side View'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              icon: Icon(
                _show3D ? Icons.view_in_ar_rounded : Icons.grid_on_rounded,
                color: Colors.blue.shade700,
                size: 20,
              ),
              tooltip: _show3D ? '2D View' : '3D View',
              onPressed: () => setState(() => _show3D = !_show3D),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              icon: Icon(Icons.refresh_rounded, color: Colors.orange.shade700, size: 20),
              tooltip: 'Reset View',
              onPressed: _resetView,
            ),
          ),
        ],
      ),
    );
  }

  Offset? _lastFocalPoint;
  double _lastScale = 1.0;

  void _onScaleStart(ScaleStartDetails details) {
    _lastFocalPoint = details.focalPoint;
    _lastScale = _zoom;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    setState(() {
      // Zoom
      _zoom = (_lastScale * details.scale).clamp(0.1, 5.0);
      
      // Pan
      if (_lastFocalPoint != null) {
        _pan += details.focalPoint - _lastFocalPoint!;
        _lastFocalPoint = details.focalPoint;
      }
      
      // Rotation (only in 3D mode)
      if (_show3D && details.pointerCount == 2) {
        _rotationZ += details.focalPointDelta.dx * 0.01;
        _rotationX += details.focalPointDelta.dy * 0.01;
        _rotationX = _rotationX.clamp(-math.pi / 2, 0);
      }
    });
  }

  void _resetView() {
    setState(() {
      _rotationX = -0.5;
      _rotationZ = 0.0;
      _zoom = 1.0;
      _pan = Offset.zero;
    });
  }
}

enum ViewMode { perspective, topDown, side }

class TrajectoryPainter extends CustomPainter {
  final List<Position> drPositions;
  final List<Position> slamPositions;
  final double rotationX;
  final double rotationZ;
  final double zoom;
  final Offset pan;
  final bool show3D;
  final ViewMode viewMode;

  TrajectoryPainter({
    required this.drPositions,
    required this.slamPositions,
    required this.rotationX,
    required this.rotationZ,
    required this.zoom,
    required this.pan,
    required this.show3D,
    required this.viewMode,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2) + pan;

    // Draw background with gradient
    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFFF8F9FA),
          const Color(0xFFE9ECEF),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      bgPaint,
    );

    // Calculate bounds for scaling
    final bounds = _calculateBounds();
    final scale = _calculateScale(size, bounds) * zoom;

    // Draw 3D grid and axes
    if (show3D) {
      _draw3DGrid(canvas, size, center, scale);
      _draw3DAxes(canvas, size, center, scale);
    } else {
      _drawGrid(canvas, size, center);
      _drawAxes(canvas, size, center);
    }

    // Draw trajectories
    if (drPositions.isNotEmpty) {
      if (show3D) {
        _draw3DTrajectory(
          canvas,
          drPositions,
          center,
          scale,
          Colors.red,
          'DR',
        );
      } else {
        _drawTrajectory(
          canvas,
          drPositions,
          center,
          scale,
          Colors.red,
          'DR',
        );
      }
    }

    if (slamPositions.isNotEmpty) {
      if (show3D) {
        _draw3DTrajectory(
          canvas,
          slamPositions,
          center,
          scale,
          Colors.blue,
          'SLAM',
        );
      } else {
        _drawTrajectory(
          canvas,
          slamPositions,
          center,
          scale,
          Colors.blue,
          'SLAM',
        );
      }
    }

    // Draw legend
    _drawLegend(canvas, size);
    
    // Draw info
    _drawInfo(canvas, size);
  }

  void _drawGrid(Canvas canvas, Size size, Offset center) {
    final paint = Paint()
      ..color = Colors.grey.withOpacity(0.15)
      ..strokeWidth = 0.5;

    const gridSpacing = 50.0;
    
    // Vertical lines
    for (double x = 0; x < size.width; x += gridSpacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    // Horizontal lines
    for (double y = 0; y < size.height; y += gridSpacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }

    // Center lines (darker)
    paint.color = Colors.grey.withOpacity(0.3);
    paint.strokeWidth = 1;
    canvas.drawLine(Offset(center.dx, 0), Offset(center.dx, size.height), paint);
    canvas.drawLine(Offset(0, center.dy), Offset(size.width, center.dy), paint);
  }

  void _draw3DGrid(Canvas canvas, Size size, Offset center, double scale) {
    final gridPaint = Paint()
      ..color = Colors.grey.withOpacity(0.2)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    const gridSize = 5.0; // meters
    const gridStep = 1.0; // 1 meter per line

    // Draw XY plane grid (floor)
    for (double x = -gridSize; x <= gridSize; x += gridStep) {
      final start = _project3D(x, -gridSize, 0, center, scale);
      final end = _project3D(x, gridSize, 0, center, scale);
      canvas.drawLine(start, end, gridPaint);
    }

    for (double y = -gridSize; y <= gridSize; y += gridStep) {
      final start = _project3D(-gridSize, y, 0, center, scale);
      final end = _project3D(gridSize, y, 0, center, scale);
      canvas.drawLine(start, end, gridPaint);
    }
  }

  void _drawAxes(Canvas canvas, Size size, Offset center) {
    final paint = Paint()..strokeWidth = 2;

    const axisLength = 80.0;

    // X-axis (red)
    paint.color = Colors.red.withOpacity(0.7);
    canvas.drawLine(center, Offset(center.dx + axisLength, center.dy), paint);
    _drawText(canvas, 'X', Offset(center.dx + axisLength + 5, center.dy - 10), Colors.red);

    // Y-axis (green)
    paint.color = Colors.green.withOpacity(0.7);
    canvas.drawLine(center, Offset(center.dx, center.dy - axisLength), paint);
    _drawText(canvas, 'Y', Offset(center.dx + 5, center.dy - axisLength - 5), Colors.green);
  }

  void _draw3DAxes(Canvas canvas, Size size, Offset center, double scale) {
    const axisLength = 2.0; // meters

    // X-axis (red)
    final xStart = _project3D(0, 0, 0, center, scale);
    final xEnd = _project3D(axisLength, 0, 0, center, scale);
    canvas.drawLine(xStart, xEnd, Paint()
      ..color = Colors.red
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round);
    _drawText(canvas, 'X', xEnd + const Offset(5, -5), Colors.red);

    // Y-axis (green)
    final yStart = _project3D(0, 0, 0, center, scale);
    final yEnd = _project3D(0, axisLength, 0, center, scale);
    canvas.drawLine(yStart, yEnd, Paint()
      ..color = Colors.green
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round);
    _drawText(canvas, 'Y', yEnd + const Offset(5, -5), Colors.green);

    // Z-axis (blue)
    final zStart = _project3D(0, 0, 0, center, scale);
    final zEnd = _project3D(0, 0, axisLength, center, scale);
    canvas.drawLine(zStart, zEnd, Paint()
      ..color = Colors.blue
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round);
    _drawText(canvas, 'Z', zEnd + const Offset(5, -5), Colors.blue);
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

    // Draw path with gradient and glow
    final paint = Paint()
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (int i = 1; i < positions.length; i++) {
      final prev = positions[i - 1];
      final curr = positions[i];
      
      final x1 = center.dx + (prev.x * scale);
      final y1 = center.dy - (prev.y * scale);
      final x2 = center.dx + (curr.x * scale);
      final y2 = center.dy - (curr.y * scale);

      // Color gradient based on position in trajectory
      final progress = i / positions.length;
      final lineColor = Color.lerp(color.withOpacity(0.4), color, progress)!;
      
      // Draw glow
      paint.strokeWidth = 7;
      paint.color = lineColor.withOpacity(0.2);
      canvas.drawLine(Offset(x1, y1), Offset(x2, y2), paint);
      
      // Draw main line
      paint.strokeWidth = 4;
      paint.color = lineColor;
      canvas.drawLine(Offset(x1, y1), Offset(x2, y2), paint);
    }

    // Draw waypoint markers with better visibility
    for (int i = 0; i < positions.length; i += 15) {
      final pos = positions[i];
      final x = center.dx + (pos.x * scale);
      final y = center.dy - (pos.y * scale);
      
      // Outer glow
      canvas.drawCircle(Offset(x, y), 4, Paint()..color = color.withOpacity(0.3));
      // Marker
      canvas.drawCircle(Offset(x, y), 2.5, Paint()..color = color.withOpacity(0.7));
    }

    // Draw start point with enhanced styling
    final startX = center.dx + (positions.first.x * scale);
    final startY = center.dy - (positions.first.y * scale);
    
    // Glow
    canvas.drawCircle(
      Offset(startX, startY),
      12,
      Paint()..color = Colors.green.withOpacity(0.3),
    );
    // Outer ring
    canvas.drawCircle(
      Offset(startX, startY),
      9,
      Paint()..color = Colors.green.shade600,
    );
    // Inner circle
    canvas.drawCircle(
      Offset(startX, startY),
      6,
      Paint()..color = Colors.white,
    );
    // Center
    canvas.drawCircle(
      Offset(startX, startY),
      3,
      Paint()..color = Colors.green.shade700,
    );

    // Draw end point (current position)
    final endX = center.dx + (positions.last.x * scale);
    final endY = center.dy - (positions.last.y * scale);
    
    // Glow
    canvas.drawCircle(
      Offset(endX, endY),
      12,
      Paint()..color = color.withOpacity(0.3),
    );
    // Outer ring
    canvas.drawCircle(
      Offset(endX, endY),
      9,
      Paint()..color = color,
    );
    // Inner circle
    canvas.drawCircle(
      Offset(endX, endY),
      5,
      Paint()..color = Colors.white,
    );
    // Center
    canvas.drawCircle(
      Offset(endX, endY),
      2.5,
      Paint()..color = color.withOpacity(0.8),
    );
  }

  void _draw3DTrajectory(
    Canvas canvas,
    List<Position> positions,
    Offset center,
    double scale,
    Color color,
    String label,
  ) {
    if (positions.isEmpty) return;

    final paint = Paint()
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Draw trajectory line with depth effect and glow
    for (int i = 1; i < positions.length; i++) {
      final prev = positions[i - 1];
      final curr = positions[i];
      
      final p1 = _project3D(prev.x, prev.y, prev.z, center, scale);
      final p2 = _project3D(curr.x, curr.y, curr.z, center, scale);

      // Color gradient and opacity based on depth and progress
      final progress = i / positions.length;
      final depth = _getDepth(curr.x, curr.y, curr.z);
      final opacity = (0.4 + depth * 0.6).clamp(0.4, 1.0);
      
      final lineColor = Color.lerp(
        color.withOpacity(opacity * 0.6),
        color.withOpacity(opacity),
        progress,
      )!;
      
      // Draw glow effect
      paint.strokeWidth = 8;
      paint.color = lineColor.withOpacity(0.2);
      canvas.drawLine(p1, p2, paint);
      
      // Draw main line
      paint.strokeWidth = 4;
      paint.color = lineColor;
      canvas.drawLine(p1, p2, paint);
    }

    // Draw waypoint markers with glow
    for (int i = 0; i < positions.length; i += 12) {
      final pos = positions[i];
      final projected = _project3D(pos.x, pos.y, pos.z, center, scale);
      final depth = _getDepth(pos.x, pos.y, pos.z);
      final size = 3.0 + depth * 2;
      
      // Glow
      canvas.drawCircle(
        projected,
        size + 2,
        Paint()..color = color.withOpacity(0.3),
      );
      // Marker
      canvas.drawCircle(
        projected,
        size,
        Paint()..color = color.withOpacity(0.8),
      );
    }

    // Draw start point (green) with enhanced visibility
    final start = positions.first;
    final startProj = _project3D(start.x, start.y, start.z, center, scale);
    
    // Outer glow
    canvas.drawCircle(startProj, 12, Paint()..color = Colors.green.withOpacity(0.3));
    // Outer ring
    canvas.drawCircle(startProj, 10, Paint()..color = Colors.green.shade600);
    // Inner circle
    canvas.drawCircle(startProj, 7, Paint()..color = Colors.white);
    // Center dot
    canvas.drawCircle(startProj, 3, Paint()..color = Colors.green.shade700);

    // Draw end point (current position) with pulsing effect
    final end = positions.last;
    final endProj = _project3D(end.x, end.y, end.z, center, scale);
    
    // Outer glow
    canvas.drawCircle(endProj, 12, Paint()..color = color.withOpacity(0.4));
    // Outer ring
    canvas.drawCircle(endProj, 10, Paint()..color = color);
    // Inner circle
    canvas.drawCircle(endProj, 6, Paint()..color = Colors.white);
    // Center dot
    canvas.drawCircle(endProj, 3, Paint()..color = color.withOpacity(0.8));

    // Draw vertical drop lines to show elevation with better visibility
    if (positions.length > 1) {
      final dropPaint = Paint()
        ..color = color.withOpacity(0.25)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      
      for (int i = 0; i < positions.length; i += 8) {
        final pos = positions[i];
        if (pos.z.abs() > 0.1) { // Only draw if there's significant elevation
          final top = _project3D(pos.x, pos.y, pos.z, center, scale);
          final bottom = _project3D(pos.x, pos.y, 0, center, scale);
          canvas.drawLine(top, bottom, dropPaint);
          
          // Draw small circle at ground level
          canvas.drawCircle(
            bottom,
            2,
            Paint()..color = color.withOpacity(0.3),
          );
        }
      }
    }
  }

  /// Project 3D coordinates to 2D screen space
  Offset _project3D(double x, double y, double z, Offset center, double scale) {
    // Apply view mode transformations
    double rx = rotationX, rz = rotationZ;
    
    switch (viewMode) {
      case ViewMode.topDown:
        rx = -math.pi / 2;
        rz = 0;
        break;
      case ViewMode.side:
        rx = 0;
        rz = -math.pi / 2;
        break;
      case ViewMode.perspective:
      // Use current rotation
        break;
    }

    // Rotate around X-axis (pitch)
    final cosX = math.cos(rx);
    final sinX = math.sin(rx);
    final y1 = y * cosX - z * sinX;
    final z1 = y * sinX + z * cosX;

    // Rotate around Z-axis (yaw)
    final cosZ = math.cos(rz);
    final sinZ = math.sin(rz);
    final x2 = x * cosZ - y1 * sinZ;
    final y2 = x * sinZ + y1 * cosZ;

    // Perspective projection
    final perspective = 1.0 / (1.0 - z1 * 0.1);
    
    return Offset(
      center.dx + x2 * scale * perspective,
      center.dy - y2 * scale * perspective,
    );
  }

  /// Calculate depth for opacity/size effects (0 = far, 1 = near)
  double _getDepth(double x, double y, double z) {
    final distance = math.sqrt(x * x + y * y + z * z);
    return (1.0 / (1.0 + distance * 0.1)).clamp(0.3, 1.0);
  }

  void _drawLegend(Canvas canvas, Size size) {
    final legendX = 20.0;
    final legendY = size.height - 100;

    // Background with shadow
    final bgPaint = Paint()
      ..color = Colors.white.withOpacity(0.97)
      ..style = PaintingStyle.fill;
    final shadowPaint = Paint()
      ..color = Colors.black.withOpacity(0.15)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(legendX - 10, legendY - 10, 150, 90),
        const Radius.circular(14),
      ),
      shadowPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(legendX - 8, legendY - 8, 146, 86),
        const Radius.circular(12),
      ),
      bgPaint,
    );

    // Border
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(legendX - 8, legendY - 8, 146, 86),
        const Radius.circular(12),
      ),
      Paint()
        ..color = Colors.blue.withOpacity(0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    _drawText(canvas, 'Legend', Offset(legendX, legendY - 2), Colors.grey.shade800, bold: true, fontSize: 13);

    // Dead Reckoning trajectory line
    final drPaint = Paint()
      ..shader = LinearGradient(
        colors: [Colors.red.shade400, Colors.red.shade700],
      ).createShader(Rect.fromLTWH(legendX, legendY + 18, 35, 3))
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(legendX, legendY + 20),
      Offset(legendX + 35, legendY + 20),
      drPaint,
    );
    _drawText(canvas, 'Path', Offset(legendX + 40, legendY + 12), Colors.grey.shade700, fontSize: 11);

    // Start marker
    canvas.drawCircle(Offset(legendX + 17, legendY + 48), 7, Paint()..color = Colors.green.shade600);
    canvas.drawCircle(Offset(legendX + 17, legendY + 48), 5, Paint()..color = Colors.white);
    _drawText(canvas, 'Start', Offset(legendX + 40, legendY + 40), Colors.grey.shade700, fontSize: 11);

    // Current position marker
    canvas.drawCircle(Offset(legendX + 17, legendY + 70), 7, Paint()..color = Colors.red.shade600);
    canvas.drawCircle(Offset(legendX + 17, legendY + 70), 4, Paint()..color = Colors.white);
    _drawText(canvas, 'Current', Offset(legendX + 40, legendY + 62), Colors.grey.shade700, fontSize: 11);
  }

  void _drawInfo(Canvas canvas, Size size) {
    final infoX = size.width - 210;
    final infoY = 20.0;

    // Background with shadow
    final shadowPaint = Paint()
      ..color = Colors.black.withOpacity(0.15)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(infoX - 2, infoY - 2, 194, 114),
        const Radius.circular(14),
      ),
      shadowPaint,
    );

    final bgPaint = Paint()
      ..color = Colors.white.withOpacity(0.97)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(infoX, infoY, 190, 110),
        const Radius.circular(12),
      ),
      bgPaint,
    );

    // Border
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(infoX, infoY, 190, 110),
        const Radius.circular(12),
      ),
      Paint()
        ..color = Colors.blue.withOpacity(0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    _drawText(canvas, '🎮 Controls', Offset(infoX + 12, infoY + 12), Colors.grey.shade800, bold: true, fontSize: 13);
    _drawText(canvas, '• Pinch to zoom in/out', Offset(infoX + 12, infoY + 35), Colors.grey.shade700, fontSize: 10);
    _drawText(canvas, '• Drag with one finger to pan', Offset(infoX + 12, infoY + 52), Colors.grey.shade700, fontSize: 10);
    _drawText(canvas, '• Two fingers to rotate view', Offset(infoX + 12, infoY + 69), Colors.grey.shade700, fontSize: 10);
    _drawText(canvas, '• Use toolbar for view modes', Offset(infoX + 12, infoY + 86), Colors.grey.shade700, fontSize: 10);
  }

  void _drawText(Canvas canvas, String text, Offset offset, Color color, {bool bold = false, double fontSize = 12}) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
        ),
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
           oldDelegate.slamPositions.length != slamPositions.length ||
           oldDelegate.rotationX != rotationX ||
           oldDelegate.rotationZ != rotationZ ||
           oldDelegate.zoom != zoom ||
           oldDelegate.pan != pan ||
           oldDelegate.show3D != show3D ||
           oldDelegate.viewMode != viewMode;
  }
}
