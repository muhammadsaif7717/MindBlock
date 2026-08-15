import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/mongodb_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:installed_apps/installed_apps.dart';
import 'package:installed_apps/app_info.dart';

class AppBlockerScreen extends StatefulWidget {
  const AppBlockerScreen({super.key});

  @override
  State<AppBlockerScreen> createState() => _AppBlockerScreenState();
}

class _AppBlockerScreenState extends State<AppBlockerScreen> {
  List<AppInfo> _installedApps = [];
  List<AppInfo> _filteredApps = [];
  bool _isLoading = true;
  bool _isBlockModeEnabled = false;
  final Set<String> _blockedPackages = {};
  static const platform = MethodChannel('com.mindlock.app/blocker');

  final TextEditingController _searchController = TextEditingController();
  String _currentFilter = 'All'; // 'All', 'Blocked', 'Unblocked'

  @override
  void initState() {
    super.initState();
    _loadBlockedApps();
    _loadApps();
  }

  Future<void> _loadBlockedApps() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool('block_mode_enabled') ?? false;
    final List<String> saved = prefs.getStringList('blocked_apps_list') ?? [];
    
    // Explicitly remove MindLock to prevent self-blocking loops
    saved.remove('com.mindlock.app');
    
    setState(() {
      _isBlockModeEnabled = enabled;
      _blockedPackages.addAll(saved);
    });
  }

  Future<void> _updateBlockedApps() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Focus mode is now timer-based (strict mode), so no mutual exclusivity toggle needed here.

    await prefs.setBool('block_mode_enabled', _isBlockModeEnabled);
    await prefs.setStringList('blocked_apps_list', _blockedPackages.toList());
    
    final String blockedAppsString = _blockedPackages.join(',');
    try {
      await platform.invokeMethod('updateBlockedApps', {
        'enabled': _isBlockModeEnabled,
        'blockedApps': blockedAppsString
      });
    } on PlatformException catch (e) {
      debugPrint("Failed to update blocked apps: '${e.message}'.");
    }
    
    // Sync to MongoDB
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await MongoDBService.syncBlockedApps(user.uid, _blockedPackages.toList());
    }
  }

  Future<void> _loadApps() async {
    try {
      final apps = await InstalledApps.getInstalledApps(excludeSystemApps: true, withIcon: true);
      apps.removeWhere((app) => app.packageName == 'com.mindlock.app');
      setState(() {
        _installedApps = apps;
        _filterApps();
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading apps: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _filterApps() {
    final query = _searchController.text.toLowerCase();
    
    _filteredApps = _installedApps.where((app) {
      final nameMatches = (app.name ?? '').toLowerCase().contains(query);
      if (!nameMatches) return false;

      final isBlocked = _blockedPackages.contains(app.packageName);
      if (_currentFilter == 'Blocked') return isBlocked;
      if (_currentFilter == 'Unblocked') return !isBlocked;
      return true; // 'All'
    }).toList();

    _filteredApps.sort((a, b) {
      final aBlocked = _blockedPackages.contains(a.packageName);
      final bBlocked = _blockedPackages.contains(b.packageName);
      if (aBlocked && !bBlocked) return -1;
      if (!aBlocked && bBlocked) return 1;
      return (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase());
    });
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
                  Icons.block,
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
                      'App Blocker',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const Text(
                      'Select apps to block during focus time',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _isBlockModeEnabled,
                activeThumbColor: Theme.of(context).colorScheme.primary,
                onChanged: (value) {
                  setState(() {
                    _isBlockModeEnabled = value;
                  });
                  _updateBlockedApps();
                },
              ),
            ],
          ),
        ),
        
        // Search & Filter Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _filterApps()),
                  enabled: _isBlockModeEnabled,
                  decoration: InputDecoration(
                    hintText: 'Search apps...',
                    prefixIcon: const Icon(Icons.search),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(30),
                      borderSide: BorderSide.none,
                    ),
                    filled: true,
                    fillColor: Theme.of(context).cardColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _currentFilter,
                    icon: const Icon(Icons.filter_list),
                    onChanged: _isBlockModeEnabled ? (String? newValue) {
                      if (newValue != null) {
                        setState(() {
                          _currentFilter = newValue;
                          _filterApps();
                        });
                      }
                    } : null,
                    items: <String>['All', 'Blocked', 'Unblocked']
                        .map<DropdownMenuItem<String>>((String value) {
                      return DropdownMenuItem<String>(
                        value: value,
                        child: Text(value, style: const TextStyle(fontSize: 14)),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
        
        // App List
        Expanded(
          child: _isLoading 
            ? const Center(child: CircularProgressIndicator())
            : _filteredApps.isEmpty 
              ? const Center(child: Text('No apps found.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _filteredApps.length,
                  itemBuilder: (context, index) {
                    final app = _filteredApps[index];
                    final isBlocked = _blockedPackages.contains(app.packageName);

                    return Opacity(
                      opacity: _isBlockModeEnabled ? 1.0 : 0.5,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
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
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                          leading: CircleAvatar(
                            backgroundColor: Colors.transparent,
                            child: app.icon != null 
                                ? Image.memory(app.icon!)
                                : const Icon(Icons.android),
                          ),
                          title: Text(
                            app.name ?? 'Unknown App',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            app.packageName ?? '',
                            style: const TextStyle(fontSize: 10),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Switch(
                            value: isBlocked,
                            activeThumbColor: Theme.of(context).colorScheme.primary,
                            onChanged: _isBlockModeEnabled ? (value) {
                              setState(() {
                                if (value) {
                                  _blockedPackages.add(app.packageName);
                                } else {
                                  _blockedPackages.remove(app.packageName);
                                }
                                _filterApps(); // Re-sort the list immediately
                              });
                              _updateBlockedApps();
                              
                              if (value) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('${app.name} is now blocked'),
                                    duration: const Duration(seconds: 1),
                                  ),
                                );
                              }
                            } : null,
                          ),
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
