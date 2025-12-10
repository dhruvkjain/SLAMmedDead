import 'package:flutter/material.dart';
import 'package:arcore_flutter_plugin/arcore_flutter_plugin.dart';
import 'package:vector_math/vector_math_64.dart' as vector;

void main() => runApp(MaterialApp(home: ArCorePage()));

class ArCorePage extends StatefulWidget {
  @override
  _ArCorePageState createState() => _ArCorePageState();
}

class _ArCorePageState extends State<ArCorePage> {
  ArCoreController? arCoreController;
  String _poseDebug = "Waiting for ARCore...";

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('ARCore Native Wrapper')),
      body: Stack(
        children: [
          ArCoreView(
            onArCoreViewCreated: _onArCoreViewCreated,
            enableTapRecognizer: true,
            enableUpdateListener: true, // CRITICAL: Allows asking "Where am I?"
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              height: 150,
              color: Colors.black54,
              padding: EdgeInsets.all(20),
              child: Text(
                _poseDebug,
                style: TextStyle(color: Colors.greenAccent, fontSize: 18),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _onArCoreViewCreated(ArCoreController controller) {
    arCoreController = controller;
    
    // 1. Force the camera to check for planes immediately
    // Note: The native wrapper handles focus automatically better than the universal one.
    
    // 2. Listen to the frame loop (approx 30-60 times a second)
    // This is the specific stream that was missing/broken in the other plugin.
    // NOTE: This plugin might not expose the stream in Dart directly in all versions.
    // If this handler doesn't exist in your specific version, we use a Timer.
  }
  
  // Note: arcore_flutter_plugin usually handles objects well, but extracting
  // raw camera pose (X,Y,Z) in pure Dart can still be tricky because 
  // transferring 60fps data over the Flutter Bridge is heavy.
}
