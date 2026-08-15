import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ReelsBlockedScreen extends StatefulWidget {
  final String blockedPackageName;
  const ReelsBlockedScreen({super.key, this.blockedPackageName = ""});

  @override
  State<ReelsBlockedScreen> createState() => _ReelsBlockedScreenState();
}

class _ReelsBlockedScreenState extends State<ReelsBlockedScreen> {
  static const platform = MethodChannel('com.mindlock.app/blocker');
  int _bypassCount = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchBypassCount();
  }

  Future<void> _fetchBypassCount() async {
    try {
      final count = await platform.invokeMethod<int>('getReelsBypassCount');
      if (mounted) {
        setState(() {
          _bypassCount = count ?? 0;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _bypassReels(int minutes) async {
    try {
      await platform.invokeMethod('bypassReels', {'minutes': minutes});
      // Exit app (goes back to previous app which is the social media app)
      SystemNavigator.pop();
    } catch (e) {
      debugPrint("Failed to bypass reels: \$e");
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    final bool limitReached = _bypassCount >= 3;

    return Scaffold(
      backgroundColor: const Color(0xFF1E1E1E), // Dark grey
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.block,
                color: Colors.redAccent,
                size: 100,
              ),
              const SizedBox(height: 32),
              const Text(
                'Reels Blocked!',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                limitReached 
                    ? 'You have reached your daily bypass limit (3/3). No more Reels today!'
                    : 'Stop scrolling! You can bypass this block $_bypassCount/3 times today.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 48),
              if (!limitReached) ...[
                const Text(
                  'Bypass Block for:',
                  style: TextStyle(fontSize: 16, color: Colors.white54, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _buildBypassButton('1 Min', () => _bypassReels(1)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildBypassButton('5 Mins', () => _bypassReels(5)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildBypassButton('10 Mins', () => _bypassReels(10)),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBypassButton(String label, VoidCallback onPressed) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.redAccent,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: onPressed,
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
    );
  }
}
