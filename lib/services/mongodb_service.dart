import 'package:mongo_dart/mongo_dart.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';

class MongoDBService {
  static Db? _db;

  static Future<void> connect() async {
    if (_db != null && _db!.isConnected) return;
    try {
      final uri = dotenv.env['MONGODB_URI'];
      final dbName = dotenv.env['MONGODB_DB_NAME'];

      if (uri == null || uri.isEmpty || uri.contains('<username>')) {
        debugPrint("MongoDB URI is missing or using default template. Skipping connection.");
        return;
      }

      // Append database name to the URI if needed, or connect directly
      String finalUri = uri;
      if (dbName != null && dbName.isNotEmpty && !uri.contains('.net/$dbName')) {
        if (uri.contains('.net/?')) {
          finalUri = uri.replaceFirst('.net/?', '.net/$dbName?');
        } else if (uri.endsWith('.net/')) {
          finalUri = '$uri$dbName';
        }
      }

      _db = await Db.create(finalUri);
      await _db!.open().timeout(const Duration(seconds: 3));
      
      debugPrint("Connected to MongoDB successfully: $dbName");
    } catch (e) {
      debugPrint("Error connecting to MongoDB: $e");
    }
  }

  static DbCollection getCollection(String collectionName) {
    if (_db == null || !_db!.isConnected) {
      throw Exception("MongoDB is not connected!");
    }
    return _db!.collection(collectionName);
  }

  static Future<void> close() async {
    if (_db != null && _db!.isConnected) {
      await _db!.close();
      debugPrint("MongoDB connection closed.");
    }
  }

  static Future<void> _ensureConnected() async {
    if (_db == null || !_db!.isConnected) {
      await connect();
    }
  }

  static Future<void> saveUser(User user, {bool isPremium = false}) async {
    await _ensureConnected();
    if (_db == null || !_db!.isConnected) return;
    
    try {
      final collection = _db!.collection('users');
      final existingUser = await collection.findOne(where.eq('uid', user.uid));
      
      if (existingUser == null) {
        await collection.insert({
          'uid': user.uid,
          'email': user.email,
          'displayName': user.displayName,
          'photoURL': user.photoURL,
          'isPremium': isPremium,
          'createdAt': DateTime.now().toIso8601String(),
          'lastLoginAt': DateTime.now().toIso8601String(),
        });
        debugPrint("New user saved to MongoDB.");
      } else {
        await collection.update(
          where.eq('uid', user.uid),
          modify.set('lastLoginAt', DateTime.now().toIso8601String())
                .set('displayName', user.displayName)
                .set('photoURL', user.photoURL),
        );
        debugPrint("Existing user updated in MongoDB.");
      }
    } catch (e) {
      debugPrint("Error saving user to MongoDB: $e");
    }
  }

  static Future<void> logLogout(String uid) async {
    await _ensureConnected();
    if (_db == null || !_db!.isConnected) return;
    try {
      final collection = _db!.collection('users');
      await collection.update(
        where.eq('uid', uid),
        modify.set('lastLogoutAt', DateTime.now().toIso8601String()),
      );
      debugPrint("User logout logged in MongoDB.");
    } catch (e) {
      debugPrint("Error logging logout: $e");
    }
  }

  static Future<void> syncBlockedApps(String uid, List<String> blockedApps) async {
    await _ensureConnected();
    if (_db == null || !_db!.isConnected) return;
    try {
      final collection = _db!.collection('users');
      await collection.update(
        where.eq('uid', uid),
        modify.set('blockedApps', blockedApps),
      );
      debugPrint("Blocked apps synced to MongoDB.");
    } catch (e) {
      debugPrint("Error syncing blocked apps: $e");
    }
  }
}
