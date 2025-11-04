import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../models/trajectory.dart';

class SessionLogger {
  /// Export session data to JSON file
  Future<bool> exportSession({
    required Trajectory drTrajectory,
    required Trajectory slamTrajectory,
  }) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final filename = 'session_$timestamp.json';
      final file = File('${directory.path}/$filename');

      final sessionData = {
        'timestamp': DateTime.now().toIso8601String(),
        'dead_reckoning': drTrajectory.toJson(),
        'slam': slamTrajectory.toJson(),
        'comparison': {
          'dr_distance': drTrajectory.getTotalDistance(),
          'slam_distance': slamTrajectory.getTotalDistance(),
          'dr_points': drTrajectory.positions.length,
          'slam_points': slamTrajectory.positions.length,
        },
      };

      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(sessionData),
      );

      print('Session exported to: ${file.path}');
      return true;
    } catch (e) {
      print('Error exporting session: $e');
      return false;
    }
  }

  /// Load session data from JSON file
  Future<Map<String, dynamic>?> loadSession(String filename) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/$filename');

      if (!await file.exists()) {
        print('File not found: ${file.path}');
        return null;
      }

      final content = await file.readAsString();
      return jsonDecode(content) as Map<String, dynamic>;
    } catch (e) {
      print('Error loading session: $e');
      return null;
    }
  }

  /// List all saved sessions
  Future<List<String>> listSessions() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final files = directory.listSync()
          .where((file) => file.path.endsWith('.json') && file.path.contains('session_'))
          .map((file) => file.path.split('/').last)
          .toList();

      return files;
    } catch (e) {
      print('Error listing sessions: $e');
      return [];
    }
  }
}
