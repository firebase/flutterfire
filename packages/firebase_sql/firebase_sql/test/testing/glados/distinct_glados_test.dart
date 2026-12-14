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

import 'package:flutter_test/flutter_test.dart';
import 'package:glados/glados.dart' as g;

import 'distinct_glados.dart';

void main() {
  group('DistinctAny.distinctPair', () {
    g.Glados(g.any.distinctPair(g.any.int)).test(
      'generates distinct values using default == equality',
      (pair) {
        final (first, second) = pair;
        expect(first, isNot(equals(second)));
      },
    );

    g.Glados(
      g.any.distinctPair(
        g.any.letters,
        equals: (a, b) => a.toLowerCase() == b.toLowerCase(),
      ),
    ).test('generates distinct values using custom equals function', (pair) {
      final (first, second) = pair;
      expect(first.toLowerCase(), isNot(equals(second.toLowerCase())));
    });

    test(
      'throws StateError if no distinct value can be found after 10 attempts',
      () {
        final constantGenerator = g.any.distinctPair(g.any.always(42));
        final random = g.Random(0);
        expect(() => constantGenerator(random, 0), throwsStateError);
      },
    );
  });

  group('DistinctAny.distinctIndexPair', () {
    g.Glados(g.any.distinctIndexPair(length: 10)).test(
      'generates valid distinct indices within range',
      (pair) {
        final (first, second) = pair;
        expect(first, inInclusiveRange(0, 9));
        expect(second, inInclusiveRange(0, 9));
        expect(first, isNot(equals(second)));
      },
    );

    g.Glados(g.any.distinctIndexPair(length: 2)).test(
      'generates valid distinct indices for length 2',
      (pair) {
        final (first, second) = pair;
        expect(first, inInclusiveRange(0, 1));
        expect(second, inInclusiveRange(0, 1));
        expect(first, isNot(equals(second)));
      },
    );

    test('generates both permutations for length 2 across samples', () {
      final generator = g.any.distinctIndexPair(length: 2);
      final observedPairs = <(int, int)>{};
      final random = g.Random(0);
      for (var i = 1; i < 50; i++) {
        observedPairs.add(generator(random, i).value);
      }
      expect(observedPairs, containsAll([(0, 1), (1, 0)]));
    });

    test('throws ArgumentError when length is less than 2', () {
      expect(() => g.any.distinctIndexPair(length: 1), throwsArgumentError);
      expect(() => g.any.distinctIndexPair(length: 0), throwsArgumentError);
      expect(() => g.any.distinctIndexPair(length: -1), throwsArgumentError);
    });
  });

  group('DistinctAny.distinctPairFrom', () {
    const items = ['apple', 'banana', 'cherry', 'date', 'elderberry'];

    g.Glados(g.any.distinctPairFrom(items)).test(
      'generates pairs of distinct elements from list',
      (pair) {
        final (first, second) = pair;
        expect(items, contains(first));
        expect(items, contains(second));
        expect(first, isNot(equals(second)));
      },
    );

    g.Glados(g.any.distinctPairFrom([100, 200])).test(
      'generates pairs for two-element collection',
      (pair) {
        final (first, second) = pair;
        expect([100, 200], contains(first));
        expect([100, 200], contains(second));
        expect(first, isNot(equals(second)));
      },
    );

    g.Glados(g.any.distinctPairFrom({'x', 'y', 'z'})).test(
      'works with Set iterable',
      (pair) {
        final (first, second) = pair;
        expect({'x', 'y', 'z'}, contains(first));
        expect({'x', 'y', 'z'}, contains(second));
        expect(first, isNot(equals(second)));
      },
    );

    test(
      'selects distinct indices even when collection elements are identical',
      () {
        final generator = g.any.distinctPairFrom(['same', 'same']);
        final random = g.Random(0);
        final (first, second) = generator(random, 1).value;
        expect(first, equals('same'));
        expect(second, equals('same'));
      },
    );

    test('throws ArgumentError when iterable has fewer than 2 elements', () {
      expect(() => g.any.distinctPairFrom(<int>[]), throwsArgumentError);
      expect(() => g.any.distinctPairFrom([1]), throwsArgumentError);
      expect(() => g.any.distinctPairFrom({'only_one'}), throwsArgumentError);
    });
  });
}
