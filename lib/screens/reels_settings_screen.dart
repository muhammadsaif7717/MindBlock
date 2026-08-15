import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ReelsSettingsScreen extends StatefulWidget {
  const ReelsSettingsScreen({super.key});

  @override
  State<ReelsSettingsScreen> createState() => _ReelsSettingsScreenState();
}

class _ReelsSettingsScreenState extends State<ReelsSettingsScreen> {
  static const platform = MethodChannel('com.mindlock.app/blocker');
  bool _reelsBlockerEnabled = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _reelsBlockerEnabled = prefs.getBool('reels_blocker_enabled') ?? false; // Default off
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleReelsBlocker(bool value) async {
    setState(() {
      _reelsBlockerEnabled = value;
    });
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('reels_blocker_enabled', value);
    
    try {
      await platform.invokeMethod('toggleReelsBlocker', {'enabled': value});
    } catch (e) {
      debugPrint("Failed to toggle native reels blocker: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reels & Shorts Blocker'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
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
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _reelsBlockerEnabled ? Icons.videocam_off : Icons.videocam,
                            color: _reelsBlockerEnabled ? Colors.redAccent : Colors.grey,
                            size: 32,
                          ),
                          const SizedBox(width: 16),
                          const Text(
                            'Reels Blocker',
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      Switch(
                        value: _reelsBlockerEnabled,
                        activeThumbColor: Colors.redAccent,
                        onChanged: _toggleReelsBlocker,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Automatically detect and block infinite scrolling feeds like Instagram Reels and YouTube Shorts.',
                    style: TextStyle(color: Colors.grey[600], fontSize: 14),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            const Text(
              'How it works',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _buildFeatureRow(Icons.search, 'Automatically detects short-form videos.'),
            _buildFeatureRow(Icons.block, 'Instantly blocks the screen to break your dopamine loop.'),
            _buildFeatureRow(Icons.history, 'You can bypass it up to 3 times per day if necessary.'),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}
