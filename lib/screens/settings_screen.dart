import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/settings_service.dart';
import '../services/db_service.dart';
import '../utils/constants.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: Consumer<SettingsService>(
        builder: (context, settings, _) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // GPS Settings Section
              _SectionHeader(title: 'GPS Settings', icon: Icons.gps_fixed),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      title: const Text('GPS Accuracy Threshold'),
                      subtitle: Text('Reject points with accuracy worse than ${settings.gpsAccuracyThreshold.toInt()}m'),
                      trailing: SizedBox(
                        width: 150,
                        child: Slider(
                          value: settings.gpsAccuracyThreshold,
                          min: 5,
                          max: 30,
                          divisions: 5,
                          label: '${settings.gpsAccuracyThreshold.toInt()}m',
                          activeColor: AppColors.primary,
                          onChanged: (value) => settings.setGpsAccuracyThreshold(value),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      title: const Text('Min Distance Between Points'),
                      subtitle: Text('${settings.minDistanceBetweenPoints.toInt()} meters'),
                      trailing: SizedBox(
                        width: 150,
                        child: Slider(
                          value: settings.minDistanceBetweenPoints,
                          min: 1,
                          max: 10,
                          divisions: 9,
                          label: '${settings.minDistanceBetweenPoints.toInt()}m',
                          activeColor: AppColors.primary,
                          onChanged: (value) => settings.setMinDistanceBetweenPoints(value),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('Auto Smooth Path'),
                      subtitle: const Text('Reduce GPS jitter with smoothing'),
                      value: settings.autoSmoothPath,
                      activeThumbColor: AppColors.primary,
                      onChanged: (value) => settings.setAutoSmoothPath(value),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('Show Accuracy Indicator'),
                      subtitle: const Text('Display GPS accuracy during scan'),
                      value: settings.showAccuracyIndicator,
                      activeThumbColor: AppColors.primary,
                      onChanged: (value) => settings.setShowAccuracyIndicator(value),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 24),
              
              // Display Settings Section
              _SectionHeader(title: 'Display Settings', icon: Icons.display_settings),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      title: const Text('Area Unit'),
                      subtitle: Text(_getAreaUnitLabel(settings.areaUnit)),
                      trailing: DropdownButton<String>(
                        value: settings.areaUnit,
                        underline: const SizedBox(),
                        items: const [
                          DropdownMenuItem(value: 'auto', child: Text('Auto')),
                          DropdownMenuItem(value: 'm2', child: Text('m²')),
                          DropdownMenuItem(value: 'ha', child: Text('Hectares')),
                          DropdownMenuItem(value: 'acres', child: Text('Acres')),
                        ],
                        onChanged: (value) {
                          if (value != null) settings.setAreaUnit(value);
                        },
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      title: const Text('Temperature Unit'),
                      trailing: SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'celsius', label: Text('°C')),
                          ButtonSegment(value: 'fahrenheit', label: Text('°F')),
                        ],
                        selected: {settings.temperatureUnit},
                        onSelectionChanged: (value) {
                          settings.setTemperatureUnit(value.first);
                        },
                        style: ButtonStyle(
                          backgroundColor: WidgetStateProperty.resolveWith((states) {
                            if (states.contains(WidgetState.selected)) {
                              return AppColors.primary;
                            }
                            return null;
                          }),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 24),
              
              // Data Management Section
              _SectionHeader(title: 'Data Management', icon: Icons.storage),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.delete_outline, color: Colors.red),
                      title: const Text('Clear All Scan History'),
                      subtitle: const Text('Delete all saved scans'),
                      onTap: () => _showClearDataDialog(context),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 24),
              
              // About Section
              _SectionHeader(title: 'About', icon: Icons.info_outline),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      title: const Text('App Version'),
                      trailing: Text(
                        'v${AppConstants.version}',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ),
                    const Divider(height: 1),
                    const ListTile(
                      title: Text('Soil Sense'),
                      subtitle: Text('Smart farming starts here\n100% Offline • No data collection'),
                      isThreeLine: true,
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 32),
            ],
          );
        },
      ),
    );
  }
  
  String _getAreaUnitLabel(String unit) {
    switch (unit) {
      case 'm2':
        return 'Square meters (m²)';
      case 'ha':
        return 'Hectares';
      case 'acres':
        return 'Acres';
      default:
        return 'Auto (m² for small, ha for large)';
    }
  }
  
  void _showClearDataDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Data?'),
        content: const Text(
          'This will permanently delete all your scan history. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              final dbService = context.read<DatabaseService>();
              await dbService.clearAllData();
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('All scan history cleared'),
                    backgroundColor: AppColors.primary,
                  ),
                );
              }
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete All'),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;

  const _SectionHeader({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade700,
          ),
        ),
      ],
    );
  }
}

