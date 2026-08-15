import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/app_localizations.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'services/auth_service.dart';
import 'services/subscription_service.dart';
import 'services/mongodb_service.dart';
import 'services/theme_provider.dart';
import 'screens/permission_screen.dart';
import 'screens/login_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/focus_mode_screen.dart';
import 'screens/app_blocker_screen.dart';
import 'screens/challenges_screen.dart';
import 'screens/premium_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/active_focus_screen.dart';
import 'screens/app_blocked_screen.dart';
import 'screens/reels_blocked_screen.dart';
import 'screens/reels_settings_screen.dart';
import 'services/fcm_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Load environment variables
  await dotenv.load(fileName: ".env");

  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  // Initialize FCM
  await FCMService.initialize();
  
  // Initialize MongoDB connection
  await MongoDBService.connect();
  
  // Check if onboarding was seen
  final prefs = await SharedPreferences.getInstance();
  final hasSeenOnboarding = prefs.getBool('hasSeenOnboarding') ?? false;
  
  // Check for active focus session
  final focusEndTimeStr = prefs.getString('focus_end_time');
  DateTime? focusEndTime;
  if (focusEndTimeStr != null) {
    focusEndTime = DateTime.tryParse(focusEndTimeStr);
    if (focusEndTime != null && focusEndTime.isBefore(DateTime.now())) {
      focusEndTime = null;
      await prefs.remove('focus_end_time');
    }
  }
  
  // Check if launched by Accessibility Service for a blocked app or Reels
  const platform = MethodChannel('com.mindlock.app/blocker');
  bool isBlockedApp = false;
  bool isReelsBlock = false;
  String blockedPackageName = "";

  try {
    final Map<dynamic, dynamic>? result = await platform.invokeMapMethod<String, dynamic>('getInitialRouteInfo');
    if (result != null) {
      isBlockedApp = result['isBlockedApp'] as bool? ?? false;
      isReelsBlock = result['isReelsBlock'] as bool? ?? false;
      blockedPackageName = result['blockedPackageName'] as String? ?? "";
    }
  } on PlatformException catch (e) {
    debugPrint("Failed to get initial route info: $e");
  }
  
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => SubscriptionService()..initialize()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ],
      child: MindLockApp(
        hasSeenOnboarding: hasSeenOnboarding, 
        focusEndTime: focusEndTime,
        isBlockedApp: isBlockedApp,
        isReelsBlock: isReelsBlock,
        blockedPackageName: blockedPackageName,
      ),
    ),
  );
}

class MindLockApp extends StatelessWidget {
  final bool hasSeenOnboarding;
  final DateTime? focusEndTime;
  final bool isBlockedApp;
  final bool isReelsBlock;
  final String blockedPackageName;
  
  const MindLockApp({
    super.key, 
    required this.hasSeenOnboarding, 
    this.focusEndTime,
    this.isBlockedApp = false,
    this.isReelsBlock = false,
    this.blockedPackageName = "",
  });

  @override
  Widget build(BuildContext context) {
    final themeMode = context.watch<ThemeProvider>().themeMode;

    return MaterialApp(
      title: 'MindLock',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en', 'US'),
      ],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6C63FF),
          brightness: Brightness.light,
        ),
        fontFamily: 'Inter',
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6C63FF),
          brightness: Brightness.dark,
        ),
        fontFamily: 'Inter',
      ),
      themeMode: themeMode,
      home: isReelsBlock
          ? ReelsBlockedScreen(blockedPackageName: blockedPackageName)
          : (isBlockedApp
              ? AppBlockedScreen(blockedPackageName: blockedPackageName)
              : (focusEndTime != null 
                  ? ActiveFocusScreen(endTime: focusEndTime!) 
                  : AuthWrapper(hasSeenOnboarding: hasSeenOnboarding))),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  final bool hasSeenOnboarding;
  const AuthWrapper({super.key, required this.hasSeenOnboarding});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        
        // If logged in, go to MainLayout
        if (snapshot.hasData && snapshot.data != null) {
          return const MainLayout();
        }

        // If not logged in, but has seen onboarding, go to LoginScreen
        if (hasSeenOnboarding) {
          return const LoginScreen();
        }

        // Otherwise, show PermissionScreen (which will lead to OnboardingScreen)
        return const PermissionScreen();
      },
    );
  }
}

class MainLayout extends StatefulWidget {
  const MainLayout({super.key});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final authService = context.watch<AuthService>();
    final user = authService.currentUser;

    final List<Widget> screens = [
      DashboardScreen(onNavigate: (index) {
        setState(() {
          _currentIndex = index;
        });
      }),
      const AppBlockerScreen(),
      const FocusModeScreen(),
      const ReelsSettingsScreen(),
      const ChallengesScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('MindLock'),
        centerTitle: true,
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            UserAccountsDrawerHeader(
              accountName: Text(user?.displayName ?? 'User Name'),
              accountEmail: Text(user?.email ?? 'user@example.com'),
              currentAccountPicture: CircleAvatar(
                backgroundColor: Colors.white,
                backgroundImage: user?.photoURL != null 
                    ? NetworkImage(user!.photoURL!) 
                    : null,
                child: user?.photoURL == null 
                    ? const Icon(Icons.person, color: Color(0xFF6C63FF))
                    : null,
              ),
              decoration: const BoxDecoration(
                color: Color(0xFF6C63FF),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.settings),
              title: const Text('Settings'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const SettingsScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.security),
              title: const Text('Permissions'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const PermissionScreen(isFromDrawer: true)),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.star),
              title: const Text('Premium Status'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const PremiumScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.info),
              title: const Text('About Us'),
              onTap: () {
                Navigator.pop(context);
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('Log Out', style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.pop(context); // Close the drawer
                await context.read<AuthService>().signOut();
                if (context.mounted) {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (context) => const LoginScreen()),
                    (Route<dynamic> route) => false,
                  );
                }
              },
            ),
          ],
        ),
      ),
      body: screens[_currentIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.block_outlined),
            selectedIcon: Icon(Icons.block),
            label: 'Block',
          ),
          NavigationDestination(
            icon: Icon(Icons.center_focus_strong_outlined),
            selectedIcon: Icon(Icons.center_focus_strong),
            label: 'Focus',
          ),
          NavigationDestination(
            icon: Icon(Icons.videocam_outlined),
            selectedIcon: Icon(Icons.videocam),
            label: 'Reels',
          ),
          NavigationDestination(
            icon: Icon(Icons.emoji_events_outlined),
            selectedIcon: Icon(Icons.emoji_events),
            label: 'Challenges',
          ),
        ],
      ),
    );
  }
}

class PlaceholderScreen extends StatelessWidget {
  final String title;
  const PlaceholderScreen({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.construction,
            size: 64,
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Coming Soon',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }
}
