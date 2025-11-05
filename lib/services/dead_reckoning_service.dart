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
  Vector3 _orientation = Vector3.zero(); // Euler (roll=x, pitch=y, yaw=z)
  Quaternion _qwb = Quaternion.identity(); // orientation body->world
  Vector3 _angularVelocity = Vector3.zero();
  
  DateTime? _lastPositionSave;
  bool _isTracking = false;
  bool _isCalibrated = false;

  // Calibration data
  // Gravity vector measured in device frame during calibration
  Vector3 _gravityDevice = Vector3.zero();
  Vector3 _gyroscopeBias = Vector3.zero();
  int _calibrationSamples = 0;
  final int _calibrationCount = 100;
  
  // Noise reduction and filtering
  static const double _accelThreshold = 0.25; // m/s² - noise rejection
  static const double _velocityDecay = 0.95; // Velocity damping
  // Low-pass filter coefficient: lower => more smoothing, higher => more responsive
  static const double _alpha = 0.25;
  Vector3 _filteredAccel = Vector3.zero();
  DateTime? _lastAccelUpdate;
  DateTime? _lastGyroUpdate;
  Vector3? _lastWorldAccel; // for trapezoidal
  Vector3? _lastVelocity;   // for trapezoidal
  static const double _beta = 0.05; // orientation correction gain (Mahony/Madgwick-like)

  // Motion thresholds and auto-stop
  bool _autoStopOnStationary = true;
  static const double _speedStationaryThreshold = 0.08; // m/s: stricter deadband for handheld
  static const double _accelStationaryThreshold = 0.12; // m/s²
  static const double _gyroStationaryThreshold = 0.05; // rad/s
  static const double _stationaryDwellSeconds = 2.0; // stop after sustained stillness
  DateTime? _stationarySince;
  static const double _minDisplacementEps = 0.02; // meters: ignore tiny moves
  
  // Step detection
  int _stepCount = 0;
  double _lastStepMagnitude = 0.0;
  DateTime? _lastStepTime;
  bool _usePDR = true; // prefer step-based updates to bound drift
  double _stepLengthMeters = 0.7; // default step length, updated adaptively
  static const double _stepPeakMin = 2.0;
  static const double _stepPeakMax = 15.0;
  static const int _minStepIntervalMs = 300;
  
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
  Quaternion get currentQuaternion => _qwb;
  bool get usePDR => _usePDR;
  set usePDR(bool v) { _usePDR = v; notifyListeners(); }
  set autoStopOnStationary(bool v) { _autoStopOnStationary = v; }

  /// Start calibration process
  Future<void> startCalibration() async {
    debugPrint('Starting calibration...');
    _isCalibrated = false;
    _calibrationSamples = 0;
    _gravityDevice = Vector3.zero();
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
  _lastAccelUpdate = DateTime.now();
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
    _qwb = Quaternion.identity();
    _angularVelocity = Vector3.zero();
    _filteredAccel = Vector3.zero();
    _lastWorldAccel = null;
    _lastVelocity = null;
    _stationarySince = null;
    _lastPositionSave = null;
    _calibrationSamples = 0;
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
      // Accumulate raw accelerometer readings to estimate the gravity vector in device frame
      _gravityDevice += Vector3(event.x, event.y, event.z);
      _calibrationSamples++;

      // Also collect gyroscope bias if gyro events have been arriving
      if (_calibrationSamples == _calibrationCount) {
        _gravityDevice = _gravityDevice / _calibrationCount.toDouble();
        // Finalize gyroscope bias if accumulated
        if (_gyroscopeBias.length > 0) {
          _gyroscopeBias = _gyroscopeBias / _calibrationCount.toDouble();
        }
        _isCalibrated = true;
        debugPrint('Calibration complete! gravityDevice: $_gravityDevice, gyroBias: $_gyroscopeBias');
      }
      notifyListeners();
      return;
    }
    
    if (!_isTracking || !_isCalibrated) return;

    if (_lastAccelUpdate == null) {
      _lastAccelUpdate = now;
      return;
    }

    final dt = now.difference(_lastAccelUpdate!).inMilliseconds / 1000.0;
    if (dt <= 0 || dt > 0.5) {
      _lastAccelUpdate = now;
      return; // Skip invalid time steps
    }
    
    _lastAccelUpdate = now;

    // Get raw acceleration in device frame
    Vector3 rawAccelDevice = Vector3(event.x, event.y, event.z);
    // Orientation correction using gravity direction (accelerometer)
    _accelerometerOrientationCorrection(rawAccelDevice);

    // Do not subtract calibrated gravity in device frame (prevents double gravity removal)
    // Bias handling can be added separately if available
    Vector3 rawAccel = rawAccelDevice;

    // Low-pass filter to reduce noise
    _filteredAccel = _filteredAccel * (1 - _alpha) + rawAccel * _alpha;

    // Transform to world frame using quaternion then remove gravity in world frame
    Vector3 worldAccel = _bodyToWorld(_filteredAccel) - Vector3(0, 0, 9.80665);

    // Maintain accel window for ZUPT
    _accelWindow.add(worldAccel.clone());
    if (_accelWindow.length > _accelWindowSize) _accelWindow.removeAt(0);

    // Step detection and optional PDR update
    final stepped = _detectStep(worldAccel);
    if (stepped && _usePDR) {
      // Adaptive step length estimate using acceleration magnitude
      final mag = worldAccel.length;
      _stepLengthMeters = (_stepLengthMeters * 0.8) + (math.min(1.2, 0.4 + 0.05 * mag)) * 0.2;
      final heading = _orientation.z; // yaw in world frame
      _position.x += _stepLengthMeters * math.cos(heading);
      _position.y += _stepLengthMeters * math.sin(heading);
      // Lightly damp velocity on step commit
      _velocity *= 0.6;
    }

    // Optional: restrict horizontal integration when using PDR (use steps for x/y)
    if (_usePDR) {
      worldAccel.x = 0;
      worldAccel.y = 0;
    }

    // Auto-stop logic on sustained stillness
    if (_autoStopOnStationary) {
      final speed = _velocity.length;
      final gyroMag = _angularVelocity.length;
      final accMag = worldAccel.length;
      final isStill = speed < _speedStationaryThreshold && gyroMag < _gyroStationaryThreshold && accMag < _accelStationaryThreshold;
      if (isStill) {
        _stationarySince ??= now;
        final dwell = now.difference(_stationarySince!).inMilliseconds / 1000.0;
        if (dwell >= _stationaryDwellSeconds) {
          stopTracking();
          return;
        }
      } else {
        _stationarySince = null;
      }
    }
    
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
    // Motion gating: if both accel and gyro are small and no step, skip integration
    final bool _gateIntegration = (_angularVelocity.length < _gyroStationaryThreshold && worldAccel.length < _accelStationaryThreshold && !_detectStep(worldAccel));
    if (_isStationary()) {
      _velocity.setValues(0, 0, 0);
      _lastVelocity = _velocity.clone();
    }

    if (!_gateIntegration) {
      // Dead reckoning integration using trapezoidal rule
      final aPrev = _lastWorldAccel ?? worldAccel;
      final vPrev = _lastVelocity ?? _velocity;
      final vNew = vPrev + (aPrev + worldAccel) * (0.5 * dt);
      final pNew = _position + (vPrev + vNew) * (0.5 * dt);
      _velocity = vNew;
      _position = pNew;
      // Velocity deadband to suppress tiny residuals when stationary
      if (_velocity.length < _speedStationaryThreshold) {
        _velocity.setValues(0, 0, 0);
      }
      _lastWorldAccel = worldAccel.clone();
      _lastVelocity = _velocity.clone();
    } else {
      _lastWorldAccel = Vector3.zero();
      _velocity.setValues(0, 0, 0);
      _lastVelocity = _velocity.clone();
    }

    // Removed hard clamping to 5 m/s which caused constant 5 m/s artifacts
    
    // Estimate drift (increases over time, resets on stops)
    if (_velocity.length > 0.1) {
      _driftEstimate += dt * 0.1; // Accumulate drift estimate
    } else {
      _driftEstimate *= 0.99; // Decay when stationary
    }

    // Save position to trajectory (every 100ms to reduce jitter), ignore tiny displacements
    if (_lastPositionSave == null || 
        now.difference(_lastPositionSave!).inMilliseconds >= 100) {
      _lastPositionSave = now;
      final last = _trajectory.lastPosition?.coordinates;
      final disp = last == null ? _minDisplacementEps : _position.distanceTo(last);
      if (disp >= _minDisplacementEps) {
        _trajectory.addPosition(Position(
          coordinates: _position.clone(),
          timestamp: now,
        ));
        notifyListeners();
      }
    }
  }

  void _accelerometerOrientationCorrection(Vector3 rawAccelDevice) {
    // Use only if magnitude is reasonable (gravity-dominant)
    final mag = rawAccelDevice.length;
    if (mag < 7.0 || mag > 12.5) return;
    final meas = rawAccelDevice / mag; // unit vector of gravity in body frame
    // Estimated gravity in body frame from current quaternion: R_bw * [0,0,1]
    final estBody = _worldToBody(Vector3(0, 0, 1));
    final est = estBody.normalized();
    // Axis-angle to rotate est -> meas in body frame
    final axis = est.cross(meas);
    final axisLen = axis.length;
    if (axisLen < 1e-6) return;
    final dot = (est.dot(meas)).clamp(-1.0, 1.0);
    final angle = math.acos(dot);
    final dqBody = Quaternion.axisAngle(axis / axisLen, angle * _beta);
    // Update body->world quaternion with inverse body correction
    _qwb = _qwb * dqBody.conjugated();
    _qwb.normalize();
    // Keep Euler in sync for UI
    _orientation = _quaternionToEuler(_qwb);
  }
  
  /// Detect steps using acceleration magnitude
  bool _detectStep(Vector3 worldAccel) {
    final magnitude = worldAccel.length;
    final now = DateTime.now();
    
    // Simple peak detection for steps
    if (magnitude > _stepPeakMin && magnitude < _stepPeakMax) {
      if (_lastStepMagnitude > 0 && magnitude < _lastStepMagnitude) {
        // Peak detected
        if (_lastStepTime == null || 
            now.difference(_lastStepTime!).inMilliseconds > _minStepIntervalMs) {
          _stepCount++;
          _lastStepTime = now;
          _lastStepMagnitude = magnitude;
          return true;
        }
      }
    }
    _lastStepMagnitude = magnitude;
    return false;
  }

  void _onGyroscopeEvent(GyroscopeEvent event) {
    final now = DateTime.now();
    
    // Calibration phase
    if (!_isCalibrated && _calibrationSamples < _calibrationCount) {
      // Accumulate gyroscope readings to compute bias
      _gyroscopeBias += Vector3(event.x, event.y, event.z);
      _lastGyroUpdate = now;
      return;
    }
    
    if (!_isTracking) return;

    if (_lastGyroUpdate == null) {
      _lastGyroUpdate = now;
      return;
    }

    final dt = now.difference(_lastGyroUpdate!).inMilliseconds / 1000.0;
    if (dt <= 0 || dt > 0.5) return;
    // Get angular velocity (rad/s) and apply calibration
    _angularVelocity = Vector3(event.x, event.y, event.z) - _gyroscopeBias;

    // Update quaternion using gyro integration (no accel correction here)
    _integrateGyroQuaternion(_angularVelocity, dt);

    // Also keep Euler angles for existing UI
    _orientation = _quaternionToEuler(_qwb);

    _lastGyroUpdate = now;
    
    // Clamp Euler angles range
    _orientation.x = _normalizeAngle(_orientation.x);
    _orientation.y = _normalizeAngle(_orientation.y);
    _orientation.z = _normalizeAngle(_orientation.z);
  }

  void _onMagnetometerEvent(MagnetometerEvent event) {
    if (!_isTracking) return;
    
    // Use light yaw correction toward magnetic north
    final magneticNorth = math.atan2(event.y, event.x);
    final yawError = _normalizeAngle(magneticNorth - _orientation.z);
    _orientation.z += yawError * 0.001;
    // Update quaternion yaw slightly to stay consistent
    final dq = Quaternion.axisAngle(Vector3(0, 0, 1), yawError * 0.001);
    _qwb = dq * _qwb;
    _qwb.normalize();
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

  /// Rotate a vector from body/device frame to world frame using quaternion
  Vector3 _bodyToWorld(Vector3 v) {
    final qv = Quaternion(v.x, v.y, v.z, 0);
    final qConj = _qwb.conjugated();
    final res = _qwb * qv * qConj;
    return Vector3(res.x, res.y, res.z);
  }

  Vector3 _worldToBody(Vector3 v) {
    final qv = Quaternion(v.x, v.y, v.z, 0);
    final qConj = _qwb.conjugated();
    final res = qConj * qv * _qwb;
    return Vector3(res.x, res.y, res.z);
  }

  /// Integrate gyro to quaternion (first-order)
  void _integrateGyroQuaternion(Vector3 omega, double dt) {
    // dq = 0.5 * q ⊗ [0, wx, wy, wz] * dt
    final wx = omega.x, wy = omega.y, wz = omega.z;
    final dq = Quaternion(
      0.5 * ( _qwb.w * wx + _qwb.y * wz - _qwb.z * wy),
      0.5 * ( _qwb.w * wy + _qwb.z * wx - _qwb.x * wz),
      0.5 * ( _qwb.w * wz + _qwb.x * wy - _qwb.y * wx),
      -0.5 * ( _qwb.x * wx + _qwb.y * wy + _qwb.z * wz),
    );
    _qwb.x += dq.x * dt;
    _qwb.y += dq.y * dt;
    _qwb.z += dq.z * dt;
    _qwb.w += dq.w * dt;
    _qwb.normalize();
  }

  Vector3 _quaternionToEuler(Quaternion q) {
    final ysqr = q.y * q.y;
    // roll (x-axis)
    final t0 = 2.0 * (q.w * q.x + q.y * q.z);
    final t1 = 1.0 - 2.0 * (q.x * q.x + ysqr);
    final roll = math.atan2(t0, t1);
    // pitch (y-axis)
    double t2 = 2.0 * (q.w * q.y - q.z * q.x);
    t2 = t2.clamp(-1.0, 1.0);
    final pitch = math.asin(t2);
    // yaw (z-axis)
    final t3 = 2.0 * (q.w * q.z + q.x * q.y);
    final t4 = 1.0 - 2.0 * (ysqr + q.z * q.z);
    final yaw = math.atan2(t3, t4);
    return Vector3(roll, pitch, yaw);
  }

  // Simple stationary detector: low accel and low gyro
  final List<Vector3> _accelWindow = [];
  static const int _accelWindowSize = 25; // ~0.5s at 50Hz
  bool _isStationary() {
    if (_accelWindow.length < _accelWindowSize) return false;
    double meanX = 0, meanY = 0, meanZ = 0;
    for (final a in _accelWindow) {
      meanX += a.x; meanY += a.y; meanZ += a.z;
    }
    meanX /= _accelWindow.length; meanY /= _accelWindow.length; meanZ /= _accelWindow.length;
    double variance = 0;
    for (final a in _accelWindow) {
      final dx = a.x - meanX, dy = a.y - meanY, dz = a.z - meanZ;
      variance += dx*dx + dy*dy + dz*dz;
    }
    variance /= _accelWindow.length;
    final gyroMag = _angularVelocity.length;
    final speed = _velocity.length;
    return variance < 0.02 && gyroMag < _gyroStationaryThreshold && speed < _speedStationaryThreshold;
  }

  @override
  void dispose() {
    stopTracking();
    super.dispose();
  }
}
