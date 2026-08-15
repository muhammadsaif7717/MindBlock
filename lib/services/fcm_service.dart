import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';

Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint("Handling a background message: ${message.messageId}");
}

class FCMService {
  static final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;

  static Future<void> initialize() async {
    // Request permission (important for iOS and Android 13+)
    NotificationSettings settings = await _firebaseMessaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    debugPrint('User granted permission: ${settings.authorizationStatus}');

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      // Get FCM Token
      String? token = await _firebaseMessaging.getToken();
      debugPrint("FCM Token: $token");

      if (token != null) {
        _saveTokenToCloud(token);
      }

      // Listen for token refreshes
      _firebaseMessaging.onTokenRefresh.listen(_saveTokenToCloud);

      // Handle background messages
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

      // Handle foreground messages
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        debugPrint('Got a message whilst in the foreground!');
        debugPrint('Message data: ${message.data}');

        if (message.notification != null) {
          debugPrint('Message also contained a notification: ${message.notification}');
          // You could show a local snackbar or toast here
        }
      });
    }
  }

  static Future<void> _saveTokenToCloud(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      // We can create a method in MongoDBService to save this token if needed
      // MongoDBService.saveFCMToken(user.uid, token);
      debugPrint("Token ready to be saved for user ${user.uid}: $token");
    }
  }
}
