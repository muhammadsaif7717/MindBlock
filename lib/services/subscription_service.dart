import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';

class SubscriptionService extends ChangeNotifier {
  bool _isPremium = false;
  bool get isPremium => _isPremium;

  Future<void> initialize() async {
    await Purchases.setLogLevel(LogLevel.debug);

    PurchasesConfiguration? configuration;
    if (Platform.isAndroid) {
      configuration = PurchasesConfiguration(dotenv.env['REVENUECAT_GOOGLE_API_KEY'] ?? '');
    } else if (Platform.isIOS) {
      configuration = PurchasesConfiguration(dotenv.env['REVENUECAT_APPLE_API_KEY'] ?? '');
    }

    if (configuration != null) {
      await Purchases.configure(configuration);
      await _checkSubscriptionStatus();
    }
  }

  Future<void> _checkSubscriptionStatus() async {
    try {
      CustomerInfo customerInfo = await Purchases.getCustomerInfo();
      // "premium" is the entitlement identifier configured in RevenueCat
      if (customerInfo.entitlements.all["premium"]?.isActive == true) {
        _isPremium = true;
      } else {
        _isPremium = false;
      }
      notifyListeners();
    } catch (e) {
      debugPrint("Error checking subscription status: $e");
    }
  }

  Future<List<Package>> getPackages() async {
    try {
      Offerings offerings = await Purchases.getOfferings();
      if (offerings.current != null && offerings.current!.availablePackages.isNotEmpty) {
        return offerings.current!.availablePackages;
      }
    } catch (e) {
      debugPrint("Error fetching offerings: $e");
    }
    return [];
  }

  Future<bool> purchasePremium(Package package) async {
    try {
      PurchaseResult result = await Purchases.purchasePackage(package);
      CustomerInfo customerInfo = result.customerInfo;
      if (customerInfo.entitlements.all["premium"]?.isActive == true) {
        _isPremium = true;
        notifyListeners();
        return true;
      }
    } catch (e) {
      debugPrint("Purchase failed: $e");
    }
    return false;
  }
}
