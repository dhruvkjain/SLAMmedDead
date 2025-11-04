# SLAM vs Dead Reckoning Comparison App

A Flutter application that compares Inertial Dead Reckoning (DR) and SLAM-based localization methods for smartphone navigation.

## 🎯 Project Objective

To develop a smartphone application that uses both Inertial Dead Reckoning (DR) and a SLAM-based method for localization, allowing comparison of the two approaches in real-world environments.

## 📱 Features

- **Real-time Motion Tracking**: Uses phone's IMU sensors (accelerometer, gyroscope)
- **Dead Reckoning**: Inertial navigation with drift accumulation demonstration
- **SLAM Integration**: Visual-inertial SLAM using ARKit (iOS) or ARCore (Android)
- **Visual Overlay**: Side-by-side comparison of both trajectories
- **Statistics Panel**: Real-time metrics including distance traveled, position, and confidence
- **Session Logging**: Export trajectory data as JSON for analysis
- **Interactive Visualization**: 2D trajectory plot with zoom and pan capabilities

## 🏗️ Architecture

```
lib/
├── main.dart                 # App entry point
├── models/                   # Data models
│   ├── position.dart        # 3D position with timestamp
│   └── trajectory.dart      # Trajectory collection
├── screens/                 # UI screens
│   ├── home_screen.dart    # Main tracking interface
│   └── settings_screen.dart # Configuration and data export
├── services/                # Business logic
│   ├── dead_reckoning_service.dart  # IMU-based tracking
│   └── slam_service.dart            # AR-based SLAM
├── widgets/                 # Reusable UI components
│   ├── trajectory_visualizer.dart   # 2D path visualization
│   └── stats_panel.dart            # Statistics display
└── utils/                   # Utilities
    └── session_logger.dart  # Data export/import
```

## 🔧 Setup Instructions

### Running the App

```bash
# Check connected devices
flutter devices

# Run on connected device
flutter run

# Run in release mode for better performance
flutter run --release
```

## 📊 Key Concepts Demonstrated

1. **State Estimation**: Using IMU sensors for position estimation
2. **Dead Reckoning Limitations**: Visualization of drift accumulation over time
3. **SLAM Correction**: Environmental anchors for drift correction
4. **Sensor Fusion**: Combining inertial and visual data

## 🎮 Usage Guide

1. **Start Tracking**:
   - Press the green "Start" button
   - Move your device around
   - Both DR and SLAM will track simultaneously

2. **View Trajectories**:
   - Red line: Dead Reckoning path
   - Blue line: SLAM path
   - Green dot: Starting position
   - Colored dots: Current positions

3. **Toggle Views**:
   - Use filter chips to show/hide trajectories
   - Compare drift differences

4. **Export Data**:
   - Go to Settings
   - Tap "Export Session Data"
   - Data saved to device storage as JSON

## 📦 Dependencies

### Core Dependencies
- `sensors_plus`: Access to accelerometer and gyroscope
- `ar_flutter_plugin`: Cross-platform AR support
- `arcore_flutter_plugin`: Android ARCore integration
- `provider`: State management
- `vector_math`: 3D math operations

### UI Dependencies
- `fl_chart`: Data visualization
- `path_provider`: File system access

### Utilities
- `permission_handler`: Runtime permissions
