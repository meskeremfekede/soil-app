import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:permission_handler/permission_handler.dart';

enum GpsStatus { disabled, noPermission, ready, tracking }
enum TrackingMode { continuous, manual }

class GpsService extends ChangeNotifier {
  GpsStatus _status = GpsStatus.disabled;
  LatLng? _currentLocation;
  double? _currentAccuracy;
  final List<LatLng> _trackPoints = [];
  final List<LatLng> _rawPoints = []; // For smoothing
  StreamSubscription<Position>? _positionStream;
  bool _isTracking = false;
  TrackingMode _trackingMode = TrackingMode.continuous;
  
  // Accuracy settings
  static const double maxAccuracyThreshold = 15.0; // meters - reject points worse than this
  static const double goodAccuracyThreshold = 5.0; // meters - ideal accuracy
  static const double minDistanceBetweenPoints = 2.0; // meters

  GpsStatus get status => _status;
  LatLng? get currentLocation => _currentLocation;
  double? get currentAccuracy => _currentAccuracy;
  List<LatLng> get trackPoints => List.unmodifiable(_trackPoints);
  bool get isTracking => _isTracking;
  int get pointCount => _trackPoints.length;
  TrackingMode get trackingMode => _trackingMode;
  
  void setTrackingMode(TrackingMode mode) {
    _trackingMode = mode;
    notifyListeners();
  }

  /// Initialize GPS and check permissions
  Future<bool> initialize() async {
    try {
      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _status = GpsStatus.disabled;
        notifyListeners();
        return false;
      }

      // Check permissions
      var permission = await Permission.location.status;
      if (permission.isDenied) {
        permission = await Permission.location.request();
      }

      if (permission.isPermanentlyDenied) {
        _status = GpsStatus.noPermission;
        notifyListeners();
        return false;
      }

      if (permission.isGranted) {
        _status = GpsStatus.ready;
        await _getCurrentLocation();
        notifyListeners();
        return true;
      }

      _status = GpsStatus.noPermission;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('GPS initialization error: $e');
      _status = GpsStatus.disabled;
      notifyListeners();
      return false;
    }
  }

  /// Get current location once
  Future<LatLng?> _getCurrentLocation() async {
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      _currentLocation = LatLng(position.latitude, position.longitude);
      notifyListeners();
      return _currentLocation;
    } catch (e) {
      debugPrint('Error getting current location: $e');
      return null;
    }
  }

  /// Start tracking GPS points for field mapping
  Future<void> startTracking() async {
    if (_isTracking) return;

    _trackPoints.clear();
    _rawPoints.clear();
    _isTracking = true;
    _status = GpsStatus.tracking;
    notifyListeners();

    const locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 1, // Get frequent updates, we'll filter ourselves
    );

    _positionStream = Geolocator.getPositionStream(
      locationSettings: locationSettings,
    ).listen(
      (Position position) {
        _currentLocation = LatLng(position.latitude, position.longitude);
        _currentAccuracy = position.accuracy;
        
        // In manual mode, only update current location display
        if (_trackingMode == TrackingMode.manual) {
          notifyListeners();
          return;
        }
        
        // Filter by accuracy - reject poor GPS readings
        if (position.accuracy > maxAccuracyThreshold) {
          debugPrint('GPS Point rejected - accuracy too low: ${position.accuracy}m');
          notifyListeners();
          return;
        }
        
        final newPoint = LatLng(position.latitude, position.longitude);
        
        // Only add if significantly different from last point
        if (_trackPoints.isEmpty || _shouldAddPoint(newPoint)) {
          _rawPoints.add(newPoint);
          
          // Apply smoothing if we have enough points
          if (_rawPoints.length >= 3) {
            final smoothed = _smoothPoint(_rawPoints.length - 2);
            if (_trackPoints.length >= _rawPoints.length - 1) {
              _trackPoints[_trackPoints.length - 1] = smoothed;
            }
          }
          
          _trackPoints.add(newPoint);
          notifyListeners();
          debugPrint('GPS Point ${_trackPoints.length}: ${newPoint.latitude}, ${newPoint.longitude} (accuracy: ${position.accuracy}m)');
        }
      },
      onError: (e) {
        debugPrint('GPS stream error: $e');
      },
    );
  }
  
  /// Add a point manually (for manual corner marking mode)
  void markCorner() {
    if (_currentLocation != null && _currentAccuracy != null) {
      if (_currentAccuracy! <= maxAccuracyThreshold) {
        _trackPoints.add(_currentLocation!);
        notifyListeners();
        debugPrint('Manual corner marked: ${_currentLocation!.latitude}, ${_currentLocation!.longitude}');
      }
    }
  }
  
  /// Smooth a point using weighted average of neighbors
  LatLng _smoothPoint(int index) {
    if (index <= 0 || index >= _rawPoints.length - 1) {
      return _rawPoints[index];
    }
    
    final prev = _rawPoints[index - 1];
    final curr = _rawPoints[index];
    final next = _rawPoints[index + 1];
    
    // Weighted average: current point gets more weight
    return LatLng(
      (prev.latitude + curr.latitude * 2 + next.latitude) / 4,
      (prev.longitude + curr.longitude * 2 + next.longitude) / 4,
    );
  }

  /// Check if new point should be added (minimum distance check)
  bool _shouldAddPoint(LatLng newPoint) {
    if (_trackPoints.isEmpty) return true;
    
    final lastPoint = _trackPoints.last;
    const distance = Distance();
    final meters = distance.as(LengthUnit.Meter, lastPoint, newPoint);
    
    return meters >= minDistanceBetweenPoints;
  }
  
  /// Get smoothed track points for final calculation
  List<LatLng> getSmoothedTrack() {
    if (_trackPoints.length < 5) return List.from(_trackPoints);
    
    final smoothed = <LatLng>[];
    smoothed.add(_trackPoints.first); // Keep first point
    
    for (int i = 1; i < _trackPoints.length - 1; i++) {
      final prev = _trackPoints[i - 1];
      final curr = _trackPoints[i];
      final next = _trackPoints[i + 1];
      
      smoothed.add(LatLng(
        (prev.latitude + curr.latitude * 2 + next.latitude) / 4,
        (prev.longitude + curr.longitude * 2 + next.longitude) / 4,
      ));
    }
    
    smoothed.add(_trackPoints.last); // Keep last point
    return smoothed;
  }

  /// Stop tracking and close polygon
  Future<List<LatLng>> stopTracking() async {
    _isTracking = false;
    _status = GpsStatus.ready;
    
    await _positionStream?.cancel();
    _positionStream = null;

    // Auto-close polygon by adding first point at end if needed
    if (_trackPoints.length >= 3) {
      // The polygon will be closed in calculations
    }

    notifyListeners();
    return List.from(_trackPoints);
  }

  /// Clear all tracked points
  void clearTrack() {
    _trackPoints.clear();
    notifyListeners();
  }

  /// Add a manual point (for testing)
  void addManualPoint(LatLng point) {
    _trackPoints.add(point);
    _currentLocation = point;
    notifyListeners();
  }

  @override
  void dispose() {
    _positionStream?.cancel();
    super.dispose();
  }
}