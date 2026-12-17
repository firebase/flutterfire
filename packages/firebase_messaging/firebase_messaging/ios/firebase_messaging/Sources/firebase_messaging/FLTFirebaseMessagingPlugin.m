// Copyright 2020 The Chromium Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
#import <TargetConditionals.h>

#import <GoogleUtilities/GULAppDelegateSwizzler.h>
#if __has_include(<firebase_core/FLTFirebasePluginRegistry.h>)
#import <firebase_core/FLTFirebasePluginRegistry.h>
#else
#import <FLTFirebasePluginRegistry.h>
#endif
#import <objc/message.h>

#import "FLTFirebaseMessagingPlugin.h"

#if __has_include(<FirebaseAuth/FirebaseAuth.h>)
@import FirebaseAuth;
#endif

NSString *const kFLTFirebaseMessagingChannelName = @"plugins.flutter.io/firebase_messaging";

NSString *const kMessagingArgumentCode = @"code";
NSString *const kMessagingArgumentMessage = @"message";
NSString *const kMessagingArgumentAdditionalData = @"additionalData";
NSString *const kMessagingPresentationOptionsUserDefaults =
    @"flutter_firebase_messaging_presentation_options";
NSString *const kMessagingBackgroundMessageHandlerUserDefaults =
    @"flutter_firebase_messaging_background_message_handler";

// Messages sent to Dart before it has set up its handler on the channel, e.g. a push that made iOS
// launch the app in the background. Flutter only keeps one by default.
static const NSInteger kFLTFirebaseMessagingChannelBufferSize = 64;

@implementation FLTFirebaseMessagingPlugin {
  FlutterMethodChannel *_channel;
  NSObject<FlutterPluginRegistrar> *_registrar;
  NSData *_apnsToken;
  NSDictionary *_initialNotification;

  // Used to track if everything as been initialized before answering
  // to the initialNotification request
  BOOL _initialNotificationGathered;
  FLTFirebaseMethodCallResult *_initialNotificationResult;
  BOOL _initialNotificationResolved;

  NSString *_initialNotificationID;
  NSString *_notificationOpenedAppID;
  NSString *_foregroundUniqueIdentifier;

  // Track if scene delegate connected (for iOS 13+ scene delegate support)
  BOOL _sceneDidConnect;

  // FCM message IDs of the pushes being delivered right now, see beginDeliveringMessage:.
  NSMutableSet *_messageIDsBeingDelivered;

  // Whether Dart registered a background message handler during this run or the previous one.
  BOOL _backgroundMessageHandlerRegistered;

  // Guard against calling setupNotificationHandling twice
  BOOL _notificationHandlingSetup;
  BOOL _applicationObserverRegistered;

  // Set once APNs registration has been requested because FCM auto-init is enabled, so the
  // auto-init check is not re-run (and registerForRemoteNotifications not re-issued) on every
  // Firebase app initialization.
  BOOL _apnsRegistrationRequested;

#if TARGET_OS_OSX
  // Tracks when plugin registration occurred after the macOS launch notification.
  BOOL _missedApplicationDidFinishLaunchingNotification;
#endif

#ifdef __FF_NOTIFICATIONS_SUPPORTED_PLATFORM
  API_AVAILABLE(ios(10), macosx(10.14))
  __weak id<UNUserNotificationCenterDelegate> _originalNotificationCenterDelegate;
  API_AVAILABLE(ios(10), macosx(10.14))
  struct {
    unsigned int willPresentNotification : 1;
    unsigned int didReceiveNotificationResponse : 1;
    unsigned int openSettingsForNotification : 1;
  } _originalNotificationCenterDelegateRespondsTo;
#endif
}

#pragma mark - FlutterPlugin

// Sends a message to Dart. Messages sent before Dart has set up its handler on the channel wait in
// a buffer that only keeps one by default, so it is enlarged with every message: Flutter drops
// messages sent before the engine runs Dart, which is when UIScene apps register plugins, so it
// cannot be done once at registration.
- (void)invokeDartMethod:(NSString *)method
               arguments:(id _Nullable)arguments
                  result:(FlutterResult _Nullable)result {
  [_channel resizeChannelBuffer:kFLTFirebaseMessagingChannelBufferSize];
  [_channel invokeMethod:method arguments:arguments result:result];
}

// Sends a message to onBackgroundMessage. Dart holds a message that arrives before the handler is
// registered, which is only worth it when the app registers one, so it is told first.
- (void)invokeBackgroundMessageHandler:(NSDictionary *)message
                                result:(FlutterResult _Nullable)result {
  [self invokeDartMethod:@"Messaging#backgroundMessageHandlerExpected"
               arguments:@(_backgroundMessageHandlerRegistered)
                  result:nil];
  [self invokeDartMethod:@"Messaging#onBackgroundMessage" arguments:message result:result];
}

- (instancetype)init {
  self = [super init];
  if (self) {
    _initialNotificationGathered = NO;
    _sceneDidConnect = NO;
    _notificationHandlingSetup = NO;
    _applicationObserverRegistered = NO;
    _messageIDsBeingDelivered = [NSMutableSet set];
    // Read and reset once per run: registering the handler again sets it for the next run, so an
    // app that stops registering one stops being treated as having one. Missing (first run of
    // this version) counts as registered, to not drop a push before Dart has had a chance.
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    id registered = [defaults objectForKey:kMessagingBackgroundMessageHandlerUserDefaults];
    _backgroundMessageHandlerRegistered = registered == nil || [registered boolValue];
    [defaults setBool:NO forKey:kMessagingBackgroundMessageHandlerUserDefaults];
  }
  return self;
}

+ (instancetype)sharedInstance {
  static FLTFirebaseMessagingPlugin *sharedInstance = nil;
  static dispatch_once_t onceToken;
  dispatch_once(&onceToken, ^{
    sharedInstance = [[FLTFirebaseMessagingPlugin alloc] init];
  });
  return sharedInstance;
}

+ (void)configureNotificationCenterDelegate {
#ifdef __FF_NOTIFICATIONS_SUPPORTED_PLATFORM
  [[FLTFirebaseMessagingPlugin sharedInstance] configureNotificationCenterDelegate];
#endif
}

- (void)configureWithFlutterMethodChannel:(FlutterMethodChannel *)channel
                andFlutterPluginRegistrar:(NSObject<FlutterPluginRegistrar> *)registrar {
  _channel = channel;
  _registrar = registrar;

  if (!_applicationObserverRegistered) {
    _applicationObserverRegistered = YES;
    // Application
    // Dart -> `getInitialNotification`
    // ObjC -> Initialize other delegates & observers
    [[NSNotificationCenter defaultCenter]
        addObserver:self
           selector:@selector(application_onDidFinishLaunchingNotification:)
#if TARGET_OS_OSX
               name:NSApplicationDidFinishLaunchingNotification
#else
               name:UIApplicationDidFinishLaunchingNotification
#endif
             object:nil];
  }
}

+ (void)registerWithRegistrar:(NSObject<FlutterPluginRegistrar> *)registrar {
  FlutterMethodChannel *channel =
      [FlutterMethodChannel methodChannelWithName:kFLTFirebaseMessagingChannelName
                                  binaryMessenger:[registrar messenger]];
  FLTFirebaseMessagingPlugin *instance = [FLTFirebaseMessagingPlugin sharedInstance];
  [instance configureWithFlutterMethodChannel:channel andFlutterPluginRegistrar:registrar];
  // Register with internal FlutterFire plugin registry.
  [[FLTFirebasePluginRegistry sharedInstance] registerFirebasePlugin:instance];

  [registrar addMethodCallDelegate:instance channel:channel];
#if TARGET_OS_OSX
  if ([[NSApplication sharedApplication] isRunning]) {
    instance->_missedApplicationDidFinishLaunchingNotification = YES;
    [instance setupNotificationHandlingWithRemoteNotification:nil];
  }
#else
  [registrar publish:instance];  // iOS only supported
  if (@available(iOS 13.0, *)) {
    if ([registrar respondsToSelector:@selector(addSceneDelegate:)]) {
      [registrar performSelector:@selector(addSceneDelegate:) withObject:instance];
    }
    // UIScene registers plugins after didFinishLaunching / scene:willConnect.
    // If a scene is already connected those callbacks were missed, so run
    // setup now. setupNotificationHandling is idempotent if a callback still
    // arrives later. iOS re-delivers the APNs token when we register again.
    if ([UIApplication sharedApplication].connectedScenes.count > 0) {
      instance->_sceneDidConnect = YES;
      [instance setupNotificationHandlingWithRemoteNotification:nil];
    }
  }
#endif
}

- (void)handleMethodCall:(FlutterMethodCall *)call result:(FlutterResult)flutterResult {
  FLTFirebaseMethodCallErrorBlock errorBlock = ^(
      NSString *_Nullable code, NSString *_Nullable message, NSDictionary *_Nullable details,
      NSError *_Nullable error) {
    if (code == nil) {
      NSDictionary *errorDetails = [self NSDictionaryForNSError:error];
      code = errorDetails[kMessagingArgumentCode];
      message = errorDetails[kMessagingArgumentMessage];
      details = errorDetails;
    } else {
      details = @{
        kMessagingArgumentCode : code,
        kMessagingArgumentMessage : message,
      };
    }

    if ([@"unknown" isEqualToString:code]) {
      NSLog(@"FLTFirebaseMessaging: An error occurred while calling method %@, errorOrNil => %@",
            call.method, [error userInfo]);
    }

    flutterResult([FLTFirebasePlugin createFlutterErrorFromCode:code
                                                        message:message
                                                optionalDetails:details
                                             andOptionalNSError:error]);
  };

  FLTFirebaseMethodCallResult *methodCallResult =
      [FLTFirebaseMethodCallResult createWithSuccess:flutterResult andErrorBlock:errorBlock];

  // Before ensureAPNSTokenSetting: apps register the handler before Firebase is configured.
  if ([@"Messaging#backgroundMessageHandlerRegistered" isEqualToString:call.method]) {
    _backgroundMessageHandlerRegistered = YES;
    [[NSUserDefaults standardUserDefaults] setBool:YES
                                            forKey:kMessagingBackgroundMessageHandlerUserDefaults];
    methodCallResult.success(nil);
    return;
  }

  [self ensureAPNSTokenSetting];

  if ([@"Messaging#getInitialMessage" isEqualToString:call.method]) {
    _initialNotificationResult = methodCallResult;
    [self initialNotificationCallback];

  } else if ([@"Messaging#deleteToken" isEqualToString:call.method]) {
    [self messagingDeleteToken:call.arguments withMethodCallResult:methodCallResult];
  } else if ([@"Messaging#getAPNSToken" isEqualToString:call.method]) {
    [self messagingGetAPNSToken:call.arguments withMethodCallResult:methodCallResult];
  } else if ([@"Messaging#setForegroundNotificationPresentationOptions"
                 isEqualToString:call.method]) {
    [self messagingSetForegroundNotificationPresentationOptions:call.arguments
                                           withMethodCallResult:methodCallResult];
  } else if ([@"Messaging#getToken" isEqualToString:call.method]) {
    [self messagingGetToken:call.arguments withMethodCallResult:methodCallResult];
  } else if ([@"Messaging#getCachedToken" isEqualToString:call.method]) {
    [self messagingGetCachedToken:call.arguments withMethodCallResult:methodCallResult];
  } else if ([@"Messaging#register" isEqualToString:call.method]) {
    [self messagingRegister:call.arguments withMethodCallResult:methodCallResult];
  } else if ([@"Messaging#unregister" isEqualToString:call.method]) {
    [self messagingUnregister:call.arguments withMethodCallResult:methodCallResult];
  } else if ([@"Messaging#getNotificationSettings" isEqualToString:call.method]) {
    if (@available(iOS 10, macOS 10.14, *)) {
      [self messagingGetNotificationSettings:call.arguments withMethodCallResult:methodCallResult];
    } else {
      // Defaults handled in Dart.
      methodCallResult.success(@{});
    }
  } else if ([@"Messaging#requestPermission" isEqualToString:call.method]) {
    if (@available(iOS 10, macOS 10.14, *)) {
      [self messagingRequestPermission:call.arguments withMethodCallResult:methodCallResult];
    } else {
      // Defaults handled in Dart.
      methodCallResult.success(@{});
    }
  } else if ([@"Messaging#setAutoInitEnabled" isEqualToString:call.method]) {
    [self messagingSetAutoInitEnabled:call.arguments withMethodCallResult:methodCallResult];
  } else if ([@"Messaging#subscribeToTopic" isEqualToString:call.method]) {
    [self messagingSubscribeToTopic:call.arguments withMethodCallResult:methodCallResult];
  } else if ([@"Messaging#unsubscribeFromTopic" isEqualToString:call.method]) {
    [self messagingUnsubscribeFromTopic:call.arguments withMethodCallResult:methodCallResult];
  } else if ([@"Messaging#startBackgroundIsolate" isEqualToString:call.method]) {
    methodCallResult.success(nil);
  } else {
    methodCallResult.success(FlutterMethodNotImplemented);
  }
}

- (FIRMessaging *)messagingWithDelegate {
  FIRMessaging *messaging = [FIRMessaging messaging];
  messaging.delegate = self;
  return messaging;
}

- (void)messagingSetForegroundNotificationPresentationOptions:(id)arguments
                                         withMethodCallResult:
                                             (FLTFirebaseMethodCallResult *)result {
  NSMutableDictionary *persistedOptions = [NSMutableDictionary dictionary];
  if ([arguments[@"alert"] isEqual:@(YES)]) {
    persistedOptions[@"alert"] = @YES;
  }
  if ([arguments[@"badge"] isEqual:@(YES)]) {
    persistedOptions[@"badge"] = @YES;
  }
  if ([arguments[@"sound"] isEqual:@(YES)]) {
    persistedOptions[@"sound"] = @YES;
  }

  [[NSUserDefaults standardUserDefaults] setObject:persistedOptions
                                            forKey:kMessagingPresentationOptionsUserDefaults];
  result.success(nil);
}

#pragma mark - Firebase Messaging Delegate

- (void)messaging:(nonnull FIRMessaging *)messaging
    didReceiveRegistrationToken:(nullable NSString *)fcmToken {
  // Don't crash if the token is reset.
  if (fcmToken == nil) {
    return;
  }

  // Send to Dart.
  [self invokeDartMethod:@"Messaging#onTokenRefresh" arguments:fcmToken result:nil];

  // If the users AppDelegate implements messaging:didReceiveRegistrationToken: then call it as well
  // so we don't break other libraries.
  SEL messaging_didReceiveRegistrationTokenSelector =
      NSSelectorFromString(@"messaging:didReceiveRegistrationToken:");
  if ([[GULAppDelegateSwizzler sharedApplication].delegate
          respondsToSelector:messaging_didReceiveRegistrationTokenSelector]) {
    void (*usersDidReceiveRegistrationTokenIMP)(id, SEL, FIRMessaging *, NSString *) =
        (typeof(usersDidReceiveRegistrationTokenIMP))&objc_msgSend;
    usersDidReceiveRegistrationTokenIMP([GULAppDelegateSwizzler sharedApplication].delegate,
                                        messaging_didReceiveRegistrationTokenSelector, messaging,
                                        fcmToken);
  }
}

- (void)messaging:(nonnull FIRMessaging *)messaging
    didReceiveRegistration:(nullable NSString *)installationId {
  if (installationId == nil) {
    return;
  }

  [self invokeDartMethod:@"Messaging#onRegistered" arguments:installationId result:nil];

  // If the users AppDelegate implements messaging:didReceiveRegistration: then call it as well
  // so we don't break other libraries.
  SEL messaging_didReceiveRegistrationSelector =
      NSSelectorFromString(@"messaging:didReceiveRegistration:");
  if ([[GULAppDelegateSwizzler sharedApplication].delegate
          respondsToSelector:messaging_didReceiveRegistrationSelector]) {
    void (*usersDidReceiveRegistrationIMP)(id, SEL, FIRMessaging *, NSString *) =
        (typeof(usersDidReceiveRegistrationIMP))&objc_msgSend;
    usersDidReceiveRegistrationIMP([GULAppDelegateSwizzler sharedApplication].delegate,
                                   messaging_didReceiveRegistrationSelector, messaging,
                                   installationId);
  }
}

- (void)messaging:(nonnull FIRMessaging *)messaging
    didUnregister:(nonnull NSString *)installationId {
  [self invokeDartMethod:@"Messaging#onUnregistered" arguments:installationId result:nil];

  // If the users AppDelegate implements messaging:didUnregister: then call it as well
  // so we don't break other libraries.
  SEL messaging_didUnregisterSelector = NSSelectorFromString(@"messaging:didUnregister:");
  if ([[GULAppDelegateSwizzler sharedApplication].delegate
          respondsToSelector:messaging_didUnregisterSelector]) {
    void (*usersDidUnregisterIMP)(id, SEL, FIRMessaging *, NSString *) =
        (typeof(usersDidUnregisterIMP))&objc_msgSend;
    usersDidUnregisterIMP([GULAppDelegateSwizzler sharedApplication].delegate,
                          messaging_didUnregisterSelector, messaging, installationId);
  }
}

#pragma mark - NSNotificationCenter Observers

- (void)setupNotificationHandlingWithRemoteNotification:
    (nullable NSDictionary *)remoteNotification {
  [self setupNotificationHandlingWithRemoteNotification:remoteNotification actionIdentifier:nil];
}

- (void)registerForRemoteNotifications {
#if TARGET_OS_OSX
  if (@available(macOS 10.14, *)) {
    [[NSApplication sharedApplication] registerForRemoteNotifications];
  }
#else
  [[UIApplication sharedApplication] registerForRemoteNotifications];
#endif
}

// Registers for APNs if FCM auto-init is enabled. Registration is deferred while auto-init is
// disabled so the APNs token cannot trigger FCM registration before the user opts in (see
// `messagingSetAutoInitEnabled:`, which registers once they do).
//
// `[FIRMessaging messaging]` requires a configured default FIRApp. When Firebase is initialized
// from Dart (`Firebase.initializeApp(options:)` with no GoogleService-Info.plist / native
// `FirebaseApp.configure()`), the default app does not exist yet at launch, so `[FIRMessaging
// messaging]` is nil and `isAutoInitEnabled` reads as NO. In that case the check is skipped here
// and re-run from `pluginConstantsForFIRApp:` once Dart has configured the app.
//
// Safe to call repeatedly: APNs registration is only requested once per process.
- (void)registerForRemoteNotificationsIfAutoInitEnabled {
  if (_apnsRegistrationRequested) {
    return;
  }
  // Checked via FIRApp.allApps rather than `[FIRApp defaultApp]` / `[FIRMessaging messaging]` so
  // a not-yet-configured app does not log the misleading "default Firebase app has not yet been
  // configured" (I-COR000003) warning during launch.
  if ([FLTFirebasePlugin firebaseAppNamed:@"[DEFAULT]"] == nil) {
    return;
  }
  if (![FIRMessaging messaging].isAutoInitEnabled) {
    return;
  }
  _apnsRegistrationRequested = YES;
  [self registerForRemoteNotifications];
  // Forward an APNs token that may have arrived before Firebase was configured.
  [self ensureAPNSTokenSetting];
}

#ifdef __FF_NOTIFICATIONS_SUPPORTED_PLATFORM
- (void)configureNotificationCenterDelegate {
  // Set UNUserNotificationCenter but preserve original delegate if necessary.
  if (@available(iOS 10.0, macOS 10.14, *)) {
    BOOL shouldReplaceDelegate = YES;
    UNUserNotificationCenter *notificationCenter =
        [UNUserNotificationCenter currentNotificationCenter];
    id<UNUserNotificationCenterDelegate> currentDelegate = notificationCenter.delegate;

    if (currentDelegate == self) {
      return;
    }

    if (currentDelegate != nil) {
#if !TARGET_OS_OSX
      // If a UNUserNotificationCenterDelegate is set and it conforms to
      // FlutterAppLifeCycleProvider then we don't want to replace it on iOS as the earlier
      // call to `[_registrar addApplicationDelegate:self];` will automatically delegate calls
      // to this plugin. If we replace it, it will cause a stack overflow as our original
      // delegate forwarding handler below causes an infinite loop of forwarding. See
      // https://github.com/firebasefire/issues/4026.
      if ([currentDelegate conformsToProtocol:@protocol(FlutterAppLifeCycleProvider)]) {
        // Note this one only executes if Firebase swizzling is **enabled**.
        shouldReplaceDelegate = NO;
      }
#endif

      if (shouldReplaceDelegate) {
        _originalNotificationCenterDelegate = currentDelegate;
        _originalNotificationCenterDelegateRespondsTo.openSettingsForNotification =
            (unsigned int)[_originalNotificationCenterDelegate
                respondsToSelector:@selector(userNotificationCenter:openSettingsForNotification:)];
        _originalNotificationCenterDelegateRespondsTo.willPresentNotification =
            (unsigned int)[_originalNotificationCenterDelegate
                respondsToSelector:@selector(userNotificationCenter:willPresentNotification:
                                             withCompletionHandler:)];
        _originalNotificationCenterDelegateRespondsTo.didReceiveNotificationResponse =
            (unsigned int)[_originalNotificationCenterDelegate
                respondsToSelector:@selector(userNotificationCenter:didReceiveNotificationResponse:
                                             withCompletionHandler:)];
      }
    }

    if (shouldReplaceDelegate) {
      __strong FLTFirebasePlugin<UNUserNotificationCenterDelegate> *strongSelf = self;
      notificationCenter.delegate = strongSelf;
    }
  }
}
#endif

- (void)setupNotificationHandlingWithRemoteNotification:(nullable NSDictionary *)remoteNotification
                                       actionIdentifier:(nullable NSString *)actionIdentifier {
  // If notification handling was already set up (e.g. from
  // application_onDidFinishLaunchingNotification) and we're called again (e.g. from
  // scene:willConnectToSession:), only process the notification but skip delegate/swizzler
  // re-registration to avoid _originalNotificationCenterDelegate being set to self, which causes
  // infinite recursion in didReceiveNotificationResponse. See #18037.
  if (_notificationHandlingSetup) {
    if (remoteNotification != nil) {
      _initialNotification =
          [FLTFirebaseMessagingPlugin remoteMessageUserInfoToDict:remoteNotification
                                             withActionIdentifier:actionIdentifier];
      _initialNotificationID = remoteNotification[@"gcm.message_id"];
      _initialNotificationGathered = YES;
      [self initialNotificationCallback];
    } else if (_sceneDidConnect && !_initialNotificationGathered) {
      // Scene connected with no notification — delay to allow didReceiveRemoteNotification
      dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)),
                     dispatch_get_main_queue(), ^{
                       if (!self->_initialNotificationGathered) {
                         self->_initialNotificationGathered = YES;
                         [self initialNotificationCallback];
                       }
                     });
    }
    return;
  }
  _notificationHandlingSetup = YES;

  if (remoteNotification != nil) {
    // If remoteNotification exists, it is the notification that opened the app.
    _initialNotification =
        [FLTFirebaseMessagingPlugin remoteMessageUserInfoToDict:remoteNotification
                                           withActionIdentifier:actionIdentifier];
    _initialNotificationID = remoteNotification[@"gcm.message_id"];
    _initialNotificationGathered = YES;
    [self initialNotificationCallback];
  } else if (_sceneDidConnect) {
    // For scene delegates, if no notification was found in connectionOptions,
    // delay marking as gathered to allow didReceiveRemoteNotification to fire first
    // for contentAvailable notifications that caused the app to launch
    [self markInitialNotificationGatheredAfterDelay];
  } else {
#if !TARGET_OS_OSX
    if (@available(iOS 13.0, *)) {
      // Scene delegate launch notification responses arrive after didFinishLaunching.
      // Give scene:willConnectToSession:options: a chance to provide the tapped notification
      // before resolving getInitialMessage() as nil.
      [self markInitialNotificationGatheredAfterDelay];
    } else {
#endif
      // For non-scene delegate apps, mark as gathered immediately
      _initialNotificationGathered = YES;
      [self initialNotificationCallback];
#if !TARGET_OS_OSX
    }
#endif
  }

  [GULAppDelegateSwizzler registerAppDelegateInterceptor:self];
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];

  SEL didReceiveRemoteNotificationWithCompletionSEL =
      NSSelectorFromString(@"application:didReceiveRemoteNotification:fetchCompletionHandler:");
  if ([[GULAppDelegateSwizzler sharedApplication].delegate
          respondsToSelector:didReceiveRemoteNotificationWithCompletionSEL]) {
    // noop - user has own implementation of this method in their AppDelegate, this
    // means GULAppDelegateSwizzler will have already replaced it with a donor method
  } else {
    // add our own donor implementation of
    // application:didReceiveRemoteNotification:fetchCompletionHandler:
    Method donorMethod = class_getInstanceMethod(object_getClass(self),
                                                 didReceiveRemoteNotificationWithCompletionSEL);
    class_addMethod(object_getClass([GULAppDelegateSwizzler sharedApplication].delegate),
                    didReceiveRemoteNotificationWithCompletionSEL,
                    method_getImplementation(donorMethod), method_getTypeEncoding(donorMethod));
  }
#if !TARGET_OS_OSX
  // `[_registrar addApplicationDelegate:self];` alone doesn't work for notifications to be received
  // without the above swizzling This commit:
  // https://github.com/google/GoogleUtilities/pull/162/files#diff-6bb6d1c46632fc66405a524071cc4baca5fc6a1a6c0eefef81d8c3e2c89cbc13L520-L533
  // broke notifications which was released with firebase-ios-sdk v11.0.0
  [_registrar addApplicationDelegate:self];
#endif

#ifdef __FF_NOTIFICATIONS_SUPPORTED_PLATFORM
  [self configureNotificationCenterDelegate];
#endif

  // We automatically register for remote notifications as
  // application:didReceiveRemoteNotification:fetchCompletionHandler: will not get called unless
  // registerForRemoteNotifications is called early on during app initialization, calling this from
  // Dart would be too late. Registration is skipped when auto-init is disabled, or deferred to
  // `pluginConstantsForFIRApp:` when Firebase has not been configured natively yet.
  [self registerForRemoteNotificationsIfAutoInitEnabled];
}

- (void)markInitialNotificationGatheredAfterDelay {
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)),
                 dispatch_get_main_queue(), ^{
                   if (!self->_initialNotificationGathered) {
                     self->_initialNotificationGathered = YES;
                     [self initialNotificationCallback];
                   }
                 });
}

- (void)application_onDidFinishLaunchingNotification:(nonnull NSNotification *)notification {
  // Setup UIApplicationDelegate.
#if TARGET_OS_OSX
  id launchNotification = notification.userInfo[NSApplicationLaunchUserNotificationKey];
  NSDictionary *remoteNotification = nil;
  if ([launchNotification isKindOfClass:[NSDictionary class]]) {
    remoteNotification = launchNotification;
  } else if ([launchNotification isKindOfClass:[UNNotificationResponse class]]) {
    // UNNotificationResponse exposes the payload via its content, not a top-level `userInfo`,
    // so it has to be unwrapped explicitly. Without this the payload is dropped and
    // getInitialMessage() resolves with null when the app is launched by tapping a
    // notification.
    remoteNotification =
        ((UNNotificationResponse *)launchNotification).notification.request.content.userInfo;
  } else if ([launchNotification respondsToSelector:@selector(userInfo)]) {
    // Covers the deprecated NSUserNotification, which does expose `userInfo` directly.
    remoteNotification = [launchNotification userInfo];
  }
#else
  NSDictionary *remoteNotification =
      notification.userInfo[UIApplicationLaunchOptionsRemoteNotificationKey];
#endif
  [self setupNotificationHandlingWithRemoteNotification:remoteNotification];
}

#pragma mark - UNUserNotificationCenter Delegate Methods

#ifdef __FF_NOTIFICATIONS_SUPPORTED_PLATFORM
// Called when a notification is received whilst the app is in the foreground.
- (void)userNotificationCenter:(UNUserNotificationCenter *)center
       willPresentNotification:(UNNotification *)notification
         withCompletionHandler:
             (void (^)(UNNotificationPresentationOptions options))completionHandler
    API_AVAILABLE(macos(10.14), ios(10.0)) {
  // We only want to handle FCM notifications.

  // FIX - bug on iOS 18 which results in duplicate foreground notifications posted
  // See this Apple issue: https://forums.developer.apple.com/forums/thread/761597
  // when it has been resolved, "_foregroundUniqueIdentifier" can be removed (i.e. the commit for
  // this fix)
  NSDictionary *userInfo = notification.request.content.userInfo;
  NSString *messageID = userInfo[@"gcm.message_id"];

  BOOL shouldCheckForDuplicate = NO;
#if !TARGET_OS_OSX
  if (@available(iOS 18.0, *)) {
    if (!@available(iOS 18.1, *)) {
      // Only iOS 18.0 specifically
      shouldCheckForDuplicate = [messageID isEqualToString:_foregroundUniqueIdentifier];
    }
  }
#endif

  if (messageID && !shouldCheckForDuplicate) {
    NSDictionary *notificationDict =
        [FLTFirebaseMessagingPlugin NSDictionaryFromUNNotification:notification];
    [self invokeDartMethod:@"Messaging#onMessage" arguments:notificationDict result:nil];
  }

  // When AppDelegate owns UNUserNotificationCenter, Flutter forwards this callback to every
  // plugin with the same completion handler. The first call decides the banner. None suppresses
  // every later plugin, including a local notification whose payload copied gcm.message_id.
  // See #18699.
  //
  // Call the handler when:
  //   - another delegate was replaced and must receive the callback, or
  //   - this plugin is the notification center delegate, so nobody else will answer, or
  //   - Flutter forwarded a remote FCM notification (aps + gcm.message_id). Always answer,
  //     including with None, so a foreground FCM notification stays hidden unless the app
  //     opted in via setForegroundNotificationPresentationOptions. Leave a forwarded local
  //     notification unanswered so the plugin that posted it can present it.
  BOOL ownsNotificationCenter = (center.delegate == self);
  BOOL isRemoteFCMNotification = (messageID != nil && userInfo[@"aps"] != nil);
  UNNotificationPresentationOptions presentationOptions = UNNotificationPresentationOptionNone;
  NSDictionary *persistedOptions = [[NSUserDefaults standardUserDefaults]
      dictionaryForKey:kMessagingPresentationOptionsUserDefaults];
  if (persistedOptions != nil) {
    if ([persistedOptions[@"alert"] isEqual:@(YES)]) {
      presentationOptions |= UNNotificationPresentationOptionAlert;
    }
    if ([persistedOptions[@"badge"] isEqual:@(YES)]) {
      presentationOptions |= UNNotificationPresentationOptionBadge;
    }
    if ([persistedOptions[@"sound"] isEqual:@(YES)]) {
      presentationOptions |= UNNotificationPresentationOptionSound;
    }
  }
  if (_originalNotificationCenterDelegate != nil &&
      _originalNotificationCenterDelegateRespondsTo.willPresentNotification) {
    [_originalNotificationCenterDelegate userNotificationCenter:center
                                        willPresentNotification:notification
                                          withCompletionHandler:completionHandler];
  } else if (ownsNotificationCenter || isRemoteFCMNotification) {
    completionHandler(presentationOptions);
  }

  // Store notification identifier for iOS 18.0 duplicate detection
#if !TARGET_OS_OSX
  if (@available(iOS 18.0, *)) {
    if (!@available(iOS 18.1, *)) {
      _foregroundUniqueIdentifier = messageID;
    }
  }
#endif
}

// Called when a user interacts with a notification.
- (void)userNotificationCenter:(UNUserNotificationCenter *)center
    didReceiveNotificationResponse:(UNNotificationResponse *)response
             withCompletionHandler:(void (^)(void))completionHandler
    API_AVAILABLE(macos(10.14), ios(10.0)) {
  NSDictionary *remoteNotification = response.notification.request.content.userInfo;
  _notificationOpenedAppID = remoteNotification[@"gcm.message_id"];
  NSDictionary *notificationDict =
      [FLTFirebaseMessagingPlugin remoteMessageUserInfoToDict:remoteNotification
                                         withActionIdentifier:response.actionIdentifier];

#if TARGET_OS_OSX
  if (_missedApplicationDidFinishLaunchingNotification && _initialNotification == nil) {
    _initialNotification = notificationDict;
    _initialNotificationID = _notificationOpenedAppID;
    _initialNotificationGathered = YES;
  }
#endif

  BOOL tappedInitialNotification =
      _notificationOpenedAppID != nil &&
      [_initialNotificationID isEqualToString:_notificationOpenedAppID];

  BOOL initialNotificationResolved;
  @synchronized(self) {
    initialNotificationResolved = _initialNotificationResolved;
  }

  if (tappedInitialNotification && _initialNotification != nil) {
    if (!initialNotificationResolved) {
      _initialNotification = notificationDict;
      [self initialNotificationCallback];
    } else {
      // Dart calls getInitialMessage() once, so a tap after it resolved null (the stored push
      // launched the app in the background) must go through onMessageOpenedApp. See #18793.
      _initialNotification = nil;
      tappedInitialNotification = NO;
    }
  }

  // We only want to handle FCM notifications and stop firing `onMessageOpenedApp()` when app is
  // coming from a terminated state.
  if (_notificationOpenedAppID != nil && !tappedInitialNotification) {
    [self invokeDartMethod:@"Messaging#onMessageOpenedApp" arguments:notificationDict result:nil];
  }

  // Same ownership rule as willPresentNotification. Calling the shared handler consumes the
  // tap. A local notification may copy gcm.message_id; aps is what APNs puts on a remote one.
  // See #18699.
  BOOL ownsNotificationCenter = (center.delegate == self);
  BOOL isRemoteFCMNotification =
      (_notificationOpenedAppID != nil && remoteNotification[@"aps"] != nil);
  if (_originalNotificationCenterDelegate != nil &&
      _originalNotificationCenterDelegateRespondsTo.didReceiveNotificationResponse) {
    [_originalNotificationCenterDelegate userNotificationCenter:center
                                 didReceiveNotificationResponse:response
                                          withCompletionHandler:completionHandler];
  } else if (ownsNotificationCenter || isRemoteFCMNotification) {
    completionHandler();
  }
}

// We don't use this for FlutterFire, but for the purpose of forwarding to any original delegates we
// implement this.
- (void)userNotificationCenter:(UNUserNotificationCenter *)center
    openSettingsForNotification:(nullable UNNotification *)notification
    API_AVAILABLE(macos(10.14), ios(10.0)) {
  // Forward on to any other delegates.
  if (_originalNotificationCenterDelegate != nil &&
      _originalNotificationCenterDelegateRespondsTo.openSettingsForNotification) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunguarded-availability-new"
    [_originalNotificationCenterDelegate userNotificationCenter:center
                                    openSettingsForNotification:notification];
#pragma clang diagnostic pop
  }
}

#endif

#pragma mark - AppDelegate Methods

#if TARGET_OS_OSX
// Called when `registerForRemoteNotifications` completes successfully.
- (void)application:(NSApplication *)application
    didRegisterForRemoteNotificationsWithDeviceToken:(NSData *)deviceToken {
#else
- (void)application:(UIApplication *)application
    didRegisterForRemoteNotificationsWithDeviceToken:(NSData *)deviceToken {
#endif
  FIRMessaging *messaging = [FIRMessaging messaging];
  if (!messaging.isAutoInitEnabled) {
    _apnsToken = deviceToken;
    return;
  }
  // Unknown reads aps-environment from the provisioning profile. DEBUG is not
  // that environment: a release build can still be development-signed.
  [messaging setAPNSToken:deviceToken type:FIRMessagingAPNSTokenTypeUnknown];
}

#if TARGET_OS_OSX
// Called when `registerForRemoteNotifications` fails to complete.
- (void)application:(NSApplication *)application
    didFailToRegisterForRemoteNotificationsWithError:(NSError *)error {
#else
- (void)application:(UIApplication *)application
    didFailToRegisterForRemoteNotificationsWithError:(NSError *)error {
#endif
  NSLog(@"%@", error.localizedDescription);
}

// Called when a remote notification is received via APNs.
#if TARGET_OS_OSX
- (void)application:(NSApplication *)application
    didReceiveRemoteNotification:(NSDictionary *)userInfo {
  // Only handle notifications from FCM.
  if (userInfo[@"gcm.message_id"]) {
    NSDictionary *notificationDict =
        [FLTFirebaseMessagingPlugin remoteMessageUserInfoToDict:userInfo];

    if ([NSApplication sharedApplication].isActive) {
      [self invokeDartMethod:@"Messaging#onMessage" arguments:notificationDict result:nil];
    } else {
      [self invokeBackgroundMessageHandler:notificationDict result:nil];
    }
  }
}
#endif

#if !TARGET_OS_OSX
// A push reaches the method below twice in the same call from iOS: through the GoogleUtilities app
// delegate proxy (registerAppDelegateInterceptor) and through Flutter's plugin app delegate
// forwarding (addApplicationDelegate). Returns NO for the second one so the message is only
// forwarded to Dart once. The ID is forgotten right after, so a later push that reuses it is
// handled again.
- (BOOL)beginDeliveringMessage:(NSDictionary *)userInfo {
  id messageID = userInfo[@"gcm.message_id"];
  @synchronized(self) {
    if ([_messageIDsBeingDelivered containsObject:messageID]) {
      return NO;
    }
    [_messageIDsBeingDelivered addObject:messageID];
  }
  dispatch_async(dispatch_get_main_queue(), ^{
    @synchronized(self) {
      [self->_messageIDsBeingDelivered removeObject:messageID];
    }
  });
  return YES;
}

// Called for silent messages (i.e. data only) in the foreground & background
- (BOOL)application:(UIApplication *)application
    didReceiveRemoteNotification:(NSDictionary *)userInfo
          fetchCompletionHandler:(void (^)(UIBackgroundFetchResult result))completionHandler {
  if (![self isKindOfClass:[FLTFirebaseMessagingPlugin class]]) {
    // This implementation was copied onto the app delegate (see
    // setupNotificationHandlingWithRemoteNotification:), so `self` is the app delegate. Hand the
    // call to where FlutterAppDelegate forwards it, so the other plugins get it too, or else to
    // this plugin.
    SEL selector = @selector(application:didReceiveRemoteNotification:fetchCompletionHandler:);
    id<FlutterApplicationLifeCycleDelegate> target = [self forwardingTargetForSelector:selector];
    if (target == nil || target == (id)self || ![target respondsToSelector:selector]) {
      target = [FLTFirebaseMessagingPlugin sharedInstance];
    }
    return [target application:application
        didReceiveRemoteNotification:userInfo
              fetchCompletionHandler:completionHandler];
  }
#if __has_include(<FirebaseAuth/FirebaseAuth.h>)
  if ([FIRApp defaultApp] != nil && [[FIRAuth auth] canHandleNotification:userInfo]) {
    completionHandler(UIBackgroundFetchResultNoData);
    return YES;
  }
#endif
  NSDictionary *notificationDict =
      [FLTFirebaseMessagingPlugin remoteMessageUserInfoToDict:userInfo];
  // Only handle notifications from FCM.
  if (userInfo[@"gcm.message_id"]) {
    if (![self beginDeliveringMessage:userInfo]) {
      // Still complete this delivery: the GoogleUtilities proxy only calls the system completion
      // handler once every delivery it made has completed.
      completionHandler(UIBackgroundFetchResultNoData);
      return YES;
    }
    // For scene delegate apps: if this notification arrives during cold launch
    // (before initial notification gathering is complete) and no notification was found
    // in connectionOptions, this is the notification that caused the launch.
    if (_sceneDidConnect && !_initialNotificationGathered && _initialNotification == nil) {
      _initialNotification = notificationDict;
      _initialNotificationID = userInfo[@"gcm.message_id"];
      _initialNotificationGathered = YES;
      [self initialNotificationCallback];
    }
    if ([UIApplication sharedApplication].applicationState == UIApplicationStateBackground) {
      __block BOOL completed = NO;

      // If app is in background state, register background task to guarantee async queues aren't
      // frozen.
      UIBackgroundTaskIdentifier __block backgroundTaskId =
          [application beginBackgroundTaskWithExpirationHandler:^{
            @synchronized(self) {
              if (completed == NO) {
                completed = YES;
                completionHandler(UIBackgroundFetchResultNewData);
                if (backgroundTaskId != UIBackgroundTaskInvalid) {
                  [application endBackgroundTask:backgroundTaskId];
                  backgroundTaskId = UIBackgroundTaskInvalid;
                }
              }
            }
          }];

      dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(25 * NSEC_PER_SEC)),
                     dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_HIGH, 0), ^{
                       @synchronized(self) {
                         if (completed == NO) {
                           completed = YES;
                           completionHandler(UIBackgroundFetchResultNewData);
                           if (backgroundTaskId != UIBackgroundTaskInvalid) {
                             [application endBackgroundTask:backgroundTaskId];
                             backgroundTaskId = UIBackgroundTaskInvalid;
                           }
                         }
                       }
                     });

      [self invokeBackgroundMessageHandler:notificationDict
                                    result:^(id _Nullable result) {
                                      @synchronized(self) {
                                        if (completed == NO) {
                                          completed = YES;
                                          completionHandler(UIBackgroundFetchResultNewData);
                                          if (backgroundTaskId != UIBackgroundTaskInvalid) {
                                            [application endBackgroundTask:backgroundTaskId];
                                            backgroundTaskId = UIBackgroundTaskInvalid;
                                          }
                                        }
                                      }
                                    }];
    } else {
      // If "alert" (i.e. notification) is present in userInfo, this will be called by the other
      // "Messaging#onMessage" channel handler
      if (userInfo[@"aps"] != nil && userInfo[@"aps"][@"alert"] == nil) {
        [self invokeDartMethod:@"Messaging#onMessage" arguments:notificationDict result:nil];
      }
      completionHandler(UIBackgroundFetchResultNoData);
    }

    return YES;
  }  // if (userInfo[@"gcm.message_id"])
  return NO;
}  // didReceiveRemoteNotification
#endif

#pragma mark - SceneDelegate Methods

#if !TARGET_OS_OSX
// FlutterSceneLifeCycleDelegate declares this as BOOL. YES means this plugin
// consumed the connection, which skips Flutter's cold-start deep link delivery
// and passes nil options to later plugins. Messaging only reads
// notificationResponse, so always return NO.
- (BOOL)scene:(UIScene *)scene
    willConnectToSession:(UISceneSession *)session
                 options:(UISceneConnectionOptions *)connectionOptions {
  // Handle launch notification if present
  // With scene delegates, the notification can be in notificationResponse if user tapped it
  _sceneDidConnect = YES;

  NSDictionary *remoteNotification = nil;
  NSString *actionIdentifier = nil;
  if (connectionOptions.notificationResponse != nil) {
    // User tapped the notification.
    remoteNotification =
        connectionOptions.notificationResponse.notification.request.content.userInfo;
    actionIdentifier = connectionOptions.notificationResponse.actionIdentifier;
    _notificationOpenedAppID = remoteNotification[@"gcm.message_id"];
  }

  [self setupNotificationHandlingWithRemoteNotification:remoteNotification
                                       actionIdentifier:actionIdentifier];
  return NO;
}
#endif

#pragma mark - Firebase Messaging API

- (void)messagingUnsubscribeFromTopic:(id)arguments
                 withMethodCallResult:(FLTFirebaseMethodCallResult *)result {
  FIRMessaging *messaging = [FIRMessaging messaging];
  NSString *topic = arguments[@"topic"];
  [messaging unsubscribeFromTopic:topic
                       completion:^(NSError *error) {
                         if (error != nil) {
                           result.error(nil, nil, nil, error);
                         } else {
                           result.success(nil);
                         }
                       }];
}

- (void)messagingSubscribeToTopic:(id)arguments
             withMethodCallResult:(FLTFirebaseMethodCallResult *)result {
  FIRMessaging *messaging = [FIRMessaging messaging];
  NSString *topic = arguments[@"topic"];
  [messaging subscribeToTopic:topic
                   completion:^(NSError *error) {
                     if (error != nil) {
                       result.error(nil, nil, nil, error);
                     } else {
                       result.success(nil);
                     }
                   }];
}

- (void)messagingSetAutoInitEnabled:(id)arguments
               withMethodCallResult:(FLTFirebaseMethodCallResult *)result {
  FIRMessaging *messaging = [FIRMessaging messaging];
  BOOL enabled = [arguments[@"enabled"] boolValue];
  messaging.autoInitEnabled = enabled;
  if (enabled) {
    _apnsRegistrationRequested = YES;
    [self registerForRemoteNotifications];
    [self ensureAPNSTokenSetting];
  }
  result.success(@{
    @"isAutoInitEnabled" : @(messaging.isAutoInitEnabled),
  });
}

- (void)messagingRequestPermission:(id)arguments
              withMethodCallResult:(FLTFirebaseMethodCallResult *)result
    API_AVAILABLE(ios(10), macosx(10.14)) {
  NSDictionary *permissions = arguments[@"permissions"];
  UNUserNotificationCenter *center = [UNUserNotificationCenter currentNotificationCenter];

  UNAuthorizationOptions options = UNAuthorizationOptionNone;

  if ([permissions[@"alert"] isEqual:@(YES)]) {
    options |= UNAuthorizationOptionAlert;
  }

  if ([permissions[@"badge"] isEqual:@(YES)]) {
    options |= UNAuthorizationOptionBadge;
  }

  if ([permissions[@"sound"] isEqual:@(YES)]) {
    options |= UNAuthorizationOptionSound;
  }

  if ([permissions[@"provisional"] isEqual:@(YES)]) {
    if (@available(iOS 12.0, *)) {
      options |= UNAuthorizationOptionProvisional;
    }
  }

  if ([permissions[@"announcement"] isEqual:@(YES)]) {
    if (@available(iOS 13.0, *)) {
      // TODO not available in iOS9 deployment target - enable once iOS10+ deployment target
      // specified in podspec. options |= UNAuthorizationOptionAnnouncement;
    }
  }

  if ([permissions[@"carPlay"] isEqual:@(YES)]) {
    options |= UNAuthorizationOptionCarPlay;
  }

  if ([permissions[@"criticalAlert"] isEqual:@(YES)]) {
    if (@available(iOS 12.0, *)) {
      options |= UNAuthorizationOptionCriticalAlert;
    }
  }

  if ([permissions[@"providesAppNotificationSettings"] isEqual:@(YES)]) {
    if (@available(iOS 12.0, *)) {
      options |= UNAuthorizationOptionProvidesAppNotificationSettings;
    }
  }

  id handler = ^(BOOL granted, NSError *_Nullable error) {
    if (error != nil) {
      result.error(nil, nil, nil, error);
    } else {
      [center getNotificationSettingsWithCompletionHandler:^(
                  UNNotificationSettings *_Nonnull settings) {
        result.success(
            [FLTFirebaseMessagingPlugin NSDictionaryFromUNNotificationSettings:settings]);
      }];
    }
  };

  [center requestAuthorizationWithOptions:options completionHandler:handler];
}

- (void)messagingGetNotificationSettings:(id)arguments
                    withMethodCallResult:(FLTFirebaseMethodCallResult *)result
    API_AVAILABLE(ios(10), macos(10.14)) {
  UNUserNotificationCenter *center = [UNUserNotificationCenter currentNotificationCenter];
  [center getNotificationSettingsWithCompletionHandler:^(
              UNNotificationSettings *_Nonnull settings) {
    result.success([FLTFirebaseMessagingPlugin NSDictionaryFromUNNotificationSettings:settings]);
  }];
}

- (void)messagingGetToken:(id)arguments withMethodCallResult:(FLTFirebaseMethodCallResult *)result {
  FIRMessaging *messaging = [FIRMessaging messaging];

  // Keep behavior consistent with android platform, newly retrieved tokens are streamed via
  // onTokenRefresh
  bool refreshToken = messaging.FCMToken == nil ? YES : NO;
  [messaging tokenWithCompletion:^(NSString *_Nullable token, NSError *_Nullable error) {
    if (error != nil) {
      result.error(nil, nil, nil, error);
    } else {
      if (refreshToken) {
        [self invokeDartMethod:@"Messaging#onTokenRefresh" arguments:token result:nil];
      }

      result.success(@{@"token" : token});
    }
  }];
}

- (void)messagingGetCachedToken:(id)arguments
           withMethodCallResult:(FLTFirebaseMethodCallResult *)result {
  // The token the SDK already holds, or nil. Unlike tokenWithCompletion:, this
  // does not wait for a token to be fetched. When the SDK holds none, the read
  // starts a fetch.
  NSString *token = [FIRMessaging messaging].FCMToken;
  result.success(@{@"token" : token ?: [NSNull null]});
}

- (void)messagingGetAPNSToken:(id)arguments
         withMethodCallResult:(FLTFirebaseMethodCallResult *)result {
  NSData *apnsToken = [FIRMessaging messaging].APNSToken;
  if (apnsToken) {
    result.success(@{@"token" : [FLTFirebaseMessagingPlugin APNSTokenFromNSData:apnsToken]});
  } else {
    result.success(@{@"token" : [NSNull null]});
  }
}

- (void)messagingDeleteToken:(id)arguments
        withMethodCallResult:(FLTFirebaseMethodCallResult *)result {
  FIRMessaging *messaging = [FIRMessaging messaging];
  [messaging deleteTokenWithCompletion:^(NSError *_Nullable error) {
    if (error != nil) {
      result.error(nil, nil, nil, error);
    } else {
      result.success(nil);
    }
  }];
}

- (void)messagingRegister:(id)arguments withMethodCallResult:(FLTFirebaseMethodCallResult *)result {
  FIRMessaging *messaging = [self messagingWithDelegate];
  [messaging registerWithCompletion:^(NSError *_Nullable error) {
    if (error != nil) {
      result.error(nil, nil, nil, error);
    } else {
      result.success(nil);
    }
  }];
}

- (void)messagingUnregister:(id)arguments
       withMethodCallResult:(FLTFirebaseMethodCallResult *)result {
  FIRMessaging *messaging = [self messagingWithDelegate];
  [messaging unregisterWithCompletion:^(NSError *_Nullable error) {
    if (error != nil) {
      result.error(nil, nil, nil, error);
    } else {
      result.success(nil);
    }
  }];
}

#pragma mark - FLTFirebasePlugin

- (void)didReinitializeFirebaseCore:(void (^)(void))completion {
  completion();
}

- (NSDictionary *_Nonnull)pluginConstantsForFIRApp:(FIRApp *)firebase_app {
  FIRMessaging *messaging = [self messagingWithDelegate];
  // Called by firebase_core right after `Firebase.initializeApp()` has configured the app. For
  // apps initialized from Dart this is the first point where `[FIRMessaging messaging]` exists,
  // so re-run the auto-init check that was skipped during launch.
  [self registerForRemoteNotificationsIfAutoInitEnabled];
  return @{
    @"AUTO_INIT_ENABLED" : @(messaging.isAutoInitEnabled),
  };
}

- (NSString *_Nonnull)firebaseLibraryName {
  return @LIBRARY_NAME;
}

- (NSString *_Nonnull)firebaseLibraryVersion {
  return @LIBRARY_VERSION;
}

- (NSString *_Nonnull)flutterChannelName {
  return kFLTFirebaseMessagingChannelName;
}

#pragma mark - Utilities

+ (NSDictionary *)NSDictionaryFromUNNotificationSettings:(UNNotificationSettings *_Nonnull)settings
    API_AVAILABLE(ios(10), macos(10.14)) {
  NSMutableDictionary *settingsDictionary = [NSMutableDictionary dictionary];

  // authorizedStatus
  NSNumber *authorizedStatus = @-1;
  if (settings.authorizationStatus == UNAuthorizationStatusNotDetermined) {
    authorizedStatus = @-1;
  } else if (settings.authorizationStatus == UNAuthorizationStatusDenied) {
    authorizedStatus = @0;
  } else if (settings.authorizationStatus == UNAuthorizationStatusAuthorized) {
    authorizedStatus = @1;
  }

  if (@available(iOS 12.0, *)) {
    if (settings.authorizationStatus == UNAuthorizationStatusProvisional) {
      authorizedStatus = @2;
    }
  }

  NSNumber *timeSensitive = @-1;
  if (@available(iOS 15.0, macOS 12.0, *)) {
    if (settings.timeSensitiveSetting == UNNotificationSettingDisabled) {
      timeSensitive = @0;
    }
    if (settings.timeSensitiveSetting == UNNotificationSettingEnabled) {
      timeSensitive = @1;
    }
  }

  NSNumber *showPreviews = @-1;
  if (@available(iOS 11.0, *)) {
    if (settings.showPreviewsSetting == UNShowPreviewsSettingNever) {
      showPreviews = @0;
    } else if (settings.showPreviewsSetting == UNShowPreviewsSettingAlways) {
      showPreviews = @1;
    } else if (settings.showPreviewsSetting == UNShowPreviewsSettingWhenAuthenticated) {
      showPreviews = @2;
    }
  }

#pragma clang diagnostic push
#pragma ide diagnostic ignored "OCSimplifyInspectionLegacy"
  if (@available(iOS 13.0, *)) {
    // TODO not available in iOS9 deployment target - enable once iOS10+ deployment target specified
    // in podspec. settingsDictionary[@"announcement"] =
    //   [FLTFirebaseMessagingPlugin NSNumberForUNNotificationSetting:settings.announcementSetting];
    settingsDictionary[@"announcement"] = @-1;
  } else {
    settingsDictionary[@"announcement"] = @-1;
  }
#pragma clang diagnostic pop

  if (@available(iOS 12.0, *)) {
    settingsDictionary[@"criticalAlert"] =
        [FLTFirebaseMessagingPlugin NSNumberForUNNotificationSetting:settings.criticalAlertSetting];
  } else {
    settingsDictionary[@"criticalAlert"] = @-1;
  }

  settingsDictionary[@"showPreviews"] = showPreviews;
  settingsDictionary[@"authorizationStatus"] = authorizedStatus;
  settingsDictionary[@"alert"] =
      [FLTFirebaseMessagingPlugin NSNumberForUNNotificationSetting:settings.alertSetting];
  settingsDictionary[@"badge"] =
      [FLTFirebaseMessagingPlugin NSNumberForUNNotificationSetting:settings.badgeSetting];
  settingsDictionary[@"sound"] =
      [FLTFirebaseMessagingPlugin NSNumberForUNNotificationSetting:settings.soundSetting];
#if TARGET_OS_OSX
  settingsDictionary[@"carPlay"] = @-1;
#else
  settingsDictionary[@"carPlay"] =
      [FLTFirebaseMessagingPlugin NSNumberForUNNotificationSetting:settings.carPlaySetting];
#endif
  settingsDictionary[@"lockScreen"] =
      [FLTFirebaseMessagingPlugin NSNumberForUNNotificationSetting:settings.lockScreenSetting];
  settingsDictionary[@"notificationCenter"] = [FLTFirebaseMessagingPlugin
      NSNumberForUNNotificationSetting:settings.notificationCenterSetting];
  settingsDictionary[@"timeSensitive"] = timeSensitive;

  if (@available(iOS 12.0, *)) {
    if (settings.providesAppNotificationSettings) {
      settingsDictionary[@"providesAppNotificationSettings"] = @1;
    } else {
      settingsDictionary[@"providesAppNotificationSettings"] = @0;
    }
  } else {
    settingsDictionary[@"providesAppNotificationSettings"] = @-1;
  }
  return settingsDictionary;
}

+ (NSNumber *)NSNumberForUNNotificationSetting:(UNNotificationSetting)setting
    API_AVAILABLE(ios(10), macos(10.14)) {
  NSNumber *asNumber = @-1;

  if (setting == UNNotificationSettingNotSupported) {
    asNumber = @-1;
  } else if (setting == UNNotificationSettingDisabled) {
    asNumber = @0;
  } else if (setting == UNNotificationSettingEnabled) {
    asNumber = @1;
  }
  return asNumber;
}

+ (NSString *)APNSTokenFromNSData:(NSData *)tokenData {
  const char *data = [tokenData bytes];

  NSMutableString *token = [NSMutableString string];
  for (NSInteger i = 0; i < tokenData.length; i++) {
    [token appendFormat:@"%02.2hhX", data[i]];
  }

  return [token copy];
}

#if TARGET_OS_OSX
+ (NSDictionary *)NSDictionaryFromUNNotification:(UNNotification *)notification
    API_AVAILABLE(macos(10.14)) {
#else
+ (NSDictionary *)NSDictionaryFromUNNotification:(UNNotification *)notification {
#endif
  return [self remoteMessageUserInfoToDict:notification.request.content.userInfo];
}

+ (NSDictionary *)remoteMessageUserInfoToDict:(NSDictionary *)userInfo {
  return [self remoteMessageUserInfoToDict:userInfo withActionIdentifier:nil];
}

+ (NSDictionary *)remoteMessageUserInfoToDict:(NSDictionary *)userInfo
                         withActionIdentifier:(nullable NSString *)actionIdentifier {
  NSMutableDictionary *message = [[NSMutableDictionary alloc] init];
  NSMutableDictionary *data = [[NSMutableDictionary alloc] init];
  NSMutableDictionary *notification = [[NSMutableDictionary alloc] init];
  NSMutableDictionary *notificationIOS = [[NSMutableDictionary alloc] init];

  // message.actionIdentifier
  if (actionIdentifier != nil) {
    message[@"actionIdentifier"] = actionIdentifier;
  }

  // message.data
  for (id key in userInfo) {
    // message.messageId
    if ([key isEqualToString:@"gcm.message_id"] || [key isEqualToString:@"google.message_id"] ||
        [key isEqualToString:@"message_id"]) {
      message[@"messageId"] = userInfo[key];
      continue;
    }

    // message.messageType
    if ([key isEqualToString:@"message_type"]) {
      message[@"messageType"] = userInfo[key];
      continue;
    }

    // message.collapseKey
    if ([key isEqualToString:@"collapse_key"]) {
      message[@"collapseKey"] = userInfo[key];
      continue;
    }

    // message.from
    if ([key isEqualToString:@"from"]) {
      message[@"from"] = userInfo[key];
      continue;
    }

    // message.sentTime
    if ([key isEqualToString:@"google.c.a.ts"]) {
      message[@"sentTime"] = userInfo[key];
      continue;
    }

    // message.to
    if ([key isEqualToString:@"to"] || [key isEqualToString:@"google.to"]) {
      message[@"to"] = userInfo[key];
      continue;
    }

    // build data dict from remaining keys but skip keys that shouldn't be included in data
    if ([key isEqualToString:@"aps"] || [key hasPrefix:@"gcm."] || [key hasPrefix:@"google."]) {
      continue;
    }

    // message.apple.imageUrl
    if ([key isEqualToString:@"fcm_options"]) {
      if (userInfo[key] != nil && userInfo[key][@"image"] != nil) {
        notificationIOS[@"imageUrl"] = userInfo[key][@"image"];
      }
      continue;
    }

    data[key] = userInfo[key];
  }
  message[@"data"] = data;

  if (userInfo[@"aps"] != nil) {
    NSDictionary *apsDict = userInfo[@"aps"];
    // message.category
    if (apsDict[@"category"] != nil) {
      message[@"category"] = apsDict[@"category"];
    }

    // message.threadId
    if (apsDict[@"thread-id"] != nil) {
      message[@"threadId"] = apsDict[@"thread-id"];
    }

    // message.contentAvailable
    if (apsDict[@"content-available"] != nil) {
      message[@"contentAvailable"] = @([apsDict[@"content-available"] boolValue]);
    }

    // message.mutableContent
    if (apsDict[@"mutable-content"] != nil && [apsDict[@"mutable-content"] intValue] == 1) {
      message[@"mutableContent"] = @([apsDict[@"mutable-content"] boolValue]);
    }

    // message.notification.*
    if (apsDict[@"alert"] != nil) {
      // can be a string or dictionary
      if ([apsDict[@"alert"] isKindOfClass:[NSString class]]) {
        // message.notification.title
        notification[@"title"] = apsDict[@"alert"];
      } else if ([apsDict[@"alert"] isKindOfClass:[NSDictionary class]]) {
        NSDictionary *apsAlertDict = apsDict[@"alert"];

        // message.notification.title
        if (apsAlertDict[@"title"] != nil) {
          notification[@"title"] = apsAlertDict[@"title"];
        }

        // message.notification.titleLocKey
        if (apsAlertDict[@"title-loc-key"] != nil) {
          notification[@"titleLocKey"] = apsAlertDict[@"title-loc-key"];
        }

        // message.notification.titleLocArgs
        if (apsAlertDict[@"title-loc-args"] != nil) {
          notification[@"titleLocArgs"] = apsAlertDict[@"title-loc-args"];
        }

        // message.notification.body
        if (apsAlertDict[@"body"] != nil) {
          notification[@"body"] = apsAlertDict[@"body"];
        }

        // message.notification.bodyLocKey
        if (apsAlertDict[@"loc-key"] != nil) {
          notification[@"bodyLocKey"] = apsAlertDict[@"loc-key"];
        }

        // message.notification.bodyLocArgs
        if (apsAlertDict[@"loc-args"] != nil) {
          notification[@"bodyLocArgs"] = apsAlertDict[@"loc-args"];
        }

        // Apple only
        // message.notification.apple.subtitle
        if (apsAlertDict[@"subtitle"] != nil) {
          notificationIOS[@"subtitle"] = apsAlertDict[@"subtitle"];
        }

        // Apple only
        // message.notification.apple.subtitleLocKey
        if (apsAlertDict[@"subtitle-loc-key"] != nil) {
          notificationIOS[@"subtitleLocKey"] = apsAlertDict[@"subtitle-loc-key"];
        }

        // Apple only
        // message.notification.apple.subtitleLocArgs
        if (apsAlertDict[@"subtitle-loc-args"] != nil) {
          notificationIOS[@"subtitleLocArgs"] = apsAlertDict[@"subtitle-loc-args"];
        }

        // Apple only
        // message.notification.apple.badge
        if (apsDict[@"badge"] != nil) {
          notificationIOS[@"badge"] = [NSString stringWithFormat:@"%@", apsDict[@"badge"]];
        }
      }

      notification[@"apple"] = notificationIOS;
      message[@"notification"] = notification;
    }

    // message.notification.apple.sound
    if (apsDict[@"sound"] != nil) {
      if ([apsDict[@"sound"] isKindOfClass:[NSString class]]) {
        // message.notification.apple.sound
        notificationIOS[@"sound"] = @{
          @"name" : apsDict[@"sound"],
          @"critical" : @NO,
          @"volume" : @1,
        };
      } else if ([apsDict[@"sound"] isKindOfClass:[NSDictionary class]]) {
        NSDictionary *apsSoundDict = apsDict[@"sound"];
        NSMutableDictionary *notificationIOSSound = [[NSMutableDictionary alloc] init];

        // message.notification.apple.sound.name String
        if (apsSoundDict[@"name"] != nil) {
          notificationIOSSound[@"name"] = apsSoundDict[@"name"];
        }

        // message.notification.apple.sound.critical Boolean
        if (apsSoundDict[@"critical"] != nil) {
          notificationIOSSound[@"critical"] = @([apsSoundDict[@"critical"] boolValue]);
        }

        // message.notification.apple.sound.volume Number
        if (apsSoundDict[@"volume"] != nil) {
          notificationIOSSound[@"volume"] = apsSoundDict[@"volume"];
        }

        // message.notification.apple.sound
        notificationIOS[@"sound"] = notificationIOSSound;
      }

      notification[@"apple"] = notificationIOS;
      message[@"notification"] = notification;
    }
  }

  return message;
}

- (void)ensureAPNSTokenSetting {
  FIRMessaging *messaging = [FIRMessaging messaging];

  if (messaging.isAutoInitEnabled && messaging.APNSToken == nil && _apnsToken != nil) {
    // Same profile detection as didRegisterForRemoteNotificationsWithDeviceToken:.
    [messaging setAPNSToken:_apnsToken type:FIRMessagingAPNSTokenTypeUnknown];
    _apnsToken = nil;
  }
}

- (nullable NSDictionary *)copyInitialNotification {
  @synchronized(self) {
    _initialNotificationResolved = YES;
#if TARGET_OS_OSX
    _missedApplicationDidFinishLaunchingNotification = NO;
#endif
    // Only return if initial notification was sent when app is terminated. Also ensure that
    // it was the initial notification that was tapped to open the app.
    if (_initialNotification != nil &&
        [_initialNotificationID isEqualToString:_notificationOpenedAppID]) {
      NSDictionary *initialNotificationCopy = [_initialNotification copy];
      _initialNotification = nil;
      return initialNotificationCopy;
    }
  }

  return nil;
}

- (void)initialNotificationCallback {
  if (_initialNotificationGathered && _initialNotificationResult != nil) {
    _initialNotificationResult.success([self copyInitialNotification]);
    _initialNotificationResult = nil;
  }
}

- (NSDictionary *)NSDictionaryForNSError:(NSError *)error {
  NSString *code = @"unknown";
  NSString *message = @"An unknown error has occurred.";

  if (error == nil) {
    return @{
      kMessagingArgumentCode : code,
      kMessagingArgumentMessage : message,
    };
  }

  // code - codes from taken from NSError+FIRMessaging.h
  if (error.code == 4) {
    code = @"unavailable";
  } else if (error.code == 7) {
    code = @"invalid-request";
  } else if (error.code == 8) {
    code = @"invalid-argument";
  } else if (error.code == 501) {
    code = @"missing-device-id";
  } else if (error.code == 1001) {
    code = @"unavailable";
  } else if (error.code == 1003) {
    code = @"invalid-argument";
  } else if (error.code == 1004) {
    code = @"save-failed";
  } else if (error.code == 1005) {
    code = @"invalid-argument";
  } else if (error.code == 2001) {
    code = @"already-connected";
  } else if (error.code == 3005) {
    code = @"pubsub-operation-cancelled";
  }

  // message
  if ([error userInfo][NSLocalizedDescriptionKey] != nil) {
    message = [error userInfo][NSLocalizedDescriptionKey];
  }

  return @{
    kMessagingArgumentCode : code,
    kMessagingArgumentMessage : message,
  };
}

@end
