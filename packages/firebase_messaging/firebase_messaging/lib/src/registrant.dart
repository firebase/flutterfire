// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart'
    show MessagingTokenProvider, registerFirebaseServiceFactory;
import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';

/// Registers Messaging as the [MessagingTokenProvider] of every app.
///
/// Flutter calls [registerWith] at startup on Android and Apple platforms,
/// through `dartPluginClass` in pubspec.yaml. On web,
/// `firebase_messaging_web` registers its own provider.
class FirebaseMessagingRegistrant {
  // Not meant to be instantiated.
  FirebaseMessagingRegistrant._();

  /// Registers the [MessagingTokenProvider] factory with [FirebaseApp].
  static void registerWith() {
    registerFirebaseServiceFactory<MessagingTokenProvider>(
      FirebaseMessagingTokenProvider.new,
    );
  }
}

/// The [MessagingTokenProvider] backed by [FirebaseMessagingPlatform].
class FirebaseMessagingTokenProvider implements MessagingTokenProvider {
  /// Creates the provider for [app].
  FirebaseMessagingTokenProvider(this.app);

  /// The app whose Messaging instance supplies the token.
  final FirebaseApp app;

  @override
  Future<String?> getFcmToken() async {
    // Messaging serves the default app only.
    if (app.name != defaultFirebaseAppName) {
      return null;
    }
    try {
      // Uses the platform instance directly: the FirebaseMessaging.instance
      // getter also reports the foreground-message state to the platform.
      // The read does not depend on the plugin constants.
      return await FirebaseMessagingPlatform.instanceFor(
        app: app,
        pluginConstants: const {},
      ).getCachedToken();
    } catch (_) {
      // A failed read is reported as no token.
      return null;
    }
  }
}
