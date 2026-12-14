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

import 'map_ordering_glados.dart';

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
  group('MapOrderingAny.equalButDistinctMaps', () {
    g.Glados(g.any.equalButDistinctMaps(g.any.map(g.any.int, g.any.int))).test(
      'generates pairs of maps with equal entries',
      (pair) {
        final (first, second) = pair;
        expect(mapEquals(first, second), isTrue);
      },
    );

    g.Glados(
      g.any.equalButDistinctMaps(g.any.map(g.any.letters, g.any.letters)),
    ).test('generates pairs of maps with equal entries for strings', (pair) {
      final (first, second) = pair;
      expect(mapEquals(first, second), isTrue);
    });

    test('generates pairs of maps for empty maps without error', () {
      final generator = g.any.equalButDistinctMaps(g.any.always(<int, int>{}));
      final random = g.Random(42);
      final (first, second) = generator(random, 1).value;
      expect(first, isEmpty);
      expect(second, isEmpty);
      expect(mapEquals(first, second), isTrue);
    });

    test(
      'works with non-comparable key types when SplayTreeMap is excluded',
      () {
        final generator = g.any.equalButDistinctMaps(
          g.any.map(g.any.int.map(_NonComparableItem.new), g.any.int),
          implementations: [
            MapImplementation.hashMap,
            MapImplementation.linkedHashMap,
            MapImplementation.unmodifiableMapView,
          ],
        );
        final random = g.Random(42);
        for (var i = 1; i < 20; i++) {
          final (first, second) = generator(random, i).value;
          expect(mapEquals(first, second), isTrue);
        }
      },
    );

    test('generates various concrete Map implementations across samples', () {
      final generator = g.any.equalButDistinctMaps(
        g.any.always({1: 'a', 2: 'b', 3: 'c', 4: 'd', 5: 'e', 6: 'f'}),
      );
      final observedTypes = <Type>{};
      final random = g.Random(0);

      for (var i = 1; i < 100; i++) {
        final (first, second) = generator(random, i).value;
        observedTypes.add(first.runtimeType);
        observedTypes.add(second.runtimeType);
      }

      expect(
        observedTypes.contains(HashMap<int, String>().runtimeType),
        isTrue,
      );
      expect(observedTypes.contains(<int, String>{}.runtimeType), isTrue);
      expect(
        observedTypes.contains(SplayTreeMap<int, String>().runtimeType),
        isTrue,
      );
      expect(
        observedTypes.contains(
          UnmodifiableMapView<int, String>(<int, String>{}).runtimeType,
        ),
        isTrue,
      );
    });

    test('only produces maps matching the specified implementations', () {
      final generator = g.any.equalButDistinctMaps(
        g.any.always({1: 'a', 2: 'b', 3: 'c'}),
        implementations: [MapImplementation.hashMap],
      );
      final random = g.Random(0);

      for (var i = 1; i < 20; i++) {
        final (first, second) = generator(random, i).value;
        expect(first, isA<HashMap<int, String>>());
        expect(second, isA<HashMap<int, String>>());
      }
    });

    test('throws ArgumentError when implementations is empty', () {
      expect(
        () => g.any.equalButDistinctMaps(
          g.any.map(g.any.int, g.any.int),
          implementations: [],
        ),
        throwsArgumentError,
      );
    });
  });

  group('MapOrderingAny.equalButDifferentOrderMaps', () {
    g.Glados(
      g.any.equalButDifferentOrderMaps(g.any.map(g.any.int, g.any.int)),
    ).test('generates pairs of maps with equal entries', (pair) {
      final (first, second) = pair;
      expect(mapEquals(first, second), isTrue);
      expect(first.runtimeType, equals(second.runtimeType));
    });

    test('throws ArgumentError when implementations is empty', () {
      expect(
        () => g.any.equalButDifferentOrderMaps(
          g.any.map(g.any.int, g.any.int),
          implementations: [],
        ),
        throwsArgumentError,
      );
    });
  });

  group('MapOrderingAny.equalButDifferentImplementationMaps', () {
    g.Glados(
      g.any.equalButDifferentImplementationMaps(
        g.any.map(g.any.int, g.any.int),
      ),
    ).test(
      'generates pairs of maps with equal entries and different implementations',
      (pair) {
        final (first, second) = pair;
        expect(mapEquals(first, second), isTrue);
        expect(first.runtimeType, isNot(equals(second.runtimeType)));
      },
    );

    test(
      'throws ArgumentError when implementations has fewer than 2 elements',
      () {
        expect(
          () => g.any.equalButDifferentImplementationMaps(
            g.any.map(g.any.int, g.any.int),
            implementations: [MapImplementation.hashMap],
          ),
          throwsArgumentError,
        );
      },
    );
  });

  group('MapOrderingAny.equalButDifferentOrderAndImplementationMaps', () {
    g.Glados(
      g.any.equalButDifferentOrderAndImplementationMaps(
        g.any.map(g.any.int, g.any.int),
      ),
    ).test(
      'generates pairs of maps with equal entries and different implementations',
      (pair) {
        final (first, second) = pair;
        expect(mapEquals(first, second), isTrue);
        expect(first.runtimeType, isNot(equals(second.runtimeType)));
      },
    );

    test(
      'throws ArgumentError when implementations has fewer than 2 elements',
      () {
        expect(
          () => g.any.equalButDifferentOrderAndImplementationMaps(
            g.any.map(g.any.int, g.any.int),
            implementations: [MapImplementation.hashMap],
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
