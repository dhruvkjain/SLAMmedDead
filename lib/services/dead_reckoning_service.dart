import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:vector_math/vector_math_64.dart';
import '../models/position.dart';
import '../models/trajectory.dart';

/// Service for Dead Reckoning using IMU sensors
class DeadReckoningService extends ChangeNotifier {
  final Trajectory _trajectory = Trajectory(
    positions: [],
    name: 'Dead Reckoning',
    type: TrajectoryType.deadReckoning,
  );

  StreamSubscription<AccelerometerEvent>? _accelerometerSubscription;
  StreamSubscription<GyroscopeEvent>? _gyroscopeSubscription;

  Vector3 _velocity = Vector3.zero();
  Vector3 _position = Vector3.zero();
  Vector3 _orientation = Vector3.zero(); // Euler angles (roll, pitch, yaw)
  
  DateTime? _lastUpdate;
  bool _isTracking = false;

  // Calibration offsets
  Vector3 _accelerometerBias = Vector3.zero();
  int _calibrationSamples = 0;
  final int _calibrationCount = 50;

  Trajectory get trajectory => _trajectory;
  bool get isTracking => _isTracking;
  Vector3 get currentPosition => _position;
  Vector3 get currentVelocity => _velocity;
  Vector3 get currentOrientation => _orientation;

  /// Start tracking with Dead Reckoning
  Future<void> startTracking() async {
    if (_isTracking) return;

    _isTracking = true;
    _lastUpdate = DateTime.now();
    _trajectory.clear();
    
    // Add initial position
    _trajectory.addPosition(Position(
      coordinates: _position.clone(),
      timestamp: DateTime.now(),
    ));

    // Start sensor streams
    _accelerometerSubscription = accelerometerEventStream(
      samplingPeriod: const Duration(milliseconds: 50),
    ).listen(_onAccelerometerEvent);

    _gyroscopeSubscription = gyroscopeEventStream(
      samplingPeriod: const Duration(milliseconds: 50),
    ).listen(_onGyroscopeEvent);

    notifyListeners();
  }

  /// Stop tracking
  void stopTracking() {
    _isTracking = false;
    _accelerometerSubscription?.cancel();
    _gyroscopeSubscription?.cancel();
    notifyListeners();
  }

  /// Reset all tracking data
  void reset() {
    stopTracking();
    _trajectory.clear();
    _position = Vector3.zero();
    _velocity = Vector3.zero();
    _orientation = Vector3.zero();
    _lastUpdate = null;
    _calibrationSamples = 0;
    _accelerometerBias = Vector3.zero();
    notifyListeners();
  }

  void _onAccelerometerEvent(AccelerometerEvent event) {
    if (!_isTracking) return;

    final now = DateTime.now();
    if (_lastUpdate == null) {
      _lastUpdate = now;
      return;
    }

    // Calibration phase
    if (_calibrationSamples < _calibrationCount) {
      _accelerometerBias = Vector3(
        _accelerometerBias.x + event.x,
        _accelerometerBias.y + event.y,
        _accelerometerBias.z + event.z + 9.81, // Gravity compensation
      );
      _calibrationSamples++;
      
      if (_calibrationSamples == _calibrationCount) {
        _accelerometerBias = _accelerometerBias / _calibrationCount.toDouble();
      }
      return;
    }

    final dt = now.difference(_lastUpdate!).inMilliseconds / 1000.0;
    _lastUpdate = now;

    // Get acceleration in device frame
    Vector3 acceleration = Vector3(event.x, event.y, event.z);
    
    // Apply calibration
    acceleration = acceleration - _accelerometerBias;
    
    // Transform to world frame using orientation
    acceleration = _rotateVector(acceleration, _orientation);
    
    // Remove gravity (assuming z-axis is up)
    acceleration.z -= 9.81;

    // Apply threshold to reduce noise
    if (acceleration.length < 0.1) {
      acceleration = Vector3.zero();
    }

    // Dead reckoning integration
    _velocity += acceleration * dt;
    _position += _velocity * dt;

    // Add position to trajectory (every 100ms)
    if (trajectory.positions.isEmpty || 
        now.difference(trajectory.lastPosition!.timestamp).inMilliseconds >= 100) {
      _trajectory.addPosition(Position(
        coordinates: _position.clone(),
        timestamp: now,
      ));
      notifyListeners();
    }
  }

  void _onGyroscopeEvent(GyroscopeEvent event) {
    if (!_isTracking || _lastUpdate == null) return;

    final now = DateTime.now();
    final dt = now.difference(_lastUpdate!).inMilliseconds / 1000.0;

    // Update orientation using gyroscope
    _orientation += Vector3(event.x, event.y, event.z) * dt;
  }

  /// Rotate a vector using Euler angles
  Vector3 _rotateVector(Vector3 v, Vector3 euler) {
    final rotation = Matrix3.identity();
    rotation.setRotationX(euler.x);
    final rotY = Matrix3.identity();
    rotY.setRotationY(euler.y);
    final rotZ = Matrix3.identity();
    rotZ.setRotationZ(euler.z);
    
    final fullRotation = rotZ * rotY * rotation;
    return fullRotation.transform(v);
  }

  @override
  void dispose() {
    stopTracking();
    super.dispose();
  }
}
