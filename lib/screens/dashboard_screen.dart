import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:app_usage/app_usage.dart';
import 'package:installed_apps/installed_apps.dart';
import 'package:installed_apps/app_info.dart';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth_service.dart';
import 'reels_settings_screen.dart';
import 'focus_mode_screen.dart';

class DashboardScreen extends StatefulWidget {
  final Function(int)? onNavigate;
  const DashboardScreen({super.key, this.onNavigate});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<AppUsageInfo> _usageInfos = [];
  final Map<String, AppInfo> _appInfoCache = {};
  int _totalScreenTimeMinutes = 0;
  bool _isLoading = true;
  bool _reelsBlockerEnabled = false;
  static const platform = MethodChannel('com.mindlock.app/blocker');

  @override
  void initState() {
    super.initState();
    _fetchReelsSettings();
    _fetchUsageStats();
  }

  Future<void> _fetchReelsSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _reelsBlockerEnabled = prefs.getBool('reels_blocker_enabled') ?? false;
      });
    }
  }

  Future<void> _fetchUsageStats() async {
    try {
      DateTime endDate = DateTime.now();
      DateTime startDate = DateTime(endDate.year, endDate.month, endDate.day); // From midnight today
      List<AppUsageInfo> infoList = await AppUsage().getAppUsage(startDate, endDate);
      
      // Fetch all non-system apps to filter the usage stats
      final installedApps = await InstalledApps.getInstalledApps(excludeSystemApps: true, withIcon: false);
      final validPackages = installedApps.map((e) => e.packageName).toSet();
      validPackages.remove("com.mindlock.app"); // Exclude our own app

      int totalMinutes = 0;
      List<AppUsageInfo> validInfos = [];

      for (var info in infoList) {
        if (info.usage.inMinutes > 0 && validPackages.contains(info.packageName)) {
          totalMinutes += info.usage.inMinutes;
          validInfos.add(info);
        }
      }
      
      validInfos.sort((a, b) => b.usage.inMinutes.compareTo(a.usage.inMinutes));
      
      // Load top 5 app icons & names
      for (int i = 0; i < validInfos.length && i < 5; i++) {
        String pkg = validInfos[i].packageName;
        try {
          AppInfo? app = await InstalledApps.getAppInfo(pkg);
          if (app != null) {
            _appInfoCache[pkg] = app;
          }
        } catch (e) {
          // Ignore app info fetch errors
        }
      }

      if (mounted) {
        setState(() {
          _usageInfos = validInfos;
          _totalScreenTimeMinutes = totalMinutes;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching usage stats: $e");
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) {
      return 'Good Morning,';
    } else if (hour >= 12 && hour < 17) {
      return 'Good Afternoon,';
    } else if (hour >= 17 && hour < 21) {
      return 'Good Evening,';
    } else {
      return 'Good Night,';
    }
  }

  @override
  Widget build(BuildContext context) {
    final authService = context.watch<AuthService>();
    final userName = authService.currentUser?.displayName ?? 'User';

    // Calculate dynamic values
    int hours = _totalScreenTimeMinutes ~/ 60;
    int minutes = _totalScreenTimeMinutes % 60;
    
    // Dynamic score logic: 100 base score, minus 5 points per hour
    int score = 100 - (hours * 5);
    if (score < 0) score = 0;
    if (score > 100) score = 100;

    double progress = _totalScreenTimeMinutes / (8 * 60); // Assuming 8 hrs is max expected
    if (progress > 1.0) progress = 1.0;

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Greeting & Digital Wellbeing Score
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _getGreeting(),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.grey,
                        ),
                  ),
                  Text(
                    userName,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Column(
                  children: [
                    Text(
                      '$score',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    Text(
                      'Score',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),

          // Screen Time Overview Card with Progress Ring
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Theme.of(context).colorScheme.primary,
                  Theme.of(context).colorScheme.primary.withValues(alpha: 0.7),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.timer, color: Colors.white),
                          SizedBox(width: 8),
                          Text(
                            'Screen Time',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '${hours}h ${minutes}m',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 40,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Total screen time today',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                // Progress Ring
                SizedBox(
                  width: 80,
                  height: 80,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 8,
                        color: Colors.white,
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                      ),
                      Center(
                        child: Text(
                          '${(progress * 100).toInt()}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),


          // Top Used Apps Section
          Text(
            'Top Used Apps',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 16),
          if (_usageInfos.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Text("No app usage data available today."),
            )
          else
            ..._usageInfos.take(5).map((info) {
              final appInfo = _appInfoCache[info.packageName];
              final appName = appInfo?.name ?? info.packageName;
              final timeStr = '${info.usage.inHours}h ${info.usage.inMinutes % 60}m';
              return _buildAppUsageItem(
                context,
                appName,
                info.packageName,
                timeStr,
                appInfo?.icon,
              );
            }),
        ],
      ),
    );
  }

  Widget _buildAppUsageItem(
    BuildContext context,
    String name,
    String category,
    String time,
    Uint8List? iconData,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: iconData != null
                ? Image.memory(iconData, width: 32, height: 32)
                : Icon(
                    Icons.android,
                    color: Theme.of(context).colorScheme.onSecondaryContainer,
                  ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                Text(
                  category,
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          ),
          Text(
            time,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ],
      ),
    );
  }


}
