// ignore_for_file: require_trailing_commas
// Copyright 2019 The Chromium Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:_flutterfire_internals/_flutterfire_internals.dart';
import 'package:firebase_auth_platform_interface/src/method_channel/method_channel_multi_factor.dart';
import 'package:firebase_auth_platform_interface/src/method_channel/utils/convert_auth_provider.dart';
import 'package:firebase_auth_platform_interface/src/pigeon/messages.pigeon.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../firebase_auth_platform_interface.dart';
import 'method_channel_user.dart';
import 'method_channel_user_credential.dart';
import 'utils/exception.dart';

/// Method Channel delegate for [FirebaseAuthPlatform].
class MethodChannelFirebaseAuth extends FirebaseAuthPlatform {
  /// The [MethodChannelFirebaseAuth] method channel.
  static const MethodChannel channel = MethodChannel(
    'plugins.flutter.io/firebase_auth',
  );

  final _api = FirebaseAuthHostApi();

  /// Map of [MethodChannelFirebaseAuth] that can be get with Firebase App Name.
  static Map<String, MethodChannelFirebaseAuth>
  methodChannelFirebaseAuthInstances = <String, MethodChannelFirebaseAuth>{};

  static Map<String, MethodChannelMultiFactor> _multiFactorInstances =
      <String, MethodChannelMultiFactor>{};

  static final Map<String, StreamController<_ValueWrapper<UserPlatform>>>
  _authStateChangesListeners =
      <String, StreamController<_ValueWrapper<UserPlatform>>>{};

  static final Map<String, StreamController<_ValueWrapper<UserPlatform>>>
  _idTokenChangesListeners =
      <String, StreamController<_ValueWrapper<UserPlatform>>>{};

  static final Map<String, StreamController<_ValueWrapper<UserPlatform>>>
  _userChangesListeners =
      <String, StreamController<_ValueWrapper<UserPlatform>>>{};

  final List<Future<void>> _listenerRegistrations = <Future<void>>[];
  final List<StreamSubscription<dynamic>> _subscriptions =
      <StreamSubscription<dynamic>>[];
  bool _isDisposed = false;

  StreamController<T> _createBroadcastStream<T>() {
    return StreamController<T>.broadcast();
  }

  /// Returns a stub instance to allow the platform interface to access
  /// the class instance statically.
  static MethodChannelFirebaseAuth get instance {
    return MethodChannelFirebaseAuth._();
  }

  AuthPigeonFirebaseApp get pigeonDefault {
    return AuthPigeonFirebaseApp(
      appName: app.name,
      tenantId: tenantId,
      customAuthDomain: customAuthDomain,
    );
  }

  /// Internal stub class initializer.
  ///
  /// When the user code calls an auth method, the real instance is
  /// then initialized via the [delegateFor] method.
  MethodChannelFirebaseAuth._() : super(appInstance: null);

  /// Returns the ID token of the user signed in to [app], or `null` when no
  /// user is signed in.
  ///
  /// Asks the native plugin directly, without creating a
  /// [MethodChannelFirebaseAuth] for [app].
  static Future<String?> getIdTokenForApp(
    FirebaseApp app,
    bool forceRefresh,
  ) async {
    // Sends the tenant ID and auth domain of the app's instance, if it has
    // one, as a call on its current user does.
    final pigeonApp =
        methodChannelFirebaseAuthInstances[app.name]?.pigeonDefault ??
        AuthPigeonFirebaseApp(appName: app.name);
    try {
      final result = await FirebaseAuthUserHostApi().getIdToken(
        pigeonApp,
        forceRefresh,
      );
      return result.token;
    } catch (e, stack) {
      if (e is PlatformException &&
          platformExceptionToFirebaseAuthException(e).code ==
              'no-current-user') {
        return null;
      }
      convertPlatformException(e, stack);
    }
  }

  /// Creates a new instance with a given [FirebaseApp].
  MethodChannelFirebaseAuth({required FirebaseApp app})
    : super(appInstance: app) {
    // Create a app instance broadcast stream for native listener events
    _authStateChangesListeners[app.name] =
        _createBroadcastStream<_ValueWrapper<UserPlatform>>();
    _idTokenChangesListeners[app.name] =
        _createBroadcastStream<_ValueWrapper<UserPlatform>>();
    _userChangesListeners[app.name] =
        _createBroadcastStream<_ValueWrapper<UserPlatform>>();

    _listenerRegistrations.add(_registerIdTokenListener(app));
    _listenerRegistrations.add(_registerAuthStateListener(app));
  }

  Future<void> _registerIdTokenListener(FirebaseApp app) async {
    try {
      final channelName = await _api.registerIdTokenListener(pigeonDefault);
      if (_isDisposed) {
        return;
      }

      final events = EventChannel(channelName, channel.codec);
      _subscriptions.add(
        events
            .receiveGuardedBroadcastStream(onError: convertPlatformException)
            .listen((arguments) {
              if (!_isDisposed) {
                _handleIdTokenChangesListener(app.name, arguments);
              }
            }),
      );
      // ignore: avoid_catches_without_on_clauses
    } catch (_) {
      // Silently ignore errors during listener registration. This can happen
      // in test environments where the host API is not set up.
    }
  }

  Future<void> _registerAuthStateListener(FirebaseApp app) async {
    try {
      final channelName = await _api.registerAuthStateListener(pigeonDefault);
      if (_isDisposed) {
        return;
      }

      final events = EventChannel(channelName, channel.codec);
      _subscriptions.add(
        events
            .receiveGuardedBroadcastStream(onError: convertPlatformException)
            .listen((arguments) {
              if (!_isDisposed) {
                _handleAuthStateChangesListener(app.name, arguments);
              }
            }),
      );
      // ignore: avoid_catches_without_on_clauses
    } catch (_) {
      // Silently ignore errors during listener registration. This can happen
      // in test environments where the host API is not set up.
    }
  }

  @override
  UserPlatform? currentUser;

  @override
  String? languageCode;

  @override
  void sendAuthChangesEvent(String appName, UserPlatform? userPlatform) {
    assert(_userChangesListeners[appName] != null);

    _userChangesListeners[appName]!.add(_ValueWrapper(userPlatform));
  }

  /// Handles any incoming [authChanges] listener events.
  // Duplicate setting of [currentUser] in [_handleAuthStateChangesListener] & [_handleIdTokenChangesListener]
  // as iOS & Android do not guarantee correct ordering
  Future<void> _handleAuthStateChangesListener(
    String appName,
    Map<dynamic, dynamic> arguments,
  ) async {
    // ignore: close_sinks
    final streamController = _authStateChangesListeners[appName];
    MethodChannelFirebaseAuth? instance =
        methodChannelFirebaseAuthInstances[appName];

    if (streamController == null || instance == null) {
      return;
    }

    MethodChannelMultiFactor? multiFactorInstance =
        _multiFactorInstances[appName];
    if (multiFactorInstance == null) {
      multiFactorInstance = MethodChannelMultiFactor(instance);
      _multiFactorInstances[appName] = multiFactorInstance;
    }

    final userList = arguments['user'];
    if (userList == null) {
      instance.currentUser = null;
      streamController.add(const _ValueWrapper.absent());
    } else {
      final MethodChannelUser user = MethodChannelUser(
        instance,
        multiFactorInstance,
        InternalUserDetails.decode([
          InternalUserInfo.decode(userList[0]!),
          userList[1],
        ]),
      );

      instance.currentUser = user;
      streamController.add(_ValueWrapper(instance.currentUser));
    }
  }

  /// Handles any incoming [idTokenChanges] listener events.
  ///
  /// This handler also manages the [currentUser] along with sending events
  /// to any [userChanges] stream subscribers.
  Future<void> _handleIdTokenChangesListener(
    String appName,
    Map<dynamic, dynamic> arguments,
  ) async {
    // ignore: close_sinks
    final idTokenStreamController = _idTokenChangesListeners[appName];
    // ignore: close_sinks
    final userChangesStreamController = _userChangesListeners[appName];
    MethodChannelFirebaseAuth? instance =
        methodChannelFirebaseAuthInstances[appName];

    if (idTokenStreamController == null ||
        userChangesStreamController == null ||
        instance == null) {
      return;
    }
    MethodChannelMultiFactor? multiFactorInstance =
        _multiFactorInstances[appName];
    if (multiFactorInstance == null) {
      multiFactorInstance = MethodChannelMultiFactor(instance);
      _multiFactorInstances[appName] = multiFactorInstance;
    }

    final userList = arguments['user'];
    if (userList == null) {
      instance.currentUser = null;
      idTokenStreamController.add(const _ValueWrapper.absent());
      userChangesStreamController.add(const _ValueWrapper.absent());
    } else {
      final MethodChannelUser user = MethodChannelUser(
        instance,
        multiFactorInstance,
        InternalUserDetails.decode([
          InternalUserInfo.decode(userList[0]!),
          userList[1],
        ]),
      );

      instance.currentUser = user;
      idTokenStreamController.add(_ValueWrapper(user));
      userChangesStreamController.add(_ValueWrapper(user));
    }
  }

  /// Gets a [FirebaseAuthPlatform] with specific arguments such as a different
  /// [FirebaseApp].
  ///
  /// Instances are cached and reused for incoming event handlers.
  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) {
    return methodChannelFirebaseAuthInstances.putIfAbsent(app.name, () {
      return MethodChannelFirebaseAuth(app: app);
    });
  }

  @override
  Future<void> dispose() async {
    _isDisposed = true;

    await Future.wait(
      _listenerRegistrations.map((registration) {
        return registration.catchError((_) {});
      }),
    );

    await Future.wait(
      _subscriptions.map((subscription) => subscription.cancel()),
    );
    _subscriptions.clear();

    await _authStateChangesListeners.remove(app.name)?.close();
    await _idTokenChangesListeners.remove(app.name)?.close();
    await _userChangesListeners.remove(app.name)?.close();
    _multiFactorInstances.remove(app.name);
    methodChannelFirebaseAuthInstances.remove(app.name);
    currentUser = null;
  }

  @override
  MethodChannelFirebaseAuth setInitialValues({
    InternalUserDetails? currentUser,
    String? languageCode,
  }) {
    if (currentUser != null) {
      final multiFactor = MethodChannelMultiFactor(this);
      this.currentUser = MethodChannelUser(this, multiFactor, currentUser);
    }

    this.languageCode = languageCode;
    return this;
  }

  @override
  Future<void> useAuthEmulator(String host, int port) async {
    try {
      await _api.useEmulator(pigeonDefault, host, port);
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<void> applyActionCode(String code) async {
    try {
      await _api.applyActionCode(pigeonDefault, code);
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<ActionCodeInfo> checkActionCode(String code) async {
    try {
      final result = await _api.checkActionCode(pigeonDefault, code);

      return ActionCodeInfo(
        operation: result.operation,
        data: ActionCodeInfoData(
          email: result.data.email,
          previousEmail: result.data.previousEmail,
        ),
      );
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<void> confirmPasswordReset(String code, String newPassword) async {
    try {
      await _api.confirmPasswordReset(pigeonDefault, code, newPassword);
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<UserCredentialPlatform> createUserWithEmailAndPassword(
    String email,
    String password,
  ) async {
    try {
      final result = await _api.createUserWithEmailAndPassword(
        pigeonDefault,
        email,
        password,
      );
      MethodChannelUserCredential userCredential = MethodChannelUserCredential(
        this,
        result,
      );

      currentUser = userCredential.user;
      return userCredential;
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<UserCredentialPlatform> signInAnonymously() async {
    try {
      final result = await _api.signInAnonymously(pigeonDefault);

      MethodChannelUserCredential userCredential = MethodChannelUserCredential(
        this,
        result,
      );

      currentUser = userCredential.user;
      return userCredential;
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<UserCredentialPlatform> signInWithCredential(
    AuthCredential credential,
  ) async {
    try {
      final result = await _api.signInWithCredential(
        pigeonDefault,
        credential.asMap(),
      );

      MethodChannelUserCredential userCredential = MethodChannelUserCredential(
        this,
        result,
      );

      currentUser = userCredential.user;
      return userCredential;
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<UserCredentialPlatform> signInWithCustomToken(String token) async {
    try {
      final result = await _api.signInWithCustomToken(pigeonDefault, token);

      MethodChannelUserCredential userCredential = MethodChannelUserCredential(
        this,
        result,
      );

      currentUser = userCredential.user;
      return userCredential;
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<UserCredentialPlatform> signInWithEmailAndPassword(
    String email,
    String password,
  ) async {
    try {
      final result = await _api.signInWithEmailAndPassword(
        pigeonDefault,
        email,
        password,
      );

      MethodChannelUserCredential userCredential = MethodChannelUserCredential(
        this,
        result,
      );

      currentUser = userCredential.user;
      return userCredential;
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<UserCredentialPlatform> signInWithEmailLink(
    String email,
    String emailLink,
  ) async {
    try {
      final result = await _api.signInWithEmailLink(
        pigeonDefault,
        email,
        emailLink,
      );

      MethodChannelUserCredential userCredential = MethodChannelUserCredential(
        this,
        result,
      );

      currentUser = userCredential.user;
      return userCredential;
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<UserCredentialPlatform> signInWithProvider(
    AuthProvider provider,
  ) async {
    try {
      // To extract scopes and custom parameters from the provider
      final convertedProvider = convertToOAuthProvider(provider);

      final result = await _api.signInWithProvider(
        pigeonDefault,
        InternalSignInProvider(
          providerId: convertedProvider.providerId,
          scopes: convertedProvider is OAuthProvider
              ? convertedProvider.scopes
              : null,
          customParameters: convertedProvider is OAuthProvider
              ? convertedProvider.parameters
              : null,
        ),
      );

      MethodChannelUserCredential userCredential = MethodChannelUserCredential(
        this,
        result,
      );

      currentUser = userCredential.user;
      return userCredential;
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<UserCredentialPlatform> signInWithPopup(AuthProvider provider) {
    throw UnimplementedError(
      'signInWithPopup() is only supported on web based platforms',
    );
  }

  @override
  Future<void> signInWithRedirect(AuthProvider provider) {
    throw UnimplementedError(
      'signInWithRedirect() is only supported on web based platforms',
    );
  }

  @override
  Future<void> signOut() async {
    try {
      await _api.signOut(pigeonDefault);

      currentUser = null;
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<List<String>> fetchSignInMethodsForEmail(String email) async {
    try {
      final data = await _api.fetchSignInMethodsForEmail(pigeonDefault, email);

      return data.nonNulls.toList();
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  Stream<UserPlatform?> _streamChanges(
    Stream<_ValueWrapper<UserPlatform>> stream,
  ) async* {
    var isSignedOut = currentUser == null;
    yield currentUser;
    yield* stream.map((event) => event.value).where((user) {
      if (user == null && isSignedOut) {
        return false;
      }
      isSignedOut = user == null;
      return true;
    });
  }

  @override
  Stream<UserPlatform?> authStateChanges() async* {
    yield* _streamChanges(_authStateChangesListeners[app.name]!.stream);
  }

  @override
  Stream<UserPlatform?> idTokenChanges() async* {
    yield* _streamChanges(_idTokenChangesListeners[app.name]!.stream);
  }

  @override
  Stream<UserPlatform?> userChanges() async* {
    yield* _streamChanges(_userChangesListeners[app.name]!.stream);
  }

  @override
  Future<void> sendPasswordResetEmail(
    String email, [
    ActionCodeSettings? actionCodeSettings,
  ]) async {
    try {
      await _api.sendPasswordResetEmail(
        pigeonDefault,
        email,
        actionCodeSettings == null
            ? null
            : InternalActionCodeSettings(
                url: actionCodeSettings.url,
                handleCodeInApp: actionCodeSettings.handleCodeInApp,
                iOSBundleId: actionCodeSettings.iOSBundleId,
                androidPackageName: actionCodeSettings.androidPackageName,
                androidInstallApp: actionCodeSettings.androidInstallApp,
                androidMinimumVersion: actionCodeSettings.androidMinimumVersion,
                linkDomain: actionCodeSettings.linkDomain,
              ),
      );
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<void> sendSignInLinkToEmail(
    String email,
    ActionCodeSettings actionCodeSettings,
  ) async {
    try {
      await _api.sendSignInLinkToEmail(
        pigeonDefault,
        email,
        InternalActionCodeSettings(
          url: actionCodeSettings.url,
          handleCodeInApp: actionCodeSettings.handleCodeInApp,
          iOSBundleId: actionCodeSettings.iOSBundleId,
          linkDomain: actionCodeSettings.linkDomain,
          androidPackageName: actionCodeSettings.androidPackageName,
          androidInstallApp: actionCodeSettings.androidInstallApp,
          androidMinimumVersion: actionCodeSettings.androidMinimumVersion,
        ),
      );
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<void> setLanguageCode(String? languageCode) async {
    try {
      final newLanguageCode = await _api.setLanguageCode(
        pigeonDefault,
        languageCode,
      );

      this.languageCode = newLanguageCode;
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<void> setSettings({
    bool appVerificationDisabledForTesting = false,
    String? userAccessGroup,
    bool migrateCurrentUser = false,
    String? phoneNumber,
    String? smsCode,
    bool? forceRecaptchaFlow,
  }) async {
    if (migrateCurrentUser && userAccessGroup == null) {
      throw ArgumentError(
        'The [userAccessGroup] must be set when [migrateCurrentUser] is true.',
      );
    }

    if (phoneNumber != null && smsCode == null ||
        phoneNumber == null && smsCode != null) {
      throw ArgumentError(
        "The [smsCode] and the [phoneNumber] must both be either 'null' or a 'String''.",
      );
    }

    try {
      final InternalUserDetails? migratedUser = await _api.setSettings(
        pigeonDefault,
        InternalFirebaseAuthSettings(
          appVerificationDisabledForTesting: appVerificationDisabledForTesting,
          userAccessGroup: userAccessGroup,
          migrateCurrentUser: migrateCurrentUser,
          phoneNumber: phoneNumber,
          smsCode: smsCode,
          forceRecaptchaFlow: forceRecaptchaFlow,
        ),
      );

      // Native migration completes before this Future resolves, but auth-state
      // events are delivered asynchronously. Assign [currentUser] from the
      // returned user (same pattern as sign-in APIs) so callers don't observe a
      // stale or transiently-null cache. The events themselves come from the
      // native listener, which the migration triggers on its own.
      if (migratedUser != null) {
        MethodChannelMultiFactor? multiFactorInstance =
            _multiFactorInstances[app.name];
        if (multiFactorInstance == null) {
          multiFactorInstance = MethodChannelMultiFactor(this);
          _multiFactorInstances[app.name] = multiFactorInstance;
        }
        currentUser = MethodChannelUser(
          this,
          multiFactorInstance,
          migratedUser,
        );
      }
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<void> setPersistence(Persistence persistence) {
    throw UnimplementedError(
      'setPersistence() is only supported on web based platforms',
    );
  }

  @override
  Future<String> verifyPasswordResetCode(String code) async {
    try {
      final userEmail = await _api.verifyPasswordResetCode(pigeonDefault, code);

      return userEmail;
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<void> verifyPhoneNumber({
    String? phoneNumber,
    MultiFactorInfo? multiFactorInfo,
    required PhoneVerificationCompleted verificationCompleted,
    required PhoneVerificationFailed verificationFailed,
    required PhoneCodeSent codeSent,
    required PhoneCodeAutoRetrievalTimeout codeAutoRetrievalTimeout,
    String? autoRetrievedSmsCodeForTesting,
    Duration timeout = const Duration(seconds: 30),
    int? forceResendingToken,
    MultiFactorSession? multiFactorSession,
  }) async {
    if (defaultTargetPlatform == TargetPlatform.macOS) {
      throw UnimplementedError(
        'verifyPhoneNumber() is not available on MacOS platforms.',
      );
    }

    try {
      final eventChannelName = await _api.verifyPhoneNumber(
        pigeonDefault,
        InternalVerifyPhoneNumberRequest(
          phoneNumber: phoneNumber,
          multiFactorInfoId: multiFactorInfo?.uid,
          timeout: timeout.inMilliseconds,
          forceResendingToken: forceResendingToken,
          autoRetrievedSmsCodeForTesting: autoRetrievedSmsCodeForTesting,
          multiFactorSessionId: multiFactorSession?.id,
        ),
      );

      EventChannel(
        eventChannelName,
      ).receiveGuardedBroadcastStream(onError: convertPlatformException).listen(
        (arguments) {
          final name = arguments['name'];
          if (name == 'Auth#phoneVerificationCompleted') {
            final int token = arguments['token'];
            final String? smsCode = arguments['smsCode'];

            PhoneAuthCredential phoneAuthCredential =
                PhoneAuthProvider.credentialFromToken(token, smsCode: smsCode);
            verificationCompleted(phoneAuthCredential);
          } else if (name == 'Auth#phoneVerificationFailed') {
            final Map<dynamic, dynamic>? error = arguments['error'];
            final Map<dynamic, dynamic>? details = error?['details'];

            FirebaseAuthException exception = FirebaseAuthException(
              message: details?['message'] ?? error?['message'],
              code: details?['code'] ?? error?['code'] ?? 'unknown',
            );

            verificationFailed(exception);
          } else if (name == 'Auth#phoneCodeSent') {
            final String verificationId = arguments['verificationId'];
            final int? forceResendingToken = arguments['forceResendingToken'];

            codeSent(verificationId, forceResendingToken);
          } else if (name == 'Auth#phoneCodeAutoRetrievalTimeout') {
            final String verificationId = arguments['verificationId'];

            codeAutoRetrievalTimeout(verificationId);
          }
        },
      );
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<void> revokeTokenWithAuthorizationCode(
    String authorizationCode,
  ) async {
    if (defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        await _api.revokeTokenWithAuthorizationCode(
          pigeonDefault,
          authorizationCode,
        );
      } catch (e, stack) {
        convertPlatformException(e, stack);
      }
    } else {
      throw UnimplementedError(
        'revokeTokenWithAuthorizationCode() is only available on apple platforms.',
      );
    }
  }

  @override
  Future<void> revokeAccessToken(String accessToken) async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      throw UnimplementedError(
        'revokeAccessToken() is only available on the Android platform.',
      );
    }

    try {
      await _api.revokeAccessToken(pigeonDefault, accessToken);
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }

  @override
  Future<void> initializeRecaptchaConfig() async {
    try {
      await _api.initializeRecaptchaConfig(pigeonDefault);
    } catch (e, stack) {
      convertPlatformException(e, stack);
    }
  }
}

/// Simple helper class to make nullable values transferable through StreamControllers.
class _ValueWrapper<T> {
  const _ValueWrapper(this.value);

  const _ValueWrapper.absent() : value = null;

  final T? value;
}
