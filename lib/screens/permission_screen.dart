import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'onboarding_screen.dart';

class PermissionScreen extends StatefulWidget {
  final bool isFromDrawer;
  const PermissionScreen({super.key, this.isFromDrawer = false});

  @override
  State<PermissionScreen> createState() => _PermissionScreenState();
}

class _PermissionScreenState extends State<PermissionScreen> with WidgetsBindingObserver {
  bool _notificationsGranted = false;
  bool _overlayGranted = false;
  bool _usageGranted = false; 
  bool _accessibilityGranted = false;

  static const platform = MethodChannel('com.mindlock.app/blocker');

  bool _notificationAccessGranted = false;

  bool get _allPermissionsGranted => _notificationsGranted && _overlayGranted && _usageGranted && _accessibilityGranted && _notificationAccessGranted;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkPermissions(); // Re-check when coming back from settings
    }
  }

  Future<void> _checkPermissions() async {
    final notif = await Permission.notification.isGranted;
    final overlay = await Permission.systemAlertWindow.isGranted;
    
    bool usage = false;
    bool accessibility = false;
    bool notifAccess = false;
    try {
      final Map<dynamic, dynamic>? result = await platform.invokeMapMethod<String, dynamic>('checkPermissions');
      if (result != null) {
        usage = result['usage'] as bool? ?? false;
        accessibility = result['accessibility'] as bool? ?? false;
        notifAccess = result['notificationAccess'] as bool? ?? false;
      }
    } on PlatformException catch (e) {
      debugPrint("Failed to check native permissions: $e");
    }

    if (mounted) {
      setState(() {
        _notificationsGranted = notif;
        _overlayGranted = overlay;
        _usageGranted = usage;
        _accessibilityGranted = accessibility;
        _notificationAccessGranted = notifAccess;
      });
    }
  }

  Future<void> _requestNotification() async {
    final status = await Permission.notification.request();
    setState(() {
      _notificationsGranted = status.isGranted;
    });
  }

  Future<void> _requestOverlay() async {
    final status = await Permission.systemAlertWindow.request();
    setState(() {
      _overlayGranted = status.isGranted;
    });
  }

  void _continue() {
    if (widget.isFromDrawer) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const OnboardingScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Required Permissions'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            const Text(
              'MindLock needs these permissions to help you build better digital habits.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView(
                children: [
                  _buildPermissionItem(
                    title: 'Notifications',
                    description: 'To remind you of your focus sessions and challenges.',
                    icon: Icons.notifications,
                    isGranted: _notificationsGranted,
                    onTap: _requestNotification,
                  ),
                  _buildPermissionItem(
                    title: 'Display over other apps',
                    description: 'Required to block distracting apps effectively.',
                    icon: Icons.layers,
                    isGranted: _overlayGranted,
                    onTap: _requestOverlay,
                  ),
                  _buildPermissionItem(
                    title: 'App Usage Access',
                    description: 'To track your screen time and top used apps.',
                    icon: Icons.data_usage,
                    isGranted: _usageGranted,
                    onTap: () async {
                      try {
                        await platform.invokeMethod('requestUsagePermission');
                      } catch (e) {
                        debugPrint("Failed to request usage permission: $e");
                      }
                    },
                  ),
                  _buildPermissionItem(
                    title: 'Accessibility Service',
                    description: 'Required to detect when you open a blocked app.',
                    icon: Icons.accessibility_new,
                    isGranted: _accessibilityGranted,
                    onTap: () async {
                      try {
                        await platform.invokeMethod('requestAccessibilityPermission');
                      } catch (e) {
                        debugPrint("Failed to request accessibility permission: $e");
                      }
                    },
                  ),
                  _buildPermissionItem(
                    title: 'Notification Access',
                    description: 'Required to block notifications from distracting apps.',
                    icon: Icons.notifications_off,
                    isGranted: _notificationAccessGranted,
                    onTap: () async {
                      try {
                        await platform.invokeMethod('requestNotificationAccess');
                      } catch (e) {
                        debugPrint("Failed to request notification access: $e");
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: (widget.isFromDrawer || _allPermissionsGranted) 
                      ? Theme.of(context).colorScheme.primary 
                      : Colors.grey.shade400,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: (widget.isFromDrawer || _allPermissionsGranted) ? _continue : null,
                child: Text(widget.isFromDrawer ? 'Done' : 'Continue', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPermissionItem({
    required String title,
    required String description,
    required IconData icon,
    required bool isGranted,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Icon(icon, size: 32, color: Theme.of(context).colorScheme.primary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Text(description),
        ),
        trailing: isGranted
            ? const Icon(Icons.check_circle, color: Colors.green)
            : ElevatedButton(
                onPressed: onTap,
                child: const Text('Allow'),
              ),
      ),
    );
  }
}
