// Copyright 2022, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mock.dart';

void main() {
  setupFirebaseDatabaseMocks();

  setUpAll(() async {
    await Firebase.initializeApp();
  });

  group('instance', () {
    test('ensure databaseUrl is correct', () {
      String secondDb = 'https://second-db.firebaseio.com';
      final shared = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: secondDb,
      );

      expect(shared.databaseURL, secondDb);
    });

    test(
      'ensure databaseUrl has "/" removed on FirebaseDatabase initialisation',
      () {
        String secondDb = 'https://second-db.firebaseio.com';
        final shared = FirebaseDatabase.instanceFor(
          app: Firebase.app(),
          // add forward slash to end
          databaseURL: '$secondDb/',
        );

        expect(shared.databaseURL, secondDb);
      },
    );
  });

  group('refFromURL()', () {
    const databaseURL = 'https://second-db.firebaseio.com';

    test('decodes the path', () {
      final database = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: databaseURL,
      );

      final ref = database.refFromURL('$databaseURL/users/John%20Smith');
      expect(ref.key, 'John Smith');
      expect(ref.parent?.key, 'users');

      // `Uri` also encodes characters that were not encoded in the URL.
      expect(database.refFromURL('$databaseURL/città').key, 'città');
      expect(database.refFromURL('$databaseURL/100%25').key, '100%');
      expect(database.refFromURL('$databaseURL/a%2520b').key, 'a%20b');
      expect(database.refFromURL('$databaseURL/a+b').key, 'a+b');
      expect(database.refFromURL('$databaseURL/foo/bar').key, 'bar');
    });

    test('returns the root for a URL without a path', () {
      final database = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: databaseURL,
      );

      expect(database.refFromURL(databaseURL).key, isNull);
      expect(database.refFromURL('$databaseURL/').key, isNull);
    });
  });
}
