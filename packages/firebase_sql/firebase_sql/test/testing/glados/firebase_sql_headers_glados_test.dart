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

import 'dart:math' show Random;

import 'package:firebase_sql/src/core/firebase_sql_headers.dart'
    show FirebaseSqlHeaders;
import 'package:flutter_test/flutter_test.dart';
import 'package:glados/glados.dart' as g;

import 'firebase_sql_headers_glados.dart' show FirebaseSqlHeadersAny;

void main() {
  group('FirebaseSqlHeadersAny', () {
    g.Glados(g.any.reservedHeaderName).test(
      'reservedHeaderName generates names recognized by FirebaseSqlHeaders.contains',
      (headerName) {
        expect(FirebaseSqlHeaders.contains(headerName), isTrue);
      },
    );

    test(
      'reservedHeaderName generates varied character casings across samples',
      () {
        final random = Random(42);
        final samples = <String>{
          for (var i = 0; i < 50; i++)
            g.any.reservedHeaderName(random, 10).value,
        };
        expect(samples.length, greaterThan(1));
        expect(
          samples.any((s) => s != s.toLowerCase() && s != s.toUpperCase()),
          isTrue,
        );
      },
    );

    g.Glados(g.any.reservedHeaderEntry).test(
      'reservedHeaderEntry generates entry with reserved header key',
      (entry) {
        expect(FirebaseSqlHeaders.contains(entry.key), isTrue);
      },
    );

    g.Glados(g.any.reservedHeaderEntries()).test(
      'reservedHeaderEntries generates 1 to 3 reserved header entries by default',
      (entries) {
        expect(entries.length, inInclusiveRange(1, 3));
        for (final entry in entries) {
          expect(FirebaseSqlHeaders.contains(entry.key), isTrue);
        }
      },
    );
  });
}
