import 'package:flutter/foundation.dart' show visibleForTesting;

/// True only in the App Store / Google Play apps, which are built with
/// --dart-define=STORE_APP=true (android-build.yml); the site never is.
///
/// Their first version sells nothing (owner's plan, 26.12.2026): the stores
/// want their own payment for VIP, Premium, İrəli çək and the blue badge, so
/// these buy buttons are not shown there. What was bought on the site shows
/// in the apps as everywhere.
const _storeApp = bool.fromEnvironment('STORE_APP');

@visibleForTesting
bool? storeAppForTest;

bool get isStoreApp => storeAppForTest ?? _storeApp;
