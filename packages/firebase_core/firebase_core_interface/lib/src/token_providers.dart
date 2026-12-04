// Copyright 2026 The Chromium Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'firebase.dart';

/// Hands out the signed-in user's ID token for one [FirebaseApp].
///
/// The package that implements Auth for an app registers one, so that
/// Firebase packages that attach the token to their own requests (as the
/// Functions SDKs do) can ask `app.getService<AuthTokenProvider>()` without
/// depending on that package. `null` from `getService` means no Auth
/// implementation is registered for the app.
///
/// The members mirror the Auth package's own token API, with the uid in
/// place of the user, so a package that moves from that API to this provider
/// keeps the same behavior and the same failures.
///
/// Not for app code: use the Auth package's own API instead.
abstract interface class AuthTokenProvider implements FirebaseService {
  /// The signed-in user's ID token, or `null` when nobody is signed in.
  ///
  /// With [forceRefresh], a fresh token is fetched even when the cached one
  /// is still valid.
  ///
  /// Throws the Auth implementation's exception when it can't produce a
  /// token, as `User.getIdToken` does.
  Future<String?> getIdToken([bool forceRefresh = false]);

  /// The signed-in user's uid, or `null` when nobody is signed in.
  ///
  /// For state a package keeps per user, such as a local cache.
  String? get uid;

  /// The signed-in user's uid, now and whenever the user or the user's ID
  /// token changes.
  ///
  /// The first event is the current state. After that there is an event on
  /// sign-in, on sign-out and on every ID token refresh. `null` means nobody
  /// is signed in.
  ///
  /// The uid repeats when only the token changed. An event is never dropped
  /// because the uid is unchanged. A consumer that only cares about sign-in
  /// and sign-out can use `.distinct()`.
  ///
  /// The event does not carry the token. A consumer calls [getIdToken] after
  /// the event, and reads [uid] again after the await, because the user can
  /// change in between.
  ///
  /// This mirrors `FirebaseAuth.idTokenChanges`, with the uid in place of the
  /// user.
  Stream<String?> get onIdTokenChange;
}

/// Hands out App Check tokens for one [FirebaseApp].
///
/// The package that implements App Check for an app registers one, so that
/// Firebase packages that attach the token to their own requests can ask
/// `app.getService<AppCheckTokenProvider>()` without depending on that
/// package. `null` from `getService` means no App Check implementation is
/// registered for the app.
///
/// The members mirror the App Check package's own token API: each one
/// returns and throws what the `FirebaseAppCheck` member of the same name
/// does. A package that moves from that API to this provider keeps the same
/// calls and the same failures.
///
/// An app that never activated App Check is not a separate state in this
/// contract. On Android and web it shows up as a failed call. On Apple
/// platforms the plugin installs a default DeviceCheck provider, so a real
/// attempt is made.
///
/// A failure is not always a `FirebaseException`: on web, a call before
/// activation throws a plain `Exception`. Consumers should catch broadly.
///
/// What to send when a call fails is up to the consumer. The native
/// Functions SDKs send a placeholder token, the JS Functions SDK omits the
/// header. Consumers that send the placeholder can use
/// [appCheckPlaceholderToken].
///
/// Not for app code: use the App Check package's own API instead.
abstract interface class AppCheckTokenProvider implements FirebaseService {
  /// The App Check token, or `null` when App Check has none to give.
  ///
  /// With [forceRefresh], a fresh token is fetched even when the cached one
  /// is still valid.
  ///
  /// Throws what `FirebaseAppCheck.getToken` throws when App Check can't
  /// produce a token, for example before App Check is activated on Android
  /// and web.
  Future<String?> getToken([bool? forceRefresh]);

  /// A limited-use App Check token, for backends that enforce replay
  /// protection.
  ///
  /// Throws what `FirebaseAppCheck.getLimitedUseToken` throws when App Check
  /// can't produce a token, for example before App Check is activated on
  /// Android and web.
  Future<String> getLimitedUseToken();

  /// The App Check token, whenever it changes.
  ///
  /// For packages that keep a connection open and re-send the token when it
  /// is refreshed. Behaves as `FirebaseAppCheck.onTokenChange` does. On web,
  /// reading it throws a plain `Exception` until App Check is activated.
  Stream<String?> get onTokenChange;
}

/// The token the App Check SDKs give other Firebase SDKs when they can't
/// produce a real one: base64 for `{"error":"UNKNOWN_ERROR"}`.
///
/// The same value as `DefaultAppCheckTokenResult.DUMMY_TOKEN` on Android,
/// `kPlaceholderTokenValue` in the Apple SDK's AppCheckCore and the JS SDK's
/// `formatDummyToken` output.
///
/// For consumers of [AppCheckTokenProvider] that send the placeholder when a
/// token request fails, as the native SDKs do.
const String appCheckPlaceholderToken = 'eyJlcnJvciI6IlVOS05PV05fRVJST1IifQ==';

/// Hands out the FCM registration token for one [FirebaseApp].
///
/// The package that implements Messaging for an app registers one, so that
/// Firebase packages that attach the token to their own requests (as the
/// Functions SDKs do) can ask `app.getService<MessagingTokenProvider>()`
/// without depending on that package. `null` from `getService` means no
/// Messaging implementation is registered for the app.
///
/// Not for app code: use the Messaging package's own API instead.
abstract interface class MessagingTokenProvider implements FirebaseService {
  /// The FCM registration token the Messaging implementation holds, or
  /// `null` when it has none.
  ///
  /// Never prompts for notification permission. On Apple platforms this is a
  /// cached read only; on Android and web it may register a token when none
  /// is stored. On Android that differs from native Functions, whose
  /// Instance ID read returns the stored token or `null` at once and only
  /// starts a sync in the background: the Messaging SDK has no public read
  /// that returns only a stored token. On Android the answer is `null`
  /// when the manifest enables the installation ID
  /// (`firebase_messaging_installation_id_enabled`), as native Functions
  /// does: fetching a legacy token then creates a second registration, and
  /// FCM rejects sends to the installation ID. Never throws, unlike
  /// [AuthTokenProvider.getIdToken] and [AppCheckTokenProvider.getToken]:
  /// when the token can't be read the answer is `null`, as the FCM header is
  /// best-effort in the native Functions SDKs too. Messaging serves the
  /// default app only, in FlutterFire as in native FCM, so the answer is
  /// `null` for any other app.
  Future<String?> getFcmToken();
}
