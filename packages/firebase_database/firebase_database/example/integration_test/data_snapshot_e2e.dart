// Copyright 2022, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_test/flutter_test.dart';

void setupDataSnapshotTests() {
  group('DataSnapshot', () {
    late DatabaseReference ref;
    DatabaseReference getRef(String path) {
      return ref.child(path);
    }

    var testCount = 0;

    setUp(() async {
      ref = FirebaseDatabase.instance.ref(
        'tests/data-snapshot-${DateTime.now().microsecondsSinceEpoch}-${testCount++}',
      );

      // Wipe the database before each test
      await ref.remove();
    });

    test('it returns the correct key', () async {
      final ref = getRef('key');
      final s = await ref.get();
      expect(s.key, 'key');
    });

    test('it returns a string value', () async {
      final ref = getRef('string');
      await ref.set('foo');
      final s = await ref.get();
      expect(s.value, 'foo');
    });

    test('it returns a number value', () async {
      final ref = getRef('num');
      await ref.set(123);
      final s = await ref.get();
      expect(s.value, 123);
    });

    test('it returns a bool value', () async {
      final ref = getRef('bool');
      await ref.set(false);
      final s = await ref.get();
      expect(s.value, false);
    });

    test('it returns a null value', () async {
      final ref = getRef('null');
      await ref.set(null);
      final s = await ref.get();
      expect(s.value, isNull);
    });

    test('it returns a List value', () async {
      final ref = getRef('list');
      final data = [
        'a',
        2,
        true,
        ['foo'],
        {0: 'hello', 1: 'foo'},
      ];
      await ref.set(data);
      final s = await ref.get();
      expect(
        s.value,
        equals([
          'a',
          2,
          true,
          ['foo'],
          ['hello', 'foo'],
        ]),
      );
    });

    test('it returns a Map value', () async {
      final ref = getRef('map');
      final data = {'foo': 'bar'};

      await ref.set(data);
      final s = await ref.get();
      expect(s.value, equals(data));
    });

    test('non-string Map keys are converted to strings', () async {
      final ref = getRef('converted');
      final data = {1: 'foo', 2: 'bar', 'foo': 'bar'};
      await ref.set(data);
      final s = await ref.get();
      expect(s.value, equals({'1': 'foo', '2': 'bar', 'foo': 'bar'}));
    });

    test('setWithPriority returns the correct priority', () async {
      final ref = getRef('priority');
      await ref.setWithPriority('foo', 1);
      final s = await ref.get();
      expect(s.priority, 1);
    });

    test('setPriority returns the correct priority', () async {
      final ref = getRef('priority-2');
      await ref.set('foo');
      await ref.setPriority(2);
      final s = await ref.get();
      expect(s.priority, 2);
    });

    test('exists returns true', () async {
      final ref = getRef('exists');
      await ref.set('foo');
      final s = await ref.get();
      expect(s.exists, isTrue);
    });

    test('exists returns false', () async {
      final ref = getRef('exists-not-here');
      final s = await ref.get();
      expect(s.exists, isFalse);
    });

    test('hasChild returns false', () async {
      final ref = getRef('has-child');
      final s = await ref.get();
      expect(s.hasChild('bar'), isFalse);
    });

    test('hasChild returns true', () async {
      final ref = getRef('has-no-child');
      await ref.set({
        'foo': {'bar': 'baz'},
      });
      final s = await ref.get();
      expect(s.hasChild('bar'), isFalse);
    });

    test('child returns the correct snapshot for lists', () async {
      final ref = getRef('list-snap');
      await ref.set([0, 1]);
      final s = await ref.get();
      expect(s.child('1'), isA<DataSnapshot>());
      expect(s.child('1').value, 1);
    });

    test('child returns the correct snapshot', () async {
      final ref = getRef('child-snap');
      await ref.set({
        'foo': {'bar': 'baz'},
      });
      final s = await ref.get();
      expect(s.child('foo/bar'), isA<DataSnapshot>());
      expect(s.child('foo/bar').value, 'baz');
    });

    test('child below a leaf value does not exist', () async {
      final ref = getRef('child-of-leaf');
      await ref.set({'name': 'Alice', 'age': 30});
      final s = await ref.get();

      expect(s.child('name/first').exists, isFalse);
      expect(s.child('name/first').value, isNull);
      expect(s.child('age').child('years').exists, isFalse);
      expect(s.child('age').child('years').value, isNull);
    });

    test('children returns the children in order', () async {
      final ref = getRef('children');
      await ref.set({'a': 3, 'b': 2, 'c': 1});
      // Use .once() instead of .get() because the REST API used by .get()
      // does not guarantee ordered results from the emulator.
      final event = await ref.orderByValue().once();

      List<DataSnapshot> children = event.snapshot.children.toList();
      expect(children[0].value, 1);
      expect(children[1].value, 2);
      expect(children[2].value, 3);
    });

    test('children returns the children for a nested list snapshot', () async {
      final ref = getRef('nested-list-children');
      await ref.set({
        'items': ['first', 'second', 'third'],
      });
      final s = await ref.get();

      final children = s.child('items').children.toList();
      expect(children.map((c) => c.key).toList(), ['0', '1', '2']);
      expect(children.map((c) => c.value).toList(), [
        'first',
        'second',
        'third',
      ]);
    });

    test(
      'children skips null slots for a nested holed list snapshot',
      () async {
        final ref = getRef('nested-holed-list-children');
        await ref.set({
          'items': [null, 'bar', 'baz'],
        });
        final s = await ref.get();

        final items = s.child('items');
        expect(items.value, [null, 'bar', 'baz']);

        final children = items.children.toList();
        expect(children.map((c) => c.key).toList(), ['1', '2']);
        expect(children.map((c) => c.value).toList(), ['bar', 'baz']);
      },
    );
  });
}
