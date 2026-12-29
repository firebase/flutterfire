// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import FirebaseAppCheck
import XCTest

@testable import firebase_app_check

private final class FakeProvider: NSObject, AppCheckProvider {
  private let error = NSError(domain: "fake", code: 1)

  func getToken(completion handler: @escaping (AppCheckToken?, Error?) -> Void) {
    handler(nil, error)
  }

  func getLimitedUseToken(completion handler: @escaping (AppCheckToken?, Error?) -> Void) {
    handler(nil, error)
  }
}

final class AppCheckProviderWrapperTests: XCTestCase {
  /// Regression test for https://github.com/firebase/flutterfire/issues/19101
  ///
  /// `activate()` replaces the provider on the main thread while App Check
  /// requests a token from a background thread. Without synchronization the
  /// replaced provider is over-released and this test crashes.
  func testProviderCanBeReplacedWhileTokensAreRequested() {
    let iterations = 200_000
    let wrapper = AppCheckProviderWrapper()
    wrapper.delegateProvider = FakeProvider()

    let finished = expectation(description: "All tokens were requested")
    var responses = 0
    DispatchQueue.global().async {
      for _ in 0..<iterations {
        wrapper.getToken { _, error in
          if (error as NSError?)?.domain == "fake" { responses += 1 }
        }
        wrapper.getLimitedUseToken { _, error in
          if (error as NSError?)?.domain == "fake" { responses += 1 }
        }
      }
      finished.fulfill()
    }
    for _ in 0..<iterations {
      wrapper.delegateProvider = FakeProvider()
    }

    wait(for: [finished], timeout: 60)
    XCTAssertEqual(responses, iterations * 2)
  }
}
