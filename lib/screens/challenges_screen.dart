import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_usage/app_usage.dart';

class ChallengesScreen extends StatefulWidget {
  const ChallengesScreen({super.key});

  @override
  State<ChallengesScreen> createState() => _ChallengesScreenState();
}

class _ChallengesScreenState extends State<ChallengesScreen> {
  List<Map<String, dynamic>> _challenges = [];
  int _totalPoints = 0;
  int _earnedPoints = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDynamicChallenges();
  }

  Future<void> _loadDynamicChallenges() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Calculate total screen time for today
    int totalMinutes = 0;
    try {
      DateTime endDate = DateTime.now();
      DateTime startDate = DateTime(endDate.year, endDate.month, endDate.day);
      List<AppUsageInfo> infoList = await AppUsage().getAppUsage(startDate, endDate);
      for (var info in infoList) {
        if (info.packageName != "com.mindlock.app") {
          totalMinutes += info.usage.inMinutes;
        }
      }
    } catch (e) {
      debugPrint("Error fetching usage stats: \$e");
    }

    int focusSessions = prefs.getInt('completed_focus_sessions') ?? 0;
    bool isEvening = DateTime.now().hour >= 20;

    List<Map<String, dynamic>> challenges = [
      {
        'title': 'Social Media Detox',
        'description': 'Stay off all social media apps for 24 hours.',
        'points': 500,
        'isCompleted': totalMinutes < 30, // Mock dynamic logic
        'icon': Icons.public_off,
        'color': Colors.blue,
      },
      {
        'title': 'Deep Work Master',
        'description': 'Complete 4 focus sessions of 60 minutes each.',
        'points': 1000,
        'isCompleted': focusSessions >= 4,
        'icon': Icons.work,
        'color': Colors.orange,
      },
      {
        'title': 'Screen-Free Evening',
        'description': 'Lock all apps after 8:00 PM today.',
        'points': 300,
        'isCompleted': isEvening && totalMinutes < 180, // Simplified
        'icon': Icons.nights_stay,
        'color': Colors.deepPurple,
      },
      {
        'title': 'Digital Minimalist',
        'description': 'Keep daily screen time under 2 hours.',
        'points': 1500,
        'isCompleted': totalMinutes < 120,
        'icon': Icons.phone_android,
        'color': Colors.teal,
      },
    ];

    int earned = 0;
    int total = 0;
    for (var c in challenges) {
      total += c['points'] as int;
      if (c['isCompleted'] == true) {
        earned += c['points'] as int;
      }
    }

    if (mounted) {
      setState(() {
        _challenges = challenges;
        _earnedPoints = earned;
        _totalPoints = total;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Header Section
        Container(
          padding: const EdgeInsets.all(24),
          color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  Icons.emoji_events,
                  size: 32,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Challenges',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const Text(
                      'Complete these challenges to reclaim your time and boost productivity',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        
        // Progress Summary
        Padding(
          padding: const EdgeInsets.all(24.0),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Theme.of(context).colorScheme.primary,
                  Theme.of(context).colorScheme.tertiary,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                  blurRadius: 15,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total Points',
                      style: TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$_earnedPoints / $_totalPoints',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.star,
                    color: Colors.amber,
                    size: 32,
                  ),
                ),
              ],
            ),
          ),
        ),

        // Challenges List
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            itemCount: _challenges.length,
            itemBuilder: (context, index) {
              final challenge = _challenges[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: challenge['isCompleted'] 
                        ? Colors.green.withValues(alpha: 0.5)
                        : Colors.transparent,
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  leading: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: challenge['color'].withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      challenge['icon'],
                      color: challenge['color'],
                      size: 28,
                    ),
                  ),
                  title: Text(
                    challenge['title'],
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Text(
                      challenge['description'],
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        height: 1.3,
                      ),
                    ),
                  ),
                  trailing: challenge['isCompleted']
                      ? const Icon(Icons.check_circle, color: Colors.green, size: 32)
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '+${challenge['points']}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.amber,
                              ),
                            ),
                            const Text('pts', style: TextStyle(fontSize: 10, color: Colors.grey)),
                          ],
                        ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
