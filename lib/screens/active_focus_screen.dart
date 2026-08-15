import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:async';
import '../main.dart'; // for MainLayout

class ActiveFocusScreen extends StatefulWidget {
  final DateTime endTime;
  const ActiveFocusScreen({super.key, required this.endTime});

  @override
  State<ActiveFocusScreen> createState() => _ActiveFocusScreenState();
}

class _ActiveFocusScreenState extends State<ActiveFocusScreen> {
  late Timer _timer;
  Duration _remaining = Duration.zero;
  static const platform = MethodChannel('com.mindlock.app/blocker');

  @override
  void initState() {
    super.initState();
    _calculateRemaining();
    
    // Send strict focus mode time to Kotlin Accessibility Service
    try {
      platform.invokeMethod('setFocusEndTime', {'endTimeMillis': widget.endTime.millisecondsSinceEpoch});
    } catch (e) {
      debugPrint("Failed to set strict focus time: $e");
    }

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _calculateRemaining();
    });
  }

  void _calculateRemaining() {
    final now = DateTime.now();
    if (widget.endTime.isAfter(now)) {
      setState(() {
        _remaining = widget.endTime.difference(now);
      });
    } else {
      _timer.cancel();
      _finishFocus();
    }
  }

  Future<void> _finishFocus() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('focus_end_time');
    
    // Increment completed sessions for the challenges screen
    int currentSessions = prefs.getInt('completed_focus_sessions') ?? 0;
    await prefs.setInt('completed_focus_sessions', currentSessions + 1);
    
    // Clear strict focus mode in Kotlin
    try {
      platform.invokeMethod('setFocusEndTime', {'endTimeMillis': 0});
    } catch (e) {
      debugPrint("Failed to clear strict focus time: $e");
    }

    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const AuthWrapper(hasSeenOnboarding: true)),
        (route) => false,
      );
    }
  }

  Future<void> _emergencyCall() async {
    final Uri url = Uri.parse('tel:911');
    if (await canLaunchUrl(url)) {
      // Temporarily stop Screen Pinning so the dialer can open
      try {
        await platform.invokeMethod('stopStrictKiosk');
      } catch (e) {
        debugPrint("Failed to stop strict kiosk: $e");
      }
      await launchUrl(url);
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    String twoDigitMinutes = twoDigits(duration.inMinutes.remainder(60));
    String twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    return "${twoDigits(duration.inHours)}:$twoDigitMinutes:$twoDigitSeconds";
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF1E1E1E), // Strictly dark
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.lock_clock,
                  size: 100,
                  color: Colors.redAccent,
                ),
                const SizedBox(height: 32),
                Text(
                  'Focus Mode Active',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Do not close this app. Stay focused.',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 48),
                Text(
                  _formatDuration(_remaining),
                  style: const TextStyle(
                    fontSize: 64,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 64),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.withValues(alpha: 0.2),
                    foregroundColor: Colors.redAccent,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                      side: const BorderSide(color: Colors.redAccent),
                    ),
                  ),
                  icon: const Icon(Icons.emergency),
                  label: const Text('Emergency Call'),
                  onPressed: _emergencyCall,
                )
              ],
            ),
          ),
        ),
      ),
    );
  }
}
