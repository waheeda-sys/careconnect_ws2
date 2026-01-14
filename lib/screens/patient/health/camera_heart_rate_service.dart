import 'dart:async';
import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';
import 'heart_rate_detector.dart';

class CameraHeartRateService {
  CameraController? _cameraController;
  HeartRateDetector? _heartRateDetector;
  bool _isMeasuringHeartRate = false;
  int _heartRate = 0;
  double _signalQuality = 0.0;
  DateTime? _measurementStartTime;
  StreamSubscription<CameraImage>? _imageStreamSubscription;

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

  Future<void> initializeCamera() async {
    try {
      final cameras = await availableCameras();
      final camera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      _cameraController = CameraController(
        camera,
        ResolutionPreset.low,
        enableAudio: false,
      );

      await _cameraController!.initialize();
    } catch (e) {
      print('Error initializing camera: $e');
    }
  }

  Future<void> startHeartRateMeasurement({
    Function(int)? onHeartRateUpdate,
    Function(int, bool)? onMeasurementComplete,
  }) async {
    _onHeartRateUpdate = onHeartRateUpdate;
    _onMeasurementComplete = onMeasurementComplete;

    final cameraStatus = await Permission.camera.request();
    
    if (!cameraStatus.isGranted) {
      _onMeasurementComplete?.call(0, false);
      return;
    }

    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      _onMeasurementComplete?.call(0, false);
      return;
    }

    _heartRateDetector?.reset();
    
    _isMeasuringHeartRate = true;
    _heartRate = 0;
    _signalQuality = 0.0;
    _measurementStartTime = DateTime.now();

    // Turn on flashlight
    await _cameraController!.setFlashMode(FlashMode.torch);

    // Start listening to camera frames
    _imageStreamSubscription = _cameraController!.startImageStream(_processCameraImage)
        as StreamSubscription<CameraImage>?;
  }

  void _processCameraImage(CameraImage image) {
    if (!_isMeasuringHeartRate || _heartRateDetector == null) return;

    try {
      _heartRateDetector!.addFrame(image, DateTime.now());

      _signalQuality = _heartRateDetector!.getSignalQuality();

      if (_heartRateDetector!.hasEnoughData()) {
        int? newHeartRate = _heartRateDetector!.calculateHeartRate();
        if (newHeartRate != null && newHeartRate != _heartRate) {
          _heartRate = newHeartRate;
          _onHeartRateUpdate?.call(_heartRate);
        }
      }

      // Auto-stop after 30 seconds
      final elapsed = DateTime.now().difference(_measurementStartTime!);
      if (elapsed.inSeconds >= 30) {
        stopHeartRateMeasurement();
      }
    } catch (e) {
      print('Error processing camera image: $e');
    }
  }

  Future<void> stopHeartRateMeasurement() async {
    _imageStreamSubscription?.cancel();
    
    if (_cameraController != null) {
      await _cameraController!.setFlashMode(FlashMode.off);
    }

    _isMeasuringHeartRate = false;
    
    final success = _heartRate > 0;
    _onMeasurementComplete?.call(_heartRate, success);
    
    // Reset callbacks
    _onHeartRateUpdate = null;
    _onMeasurementComplete = null;
  }

  void dispose() {
    stopHeartRateMeasurement();
    _cameraController?.dispose();
    _imageStreamSubscription?.cancel();
  }
}