// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

@TestOn('browser')
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mock.dart';

void main() {
  setupCloudFirestoreMocks();
  late FirebaseFirestore firestore;

  setUpAll(() async {
    await Firebase.initializeApp();
    firestore = FirebaseFirestore.instance;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  group('ListenSource.cache on web', () {
    test(
      'does not throw UnimplementedError when TargetPlatform is windows',
      () {
        expect(kIsWeb, isTrue);
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;

        expect(
          () =>
              firestore.collection('foo').snapshots(source: ListenSource.cache),
          returnsNormally,
        );
        expect(
          () => firestore.doc('foo/bar').snapshots(source: ListenSource.cache),
          returnsNormally,
        );
      },
    );
  });
}
