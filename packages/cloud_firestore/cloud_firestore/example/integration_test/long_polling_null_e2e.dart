// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'firebase_options.dart';
import 'report_test_results.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  reportTestResultsToDriver(binding);

  testWidgets('omitted long-polling timeout initializes Firestore', (
    tester,
  ) async {
    expect(kIsWeb, isTrue);

    const appName = 'long-polling-null-timeout';
    await Firebase.initializeApp(
      name: appName,
      options: DefaultFirebaseOptions.currentPlatform,
    );
    final firestore = FirebaseFirestore.instanceFor(app: Firebase.app(appName));
    firestore.settings = const Settings(
      persistenceEnabled: false,
      webExperimentalLongPollingOptions: WebExperimentalLongPollingOptions(),
    );

    Object? thrown;
    var read = '';
    try {
      firestore.useFirestoreEmulator('localhost', 8080);
      final snapshot = await firestore
          .collection('flutter-tests')
          .doc('long-polling-null-timeout')
          .get();
      read = 'exists=${snapshot.exists}';
    } catch (e) {
      thrown = e;
    }

    final result = thrown == null
        ? 'initialized $read'
        : 'threw ${thrown.runtimeType}: $thrown';
    binding.reportData ??= <String, dynamic>{};
    binding.reportData!.addAll(<String, dynamic>{
      'mode': 'debug=$kDebugMode profile=$kProfileMode release=$kReleaseMode',
      'result': result,
    });
    expect(
      kDebugMode,
      isFalse,
      reason: 'Debug mode swallows initializeFirestore errors.',
    );
    expect(thrown, isNull, reason: result);
  });
}
