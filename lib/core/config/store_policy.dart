// lib/core/config/store_policy.dart
//
// Whether this build may point students to the website to buy or renew.
//
// Play Store and App Store builds must not: plans are sold on the website,
// and Apple (guideline 3.1.3(b), multiplatform services) and Google Play
// allow an app to unlock what was bought elsewhere, but not to send the
// student off to pay. So the default is off, and a store build is simply a
// build without the flag — forgetting it can never cause a rejection.
//
// A direct APK (sideloaded, not from a store) can turn the website prompts
// back on:
//
//   flutter build apk --release --dart-define=SHOW_WEB_PURCHASE=true
//
// Off, locked content says it is not in the current plan and offers a
// refresh, and expiry is shown as plain status. Links to non-purchase pages
// (privacy, terms, support, account deletion) are not affected.
import 'package:flutter/foundation.dart';

const bool kShowWebPurchase = bool.fromEnvironment(
  'SHOW_WEB_PURCHASE',
  defaultValue: false,
);

/// Set by tests to cover both kinds of build; null everywhere else.
@visibleForTesting
bool? debugShowWebPurchaseOverride;

/// What the app reads: [kShowWebPurchase], unless a test has said otherwise.
bool get showWebPurchase => debugShowWebPurchaseOverride ?? kShowWebPurchase;
