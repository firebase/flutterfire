// Copyright 2025 The Chromium Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import DeviceCheck
import FirebaseAppCheck
import FirebaseCore

#if canImport(FlutterMacOS)
  import FlutterMacOS
#else
  import Flutter
#endif

#if canImport(firebase_core)
  import firebase_core
#else
  import firebase_core_shared
#endif

let kFirebaseAppCheckChannelName = "plugins.flutter.io/firebase_app_check"
let kFirebaseAppCheckTokenChannelPrefix = "plugins.flutter.io/firebase_app_check/token/"

/// Has a fixed Objective-C name because `firebase_core` looks this class up by
/// name. Keep it in sync with `installAppCheckProviderFactoryIfLinked` in
/// FLTFirebaseCorePlugin.
@objc(FirebaseAppCheckPlugin)
public class FirebaseAppCheckPlugin: NSObject, FlutterPlugin,
  FLTFirebasePluginProtocol, FirebaseAppCheckHostApi
{
  private var eventChannels: [String: FlutterEventChannel] = [:]
  private var streamHandlers: [String: AppCheckTokenStreamHandler] = [:]
  private var providerFactory: FlutterAppCheckProviderFactory?

  /// The Apple SDK asks the installed factory for a provider during
  /// `FirebaseApp.configure()` and keeps that provider. `activate()`
  /// reconfigures the provider this factory handed out, so there must only
  /// ever be one factory.
  static let sharedProviderFactory = FlutterAppCheckProviderFactory()

  /// `firebase_core` calls this immediately before `FirebaseApp.configure()`.
  /// Flutter registers `firebase_core` first, so installing the factory from
  /// `register(with:)` alone would be too late.
  @objc static func installProviderFactory() {
    AppCheck.setAppCheckProviderFactory(sharedProviderFactory)
  }

  static let shared: FirebaseAppCheckPlugin = {
    let instance = FirebaseAppCheckPlugin()
    instance.providerFactory = sharedProviderFactory
    installProviderFactory()
    FLTFirebasePluginRegistry.sharedInstance().register(instance)
    return instance
  }()

  public static func register(with registrar: FlutterPluginRegistrar) {
    let binaryMessenger: FlutterBinaryMessenger

    #if os(macOS)
      binaryMessenger = registrar.messenger
    #elseif os(iOS)
      binaryMessenger = registrar.messenger()
    #endif

    let instance = shared
    instance.binaryMessenger = binaryMessenger
    FirebaseAppCheckHostApiSetup.setUp(binaryMessenger: binaryMessenger, api: instance)

    if FirebaseApp.responds(to: NSSelectorFromString("registerLibrary:withVersion:")) {
      FirebaseApp.perform(
        NSSelectorFromString("registerLibrary:withVersion:"),
        with: instance.firebaseLibraryName(),
        with: instance.firebaseLibraryVersion()
      )
    }
  }

  private var binaryMessenger: FlutterBinaryMessenger?

  func activate(
    appName: String, androidProvider: String?, appleProvider: String?,
    debugToken: String?, recaptchaSiteKey: String?, windowsProvider: String?,
    completion: @escaping (Result<Void, Error>) -> Void
  ) {
    guard let app = FLTFirebasePlugin.firebaseAppNamed(appName) else {
      completion(
        .failure(
          FlutterError(
            code: "unknown", message: "Firebase app not found: \(appName)", details: nil
          )
        )
      )
      return
    }
    let provider = appleProvider ?? "deviceCheck"

    providerFactory?.configure(
      app: app,
      providerName: provider,
      debugToken: debugToken,
      recaptchaSiteKey: recaptchaSiteKey
    )

    completion(.success(()))
  }

  func getToken(
    appName: String, forceRefresh: Bool,
    completion: @escaping (Result<String?, Error>) -> Void
  ) {
    guard let app = FLTFirebasePlugin.firebaseAppNamed(appName),
      let appCheck = AppCheck.appCheck(app: app)
    else {
      completion(
        .failure(
          FlutterError(
            code: "unknown", message: "App Check not available for app: \(appName)", details: nil
          )
        )
      )
      return
    }

    appCheck.token(forcingRefresh: forceRefresh) { token, error in
      if let error {
        completion(.failure(self.createFlutterError(error)))
      } else {
        completion(.success(token?.token))
      }
    }
  }

  func getTokenResult(
    appName: String, forceRefresh: Bool,
    completion: @escaping (Result<InternalAppCheckTokenResult?, Error>) -> Void
  ) {
    guard let app = FLTFirebasePlugin.firebaseAppNamed(appName),
      let appCheck = AppCheck.appCheck(app: app)
    else {
      completion(
        .failure(
          FlutterError(
            code: "unknown", message: "App Check not available for app: \(appName)", details: nil
          )
        )
      )
      return
    }

    appCheck.token(forcingRefresh: forceRefresh) { token, error in
      if let error {
        completion(.failure(self.createFlutterError(error)))
      } else {
        completion(
          .success(
            token.map {
              InternalAppCheckTokenResult(
                token: $0.token,
                expirationTimestamp: Int64($0.expirationDate.timeIntervalSince1970 * 1000)
              )
            }
          )
        )
      }
    }
  }

  func setTokenAutoRefreshEnabled(
    appName: String, isTokenAutoRefreshEnabled: Bool,
    completion: @escaping (Result<Void, Error>) -> Void
  ) {
    guard let app = FLTFirebasePlugin.firebaseAppNamed(appName),
      let appCheck = AppCheck.appCheck(app: app)
    else {
      completion(
        .failure(
          FlutterError(
            code: "unknown", message: "App Check not available for app: \(appName)", details: nil
          )
        )
      )
      return
    }
    appCheck.isTokenAutoRefreshEnabled = isTokenAutoRefreshEnabled
    completion(.success(()))
  }

  func registerTokenListener(
    appName: String,
    completion: @escaping (Result<String, Error>) -> Void
  ) {
    let name = kFirebaseAppCheckTokenChannelPrefix + appName

    guard let messenger = binaryMessenger else {
      completion(
        .failure(
          FlutterError(
            code: "no-messenger",
            message: "Binary messenger not available",
            details: nil
          )
        )
      )
      return
    }

    let channel = FlutterEventChannel(name: name, binaryMessenger: messenger)
    let handler = AppCheckTokenStreamHandler()
    channel.setStreamHandler(handler)

    eventChannels[name] = channel
    streamHandlers[name] = handler

    completion(.success(name))
  }

  func getLimitedUseAppCheckToken(
    appName: String,
    completion: @escaping (Result<String, Error>) -> Void
  ) {
    guard let app = FLTFirebasePlugin.firebaseAppNamed(appName),
      let appCheck = AppCheck.appCheck(app: app)
    else {
      completion(
        .failure(
          FlutterError(
            code: "unknown", message: "App Check not available for app: \(appName)", details: nil
          )
        )
      )
      return
    }

    appCheck.limitedUseToken { token, error in
      if let error {
        completion(.failure(self.createFlutterError(error)))
      } else {
        completion(.success(token?.token ?? ""))
      }
    }
  }

  // MARK: - FLTFirebasePluginProtocol

  public func didReinitializeFirebaseCore(_ completion: @escaping () -> Void) {
    for (_, channel) in eventChannels {
      channel.setStreamHandler(nil)
    }
    for (_, handler) in streamHandlers {
      _ = handler.onCancel(withArguments: nil)
    }
    eventChannels.removeAll()
    streamHandlers.removeAll()
    completion()
  }

  public func pluginConstants(for firebaseApp: FirebaseApp) -> [AnyHashable: Any] {
    [:]
  }

  public func firebaseLibraryName() -> String {
    "flutter-fire-app-check"
  }

  public func firebaseLibraryVersion() -> String {
    versionNumber
  }

  public func flutterChannelName() -> String {
    kFirebaseAppCheckChannelName
  }

  private func createFlutterError(_ error: Error) -> FlutterError {
    let nsError = error as NSError
    var code = "unknown"
    if nsError.domain == AppCheckErrorDomain {
      switch AppCheckErrorCode.Code(rawValue: nsError.code) {
      case .serverUnreachable:
        code = "server-unreachable"
      case .invalidConfiguration:
        code = "invalid-configuration"
      case .keychain:
        code = "code-keychain"
      case .unsupported:
        code = "code-unsupported"
      default:
        code = "unknown"
      }
    }
    return FlutterError(
      code: code,
      message: nsError.localizedDescription,
      details: nil
    )
  }
}

// MARK: - Token Stream Handler

class AppCheckTokenStreamHandler: NSObject, FlutterStreamHandler {
  private var observer: NSObjectProtocol?

  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    observer = NotificationCenter.default.addObserver(
      forName: NSNotification.Name("FIRAppCheckAppCheckTokenDidChangeNotification"),
      object: nil,
      queue: nil
    ) { notification in
      if let token = notification.userInfo?["FIRAppCheckTokenNotificationKey"] as? String {
        events(["token": token])
      }
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    if let observer {
      NotificationCenter.default.removeObserver(observer)
      self.observer = nil
    }
    return nil
  }
}

// MARK: - App Check Provider Factory

class FlutterAppCheckProviderFactory: NSObject, AppCheckProviderFactory {
  private var providers: [String: AppCheckProviderWrapper] = [:]

  func createProvider(with app: FirebaseApp) -> (any AppCheckProvider)? {
    if providers[app.name] == nil {
      let wrapper = AppCheckProviderWrapper()
      // Default to deviceCheck. activate() will reconfigure with the correct provider.
      wrapper.configure(
        app: app,
        providerName: "deviceCheck",
        debugToken: nil,
        recaptchaSiteKey: nil
      )
      providers[app.name] = wrapper
    }
    return providers[app.name]
  }

  func configure(
    app: FirebaseApp,
    providerName: String,
    debugToken: String?,
    recaptchaSiteKey: String?
  ) {
    if providers[app.name] == nil {
      providers[app.name] = AppCheckProviderWrapper()
    }
    providers[app.name]?.configure(
      app: app,
      providerName: providerName,
      debugToken: debugToken,
      recaptchaSiteKey: recaptchaSiteKey
    )
  }
}

class AppCheckProviderWrapper: NSObject, AppCheckProvider {
  private let lock = NSLock()
  private var lockedDelegateProvider: (any AppCheckProvider)?

  /// `activate()` replaces the provider on the main thread while the App Check
  /// SDK can be requesting a token from a background thread, so every access
  /// goes through `lock`.
  var delegateProvider: (any AppCheckProvider)? {
    get {
      lock.lock()
      defer { lock.unlock() }
      return lockedDelegateProvider
    }
    set {
      lock.lock()
      let previous = lockedDelegateProvider
      lockedDelegateProvider = newValue
      lock.unlock()
      // Release the replaced provider outside the lock.
      _ = previous
    }
  }

  func configure(
    app: FirebaseApp,
    providerName: String,
    debugToken: String?,
    recaptchaSiteKey: String?
  ) {
    switch providerName {
    case "debug":
      let priorEnvToken = getenv("AppCheckDebugToken").map { String(cString: $0) }
      if let debugToken, !debugToken.isEmpty {
        setenv("AppCheckDebugToken", debugToken, 1)
      }
      defer {
        if let priorEnvToken {
          setenv("AppCheckDebugToken", priorEnvToken, 1)
        } else {
          unsetenv("AppCheckDebugToken")
        }
      }
      // The debug token is not printed here. The native SDK logs a locally
      // generated token with instructions for registering it, and does not log
      // a token provisioned by the Firebase CLI.
      delegateProvider = AppCheckDebugProvider(app: app)
    case "appAttest":
      if #available(iOS 14.0, macOS 14.0, macCatalyst 14.0, tvOS 15.0, watchOS 9.0, *) {
        delegateProvider = AppAttestProvider(app: app)
      } else {
        delegateProvider = AppCheckDebugProvider(app: app)
      }
    case "appAttestWithDeviceCheckFallback":
      // A new enough OS is not sufficient: the device must also support App
      // Attest, which is often false on macOS. The SDK only reports that when a
      // token is first requested, so check the same capability it checks —
      // otherwise this provider never actually falls back. Typed as the
      // protocol to keep the availability-annotated type inside `#available`.
      var appAttestProvider: (any AppCheckProvider)?
      if #available(iOS 14.0, macOS 14.0, *), DCAppAttestService.shared.isSupported {
        appAttestProvider = AppAttestProvider(app: app)
      }
      delegateProvider = appAttestProvider ?? DeviceCheckProvider(app: app)
    case "recaptcha":
      #if os(iOS)
        // The reCAPTCHA Enterprise SDK can be left out of the build (CocoaPods,
        // or FIREBASE_APP_CHECK_WITHOUT_RECAPTCHA with Swift Package Manager).
        // RecaptchaProvider then raises an Objective-C exception, so look up the
        // class the Firebase SDK uses to detect it first.
        let recaptchaLinked = NSClassFromString("RecaptchaEnterprise.RCARecaptcha") != nil
        if recaptchaLinked, let recaptchaSiteKey {
          delegateProvider = RecaptchaProvider(app: app, siteKey: recaptchaSiteKey)
        } else {
          delegateProvider = nil
        }
        if !recaptchaLinked {
          print(
            "Firebase App Check: failed to initialize RecaptchaProvider. Link the reCAPTCHA Enterprise SDK."
          )
        } else if delegateProvider == nil {
          print(
            "Firebase App Check: failed to initialize RecaptchaProvider. Ensure site key is provided."
          )
        }
      #else
        print("Firebase App Check: reCAPTCHA is only supported on iOS.")
      #endif
    default:
      // deviceCheck
      delegateProvider = DeviceCheckProvider(app: app)
    }
  }

  func getToken(completion handler: @escaping (AppCheckToken?, Error?) -> Void) {
    guard let delegateProvider else {
      handler(
        nil,
        NSError(
          domain: "firebase_app_check", code: -1,
          userInfo: [NSLocalizedDescriptionKey: "Provider not configured"]
        )
      )
      return
    }
    delegateProvider.getToken(completion: handler)
  }

  // `getLimitedUseToken(completion:)` is optional on `AppCheckProvider`. Without
  // forwarding it, FirebaseAppCheck falls back to `getToken` and
  // `getLimitedUseToken()` returns standard (reusable) tokens, which services
  // with replay protection enforced (e.g. Firebase AI Logic) reject.
  func getLimitedUseToken(completion handler: @escaping (AppCheckToken?, Error?) -> Void) {
    guard let delegateProvider else {
      handler(
        nil,
        NSError(
          domain: "firebase_app_check", code: -1,
          userInfo: [NSLocalizedDescriptionKey: "Provider not configured"]
        )
      )
      return
    }
    if let getLimitedUseToken = delegateProvider.getLimitedUseToken {
      getLimitedUseToken(handler)
    } else {
      delegateProvider.getToken(completion: handler)
    }
  }
}
