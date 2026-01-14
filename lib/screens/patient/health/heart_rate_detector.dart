import 'dart:math';
import 'package:camera/camera.dart';

class HeartRateDetector {
  static const int SAMPLE_RATE = 30; // FPS
  static const int BUFFER_SIZE = 150; // 5 seconds of data
  static const double MIN_FREQUENCY = 0.7; // 42 BPM
  static const double MAX_FREQUENCY = 3.0; // 180 BPM

  final List<double> _redValues = [];
  final List<int> _timestamps = [];
  int _frameCount = 0;

  // Add a new camera frame for analysis
  void addFrame(CameraImage image, DateTime timestamp) {
    try {
      // Only process every 3rd frame to reduce CPU load
      _frameCount++;
      if (_frameCount % 3 != 0) return;

      double red = 0;
      int pixelCount = 0;

      // Sample center region (finger placement area)
      int centerX = image.width ~/ 2;
      int centerY = image.height ~/ 2;
      int sampleSize = 50; // Small fixed sample size

      int startX = max(0, centerX - sampleSize ~/ 2);
      int endX = min(image.width, centerX + sampleSize ~/ 2);
      int startY = max(0, centerY - sampleSize ~/ 2);
      int endY = min(image.height, centerY + sampleSize ~/ 2);

      // Process YUV420 format (most common)
      if (image.format.group == ImageFormatGroup.yuv420) {
        // Sample every 4th pixel for speed
        for (int y = startY; y < endY; y += 4) {
          for (int x = startX; x < endX; x += 4) {
            try {
              final int pixelIndex = y * image.planes[0].bytesPerRow + x;
              if (pixelIndex < image.planes[0].bytes.length) {
                final yValue = image.planes[0].bytes[pixelIndex];
                
                // Simple red extraction from Y channel
                // Red increases brightness in Y channel
                red += yValue.toDouble();
                pixelCount++;
              }
            } catch (e) {
              continue;
            }
          }
        }
      }
      // Process BGRA format (iOS)
      else if (image.format.group == ImageFormatGroup.bgra8888) {
        for (int y = startY; y < endY; y += 4) {
          for (int x = startX; x < endX; x += 4) {
            try {
              final int pixelIndex = (y * image.planes[0].bytesPerRow + x * 4);
              if (pixelIndex + 2 < image.planes[0].bytes.length) {
                red += image.planes[0].bytes[pixelIndex + 2].toDouble();
                pixelCount++;
              }
            } catch (e) {
              continue;
            }
          }
        }
      }

      if (pixelCount > 0) {
        red /= pixelCount;
        
        _redValues.add(red);
        _timestamps.add(timestamp.millisecondsSinceEpoch);

        // Keep buffer size limited
        if (_redValues.length > BUFFER_SIZE) {
          _redValues.removeAt(0);
          _timestamps.removeAt(0);
        }
      }
    } catch (e) {
      print('Error processing frame: $e');
    }
  }

  // Calculate heart rate using peak detection
  int? calculateHeartRate() {
    if (_redValues.length < 60) { // Need at least 2 seconds
      return null;
    }

    try {
      // Use simple peak detection method (more reliable than FFT)
      List<double> signal = List.from(_redValues);
      
      // Remove DC component
      double mean = signal.reduce((a, b) => a + b) / signal.length;
      signal = signal.map((x) => x - mean).toList();
      
      // Find peaks
      List<int> peaks = [];
      double threshold = _calculateThreshold(signal);
      
      for (int i = 1; i < signal.length - 1; i++) {
        if (signal[i] > threshold &&
            signal[i] > signal[i - 1] &&
            signal[i] > signal[i + 1]) {
          peaks.add(i);
        }
      }
      
      if (peaks.length < 3) return null;
      
      // Calculate average time between peaks
      List<int> intervals = [];
      for (int i = 1; i < peaks.length; i++) {
        intervals.add(_timestamps[peaks[i]] - _timestamps[peaks[i - 1]]);
      }
      
      if (intervals.isEmpty) return null;
      
      // Calculate median interval (more robust than mean)
      intervals.sort();
      int medianInterval = intervals[intervals.length ~/ 2];
      
      // Convert to BPM
      double bpm = 60000.0 / medianInterval;
      
      // Validate range
      if (bpm < 40 || bpm > 200) return null;
      
      return bpm.round();
    } catch (e) {
      print('Error calculating heart rate: $e');
      return null;
    }
  }

  double _calculateThreshold(List<double> signal) {
    // Calculate standard deviation
    double mean = signal.reduce((a, b) => a + b) / signal.length;
    double variance = signal.map((x) => pow(x - mean, 2)).reduce((a, b) => a + b) / signal.length;
    double stdDev = sqrt(variance);
    
    // Threshold is mean + 0.5 * standard deviation
    return mean + 0.5 * stdDev;
  }

  // Get signal quality (0-1)
  double getSignalQuality() {
    if (_redValues.length < 30) return 0.0;
    
    try {
      // Calculate signal-to-noise ratio
      List<double> recentValues = _redValues.sublist(max(0, _redValues.length - 30));
      
      double mean = recentValues.reduce((a, b) => a + b) / recentValues.length;
      double variance = recentValues.map((x) => pow(x - mean, 2)).reduce((a, b) => a + b) / recentValues.length;
      double stdDev = sqrt(variance);
      
      // Good signal has moderate variance (finger is covering camera properly)
      // Too low = finger not covering, too high = too much movement
      double quality = 0.0;
      
      if (stdDev > 5 && stdDev < 50) {
        quality = min(stdDev / 30.0, 1.0);
      }
      
      // Also check if brightness is reasonable (flash is working)
      if (mean < 50) quality *= 0.5; // Too dark
      if (mean > 250) quality *= 0.5; // Too bright (no finger)
      
      return quality.clamp(0.0, 1.0);
    } catch (e) {
      return 0.0;
    }
  }

  // Clear all data
  void reset() {
    _redValues.clear();
    _timestamps.clear();
    _frameCount = 0;
  }

  // Check if we have enough data
  bool hasEnoughData() {
    return _redValues.length >= 60; // At least 2 seconds
  }
}