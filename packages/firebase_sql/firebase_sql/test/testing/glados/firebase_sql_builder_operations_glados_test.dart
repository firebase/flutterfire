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

import 'package:firebase_sql/firebase_sql.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glados/glados.dart' as glados;

import '../mockito/mocks.dart' as mocks;
import '../recording_http_client.dart' show RecordingHttpClient;
import 'firebase_sql_builder_operations_glados.dart';

void main() {
  group('firebaseSqlOperationsApplier default generator', () {
    test(
      'generates both null and non-null headers, and both FirebaseSqlFromOperation and FirebaseSqlRpcOperation chains',
      () {
        final random = Random(42);
        final generator = glados.any.firebaseSqlOperationsApplier();

        var hasNullHeaders = false;
        var hasNonNullHeaders = false;
        var hasFromOperation = false;
        var hasRpcOperation = false;

        for (var i = 0; i < 100; i++) {
          final applier = generator(random, 10).value;
          if (applier.headers == null) {
            hasNullHeaders = true;
          } else {
            hasNonNullHeaders = true;
          }

          final firstOp = applier.operations.first;
          if (firstOp is FirebaseSqlFromOperation) {
            hasFromOperation = true;
          } else if (firstOp is FirebaseSqlRpcOperation) {
            hasRpcOperation = true;
          }

          if (hasNullHeaders &&
              hasNonNullHeaders &&
              hasFromOperation &&
              hasRpcOperation) {
            break;
          }
        }

        expect(hasNullHeaders, isTrue, reason: 'Should generate null headers');
        expect(
          hasNonNullHeaders,
          isTrue,
          reason: 'Should generate non-null headers',
        );
        expect(
          hasFromOperation,
          isTrue,
          reason: 'Should generate FirebaseSqlFromOperation chain',
        );
        expect(
          hasRpcOperation,
          isTrue,
          reason: 'Should generate FirebaseSqlRpcOperation chain',
        );
      },
    );

    glados.Glados(glados.any.firebaseSqlOperationsApplier()).test(
      'applier.operations is a non-empty flat list of valid operation instances starting with FirebaseSqlOperation',
      (applier) {
        expect(applier.operations, isNotEmpty);
        expect(applier.operations.first, isA<FirebaseSqlOperation>());
        for (final operation in applier.operations) {
          expect(
            operation,
            anyOf(
              isA<FirebaseSqlOperation>(),
              isA<FirebaseSqlQueryBuilderOperation<dynamic>>(),
              isA<FirebaseSqlFilterBuilderOperation>(),
              isA<FirebaseSqlTransformBuilderOperation<dynamic>>(),
              isA<FirebaseSqlBuilderOperation>(),
            ),
          );
        }
      },
    );

    glados.Glados(glados.any.firebaseSqlOperationsApplier()).test(
      'executing applier.apply succeeds and records 1 HTTP request',
      (applier) async {
        final recordingHttpClient = RecordingHttpClient();
        final mockFirebaseApp = mocks.mockFirebaseApp();

        final firebaseSql = FirebaseSql.instanceFor(
          app: mockFirebaseApp,
          config: const ServiceConfig(
            serviceId: 'test-service',
            location: 'us-central1',
          ),
          settings: FirebaseSqlSettings(
            headers: applier.headers ?? const {},
            httpClientFactory: () => recordingHttpClient,
          ),
        );
        try {
          final builder = applier.apply(firebaseSql);
          await builder;

          expect(recordingHttpClient.requests, hasLength(1));
        } finally {
          await firebaseSql.terminate();
        }
      },
    );

    test('includeHeaders: const [] behaves like omitting includeHeaders', () {
      final random1 = Random(42);
      final random2 = Random(42);

      final defaultGenerator = glados.any.firebaseSqlOperationsApplier();
      final emptyIncludeHeadersGenerator = glados.any
          .firebaseSqlOperationsApplier(includeHeaders: const []);

      for (var i = 0; i < 20; i++) {
        final sample1 = defaultGenerator(random1, 10).value;
        final sample2 = emptyIncludeHeadersGenerator(random2, 10).value;

        expect(sample1.headers, equals(sample2.headers));
        expect(sample1.operations.length, equals(sample2.operations.length));
        for (var j = 0; j < sample1.operations.length; j++) {
          expect(
            sample1.operations[j].runtimeType,
            equals(sample2.operations[j].runtimeType),
          );
        }
      }
    });
  });

  group('firebaseSqlOperationsApplier with includeHeaders', () {
    MapEntry<String, String>? _extractSetHeaderEntry(dynamic operation) {
      return switch (operation) {
        FirebaseSqlFilterBuilderSetHeaderOperation(:final key, :final value) =>
          MapEntry(key, value),
        FirebaseSqlTransformBuilderSetHeaderOperation(
          :final key,
          :final value,
        ) =>
          MapEntry(key, value),
        FirebaseSqlBuilderSetHeaderOperation(:final key, :final value) =>
          MapEntry(key, value),
        _ => null,
      };
    }

    final testCases = <String, List<MapEntry<String, String>>>{
      '1 entry': const [MapEntry('X-Test', 'v1')],
      'multiple distinct entries': const [
        MapEntry('X-Header-1', 'val1'),
        MapEntry('X-Header-2', 'val2'),
        MapEntry('X-Header-3', 'val3'),
      ],
      'duplicate keys': const [
        MapEntry('X-Test', 'v1'),
        MapEntry('X-Test', 'v2'),
      ],
      'case-variant keys': const [
        MapEntry('X-Test', 'v1'),
        MapEntry('x-test', 'v2'),
        MapEntry('X-Other', 'v3'),
      ],
    };

    for (final MapEntry(key: name, value: includeHeaders)
        in testCases.entries) {
      group(name, () {
        final includeHeadersKeysLowercase = includeHeaders
            .map((e) => e.key.toLowerCase())
            .toSet();

        glados.Glados(
          glados.any.firebaseSqlOperationsApplier(
            includeHeaders: includeHeaders,
          ),
        ).test(
          'extracting all matching header entries yields exact pairs in exact order',
          (applier) {
            final extractedEntries = <MapEntry<String, String>>[];

            if (applier.headers != null) {
              for (final entry in applier.headers!.entries) {
                if (includeHeadersKeysLowercase.contains(
                  entry.key.toLowerCase(),
                )) {
                  extractedEntries.add(MapEntry(entry.key, entry.value));
                }
              }
            }

            for (final op in applier.operations) {
              final entry = _extractSetHeaderEntry(op);
              if (entry != null &&
                  includeHeadersKeysLowercase.contains(
                    entry.key.toLowerCase(),
                  )) {
                extractedEntries.add(entry);
              }
            }

            expect(extractedEntries.length, equals(includeHeaders.length));
            for (var i = 0; i < includeHeaders.length; i++) {
              expect(extractedEntries[i].key, equals(includeHeaders[i].key));
              expect(
                extractedEntries[i].value,
                equals(includeHeaders[i].value),
              );
            }
          },
        );

        glados.Glados(
          glados.any.firebaseSqlOperationsApplier(
            includeHeaders: includeHeaders,
          ),
        ).test(
          'at most 1 entry in applier.headers matches, and equals includeHeaders.first',
          (applier) {
            if (applier.headers != null) {
              final matchingHeaders = applier.headers!.entries
                  .where(
                    (e) => includeHeadersKeysLowercase.contains(
                      e.key.toLowerCase(),
                    ),
                  )
                  .toList();

              expect(matchingHeaders.length, lessThanOrEqualTo(1));
              if (matchingHeaders.isNotEmpty) {
                expect(
                  matchingHeaders.first.key,
                  equals(includeHeaders.first.key),
                );
                expect(
                  matchingHeaders.first.value,
                  equals(includeHeaders.first.value),
                );
              }
            }
          },
        );

        glados.Glados(
          glados.any.firebaseSqlOperationsApplier(
            includeHeaders: includeHeaders,
          ),
        ).test(
          'no randomly generated header collides case-insensitively with includeHeaders',
          (applier) {
            // If includeHeaders.first was placed in headers, exactly 1 entry in headers matches.
            // All other header entries must not match includeHeadersKeysLowercase.
            if (applier.headers != null) {
              var matchCount = 0;
              for (final entry in applier.headers!.entries) {
                if (includeHeadersKeysLowercase.contains(
                  entry.key.toLowerCase(),
                )) {
                  matchCount++;
                }
              }
              expect(matchCount, lessThanOrEqualTo(1));
            }

            // Count matching setHeader operations. Every matching operation must correspond
            // to an element in includeHeaders.
            final matchingOps = <MapEntry<String, String>>[];
            for (final op in applier.operations) {
              final entry = _extractSetHeaderEntry(op);
              if (entry != null &&
                  includeHeadersKeysLowercase.contains(
                    entry.key.toLowerCase(),
                  )) {
                matchingOps.add(entry);
              }
            }

            final headersMatchedCount =
                (applier.headers != null &&
                    applier.headers!.entries.any(
                      (e) => includeHeadersKeysLowercase.contains(
                        e.key.toLowerCase(),
                      ),
                    ))
                ? 1
                : 0;

            expect(
              matchingOps.length + headersMatchedCount,
              equals(includeHeaders.length),
            );
          },
        );

        glados.Glados(
          glados.any.firebaseSqlOperationsApplier(
            includeHeaders: includeHeaders,
          ),
        ).test(
          'recorded HTTP request includes each key with last case-insensitive value',
          (applier) async {
            final recordingHttpClient = RecordingHttpClient();
            final mockFirebaseApp = mocks.mockFirebaseApp();

            final firebaseSql = FirebaseSql.instanceFor(
              app: mockFirebaseApp,
              config: const ServiceConfig(
                serviceId: 'test-service',
                location: 'us-central1',
              ),
              settings: FirebaseSqlSettings(
                headers: applier.headers ?? const {},
                httpClientFactory: () => recordingHttpClient,
              ),
            );
            try {
              final builder = applier.apply(firebaseSql);
              await builder;

              expect(recordingHttpClient.requests, hasLength(1));

              // Determine expected final value for each case-insensitive key
              final expectedLastValues =
                  <String, (String originalKey, String value)>{};
              for (final entry in includeHeaders) {
                expectedLastValues[entry.key.toLowerCase()] = (
                  entry.key,
                  entry.value,
                );
              }

              for (final pair in expectedLastValues.values) {
                recordingHttpClient.expectLastRequestHeaderValue(
                  pair.$1,
                  expectedValue: pair.$2,
                );
              }
            } finally {
              await firebaseSql.terminate();
            }
          },
        );
      });
    }

    test(
      'includeHeaders entries are placed in applier.headers and across all 3 header-bearing builder stages',
      () {
        final random = Random(42);
        const testHeaders = [
          MapEntry('X-H1', 'v1'),
          MapEntry('X-H2', 'v2'),
          MapEntry('X-H3', 'v3'),
          MapEntry('X-H4', 'v4'),
        ];

        final generator = glados.any.firebaseSqlOperationsApplier(
          includeHeaders: testHeaders,
        );

        var hasInHeaders = false;
        var hasFilterBuilder = false;
        var hasTransformBuilder = false;
        var hasFirebaseSqlBuilder = false;

        for (var i = 0; i < 250; i++) {
          final applier = generator(random, 10).value;

          if (applier.headers != null &&
              applier.headers!.containsKey(testHeaders.first.key)) {
            hasInHeaders = true;
          }

          for (final op in applier.operations) {
            switch (op) {
              case FirebaseSqlFilterBuilderSetHeaderOperation():
                hasFilterBuilder = true;
              case FirebaseSqlTransformBuilderSetHeaderOperation():
                hasTransformBuilder = true;
              case FirebaseSqlBuilderSetHeaderOperation():
                hasFirebaseSqlBuilder = true;
            }
          }

          if (hasInHeaders &&
              hasFilterBuilder &&
              hasTransformBuilder &&
              hasFirebaseSqlBuilder) {
            break;
          }
        }

        expect(
          hasInHeaders,
          isTrue,
          reason: 'includeHeaders should be placed in applier.headers',
        );
        expect(
          hasFilterBuilder,
          isTrue,
          reason:
              'includeHeaders should be placed in FirebaseSqlFilterBuilderSetHeaderOperation',
        );
        expect(
          hasTransformBuilder,
          isTrue,
          reason:
              'includeHeaders should be placed in FirebaseSqlTransformBuilderSetHeaderOperation',
        );
        expect(
          hasFirebaseSqlBuilder,
          isTrue,
          reason:
              'includeHeaders should be placed in FirebaseSqlBuilderSetHeaderOperation',
        );
      },
    );

    test(
      'generator expands operation chain when includeHeaders exceeds default max operations',
      () async {
        final largeHeaders = List.generate(
          25,
          (i) => MapEntry('X-Header-$i', 'value-$i'),
        );
        final largeHeadersKeysLowercase = largeHeaders
            .map((e) => e.key.toLowerCase())
            .toSet();

        final random = Random(42);
        final generator = glados.any.firebaseSqlOperationsApplier(
          includeHeaders: largeHeaders,
        );

        for (var sample = 0; sample < 10; sample++) {
          final applier = generator(random, 10).value;

          final extractedEntries = <MapEntry<String, String>>[];
          if (applier.headers != null) {
            for (final entry in applier.headers!.entries) {
              if (largeHeadersKeysLowercase.contains(entry.key.toLowerCase())) {
                extractedEntries.add(MapEntry(entry.key, entry.value));
              }
            }
          }

          for (final op in applier.operations) {
            final entry = _extractSetHeaderEntry(op);
            if (entry != null &&
                largeHeadersKeysLowercase.contains(entry.key.toLowerCase())) {
              extractedEntries.add(entry);
            }
          }

          expect(extractedEntries.length, equals(25));
          for (var i = 0; i < 25; i++) {
            expect(extractedEntries[i].key, equals(largeHeaders[i].key));
            expect(extractedEntries[i].value, equals(largeHeaders[i].value));
          }

          final recordingHttpClient = RecordingHttpClient();
          final mockFirebaseApp = mocks.mockFirebaseApp();

          final firebaseSql = FirebaseSql.instanceFor(
            app: mockFirebaseApp,
            config: const ServiceConfig(
              serviceId: 'test-service',
              location: 'us-central1',
            ),
            settings: FirebaseSqlSettings(
              headers: applier.headers ?? const {},
              httpClientFactory: () => recordingHttpClient,
            ),
          );
          try {
            final builder = applier.apply(firebaseSql);
            await builder;

            expect(recordingHttpClient.requests, hasLength(1));
            for (final entry in largeHeaders) {
              recordingHttpClient.expectLastRequestHeaderValue(
                entry.key,
                expectedValue: entry.value,
              );
            }
          } finally {
            await firebaseSql.terminate();
          }
        }
      },
    );
  });
}
