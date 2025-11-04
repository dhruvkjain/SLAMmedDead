# Dead Reckoning 3D - User Guide

## 🎯 Quick Start

### 1. Launch the App
- Open the app to see the main tracking screen
- You'll see a 3D visualization area at the top and statistics at the bottom

### 2. Start Tracking
1. Tap the green **"Start Tracking"** button at the bottom
2. Keep your device still and flat during the 2-second calibration
3. Wait for the calibration to complete (progress bar will show 100%)
4. Start moving! The app will now track your movement in 3D

### 3. During Tracking
- The red line shows your path in 3D space
- Green circle = starting position
- Red circle = current position
- Watch real-time statistics update:
  - Distance traveled
  - Current speed
  - Steps counted
  - X, Y, Z coordinates
  - Movement quality

### 4. Stop Tracking
- Tap the red **"Stop Tracking"** button
- View your total distance in the notification

### 5. Reset
- Tap the orange **"Reset"** button to clear all data
- Confirm the action in the dialog

## 📊 Understanding the Statistics

### Primary Metrics
- **Distance**: Total distance traveled in meters
- **Speed**: Current speed in meters per second
- **Steps**: Number of steps detected

### Position & Velocity
- **X, Y, Z Position**: Your 3D coordinates relative to start
- **Vel X, Y**: Velocity components in X and Y directions
- **Heading**: Direction you're facing in degrees

### Quality Indicators
- **Movement Quality**: Shows how smooth your movement is (0-100%)
  - 🟢 Green (>80%): Excellent tracking
  - 🟠 Orange (60-80%): Good tracking
  - 🔴 Red (<60%): Poor tracking - move more smoothly

## 🎮 3D Visualization Controls

### Gestures
- **Pinch**: Zoom in/out
- **Drag (one finger)**: Pan the view
- **Drag (two fingers)**: Rotate the 3D view

### Toolbar Controls
- **View Mode Menu** 📐: Switch between Perspective, Top-Down, or Side view
- **2D/3D Toggle** 🎲: Switch between 2D and 3D visualization
- **Reset View** 🔄: Reset camera to default position

### View Modes
1. **Perspective** (default): Full 3D view with depth
2. **Top-Down**: Bird's eye view from above
3. **Side View**: Profile view from the side

## 💡 Tips for Best Results

### Before Starting
✅ Place your device on a flat, stable surface during calibration
✅ Ensure your device is not moving at all
✅ Wait for calibration to complete 100%

### During Tracking
✅ Move slowly and smoothly
✅ Hold your device steady
✅ Avoid sudden jerky movements
✅ Try to maintain consistent walking pace
✅ Keep the device in the same orientation

### What to Avoid
❌ Don't shake the device
❌ Avoid rapid direction changes
❌ Don't rotate the device unnecessarily
❌ Avoid starting from unstable positions

## 🔍 Understanding Accuracy

### Factors Affecting Accuracy
1. **Calibration Quality**: Better calibration = better tracking
2. **Movement Smoothness**: Smooth movements track better
3. **Device Quality**: Better IMU sensors = better accuracy
4. **Time Duration**: Accuracy decreases over time (drift)
5. **Movement Type**: Walking tracks better than running

### Expected Accuracy
- **Short Duration** (<1 min): Very good
- **Medium Duration** (1-3 min): Good
- **Long Duration** (>3 min): Fair (drift accumulates)

### When to Reset
- If the trajectory looks incorrect
- If the quality indicator is consistently low
- After long tracking sessions
- If the device was moved during calibration

## 📱 Interface Guide

### Top Section - 3D Visualization
- Shows your movement path in 3D space
- Use gestures to interact
- Legend in bottom-left corner
- Controls guide in top-right corner

### Bottom Section - Statistics
- Real-time metrics update
- Color-coded cards for easy reading
- Quality indicator shows tracking confidence

### Bottom Controls
- **Reset Button** (Orange): Clear all tracking data
- **Start/Stop Button** (Green/Red): Control tracking
- Always visible and accessible

## ❓ FAQ

### Q: Why do I need to calibrate?
A: Calibration removes sensor bias and ensures accurate starting position.

### Q: How long should I track?
A: Best results under 2-3 minutes. Longer durations accumulate drift.

### Q: Why is my path drifting?
A: This is normal for dead reckoning. It's caused by accumulated sensor errors over time.

### Q: Can I use this without GPS?
A: Yes! That's the point - it works entirely with device sensors, no GPS needed.

### Q: What do the steps mean?
A: The app detects your footsteps using accelerometer data.

### Q: Why is quality dropping?
A: Sudden movements reduce quality. Move more smoothly for better tracking.

### Q: What's the red/blue path?
A: Red = Dead Reckoning path (IMU sensors). Blue = SLAM (not yet implemented).

## 🎓 Technical Details

### Sensors Used
1. **Accelerometer**: Measures linear acceleration (movement)
2. **Gyroscope**: Measures angular velocity (rotation)
3. **Magnetometer**: Provides heading reference

### How It Works
1. Sensors measure movement and rotation
2. Algorithms integrate acceleration to get velocity
3. Velocity is integrated to get position
4. Rotation is tracked separately
5. All combined to create 3D trajectory

### Limitations
- No absolute positioning (only relative to start)
- Drift accumulates over time
- Accuracy depends on sensor quality
- Requires smooth movement for best results

## 🆘 Troubleshooting

### Calibration Never Completes
- Device might be moving - place on stable surface
- Restart the app and try again

### Path Looks Wrong
- Tap Reset and recalibrate
- Ensure smooth movements
- Check device sensor functionality

### Low Quality Score
- Move more smoothly
- Avoid sudden accelerations
- Hold device steadily

### App Crashes
- Clear app data and restart
- Check for app updates
- Report bug with details

## 📞 Support

For issues or questions:
1. Check this guide first
2. Review the IMPROVEMENTS.md file
3. Check the info dialog in the app (? icon)
4. Report issues on GitHub

## 🎉 Pro Tips

1. **Practice First**: Do a few test runs to understand behavior
2. **Smooth Walking**: Best accuracy with steady walking pace
3. **Short Sessions**: Keep tracking under 2-3 minutes
4. **Good Calibration**: Take time for proper calibration
5. **Reset Often**: Don't hesitate to reset if things look off
6. **Watch Quality**: Keep an eye on the quality indicator
7. **Explore Views**: Try different view modes to understand your path better

---

Enjoy tracking your movements in 3D! 🚀
