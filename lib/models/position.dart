import 'package:vector_math/vector_math_64.dart';

/// Represents a 2D or 3D position with timestamp
class Position {
  final Vector3 coordinates;
  final DateTime timestamp;
  final double? confidence; // Optional confidence level for SLAM

  Position({
    required this.coordinates,
    required this.timestamp,
    this.confidence,
  });

  double get x => coordinates.x;
  double get y => coordinates.y;
  double get z => coordinates.z;

  Position copyWith({
    Vector3? coordinates,
    DateTime? timestamp,
    double? confidence,
  }) {
    return Position(
      coordinates: coordinates ?? this.coordinates,
      timestamp: timestamp ?? this.timestamp,
      confidence: confidence ?? this.confidence,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'x': x,
      'y': y,
      'z': z,
      'timestamp': timestamp.toIso8601String(),
      'confidence': confidence,
    };
  }

  factory Position.fromJson(Map<String, dynamic> json) {
    return Position(
      coordinates: Vector3(
        json['x'] as double,
        json['y'] as double,
        json['z'] as double,
      ),
      timestamp: DateTime.parse(json['timestamp'] as String),
      confidence: json['confidence'] as double?,
    );
  }

  @override
  String toString() {
    return 'Position(x: ${x.toStringAsFixed(2)}, y: ${y.toStringAsFixed(2)}, z: ${z.toStringAsFixed(2)}, confidence: $confidence)';
  }
}
