import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_usage/app_usage.dart';
import 'package:installed_apps/installed_apps.dart';
import 'login_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _isLoading = true;
  List<Map<String, dynamic>> _dynamicOnboardingData = [];

  @override
  void initState() {
    super.initState();
    _fetchUsageAndPrepareSlides();
  }

  Future<void> _fetchUsageAndPrepareSlides() async {
    try {
      DateTime endDate = DateTime.now();
      DateTime startDate = DateTime(endDate.year, endDate.month, endDate.day);
      List<AppUsageInfo> infoList = await AppUsage().getAppUsage(startDate, endDate);

      final installedApps = await InstalledApps.getInstalledApps(excludeSystemApps: true, withIcon: false);
      final validPackages = installedApps.map((e) => e.packageName).toSet();
      validPackages.remove("com.mindlock.app");

      int totalMinutes = 0;
      for (var info in infoList) {
        if (info.usage.inMinutes > 0 && validPackages.contains(info.packageName)) {
          totalMinutes += info.usage.inMinutes;
        }
      }

      int hours = totalMinutes ~/ 60;
      int minutes = totalMinutes % 60;
      int yearDaysLost = (totalMinutes * 365) ~/ (60 * 24);

      if (totalMinutes > 0) {
        _dynamicOnboardingData = [
          {
            'title': 'Reality Check',
            'description': 'You have spent ${hours}h ${minutes}m on your phone today.\nAt this rate, you are losing $yearDaysLost full days of your life every year!',
            'icon': Icons.warning_amber_rounded,
          },
          {
            'title': 'Reclaim Your Time',
            'description': 'By using MindLock\'s Deep Focus and App Blocker, you can cut your screen time in half and get those days back.',
            'icon': Icons.timer,
          },
          {
            'title': 'Build Healthy Habits',
            'description': 'Complete digital detox challenges, block distracting Reels, and improve your digital wellbeing score.',
            'icon': Icons.emoji_events,
          },
        ];
      } else {
        throw Exception("No usage data");
      }
    } catch (e) {
      // Fallback if permission is denied or no data
      _dynamicOnboardingData = [
        {
          'title': 'Reclaim Your Time',
          'description': 'Track your screen time and discover where your time really goes every day.',
          'icon': Icons.timer,
        },
        {
          'title': 'Deep Focus Mode',
          'description': 'Block distracting apps and stay in the zone to boost your productivity.',
          'icon': Icons.center_focus_strong,
        },
        {
          'title': 'Build Healthy Habits',
          'description': 'Complete digital detox challenges and improve your digital wellbeing score.',
          'icon': Icons.emoji_events,
        },
      ];
    }

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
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
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() {
                    _currentPage = index;
                  });
                },
                itemCount: _dynamicOnboardingData.length,
                itemBuilder: (context, index) {
                  return Padding(
                    padding: const EdgeInsets.all(40.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _dynamicOnboardingData[index]['icon'] as IconData,
                          size: 120,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 48),
                        Text(
                          _dynamicOnboardingData[index]['title'] as String,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _dynamicOnboardingData[index]['description'] as String,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            color: Colors.grey,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            
            // Pagination Indicators
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _dynamicOnboardingData.length,
                (index) => AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  height: 8,
                  width: _currentPage == index ? 24 : 8,
                  decoration: BoxDecoration(
                    color: _currentPage == index
                        ? Theme.of(context).colorScheme.primary
                        : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 40),

            // Next / Get Started Button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24.0),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () async {
                    if (_currentPage == _dynamicOnboardingData.length - 1) {
                      // Save to SharedPreferences
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('hasSeenOnboarding', true);

                      // Navigate to Login Screen
                      if (context.mounted) {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const LoginScreen(),
                          ),
                        );
                      }
                    } else {
                      _pageController.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeIn,
                      );
                    }
                  },
                  child: Text(
                    _currentPage == _dynamicOnboardingData.length - 1 ? 'Get Started' : 'Next',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
