// Copyright 2026 Google LLC
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glados/glados.dart' as g;

import 'set_ordering_glados.dart';

@immutable
class _NonComparableItem {
  final int id;
  _NonComparableItem(this.id);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _NonComparableItem &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}

void main() {
  group('SetOrderingAny.equalButDistinctSets', () {
    g.Glados(g.any.equalButDistinctSets(g.any.set(g.any.int))).test(
      'generates pairs of sets with equal elements',
      (pair) {
        final (first, second) = pair;
        expect(setEquals(first, second), isTrue);
      },
    );

    g.Glados(g.any.equalButDistinctSets(g.any.set(g.any.letters))).test(
      'generates pairs of sets with equal elements for strings',
      (pair) {
        final (first, second) = pair;
        expect(setEquals(first, second), isTrue);
      },
    );

    test('generates pairs of sets for empty sets without error', () {
      final generator = g.any.equalButDistinctSets(g.any.always(<int>{}));
      final random = g.Random(42);
      final (first, second) = generator(random, 1).value;
      expect(first, isEmpty);
      expect(second, isEmpty);
      expect(setEquals(first, second), isTrue);
    });

    test(
      'works with non-comparable element types when SplayTreeSet is excluded',
      () {
        final generator = g.any.equalButDistinctSets(
          g.any
              .list(g.any.int)
              .map((list) => list.map(_NonComparableItem.new).toSet()),
          implementations: [
            SetImplementation.hashSet,
            SetImplementation.linkedHashSet,
            SetImplementation.unmodifiableSetView,
          ],
        );
        final random = g.Random(42);
        for (var i = 1; i < 20; i++) {
          final (first, second) = generator(random, i).value;
          expect(setEquals(first, second), isTrue);
        }
      },
    );

    test('generates various concrete Set implementations across samples', () {
      final generator = g.any.equalButDistinctSets(
        g.any.always({1, 2, 3, 4, 5, 6, 7, 8, 9, 10}),
      );
      final observedTypes = <Type>{};
      final random = g.Random(0);

      for (var i = 1; i < 100; i++) {
        final (first, second) = generator(random, i).value;
        observedTypes.add(first.runtimeType);
        observedTypes.add(second.runtimeType);
      }

      expect(observedTypes.contains(HashSet<int>().runtimeType), isTrue);
      // ignore: prefer_collection_literals
      expect(observedTypes.contains(LinkedHashSet<int>().runtimeType), isTrue);
      expect(observedTypes.contains(SplayTreeSet<int>().runtimeType), isTrue);
      expect(
        observedTypes.contains(UnmodifiableSetView<int>(<int>{}).runtimeType),
        isTrue,
      );
    });

    test('only produces sets matching the specified implementations', () {
      final generator = g.any.equalButDistinctSets(
        g.any.always({1, 2, 3}),
        implementations: [SetImplementation.hashSet],
      );
      final random = g.Random(0);

      for (var i = 1; i < 20; i++) {
        final (first, second) = generator(random, i).value;
        expect(first, isA<HashSet<int>>());
        expect(second, isA<HashSet<int>>());
      }
    });

    test('throws ArgumentError when implementations is empty', () {
      expect(
        () => g.any.equalButDistinctSets(
          g.any.set(g.any.int),
          implementations: [],
        ),
        throwsArgumentError,
      );
    });
  });
}
