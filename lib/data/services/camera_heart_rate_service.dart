import 'dart:async';
import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../screens/patient/health/heart_rate_detector.dart';

class CameraHeartRateService {
  CameraController? _cameraController;
  HeartRateDetector _heartRateDetector = HeartRateDetector();
  bool _isMeasuringHeartRate = false;
  int _heartRate = 0;
  double _signalQuality = 0.0;
  DateTime? _measurementStartTime;
  Timer? _updateTimer;

  // Callbacks
  Function(int)? _onHeartRateUpdate;
  Function(int, bool)? _onMeasurementComplete;

  // Getters
  bool get isMeasuringHeartRate => _isMeasuringHeartRate;
  int get heartRate => _heartRate;
  double get signalQuality => _signalQuality;

  set heartRateDetector(HeartRateDetector detector) {
    _heartRateDetector = detector;
  }

  Future<bool> initializeCamera() async {
    try {
      // Request camera permission first
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        print('Camera permission denied');
        return false;
      }

      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        print('No cameras available');
        return false;
      }

      final camera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      _cameraController = CameraController(
        camera,
        ResolutionPreset.low,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420, // Explicitly set format
      );

      await _cameraController!.initialize();
      
      // Check if flash is available
      if (!_cameraController!.value.isInitialized) {
        print('Camera failed to initialize');
        return false;
      }

      print('Camera initialized successfully');
      return true;
    } catch (e) {
      print('Error initializing camera: $e');
      return false;
    }
  }

  Future<void> startHeartRateMeasurement({
    Function(int)? onHeartRateUpdate,
    Function(int, bool)? onMeasurementComplete,
  }) async {
    print('Starting heart rate measurement...');
    
    _onHeartRateUpdate = onHeartRateUpdate;
    _onMeasurementComplete = onMeasurementComplete;

    // Initialize camera if not already initialized
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      final success = await initializeCamera();
      if (!success) {
        _onMeasurementComplete?.call(0, false);
        return;
      }
    }

    _heartRateDetector.reset();
    
    _isMeasuringHeartRate = true;
    _heartRate = 0;
    _signalQuality = 0.0;
    _measurementStartTime = DateTime.now();

    try {
      // Turn on flashlight
      await _cameraController!.setFlashMode(FlashMode.torch);
      print('Flash enabled');

      // Start image stream
      await _cameraController!.startImageStream((CameraImage image) {
        if (_isMeasuringHeartRate) {
          _processCameraImage(image);
        }
      });

      // Start periodic update timer
      _updateTimer = Timer.periodic(const Duration(milliseconds: 500), (timer) {
        _updateHeartRate();
      });

      print('Image stream started');
    } catch (e) {
      print('Error starting measurement: $e');
      _onMeasurementComplete?.call(0, false);
      stopHeartRateMeasurement();
    }
  }

  void _processCameraImage(CameraImage image) {
    try {
      _heartRateDetector.addFrame(image, DateTime.now());
      _signalQuality = _heartRateDetector.getSignalQuality();
    } catch (e) {
      print('Error processing image: $e');
    }
  }

  void _updateHeartRate() {
    if (!_isMeasuringHeartRate) return;

    try {
      // Check if enough time has passed
      final elapsed = DateTime.now().difference(_measurementStartTime!);
      
      if (_heartRateDetector.hasEnoughData()) {
        int? newHeartRate = _heartRateDetector.calculateHeartRate();
        
        if (newHeartRate != null && newHeartRate > 0) {
          _heartRate = newHeartRate;
          _onHeartRateUpdate?.call(_heartRate);
          print('Heart rate updated: $_heartRate BPM');
        }
      }

      // Auto-stop after 15 seconds
      if (elapsed.inSeconds >= 15) {
        print('Measurement timeout');
        stopHeartRateMeasurement();
      }
    } catch (e) {
      print('Error updating heart rate: $e');
    }
  }

  Future<void> stopHeartRateMeasurement() async {
    print('Stopping heart rate measurement...');
    
    _updateTimer?.cancel();
    _updateTimer = null;
    
    if (_cameraController != null && _cameraController!.value.isStreamingImages) {
      try {
        await _cameraController!.stopImageStream();
        await _cameraController!.setFlashMode(FlashMode.off);
      } catch (e) {
        print('Error stopping stream: $e');
      }
    }

    _isMeasuringHeartRate = false;
    
    final success = _heartRate > 40 && _heartRate < 200;
    _onMeasurementComplete?.call(_heartRate, success);
    
    print('Measurement stopped. Final HR: $_heartRate, Success: $success');
    
    // Reset callbacks
    _onHeartRateUpdate = null;
    _onMeasurementComplete = null;
  }

  void dispose() {
    _updateTimer?.cancel();
    stopHeartRateMeasurement();
    _cameraController?.dispose();
  }
}
