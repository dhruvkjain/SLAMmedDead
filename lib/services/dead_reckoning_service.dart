import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:vector_math/vector_math_64.dart';
import '../models/position.dart';
import '../models/trajectory.dart';

/// Service for Dead Reckoning using IMU sensors with enhanced accuracy
class DeadReckoningService extends ChangeNotifier {
  final Trajectory _trajectory = Trajectory(
    positions: [],
    name: 'Dead Reckoning',
    type: TrajectoryType.deadReckoning,
  );

  StreamSubscription<AccelerometerEvent>? _accelerometerSubscription;
  StreamSubscription<GyroscopeEvent>? _gyroscopeSubscription;
  StreamSubscription<MagnetometerEvent>? _magnetometerSubscription;

  Vector3 _velocity = Vector3.zero();
  Vector3 _position = Vector3.zero();
  Vector3 _orientation = Vector3.zero(); // Euler angles (roll, pitch, yaw)
  Vector3 _angularVelocity = Vector3.zero();
  
  DateTime? _lastUpdate;
  DateTime? _lastPositionSave;
  bool _isTracking = false;
  bool _isCalibrated = false;

  // Calibration data
  Vector3 _accelerometerBias = Vector3.zero();
  Vector3 _gyroscopeBias = Vector3.zero();
  int _calibrationSamples = 0;
  final int _calibrationCount = 100;
  
  // Noise reduction and filtering
  static const double _accelThreshold = 0.2; // m/s² - increased for better noise rejection
  static const double _velocityDecay = 0.95; // Velocity damping - stronger decay
  static const double _alpha = 0.85; // Low-pass filter coefficient - more aggressive filtering
  Vector3 _filteredAccel = Vector3.zero();
  
  // Step detection
  int _stepCount = 0;
  double _lastStepMagnitude = 0.0;
  DateTime? _lastStepTime;
  
  // Movement quality metrics
  double _movementQuality = 1.0; // 0-1, higher is better
  double _driftEstimate = 0.0; // Estimated drift in meters

  Trajectory get trajectory => _trajectory;
  bool get isTracking => _isTracking;
  bool get isCalibrated => _isCalibrated;
  Vector3 get currentPosition => _position;
  Vector3 get currentVelocity => _velocity;
  Vector3 get currentOrientation => _orientation;
  Vector3 get currentAngularVelocity => _angularVelocity;
  double get calibrationProgress => _calibrationSamples / _calibrationCount;
  double get currentSpeed => _velocity.length;
  double get totalDistance => _trajectory.getTotalDistance();
  int get stepCount => _stepCount;
  double get movementQuality => _movementQuality;
  double get driftEstimate => _driftEstimate;

  /// Start calibration process
  Future<void> startCalibration() async {
    debugPrint('Starting calibration...');
    _isCalibrated = false;
    _calibrationSamples = 0;
    _accelerometerBias = Vector3.zero();
    _gyroscopeBias = Vector3.zero();
    notifyListeners();
  }

  /// Start tracking with Dead Reckoning
  Future<void> startTracking() async {
    if (_isTracking) return;

    // Start calibration if not calibrated
    if (!_isCalibrated) {
      await startCalibration();
    }

    _isTracking = true;
    _lastUpdate = DateTime.now();
    _lastPositionSave = DateTime.now();
    _trajectory.clear();
    
    // Add initial position
    _trajectory.addPosition(Position(
      coordinates: _position.clone(),
      timestamp: DateTime.now(),
    ));

    // Start sensor streams with high frequency
    _accelerometerSubscription = accelerometerEventStream(
      samplingPeriod: const Duration(milliseconds: 20), // 50 Hz
    ).listen(_onAccelerometerEvent);

    _gyroscopeSubscription = gyroscopeEventStream(
      samplingPeriod: const Duration(milliseconds: 20), // 50 Hz
    ).listen(_onGyroscopeEvent);

    _magnetometerSubscription = magnetometerEventStream(
      samplingPeriod: const Duration(milliseconds: 100), // 10 Hz
    ).listen(_onMagnetometerEvent);

    notifyListeners();
  }

  /// Stop tracking
  void stopTracking() {
    _isTracking = false;
    _accelerometerSubscription?.cancel();
    _gyroscopeSubscription?.cancel();
    _magnetometerSubscription?.cancel();
    
    // Apply final velocity decay
    _velocity = Vector3.zero();
    
    notifyListeners();
  }

  /// Reset all tracking data
  void reset() {
    stopTracking();
    _trajectory.clear();
    _position = Vector3.zero();
    _velocity = Vector3.zero();
    _orientation = Vector3.zero();
    _angularVelocity = Vector3.zero();
    _filteredAccel = Vector3.zero();
    _lastUpdate = null;
    _lastPositionSave = null;
    _calibrationSamples = 0;
    _accelerometerBias = Vector3.zero();
    _gyroscopeBias = Vector3.zero();
    _isCalibrated = false;
    _stepCount = 0;
    _lastStepMagnitude = 0.0;
    _lastStepTime = null;
    _movementQuality = 1.0;
    _driftEstimate = 0.0;
    notifyListeners();
  }

  void _onAccelerometerEvent(AccelerometerEvent event) {
    final now = DateTime.now();
    
    // Calibration phase - device must be stationary
    if (!_isCalibrated && _calibrationSamples < _calibrationCount) {
      _accelerometerBias += Vector3(event.x, event.y, event.z - 9.81);
      _calibrationSamples++;
      
      if (_calibrationSamples == _calibrationCount) {
        _accelerometerBias = _accelerometerBias / _calibrationCount.toDouble();
        _isCalibrated = true;
        debugPrint('Calibration complete! Bias: $_accelerometerBias');
      }
      notifyListeners();
      return;
    }
    
    if (!_isTracking || !_isCalibrated) return;

    if (_lastUpdate == null) {
      _lastUpdate = now;
      return;
    }

    final dt = now.difference(_lastUpdate!).inMilliseconds / 1000.0;
    if (dt <= 0 || dt > 0.5) {
      _lastUpdate = now;
      return; // Skip invalid time steps
    }
    
    _lastUpdate = now;

    // Get raw acceleration in device frame
    Vector3 rawAccel = Vector3(event.x, event.y, event.z);
    
    // Apply calibration bias
    rawAccel -= _accelerometerBias;
    
    // Low-pass filter to reduce noise
    _filteredAccel = _filteredAccel * (1 - _alpha) + rawAccel * _alpha;
    
    // Transform to world frame using current orientation
    Vector3 worldAccel = _rotateToWorldFrame(_filteredAccel);
    
    // Remove gravity component
    worldAccel.z -= 9.81;

    // Step detection
    _detectStep(worldAccel);
    
    // Apply threshold to eliminate sensor noise when stationary
    if (worldAccel.length < _accelThreshold) {
      worldAccel = Vector3.zero();
      // Apply stronger velocity decay when no significant acceleration
      _velocity *= 0.85;
    } else {
      // Apply lighter velocity decay when moving
      _velocity *= _velocityDecay;
      
      // Update movement quality based on acceleration smoothness
      final accelMagnitude = worldAccel.length;
      if (accelMagnitude > 5.0) {
        // Sudden movement reduces quality
        _movementQuality = (_movementQuality * 0.9 + 0.5) / 2;
      } else {
        // Smooth movement improves quality
        _movementQuality = math.min(1.0, _movementQuality * 1.001);
      }
    }

    // Dead reckoning integration using midpoint method for better accuracy
    final midVelocity = _velocity + (worldAccel * dt * 0.5);
    _position += midVelocity * dt;
    _velocity += worldAccel * dt;

    // Clamp velocity to realistic values (max 5 m/s for walking/jogging)
    if (_velocity.length > 5.0) {
      _velocity = _velocity.normalized() * 5.0;
    }
    
    // Estimate drift (increases over time, resets on stops)
    if (_velocity.length > 0.1) {
      _driftEstimate += dt * 0.1; // Accumulate drift estimate
    } else {
      _driftEstimate *= 0.99; // Decay when stationary
    }

    // Save position to trajectory (every 50ms for smooth visualization)
    if (_lastPositionSave == null || 
        now.difference(_lastPositionSave!).inMilliseconds >= 50) {
      _lastPositionSave = now;
      _trajectory.addPosition(Position(
        coordinates: _position.clone(),
        timestamp: now,
      ));
      notifyListeners();
    }
  }
  
  /// Detect steps using acceleration magnitude
  void _detectStep(Vector3 worldAccel) {
    final magnitude = worldAccel.length;
    final now = DateTime.now();
    
    // Simple peak detection for steps
    if (magnitude > 2.0 && magnitude < 15.0) {
      if (_lastStepMagnitude > 0 && magnitude < _lastStepMagnitude) {
        // Peak detected
        if (_lastStepTime == null || 
            now.difference(_lastStepTime!).inMilliseconds > 300) {
          _stepCount++;
          _lastStepTime = now;
        }
      }
    }
    _lastStepMagnitude = magnitude;
  }

  void _onGyroscopeEvent(GyroscopeEvent event) {
    final now = DateTime.now();
    
    // Calibration phase
    if (!_isCalibrated && _calibrationSamples < _calibrationCount) {
      _gyroscopeBias += Vector3(event.x, event.y, event.z);
      return;
    }
    
    if (_calibrationSamples == _calibrationCount && _gyroscopeBias.length > 0) {
      _gyroscopeBias = _gyroscopeBias / _calibrationCount.toDouble();
    }
    
    if (!_isTracking || _lastUpdate == null) return;

    final dt = now.difference(_lastUpdate!).inMilliseconds / 1000.0;
    if (dt <= 0 || dt > 0.5) return;

    // Get angular velocity and apply calibration
    _angularVelocity = Vector3(event.x, event.y, event.z) - _gyroscopeBias;

    // Update orientation using gyroscope (Euler integration)
    _orientation += _angularVelocity * dt;
    
    // Normalize angles to prevent overflow
    _orientation.x = _normalizeAngle(_orientation.x);
    _orientation.y = _normalizeAngle(_orientation.y);
    _orientation.z = _normalizeAngle(_orientation.z);
  }

  void _onMagnetometerEvent(MagnetometerEvent event) {
    if (!_isTracking) return;
    
    // Magnetometer can be used for drift correction (future enhancement)
    // For now, we'll use it to correct yaw drift periodically
    final magneticNorth = math.atan2(event.y, event.x);
    
    // Gradually adjust yaw to magnetic north (very light correction)
    // This helps reduce long-term drift
    final yawCorrection = (magneticNorth - _orientation.z) * 0.001;
    _orientation.z += yawCorrection;
  }

  /// Normalize angle to [-π, π]
  double _normalizeAngle(double angle) {
    while (angle > math.pi) {
      angle -= 2 * math.pi;
    }
    while (angle < -math.pi) {
      angle += 2 * math.pi;
    }
    return angle;
  }

  /// Rotate a vector from device frame to world frame using Euler angles
  Vector3 _rotateToWorldFrame(Vector3 v) {
    // Create rotation matrix from Euler angles (ZYX convention)
    final cosX = math.cos(_orientation.x);
    final sinX = math.sin(_orientation.x);
    final cosY = math.cos(_orientation.y);
    final sinY = math.sin(_orientation.y);
    final cosZ = math.cos(_orientation.z);
    final sinZ = math.sin(_orientation.z);

    // Rotation matrix (optimized)
    return Vector3(
      v.x * (cosY * cosZ) + v.y * (sinX * sinY * cosZ - cosX * sinZ) + v.z * (cosX * sinY * cosZ + sinX * sinZ),
      v.x * (cosY * sinZ) + v.y * (sinX * sinY * sinZ + cosX * cosZ) + v.z * (cosX * sinY * sinZ - sinX * cosZ),
      v.x * (-sinY) + v.y * (sinX * cosY) + v.z * (cosX * cosY),
    );
  }

  @override
  void dispose() {
    stopTracking();
    super.dispose();
  }
}
