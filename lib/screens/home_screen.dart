import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/dead_reckoning_service.dart';
import '../services/slam_service.dart';
import '../widgets/trajectory_visualizer.dart';
import '../widgets/stats_panel.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _showDR = true;
  bool _showSLAM = true;

  @override
  void initState() {
    super.initState();
    // Initialize SLAM service
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SLAMService>().initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SLAM vs Dead Reckoning'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Trajectory Visualizer
          Expanded(
            flex: 3,
            child: TrajectoryVisualizer(
              showDeadReckoning: _showDR,
              showSLAM: _showSLAM,
            ),
          ),
          
          // Toggle controls
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilterChip(
                  label: const Text('Dead Reckoning'),
                  selected: _showDR,
                  onSelected: (selected) {
                    setState(() => _showDR = selected);
                  },
                  selectedColor: Colors.red.withOpacity(0.3),
                ),
                const SizedBox(width: 16),
                FilterChip(
                  label: const Text('SLAM'),
                  selected: _showSLAM,
                  onSelected: (selected) {
                    setState(() => _showSLAM = selected);
                  },
                  selectedColor: Colors.blue.withOpacity(0.3),
                ),
              ],
            ),
          ),

          // Stats Panel
          const Expanded(
            flex: 2,
            child: StatsPanel(),
          ),
        ],
      ),
      floatingActionButton: _buildControlButtons(context),
    );
  }

  Widget _buildControlButtons(BuildContext context) {
    final drService = context.watch<DeadReckoningService>();
    final slamService = context.watch<SLAMService>();
    final isTracking = drService.isTracking || slamService.isTracking;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isTracking)
          FloatingActionButton.extended(
            heroTag: 'start',
            onPressed: () => _startTracking(context),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Start'),
            backgroundColor: Colors.green,
          )
        else
          FloatingActionButton.extended(
            heroTag: 'stop',
            onPressed: () => _stopTracking(context),
            icon: const Icon(Icons.stop),
            label: const Text('Stop'),
            backgroundColor: Colors.red,
          ),
        const SizedBox(height: 8),
        FloatingActionButton(
          heroTag: 'reset',
          onPressed: () => _resetTracking(context),
          child: const Icon(Icons.refresh),
          backgroundColor: Colors.orange,
        ),
      ],
    );
  }

  void _startTracking(BuildContext context) {
    context.read<DeadReckoningService>().startTracking();
    context.read<SLAMService>().startTracking();
  }

  void _stopTracking(BuildContext context) {
    context.read<DeadReckoningService>().stopTracking();
    context.read<SLAMService>().stopTracking();
  }

  void _resetTracking(BuildContext context) {
    context.read<DeadReckoningService>().reset();
    context.read<SLAMService>().reset();
  }
}
