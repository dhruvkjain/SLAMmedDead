import 'dart:async';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:vector_math/vector_math_64.dart' as vm;
import '../services/dead_reckoning_service.dart';

class CameraARView extends StatefulWidget {
  const CameraARView({super.key});

  @override
  State<CameraARView> createState() => _CameraARViewState();
}

class _CameraARViewState extends State<CameraARView> with WidgetsBindingObserver {
  CameraController? _controller;
  Future<void>? _initFuture;
  bool _hasPermission = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted || _controller == null || !_controller!.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      _controller?.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  Future<void> _initCamera() async {
    final status = await Permission.camera.request();
    _hasPermission = status.isGranted;
    if (!_hasPermission) {
      if (mounted) setState(() {});
      return;
    }

    final cameras = await availableCameras();
    final back = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );

    final controller = CameraController(
      back,
      ResolutionPreset.medium,
      enableAudio: false,
    );
    _controller = controller;
    _initFuture = controller.initialize();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final dr = context.watch<DeadReckoningService>();

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('AR Orientation View'),
      ),
      body: _hasPermission
          ? (_controller == null
              ? const Center(child: CircularProgressIndicator())
              : FutureBuilder<void>(
                  future: _initFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        CameraPreview(_controller!),
                        IgnorePointer(
                          child: CustomPaint(
                            painter: _AROvelayPainter(
                              euler: dr.currentOrientation,
                              positions: dr.trajectory.positions,
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 16,
                          left: 16,
                          right: 16,
                          child: _buildHUD(dr),
                        ),
                      ],
                    );
                  },
                ))
          : _buildPermissionPrompt(),
    );
  }

  Widget _buildPermissionPrompt() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.camera_alt_rounded, size: 48, color: Colors.white70),
          const SizedBox(height: 12),
          const Text('Camera permission required', style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: () async {
              await openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  Widget _buildHUD(DeadReckoningService dr) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white24),
      ),
      child: DefaultTextStyle(
        style: const TextStyle(color: Colors.white, fontSize: 12),
        child: Row(
          children: [
            const Icon(Icons.explore, color: Colors.white70, size: 16),
            const SizedBox(width: 6),
            Text('Yaw ${_rad2deg(dr.currentOrientation.z).toStringAsFixed(0)}°'),
            const SizedBox(width: 12),
            Text('Pitch ${_rad2deg(dr.currentOrientation.x).toStringAsFixed(0)}°'),
            const SizedBox(width: 12),
            Text('Roll ${_rad2deg(dr.currentOrientation.y).toStringAsFixed(0)}°'),
            const Spacer(),
            Text('Speed ${dr.currentSpeed.toStringAsFixed(2)} m/s'),
          ],
        ),
      ),
    );
  }

  double _rad2deg(double r) => r * 180 / math.pi;
}

class _AROvelayPainter extends CustomPainter {
  final vm.Vector3 euler; // roll (x), pitch (y), yaw (z)
  final List positions;
  _AROvelayPainter({required this.euler, required this.positions});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.18;

    // Horizon
    _drawHorizon(canvas, center, radius);

    // 3D axes cube
    _drawAxes(canvas, center, radius * 0.9);

    // Mini trajectory graph overlay with lines
    _drawMiniTrajectory(canvas, size);
  }

  void _drawHorizon(Canvas canvas, Offset center, double r) {
    final yaw = euler.z;
    final pitch = euler.x;
    final roll = euler.y;

    final horizonPaint = Paint()
      ..color = Colors.white70
      ..strokeWidth = 2;

    // Tilt line to reflect roll
    final tilt = roll;
    final p1 = center + Offset(-r * math.cos(tilt), -r * math.sin(tilt));
    final p2 = center + Offset(r * math.cos(tilt), r * math.sin(tilt));
    canvas.drawLine(p1, p2, horizonPaint);

    // Pitch markers
    final pitchOffset = pitch * r * 0.5;
    canvas.drawLine(p1.translate(0, pitchOffset), p2.translate(0, pitchOffset), Paint()
      ..color = Colors.orangeAccent
      ..strokeWidth = 2);

    // Yaw tick at top
    final tick = center + Offset(r * math.sin(yaw), -r * math.cos(yaw));
    canvas.drawCircle(tick, 3, Paint()..color = Colors.lightBlueAccent);
  }

  void _drawAxes(Canvas canvas, Offset center, double scale) {
    // Build rotation matrix from euler (service convention: x=roll, y=pitch, z=yaw)
    final cx = math.cos(euler.x), sx = math.sin(euler.x);
    final cy = math.cos(euler.y), sy = math.sin(euler.y);
    final cz = math.cos(euler.z), sz = math.sin(euler.z);

    final r00 = cy * cz;
    final r01 = sx * sy * cz - cx * sz;
    final r02 = cx * sy * cz + sx * sz;
    final r10 = cy * sz;
    final r11 = sx * sy * sz + cx * cz;
    final r12 = cx * sy * sz - sx * cz;
    final r20 = -sy;
    final r21 = sx * cy;
    final r22 = cx * cy;

    Offset project(vm.Vector3 v) => Offset(
      center.dx + (r00 * v.x + r01 * v.y + r02 * v.z) * scale,
      center.dy - (r10 * v.x + r11 * v.y + r12 * v.z) * scale,
    );

    final origin = center;
    final xEnd = project(vm.Vector3(1, 0, 0));
    final yEnd = project(vm.Vector3(0, 1, 0));
    final zEnd = project(vm.Vector3(0, 0, 1));

    canvas.drawLine(origin, xEnd, Paint()
      ..color = Colors.redAccent
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round);
    canvas.drawLine(origin, yEnd, Paint()
      ..color = Colors.greenAccent
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round);
    canvas.drawLine(origin, zEnd, Paint()
      ..color = Colors.lightBlueAccent
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round);
  }

  void _drawMiniTrajectory(Canvas canvas, Size size) {
    if (positions.isEmpty) return;
    // Draw a small graph bottom-right
    const double pad = 16;
    const double w = 160;
    const double h = 120;
    final rect = Rect.fromLTWH(size.width - w - pad, size.height - h - pad - 64, w, h);

    // Background
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(10)),
      Paint()..color = Colors.black.withOpacity(0.35),
    );
    // Border
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(10)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white24,
    );

    // Compute bounds
    double minX = 0, maxX = 0, minY = 0, maxY = 0;
    for (final p in positions) {
      final x = p.coordinates.x;
      final y = p.coordinates.y;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
    final rangeX = (maxX - minX).abs();
    final rangeY = (maxY - minY).abs();
    final sx = rangeX > 0 ? (w - 24) / rangeX : 40.0;
    final sy = rangeY > 0 ? (h - 24) / rangeY : 40.0;
    final scale = math.min(sx, sy).clamp(10.0, 80.0);

    final cx = rect.left + w / 2;
    final cy = rect.top + h / 2;

    Offset toScreen(double x, double y) => Offset(
      cx + (x - (minX + maxX) / 2) * scale,
      cy - (y - (minY + maxY) / 2) * scale,
    );

    // Grid
    final gridPaint = Paint()
      ..color = Colors.white10
      ..strokeWidth = 1;
    for (int i = 1; i <= 2; i++) {
      final gx = rect.left + (w / 3) * i;
      final gy = rect.top + (h / 3) * i;
      canvas.drawLine(Offset(gx, rect.top), Offset(gx, rect.bottom), gridPaint);
      canvas.drawLine(Offset(rect.left, gy), Offset(rect.right, gy), gridPaint);
    }

    // Path lines
    final pathPaintGlow = Paint()
      ..color = Colors.lightBlueAccent.withOpacity(0.25)
      ..strokeWidth = 5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final pathPaint = Paint()
      ..color = Colors.lightBlueAccent
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (int i = 1; i < positions.length; i++) {
      final p1 = positions[i - 1];
      final p2 = positions[i];
      final a = toScreen(p1.coordinates.x, p1.coordinates.y);
      final b = toScreen(p2.coordinates.x, p2.coordinates.y);
      canvas.drawLine(a, b, pathPaintGlow);
      canvas.drawLine(a, b, pathPaint);
    }

    // Current point
    final last = positions.last;
    final lp = toScreen(last.coordinates.x, last.coordinates.y);
    canvas.drawCircle(lp, 4, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _AROvelayPainter oldDelegate) {
    return oldDelegate.euler != euler || oldDelegate.positions.length != positions.length;
  }
}


