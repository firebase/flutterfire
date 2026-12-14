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

import 'package:firebase_sql/firebase_sql.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:glados/glados.dart' as g;
import 'package:http/http.dart' show Client;

import 'testing/equals_by_hash_code.dart';
import 'testing/glados/distinct_glados.dart';
import 'testing/glados/http_glados.dart';
import 'testing/glados/map_ordering_glados.dart';
import 'testing/glados/service_config_glados.dart';

void main() {
  group('FirebaseSqlSettings', () {
    test('default arguments', () {
      const settings = FirebaseSqlSettings();
      expect(settings.headers, isEmpty);
      expect(settings.httpClientFactory, isNull);
    });

    group('operator ==', () {
      g.Glados(g.any.firebaseSqlSettings).test('equal to itself', (settings) {
        expect(settings == settings, isTrue);
      });

      g.Glados(g.any.firebaseSqlSettingsConstructorArguments).test(
        'equal to distinct instance with same properties',
        (args) {
          final s1 = FirebaseSqlSettings(
            headers: Map.from(args.headers),
            httpClientFactory: args.httpClientFactory,
          );
          final s2 = FirebaseSqlSettings(
            headers: Map.from(args.headers),
            httpClientFactory: args.httpClientFactory,
          );
          expect(s1 == s2, isTrue);
          expect(s1.hashCode, equals(s2.hashCode));
        },
      );

      g.Glados2(
        g.any.either(g.any.null_, g.any.httpClientFactory),
        g.any.equalButDistinctMaps(g.any.map(g.any.letters, g.any.letters)),
      ).test('equal when headers differs only by order/implementation', (
        factory,
        headersValues,
      ) {
        final s1 = FirebaseSqlSettings(
          headers: headersValues.$1,
          httpClientFactory: factory,
        );
        final s2 = FirebaseSqlSettings(
          headers: headersValues.$2,
          httpClientFactory: factory,
        );
        expect(s1 == s2, isTrue);
        expect(s1.hashCode, equals(s2.hashCode));
      });

      test('header names are case-sensitive and values are not trimmed', () {
        expect(
          const FirebaseSqlSettings(headers: {'X-Foo': 'bar'}) ==
              const FirebaseSqlSettings(headers: {'x-foo': 'bar'}),
          isFalse,
        );
        expect(
          const FirebaseSqlSettings(headers: {'X-Foo': 'bar'}) ==
              const FirebaseSqlSettings(headers: {'X-Foo': ' bar '}),
          isFalse,
        );
      });

      test('uses Dart function equality for httpClientFactory', () {
        expect(
          const FirebaseSqlSettings(httpClientFactory: Client.new) ==
              const FirebaseSqlSettings(httpClientFactory: Client.new),
          isTrue,
        );
        const f1 = Client.new;
        const f2 = FakeHttpClient.new;
        expect(
          const FirebaseSqlSettings(httpClientFactory: f1) ==
              const FirebaseSqlSettings(httpClientFactory: f2),
          isFalse,
        );
      });

      g.Glados2(
        g.any.either(g.any.null_, g.any.httpClientFactory),
        g.any.distinctPair(
          g.any.map(g.any.letters, g.any.letters),
          equals: mapEquals,
        ),
      ).test('unequal when headers differs', (factory, values) {
        final s1 = FirebaseSqlSettings(
          headers: values.$1,
          httpClientFactory: factory,
        );
        final s2 = FirebaseSqlSettings(
          headers: values.$2,
          httpClientFactory: factory,
        );
        expect(s1 == s2, isFalse);
      });

      g.Glados2(
        g.any.map(g.any.letters, g.any.letters),
        g.any.distinctPair(g.any.either(g.any.null_, g.any.httpClientFactory)),
      ).test('unequal when httpClientFactory differs', (headers, values) {
        final s1 = FirebaseSqlSettings(
          headers: headers,
          httpClientFactory: values.$1,
        );
        final s2 = FirebaseSqlSettings(
          headers: headers,
          httpClientFactory: values.$2,
        );
        expect(s1 == s2, isFalse);
      });

      g.Glados2(
        g.any.map(g.any.letters, g.any.letters),
        g.any.distinctPair(
          g.any.either(g.any.null_, g.any.httpClientFactory),
          equals: equalsByHashCode,
        ),
      ).test('hashCode reflects httpClientFactory', (headers, values) {
        final s1 = FirebaseSqlSettings(
          headers: headers,
          httpClientFactory: values.$1,
        );
        final s2 = FirebaseSqlSettings(
          headers: headers,
          httpClientFactory: values.$2,
        );
        expect(s1.hashCode, isNot(equals(s2.hashCode)));
      });
    });
  });
}
