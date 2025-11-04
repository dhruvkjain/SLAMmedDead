import 'position.dart';

/// Represents a trajectory as a collection of positions
class Trajectory {
  final List<Position> positions;
  final String name;
  final TrajectoryType type;

  Trajectory({
    required this.positions,
    required this.name,
    required this.type,
  });

  void addPosition(Position position) {
    positions.add(position);
  }

  void clear() {
    positions.clear();
  }

  double getTotalDistance() {
    if (positions.length < 2) return 0.0;
    
    double totalDistance = 0.0;
    for (int i = 1; i < positions.length; i++) {
      final prev = positions[i - 1].coordinates;
      final curr = positions[i].coordinates;
      totalDistance += prev.distanceTo(curr);
    }
    return totalDistance;
  }

  Position? get lastPosition => positions.isEmpty ? null : positions.last;
  Position? get firstPosition => positions.isEmpty ? null : positions.first;

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'type': type.toString(),
      'positions': positions.map((p) => p.toJson()).toList(),
    };
  }
}

enum TrajectoryType {
  deadReckoning,
  slam,
}
