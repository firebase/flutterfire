// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

#import "ProviderSignInTestChannel.h"

#import <SafariServices/SafariServices.h>
#import <objc/runtime.h>

static NSURL *capturedHandlerURL;
static IMP originalInitWithURL;
static IMP originalInitWithURLConfiguration;
static BOOL intercepting;
static NSInteger verifyAssertionCount;
static id fetcherObserver;

static id ProviderSignInTestInitWithURL(id self, SEL _cmd, NSURL *url) {
  capturedHandlerURL = [url copy];
  return ((id (*)(id, SEL, NSURL *))originalInitWithURL)(self, _cmd, url);
}

static id ProviderSignInTestInitWithURLConfiguration(
    id self, SEL _cmd, NSURL *url, SFSafariViewControllerConfiguration *configuration) {
  capturedHandlerURL = [url copy];
  return ((id (*)(id, SEL, NSURL *,
                  SFSafariViewControllerConfiguration *))originalInitWithURLConfiguration)(
      self, _cmd, url, configuration);
}

@implementation ProviderSignInTestChannel

+ (void)registerWithRegistrar:(NSObject<FlutterPluginRegistrar> *)registrar {
  FlutterMethodChannel *channel =
      [FlutterMethodChannel methodChannelWithName:@"tests/provider_sign_in"
                                  binaryMessenger:[registrar messenger]];
  [channel setMethodCallHandler:^(FlutterMethodCall *call, FlutterResult result) {
    if ([call.method isEqualToString:@"start"]) {
      [self startIntercepting];
      result(nil);
    } else if ([call.method isEqualToString:@"handlerUrl"]) {
      result(capturedHandlerURL.absoluteString);
    } else if ([call.method isEqualToString:@"verifyAssertionCount"]) {
      result(@(verifyAssertionCount));
    } else if ([call.method isEqualToString:@"dismiss"]) {
      [self dismissSafari];
      result(nil);
    } else if ([call.method isEqualToString:@"stop"]) {
      [self stopIntercepting];
      result(nil);
    } else {
      result(FlutterMethodNotImplemented);
    }
  }];
}

+ (void)startIntercepting {
  capturedHandlerURL = nil;
  verifyAssertionCount = 0;
  if (fetcherObserver == nil) {
    fetcherObserver = [[NSNotificationCenter defaultCenter]
        addObserverForName:@"kGTMSessionFetcherStartedNotification"
                    object:nil
                     queue:[NSOperationQueue mainQueue]
                usingBlock:^(NSNotification *note) {
                  if (!intercepting) {
                    return;
                  }
                  NSURLRequest *request = [note.object valueForKey:@"request"];
                  if ([request.URL.absoluteString containsString:@"verifyAssertion"]) {
                    verifyAssertionCount += 1;
                  }
                }];
  }
  if (intercepting) {
    return;
  }
  Method initWithURL =
      class_getInstanceMethod([SFSafariViewController class], @selector(initWithURL:));
  originalInitWithURL = method_setImplementation(initWithURL, (IMP)ProviderSignInTestInitWithURL);
  Method initWithURLConfiguration = class_getInstanceMethod([SFSafariViewController class],
                                                            @selector(initWithURL:configuration:));
  originalInitWithURLConfiguration = method_setImplementation(
      initWithURLConfiguration, (IMP)ProviderSignInTestInitWithURLConfiguration);
  intercepting = YES;
}

+ (void)stopIntercepting {
  [self dismissSafari];
  if (!intercepting) {
    capturedHandlerURL = nil;
    return;
  }
  Method initWithURL =
      class_getInstanceMethod([SFSafariViewController class], @selector(initWithURL:));
  method_setImplementation(initWithURL, originalInitWithURL);
  Method initWithURLConfiguration = class_getInstanceMethod([SFSafariViewController class],
                                                            @selector(initWithURL:configuration:));
  method_setImplementation(initWithURLConfiguration, originalInitWithURLConfiguration);
  intercepting = NO;
  capturedHandlerURL = nil;
}

+ (UIViewController *)rootViewController {
  for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
    if (![scene isKindOfClass:[UIWindowScene class]]) {
      continue;
    }
    for (UIWindow *window in ((UIWindowScene *)scene).windows) {
      if (window.isKeyWindow && window.rootViewController != nil) {
        return window.rootViewController;
      }
    }
  }
  return UIApplication.sharedApplication.delegate.window.rootViewController;
}

+ (void)dismissSafari {
  UIViewController *root = [self rootViewController];
  UIViewController *presented = root;
  while (presented.presentedViewController != nil) {
    presented = presented.presentedViewController;
  }
  if ([presented isKindOfClass:[SFSafariViewController class]]) {
    [presented.presentingViewController dismissViewControllerAnimated:NO completion:nil];
  }
}

@end
