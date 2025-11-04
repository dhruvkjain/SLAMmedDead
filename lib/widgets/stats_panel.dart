import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/dead_reckoning_service.dart';
import '../services/slam_service.dart';

class StatsPanel extends StatelessWidget {
  const StatsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final drService = context.watch<DeadReckoningService>();
    final slamService = context.watch<SLAMService>();

    return Card(
      margin: const EdgeInsets.all(8.0),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Statistics',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: _buildMethodStats(
                      'Dead Reckoning',
                      Colors.red,
                      drService,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildSLAMStats(
                      'SLAM',
                      Colors.blue,
                      slamService,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMethodStats(
    String title,
    Color color,
    DeadReckoningService service,
  ) {
    final trajectory = service.trajectory;
    final distance = trajectory.getTotalDistance();
    final position = service.currentPosition;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: color.withOpacity(0.3)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildStatRow('Points', trajectory.positions.length.toString()),
          _buildStatRow('Distance', '${distance.toStringAsFixed(2)} m'),
          _buildStatRow('X', '${position.x.toStringAsFixed(2)} m'),
          _buildStatRow('Y', '${position.y.toStringAsFixed(2)} m'),
          _buildStatRow('Z', '${position.z.toStringAsFixed(2)} m'),
        ],
      ),
    );
  }

  Widget _buildSLAMStats(
    String title,
    Color color,
    SLAMService service,
  ) {
    final trajectory = service.trajectory;
    final distance = trajectory.getTotalDistance();
    final position = service.currentPosition;
    final avgConfidence = _calculateAverageConfidence(trajectory.positions);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: color.withOpacity(0.3)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildStatRow('Points', trajectory.positions.length.toString()),
          _buildStatRow('Distance', '${distance.toStringAsFixed(2)} m'),
          _buildStatRow('X', '${position.x.toStringAsFixed(2)} m'),
          _buildStatRow('Y', '${position.y.toStringAsFixed(2)} m'),
          _buildStatRow('Confidence', '${(avgConfidence * 100).toStringAsFixed(0)}%'),
        ],
      ),
    );
  }

  Widget _buildStatRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  double _calculateAverageConfidence(List positions) {
    if (positions.isEmpty) return 0.0;
    
    double sum = 0.0;
    int count = 0;
    
    for (final pos in positions) {
      if (pos.confidence != null) {
        sum += pos.confidence!;
        count++;
      }
    }
    
    return count > 0 ? sum / count : 0.0;
  }
}
