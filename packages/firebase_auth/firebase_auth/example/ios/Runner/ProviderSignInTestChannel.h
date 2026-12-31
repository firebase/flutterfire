// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

#import <Flutter/Flutter.h>

/// Test-only channel used by `integration_test/e2e_test.dart`.
///
/// Captures the URL `SFSafariViewController` is asked to open so the test can
/// finish the Auth emulator provider flow without tapping the page.
@interface ProviderSignInTestChannel : NSObject

+ (void)registerWithRegistrar:(NSObject<FlutterPluginRegistrar>*)registrar;

@end
