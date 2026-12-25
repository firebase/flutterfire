// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:cloud_firestore_web/cloud_firestore_web.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  JSObject? persistentCacheSettings;

  setUpAll(() {
    // Minimal stand-in for the Firestore JS SDK, which unit tests do not load.
    final firestoreSdk = JSObject();
    firestoreSdk['memoryLocalCache'] = ((JSAny? settings) => JSObject()).toJS;
    firestoreSdk['persistentLocalCache'] = ((JSObject settings) {
      persistentCacheSettings = settings;
      return JSObject();
    }).toJS;
    globalContext['firebase_firestore'] = firestoreSdk;
  });

  test('settings keeps the long polling fields', () {
    final firestore = FirebaseFirestoreWeb();
    const longPollingOptions = WebExperimentalLongPollingOptions(
      timeoutDuration: Duration(seconds: 10),
    );

    firestore.settings = const Settings(
      webExperimentalForceLongPolling: true,
      webExperimentalAutoDetectLongPolling: false,
      webExperimentalLongPollingOptions: longPollingOptions,
    );

    expect(firestore.settings.webExperimentalForceLongPolling, isTrue);
    expect(firestore.settings.webExperimentalAutoDetectLongPolling, isFalse);
    expect(
      firestore.settings.webExperimentalLongPollingOptions,
      longPollingOptions,
    );
  });

  test('settings omits cacheSizeBytes when it is not set', () {
    final firestore = FirebaseFirestoreWeb();

    firestore.settings = const Settings(persistenceEnabled: true);

    final settings = persistentCacheSettings;
    expect(settings, isNotNull);
    expect(settings?.has('cacheSizeBytes'), isFalse);
  });

  test('settings passes cacheSizeBytes when it is set', () {
    final firestore = FirebaseFirestoreWeb();

    firestore.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: 50000000,
    );

    final settings = persistentCacheSettings;
    expect(settings, isNotNull);
    expect((settings?['cacheSizeBytes'] as JSNumber?)?.toDartInt, 50000000);
  });

  test('settings omits unset long polling fields', () {
    final firestore = FirebaseFirestoreWeb();

    firestore.settings = const Settings();

    final settings = firestore.interopSettingsForTest;
    expect(settings, isNotNull);
    expect(settings?.has('experimentalForceLongPolling'), isFalse);
    expect(settings?.has('experimentalAutoDetectLongPolling'), isFalse);
    expect(settings?.has('experimentalLongPollingOptions'), isFalse);
  });

  test('settings omits timeoutSeconds when the duration is unset', () {
    final firestore = FirebaseFirestoreWeb();

    firestore.settings = const Settings(
      webExperimentalLongPollingOptions: WebExperimentalLongPollingOptions(),
    );

    final options =
        firestore.interopSettingsForTest?['experimentalLongPollingOptions']
            as JSObject?;
    expect(options, isNotNull);
    expect(options?.has('timeoutSeconds'), isFalse);
  });

  test('settings passes long polling values when they are set', () {
    final firestore = FirebaseFirestoreWeb();

    firestore.settings = const Settings(
      webExperimentalForceLongPolling: true,
      webExperimentalAutoDetectLongPolling: false,
      webExperimentalLongPollingOptions: WebExperimentalLongPollingOptions(
        timeoutDuration: Duration(seconds: 10),
      ),
    );

    final settings = firestore.interopSettingsForTest;
    expect(
      (settings?['experimentalForceLongPolling'] as JSBoolean?)?.toDart,
      isTrue,
    );
    expect(
      (settings?['experimentalAutoDetectLongPolling'] as JSBoolean?)?.toDart,
      isFalse,
    );
    final options = settings?['experimentalLongPollingOptions'] as JSObject?;
    expect((options?['timeoutSeconds'] as JSNumber?)?.toDartInt, 10);
  });
}
