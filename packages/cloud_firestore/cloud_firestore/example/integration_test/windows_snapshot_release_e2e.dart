// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'process_handle_count_stub.dart'
    if (dart.library.io) 'process_handle_count_io.dart';

void runWindowsSnapshotReleaseTests() {
  group('Windows snapshot listener release', () {
    const warmUpCycles = 20;
    const measuredCycles = 100;

    // A Query or DocumentReference that outlives its listener keeps several
    // Win32 handles open, so a leak grows the count by more than one handle
    // per cycle. Smaller changes come from the engine and the SDK itself.
    Future<void> expectHandlesReleased<T>(
      Stream<T> Function() snapshots,
    ) async {
      Future<void> listenAndCancel(int cycles) async {
        for (var i = 0; i < cycles; i++) {
          await snapshots().first.timeout(const Duration(seconds: 10));
        }
        await Future<void>.delayed(const Duration(seconds: 1));
      }

      await listenAndCancel(warmUpCycles);
      final before = processHandleCount();
      await listenAndCancel(measuredCycles);
      final growth = processHandleCount() - before;

      expect(growth, lessThan(measuredCycles));
    }

    test('releases the DocumentReference when cancelled', () async {
      final document = FirebaseFirestore.instance.doc(
        'flutter-tests/document-snapshot-release',
      );
      await document.set({'value': 1});
      await expectHandlesReleased(document.snapshots);
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('releases the Query when cancelled', () async {
      final collection = FirebaseFirestore.instance.collection(
        'flutter-tests/query-snapshot-release/query-tests',
      );
      await collection.doc('counter').set({'value': 1});
      await expectHandlesReleased(collection.snapshots);
    }, timeout: const Timeout(Duration(minutes: 2)));
  }, skip: kIsWeb || defaultTargetPlatform != TargetPlatform.windows);
}
