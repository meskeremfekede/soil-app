import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class SettingsService extends ChangeNotifier {
  Database? _db;
  
  // GPS Settings
  double _gpsAccuracyThreshold = 15.0;
  double _minDistanceBetweenPoints = 2.0;
  
  // Display Settings
  String _areaUnit = 'auto'; // 'auto', 'm2', 'ha', 'acres'
  String _temperatureUnit = 'celsius'; // 'celsius', 'fahrenheit'
  bool _darkMode = false;
  
  // Scan Settings
  bool _autoSmoothPath = true;
  bool _showAccuracyIndicator = true;
  
  // Getters
  double get gpsAccuracyThreshold => _gpsAccuracyThreshold;
  double get minDistanceBetweenPoints => _minDistanceBetweenPoints;
  String get areaUnit => _areaUnit;
  String get temperatureUnit => _temperatureUnit;
  bool get darkMode => _darkMode;
  bool get autoSmoothPath => _autoSmoothPath;
  bool get showAccuracyIndicator => _showAccuracyIndicator;
  
  Future<void> initialize() async {
    final dbPath = await getDatabasesPath();
    _db = await openDatabase(
      join(dbPath, 'settings.db'),
      onCreate: (db, version) {
        return db.execute('''
          CREATE TABLE settings(
            key TEXT PRIMARY KEY,
            value TEXT
          )
        ''');
      },
      version: 1,
    );
    await _loadSettings();
  }
  
  Future<void> _loadSettings() async {
    if (_db == null) return;
    
    final results = await _db!.query('settings');
    for (final row in results) {
      final key = row['key'] as String;
      final value = row['value'] as String;
      
      switch (key) {
        case 'gpsAccuracyThreshold':
          _gpsAccuracyThreshold = double.tryParse(value) ?? 15.0;
        case 'minDistanceBetweenPoints':
          _minDistanceBetweenPoints = double.tryParse(value) ?? 2.0;
        case 'areaUnit':
          _areaUnit = value;
        case 'temperatureUnit':
          _temperatureUnit = value;
        case 'darkMode':
          _darkMode = value == 'true';
        case 'autoSmoothPath':
          _autoSmoothPath = value == 'true';
        case 'showAccuracyIndicator':
          _showAccuracyIndicator = value == 'true';
      }
    }
    notifyListeners();
  }
  
  Future<void> _saveSetting(String key, String value) async {
    if (_db == null) return;
    await _db!.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
  
  // Setters
  Future<void> setGpsAccuracyThreshold(double value) async {
    _gpsAccuracyThreshold = value;
    await _saveSetting('gpsAccuracyThreshold', value.toString());
    notifyListeners();
  }
  
  Future<void> setMinDistanceBetweenPoints(double value) async {
    _minDistanceBetweenPoints = value;
    await _saveSetting('minDistanceBetweenPoints', value.toString());
    notifyListeners();
  }
  
  Future<void> setAreaUnit(String value) async {
    _areaUnit = value;
    await _saveSetting('areaUnit', value);
    notifyListeners();
  }
  
  Future<void> setTemperatureUnit(String value) async {
    _temperatureUnit = value;
    await _saveSetting('temperatureUnit', value);
    notifyListeners();
  }
  
  Future<void> setDarkMode(bool value) async {
    _darkMode = value;
    await _saveSetting('darkMode', value.toString());
    notifyListeners();
  }
  
  Future<void> setAutoSmoothPath(bool value) async {
    _autoSmoothPath = value;
    await _saveSetting('autoSmoothPath', value.toString());
    notifyListeners();
  }
  
  Future<void> setShowAccuracyIndicator(bool value) async {
    _showAccuracyIndicator = value;
    await _saveSetting('showAccuracyIndicator', value.toString());
    notifyListeners();
  }
  
  // Helper methods
  String formatArea(double m2) {
    switch (_areaUnit) {
      case 'm2':
        return '${m2.toStringAsFixed(0)} m²';
      case 'ha':
        return '${(m2 / 10000).toStringAsFixed(3)} ha';
      case 'acres':
        return '${(m2 / 4046.86).toStringAsFixed(3)} acres';
      default: // auto
        if (m2 < 10000) {
          return '${m2.toStringAsFixed(0)} m²';
        } else {
          return '${(m2 / 10000).toStringAsFixed(3)} ha';
        }
    }
  }
  
  String formatTemperature(double celsius) {
    if (_temperatureUnit == 'fahrenheit') {
      final f = celsius * 9 / 5 + 32;
      return '${f.toStringAsFixed(0)}°F';
    }
    return '${celsius.toStringAsFixed(0)}°C';
  }
}

