// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'firebase.dart';

/// Provides the signed-in user's ID token and uid for a [FirebaseApp].
///
/// The Auth package registers an implementation for each app. Other Firebase
/// packages get it with `app.getService<AuthTokenProvider>()`, which returns
/// `null` when the app has no Auth package.
///
/// Intended for Firebase packages, not for app code.
abstract interface class AuthTokenProvider implements FirebaseService {
  /// Returns the signed-in user's ID token, or `null` when no user is signed
  /// in.
  ///
  /// When [forceRefresh] is `true`, fetches a new token even if the current
  /// one has not expired.
  ///
  /// Throws the Auth package's exception when the token cannot be fetched.
  Future<String?> getIdToken([bool forceRefresh = false]);

  /// The signed-in user's uid, or `null` when no user is signed in.
  String? get uid;

  /// The signed-in user's uid, emitted on listen and then on every sign-in,
  /// sign-out and ID token refresh.
  ///
  /// Emits `null` when no user is signed in. A token refresh emits the same
  /// uid again, so use `distinct()` to follow sign-in and sign-out only.
  ///
  /// Events do not carry the token. Call [getIdToken] to get it, then read
  /// [uid] again, because the user can change while the token is fetched.
  Stream<String?> get onIdTokenChange;
}

/// Provides App Check tokens for a [FirebaseApp].
///
/// The App Check package registers an implementation for each app. Other
/// Firebase packages get it with `app.getService<AppCheckTokenProvider>()`,
/// which returns `null` when the app has no App Check package.
///
/// The token methods throw when App Check cannot produce a token, for example
/// on Android and web when the app has not activated App Check.
///
/// Intended for Firebase packages, not for app code.
abstract interface class AppCheckTokenProvider implements FirebaseService {
  /// Returns the App Check token, or `null` when App Check has none.
  ///
  /// When [forceRefresh] is `true`, fetches a new token even if the cached
  /// one has not expired.
  ///
  /// Throws the App Check package's exception when the token cannot be
  /// fetched.
  Future<String?> getToken([bool? forceRefresh]);

  /// Returns a limited-use App Check token, for backends that enforce replay
  /// protection.
  ///
  /// Throws the App Check package's exception when the token cannot be
  /// fetched.
  Future<String> getLimitedUseToken();

  /// The App Check token, emitted whenever it changes.
  ///
  /// On web, reading this throws when the app has not activated App Check.
  Stream<String?> get onTokenChange;
}

/// The placeholder to send in place of an App Check token when one cannot be
/// fetched.
///
/// It is the base64 encoding of `{"error":"UNKNOWN_ERROR"}`.
const String appCheckPlaceholderToken = 'eyJlcnJvciI6IlVOS05PV05fRVJST1IifQ==';

/// Provides the FCM registration token for a [FirebaseApp].
///
/// The Messaging package registers an implementation for each app. Other
/// Firebase packages get it with `app.getService<MessagingTokenProvider>()`,
/// which returns `null` when the app has no Messaging package.
///
/// Intended for Firebase packages, not for app code.
abstract interface class MessagingTokenProvider implements FirebaseService {
  /// Returns the FCM registration token, or `null` when there is none to
  /// return.
  ///
  /// Never throws and never asks for notification permission.
  ///
  /// Returns `null` in each of these cases:
  ///
  /// * No token is stored.
  /// * The token cannot be read.
  /// * The app is not the default app.
  /// * The app sets `firebase_messaging_installation_id_enabled` on Android
  ///   or `FirebaseMessagingInstallationIdEnabled` on Apple platforms.
  /// * On web, notification permission has not been granted.
  ///
  /// On Android and Apple platforms, when no token is stored the call returns
  /// `null` without waiting and starts fetching one for later calls. On web,
  /// it fetches a token and waits for it.
  Future<String?> getFcmToken();
}
