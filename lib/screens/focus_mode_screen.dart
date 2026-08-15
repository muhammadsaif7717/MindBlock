import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'active_focus_screen.dart';

class FocusModeScreen extends StatefulWidget {
  const FocusModeScreen({super.key});

  @override
  State<FocusModeScreen> createState() => _FocusModeScreenState();
}

class _FocusModeScreenState extends State<FocusModeScreen> {
  double _focusDuration = 25.0; // Minutes

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Spacer(),
            const Icon(
              Icons.center_focus_strong,
              size: 80,
              color: Color(0xFF6C63FF),
            ),
            const SizedBox(height: 24),
            Text(
              'Focus Mode',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Select how long you want to focus.\nAll distracting apps will be blocked.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 16, height: 1.5),
            ),
            const SizedBox(height: 48),
            
            // Time Selector
            Text(
              '${_focusDuration.toInt()} Minutes',
              style: const TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.bold,
                color: Color(0xFF6C63FF),
              ),
            ),
            const SizedBox(height: 16),
            Slider(
              value: _focusDuration,
              min: 1,
              max: 180,
              divisions: 179, // 1 min increments
              activeColor: const Color(0xFF6C63FF),
              onChanged: (value) {
                setState(() {
                  _focusDuration = value;
                });
              },
            ),
            const Spacer(),

            // Start Button
            SizedBox(
              width: double.infinity,
              height: 60,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6C63FF),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 5,
                ),
                onPressed: () async {
                  final endTime = DateTime.now().add(Duration(minutes: _focusDuration.toInt()));
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString('focus_end_time', endTime.toIso8601String());
                  
                  if (context.mounted) {
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (context) => ActiveFocusScreen(endTime: endTime)),
                      (route) => false,
                    );
                  }
                },
                child: const Text(
                  'Start Focus Session',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
