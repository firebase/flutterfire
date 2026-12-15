// ignore_for_file: require_trailing_commas
// Copyright 2021 The Chromium Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
import 'dart:async';
import 'dart:js_interop';

import 'package:firebase_app_check_platform_interface/firebase_app_check_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart'
    show AppCheckTokenProvider, registerFirebaseServiceFactory;
import 'package:firebase_core_web/firebase_core_web.dart';
import 'package:firebase_core_web/firebase_core_web_interop.dart'
    as core_interop;
import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:web/web.dart' as web;

import 'src/internals.dart';
import 'src/interop/app_check.dart' as app_check_interop;

import 'src/firebase_app_check_version.dart';
import 'src/firebase_app_check_web_token_provider.dart';

class FirebaseAppCheckWeb extends FirebaseAppCheckPlatform {
  static const String _libraryName = 'flutter-fire-app-check';
  static const recaptchaTypeV3 = 'recaptcha-v3';
  static const recaptchaTypeEnterprise = 'enterprise';
  static const recaptchaTypeDebug = 'debug';
  static Map<String, StreamController<String?>> _tokenChangesListeners = {};

  /// Stub initializer to allow the [registerWith] to create an instance without
  /// registering the web delegates or listeners.
  FirebaseAppCheckWeb._() : super(appInstance: null);

  /// The entry point for the [FirebaseAuthWeb] class.
  FirebaseAppCheckWeb({required FirebaseApp app}) : super(appInstance: app);

  /// Called by PluginRegistry to register this plugin for Flutter Web
  static void registerWith(Registrar registrar) {
    FirebaseCoreWeb.registerLibraryVersion(_libraryName, packageVersion);

    FirebaseCoreWeb.registerService(
      'app-check',
      productNameOverride: 'app_check',
      ensurePluginInitialized: (firebaseApp) async {
        final instance = FirebaseAppCheckWeb(
          app: Firebase.app(firebaseApp.name),
        );
        String? recaptchaType;
        String? recaptchaSiteKey;
        try {
          recaptchaType = web.window.localStorage.getItem(
            _sessionKeyRecaptchaType(firebaseApp.name),
          );
          recaptchaSiteKey = web.window.localStorage.getItem(
            _sessionKeyRecaptchaSiteKey(firebaseApp.name),
          );

          // For backwards compatibility, with previously used session storage
          if (recaptchaType == null || recaptchaSiteKey == null) {
            recaptchaType = web.window.sessionStorage.getItem(
              _sessionKeyRecaptchaType(firebaseApp.name),
            );
            recaptchaSiteKey = web.window.sessionStorage.getItem(
              _sessionKeyRecaptchaSiteKey(firebaseApp.name),
            );
          }
        } catch (_) {
          // Accessing web storage throws a SecurityError when the user blocks
          // site data. Nothing can have been persisted then.
          recaptchaType = null;
          recaptchaSiteKey = null;
        }

        if (recaptchaType != null) {
          final WebProvider provider;
          if (recaptchaType == recaptchaTypeDebug) {
            final debugToken = recaptchaSiteKey?.isNotEmpty ?? false
                ? recaptchaSiteKey
                : null;
            provider = WebDebugProvider(debugToken: debugToken);
          } else if (recaptchaSiteKey != null) {
            if (recaptchaType == recaptchaTypeV3) {
              provider = ReCaptchaV3Provider(recaptchaSiteKey);
            } else if (recaptchaType == recaptchaTypeEnterprise) {
              provider = ReCaptchaEnterpriseProvider(recaptchaSiteKey);
            } else {
              throw Exception('Invalid recaptcha type: $recaptchaType');
            }
          } else {
            return;
          }
          await instance.activate(providerWeb: provider);
        }
      },
    );

    FirebaseAppCheckPlatform.instance = FirebaseAppCheckWeb.instance;
    // Makes App Check tokens available to other Firebase packages.
    registerFirebaseServiceFactory<AppCheckTokenProvider>(
      FirebaseAppCheckWebTokenProvider.new,
    );
  }

  /// Initializes a stub instance to allow the class to be registered.
  static FirebaseAppCheckWeb get instance {
    return FirebaseAppCheckWeb._();
  }

  static String _sessionKeyRecaptchaType(String appName) {
    return 'FlutterFire-$appName-recaptchaType';
  }

  static String _sessionKeyRecaptchaSiteKey(String appName) {
    return 'FlutterFire-$appName-recaptchaSiteKey';
  }

  /// The activated JS App Check instance of each app, by app name.
  ///
  /// Shared by every [FirebaseAppCheckWeb] created for the app, so that all
  /// of them see the same activation.
  static final Map<String, app_check_interop.AppCheck> _webAppChecks = {};

  /// The app's JS App Check instance. Throws if the app has not activated App
  /// Check.
  app_check_interop.AppCheck? get _delegate {
    final webAppCheck = _webAppChecks[app.name];
    if (webAppCheck == null) {
      throw Exception(
        "Before using other Firebase App Check APIs, FirebaseAppCheck.instance.activate() must be called first once you've initialized your Firebase app.",
      );
    }
    return webAppCheck;
  }

  @override
  FirebaseAppCheckPlatform delegateFor({required FirebaseApp app}) {
    return FirebaseAppCheckWeb(app: app);
  }

  @override
  FirebaseAppCheckWeb setInitialValues() {
    return this;
  }

  @override
  Future<void> dispose() async {
    final webAppCheck = _webAppChecks.remove(app.name);
    // Ends the app's token stream and removes the JS listener behind it.
    final tokenChanges = _tokenChangesListeners.remove(app.name);
    unawaited(webAppCheck?.idTokenChangedController?.close());
    unawaited(tokenChanges?.close());
  }

  @override
  Future<void> activate({
    WebProvider? providerWeb,
    AndroidAppCheckProvider? providerAndroid,
    AppleAppCheckProvider? providerApple,
    WindowsAppCheckProvider? providerWindows,
  }) async {
    // save the recaptcha type and site key for future startups
    if (providerWeb != null) {
      final String recaptchaType;
      if (providerWeb is WebDebugProvider) {
        recaptchaType = recaptchaTypeDebug;
      } else if (providerWeb is ReCaptchaV3Provider) {
        recaptchaType = recaptchaTypeV3;
      } else if (providerWeb is ReCaptchaEnterpriseProvider) {
        recaptchaType = recaptchaTypeEnterprise;
      } else {
        throw Exception('Invalid web provider: $providerWeb');
      }
      try {
        web.window.localStorage.setItem(
          _sessionKeyRecaptchaType(app.name),
          recaptchaType,
        );
        web.window.localStorage.setItem(
          _sessionKeyRecaptchaSiteKey(app.name),
          providerWeb is WebDebugProvider
              ? providerWeb.debugToken ?? ''
              : providerWeb.siteKey,
        );
      } catch (_) {
        // Accessing web storage throws a SecurityError when the user blocks
        // site data. Persisting is only for the next startup, so continue.
      }
    }

    // activate API no longer exists, recaptcha key has to be passed on initialization of app-check instance.
    return convertWebExceptions<Future<void>>(() async {
      final webAppCheck =
          _webAppChecks[app.name] ??
          app_check_interop.getAppCheckInstance(
            core_interop.app(app.name),
            providerWeb,
          );
      if (webAppCheck != null) {
        _webAppChecks[app.name] = webAppCheck;
      }
      _initialiseStreamController();
    });
  }

  void _initialiseStreamController() {
    if (_tokenChangesListeners[app.name] != null) {
      return;
    }
    // Read first, so that nothing is kept when the app has not activated App
    // Check.
    final webAppCheck = _delegate!;
    late final StreamController<String?> tokenChanges;
    tokenChanges = StreamController<String?>.broadcast(
      onCancel: () {
        tokenChanges.close();
        if (_tokenChangesListeners[app.name] == tokenChanges) {
          _tokenChangesListeners.remove(app.name);
        }
        webAppCheck.idTokenChangedController?.close();
      },
    );
    webAppCheck
        .onTokenChanged(app.name)
        .listen(
          (event) {
            if (!tokenChanges.isClosed) {
              tokenChanges.add(event.token.toDart);
            }
          },
          // Forward JS SDK errors (e.g. network failures during background
          // token refresh) to the broadcast controller instead of letting them
          // surface as unhandled zone errors. If nobody is listening on the
          // broadcast stream the error is silently dropped.
          onError: (Object error) {
            if (!tokenChanges.isClosed) {
              tokenChanges.addError(error);
            }
          },
        );
    _tokenChangesListeners[app.name] = tokenChanges;
  }

  @override
  Future<String?> getToken(bool forceRefresh) async {
    return (await getTokenResult(forceRefresh))?.token;
  }

  @override
  Future<AppCheckTokenResult?> getTokenResult(bool forceRefresh) async {
    return convertWebExceptions<Future<AppCheckTokenResult?>>(() async {
      app_check_interop.AppCheckTokenResultJsImpl result = await _delegate!
          .getToken(forceRefresh);
      return AppCheckTokenResult(token: result.token.toDart);
    });
  }

  @override
  Future<String> getLimitedUseToken() async {
    return convertWebExceptions<Future<String>>(() async {
      app_check_interop.AppCheckTokenResultJsImpl result = await _delegate!
          .getLimitedUseToken();
      return result.token.toDart;
    });
  }

  @override
  Future<void> setTokenAutoRefreshEnabled(
    bool isTokenAutoRefreshEnabled,
  ) async {
    return convertWebExceptions<Future<void>>(
      () async =>
          _delegate!.setTokenAutoRefreshEnabled(isTokenAutoRefreshEnabled),
    );
  }

  @override
  Stream<String?> get onTokenChange {
    _initialiseStreamController();
    return convertWebExceptions(() => _tokenChangesListeners[app.name]!.stream);
  }
}
