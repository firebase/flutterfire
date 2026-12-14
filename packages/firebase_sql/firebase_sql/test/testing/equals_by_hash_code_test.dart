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

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glados/glados.dart' as g;

import 'equals_by_hash_code.dart';
import 'glados/distinct_glados.dart';

void main() {
  group('equalsByHashCode', () {
    g.Glados2(g.any.letters, g.any.int).test(
      'returns true for equal values with same hashCode',
      (value, hashCode) {
        final obj1 = _ValueWithCustomHashCode(value, hashCode);
        final obj2 = _ValueWithCustomHashCode(value, hashCode);
        if (obj1 != obj2) {
          throw AssertionError('internal error: obj1 != obj2');
        }
        expect(equalsByHashCode(obj1, obj2), isTrue);
      },
    );

    g.Glados2(g.any.distinctPair(g.any.letters), g.any.int).test(
      'returns true for unequal values with same hashCode',
      (values, hashCode) {
        final obj1 = _ValueWithCustomHashCode(values.$1, hashCode);
        final obj2 = _ValueWithCustomHashCode(values.$2, hashCode);
        if (obj1 == obj2) {
          throw AssertionError('internal error: obj1 == obj2');
        }
        expect(equalsByHashCode(obj1, obj2), isTrue);
      },
    );
    g.Glados2(
      g.any.distinctPair(g.any.letters),
      g.any.distinctPair(g.any.int),
    ).test('returns false for unequal values with different hashCodes', (
      values,
      hashCodes,
    ) {
      final obj1 = _ValueWithCustomHashCode(values.$1, hashCodes.$1);
      final obj2 = _ValueWithCustomHashCode(values.$2, hashCodes.$2);
      if (obj1 == obj2) {
        throw AssertionError('internal error: obj1 == obj2');
      }
      expect(equalsByHashCode(obj1, obj2), isFalse);
    });
  });
}

@immutable
class _ValueWithCustomHashCode {
  _ValueWithCustomHashCode(this.value, this.hashCode);

  final String value;

  @override
  final int hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _ValueWithCustomHashCode && other.value == value;
}
