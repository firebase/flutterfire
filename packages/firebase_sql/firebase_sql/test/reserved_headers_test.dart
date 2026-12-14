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
import 'package:flutter_test/flutter_test.dart';
import 'package:glados/glados.dart' as glados;

import 'testing/glados/firebase_sql_builder_operations_glados.dart'
    show FirebaseSqlBuilderOperationsApplierAny, FirebaseSqlOperationsApplier;
import 'testing/glados/firebase_sql_headers_glados.dart'
    show FirebaseSqlHeadersAny;
import 'testing/mockito/mocks.dart' as mocks;
import 'testing/recording_http_client.dart' show RecordingHttpClient;

void main() {
  group('Reserved headers', () {
    glados.Glados(glados.any.reservedHeaderEntry).test(
      'FirebaseSql.instanceFor throws FirebaseSqlException with reserved-header synchronously when settings.headers contains a reserved header',
      (reservedHeader) {
        final recordingHttpClient = RecordingHttpClient();
        const config = ServiceConfig(
          serviceId: 'test-service',
          location: 'us-central1',
        );
        final settings = FirebaseSqlSettings(
          headers: {reservedHeader.key: reservedHeader.value},
          httpClientFactory: () => recordingHttpClient,
        );

        expect(
          () => FirebaseSql.instanceFor(
            app: mocks.mockFirebaseApp(),
            config: config,
            settings: settings,
          ),
          throwsA(
            isA<FirebaseSqlException>()
                .having(
                  (e) => e.message,
                  'message',
                  equals('Cannot set protected header ${reservedHeader.key}.'),
                )
                .having(
                  (e) => e.code,
                  'code',
                  equals(FirebaseSqlErrorCode.reservedHeader),
                )
                .having(
                  (e) => e.category,
                  'category',
                  equals(FirebaseSqlExceptionCategory.sqlClient),
                ),
          ),
        );
        expect(recordingHttpClient.requests, isEmpty);
      },
    );

    glados.Glados(_reservedHeadersAndApplierGenerator).test(
      'setHeader throws FirebaseSqlException with reserved-header synchronously without sending HTTP requests',
      (testParameters) async {
        final (reservedHeaders, applier) = testParameters;
        final recordingHttpClient = RecordingHttpClient();
        const config = ServiceConfig(
          serviceId: 'test-service',
          location: 'us-central1',
        );
        final settings = FirebaseSqlSettings(
          headers: applier.headers ?? const {},
          httpClientFactory: () => recordingHttpClient,
        );

        void verifyThrowsReserved(void Function() fn) {
          expect(
            fn,
            throwsA(
              isA<FirebaseSqlException>()
                  .having(
                    (e) => e.message,
                    'message',
                    anyOf(
                      reservedHeaders
                          .map((r) => 'Cannot set protected header ${r.key}.')
                          .toList(),
                    ),
                  )
                  .having(
                    (e) => e.code,
                    'code',
                    equals(FirebaseSqlErrorCode.reservedHeader),
                  )
                  .having(
                    (e) => e.category,
                    'category',
                    equals(FirebaseSqlExceptionCategory.sqlClient),
                  ),
            ),
          );
        }

        if (applier.headers != null &&
            applier.headers!.keys.any(
              (k) => reservedHeaders.any((r) => r.key == k),
            )) {
          verifyThrowsReserved(
            () => FirebaseSql.instanceFor(
              app: mocks.mockFirebaseApp(),
              config: config,
              settings: settings,
            ),
          );
        } else {
          final firebaseSql = FirebaseSql.instanceFor(
            app: mocks.mockFirebaseApp(),
            config: config,
            settings: settings,
          );
          try {
            verifyThrowsReserved(() => applier.apply(firebaseSql));
          } finally {
            await firebaseSql.terminate();
          }
        }
        expect(recordingHttpClient.requests, isEmpty);
      },
    );

    test(
      'rejects all 19 reserved headers (including whitespace-padded) across builder stages',
      () async {
        const allReserved = [
          'x-goog-api-client',
          'x-client-version',
          'x-firebase-gmpid',
          'x-firebase-auth-token',
          'x-firebase-appcheck',
          'x-firebase-sqlconnect-affinity',
          'x-goog-request-params',
          'x-firebase-client',
          'x-firebase-client-log-type',
          'authorization',
          'x-firebase-auth-impersonate',
          'accept-profile',
          'content-profile',
          'x-retry-count',
          'prefer',
          'accept',
          'content-type',
          'range',
          'range-unit',
        ];
        final recordingHttpClient = RecordingHttpClient();
        final firebaseSql = FirebaseSql.instanceFor(
          app: mocks.mockFirebaseApp(),
          config: const ServiceConfig(
            serviceId: 'test-service',
            location: 'us-central1',
          ),
          settings: FirebaseSqlSettings(
            httpClientFactory: () => recordingHttpClient,
          ),
        );
        try {
          for (final header in allReserved) {
            final padded = ' $header ';
            final expectedMatcher = throwsA(
              isA<FirebaseSqlException>()
                  .having(
                    (e) => e.code,
                    'code',
                    equals(FirebaseSqlErrorCode.reservedHeader),
                  )
                  .having(
                    (e) => e.category,
                    'category',
                    equals(FirebaseSqlExceptionCategory.sqlClient),
                  )
                  .having(
                    (e) => e.message,
                    'message',
                    equals('Cannot set protected header $padded.'),
                  ),
            );
            expect(
              () => firebaseSql.from('t').select().setHeader(padded, 'v'),
              expectedMatcher,
            );
            expect(
              () => firebaseSql
                  .from('t')
                  .insert(const {'a': 1})
                  .setHeader(padded, 'v'),
              expectedMatcher,
            );
            expect(
              () => firebaseSql
                  .from('t')
                  .select()
                  .single()
                  .setHeader(padded, 'v'),
              expectedMatcher,
            );
          }
          expect(recordingHttpClient.requests, isEmpty);
        } finally {
          await firebaseSql.terminate();
        }
      },
    );
  });
}

glados.Generator<
  (
    List<MapEntry<String, String>> reservedHeaders,
    FirebaseSqlOperationsApplier applier,
  )
>
get _reservedHeadersAndApplierGenerator =>
    glados.any.reservedHeaderEntries().bind(
      (reservedHeaders) => glados.any
          .firebaseSqlOperationsApplier(includeHeaders: reservedHeaders)
          .map((applier) => (reservedHeaders, applier)),
    );
