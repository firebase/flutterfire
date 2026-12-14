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

import 'package:glados/glados.dart';

extension DistinctAny on Any {
  Generator<(T, T)> distinctPair<T>(
    Generator<T> item, {
    bool Function(T a, T b)? equals,
  }) {
    final resolvedEquals = equals ?? (a, b) => a == b;
    return simple(
      generate: (random, size) {
        final item1 = item(random, size);
        for (var attempts = 1; attempts <= 10; attempts++) {
          final item2 = item(random, size + attempts);
          if (!resolvedEquals(item1.value, item2.value)) {
            return (item1.value, item2.value);
          }
        }
        throw StateError(
          'Could not generate a distinct value after 10 attempts.',
        );
      },
      shrink: (_) => [],
    );
  }

  Generator<(T, T)> distinctPairFrom<T>(Iterable<T> items) {
    final itemsList = List.unmodifiable(items);
    if (itemsList.length < 2) {
      throw ArgumentError.value(
        items,
        'items',
        'items must have at least 2 elements, but only got ${itemsList.length}',
      );
    }
    return distinctIndexPair(
      length: itemsList.length,
    ).map((indices) => (itemsList[indices.$1], itemsList[indices.$2]));
  }

  Generator<(int, int)> distinctIndexPair({required int length}) {
    if (length < 2) {
      throw ArgumentError.value(length, 'length', 'must be at least 2');
    }
    return combine2(
      intInRange(0, length),
      intInRange(0, length - 1),
      (a, b) => (a, a <= b ? b + 1 : b),
    );
  }
}
