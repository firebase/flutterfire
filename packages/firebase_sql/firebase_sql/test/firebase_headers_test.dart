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

import 'dart:io' show Platform;

import 'package:firebase_app_check/firebase_app_check.dart'
    show FirebaseAppCheck;
import 'package:firebase_core/firebase_core.dart'
    show FirebaseApp, FirebaseOptions;
import 'package:firebase_sql/firebase_sql.dart';
import 'package:firebase_sql/src/firebase_sql_version.dart' show packageVersion;
import 'package:flutter_test/flutter_test.dart';
import 'package:glados/glados.dart' as glados;
import 'package:mockito/mockito.dart' show any, when;

import 'testing/glados/firebase_sql_builder_operations_glados.dart'
    show FirebaseSqlBuilderOperationsApplierAny;
import 'testing/mockito/mocks.dart' as mocks;
import 'testing/mockito/mocks.mocks.dart' show MockFirebaseAppCheck;
import 'testing/recording_http_client.dart' show RecordingHttpClient;

void main() {
  group('Firebase SDK HTTP headers', () {
    glados.Glados(glados.any.firebaseSqlOperationsApplier()).test(
      'includes x-goog-api-client, x-client-version, and x-firebase-gmpid headers and omits x-firebase-client',
      (applier) async {
        final app = mocks.mockFirebaseApp(
          options: const FirebaseOptions(
            apiKey: 'test-api-key',
            appId: '1:1234567890:ios:abcdef',
            messagingSenderId: '1234567890',
            projectId: 'test-project',
          ),
        );
        final (firebaseSql, recordingHttpClient) = _firebaseSqlWithApp(
          firebaseApp: app,
          headers: applier.headers,
        );
        try {
          await applier.apply(firebaseSql);

          recordingHttpClient.expectAllRequestsIncludeHeader(
            'x-goog-api-client',
            'gl-dart/$packageVersion fire/$packageVersion gl-${Platform.operatingSystem}',
            expectedCount: 1,
          );
          recordingHttpClient.expectAllRequestsOmitHeader(
            'x-firebase-client',
            expectedCount: 1,
          );
          recordingHttpClient.expectAllRequestsIncludeHeader(
            'x-client-version',
            'flutter/$packageVersion',
            expectedCount: 1,
          );
          recordingHttpClient.expectAllRequestsIncludeHeader(
            'x-firebase-gmpid',
            '1:1234567890:ios:abcdef',
            expectedCount: 1,
          );
        } finally {
          await firebaseSql.terminate();
        }
      },
    );

    test('omits x-firebase-gmpid when app.options.appId is empty', () async {
      final app = mocks.mockFirebaseApp(
        options: const FirebaseOptions(
          apiKey: 'test-api-key',
          appId: '',
          messagingSenderId: '1234567890',
          projectId: 'test-project',
        ),
      );
      final (firebaseSql, recordingHttpClient) = _firebaseSqlWithApp(
        firebaseApp: app,
      );
      try {
        await firebaseSql.from('users').select();

        recordingHttpClient.expectAllRequestsOmitHeader(
          'x-firebase-gmpid',
          expectedCount: 1,
        );
      } finally {
        await firebaseSql.terminate();
      }
    });
  });

  group('FirebaseAppCheck token integration', () {
    glados.Glados(glados.any.firebaseSqlOperationsApplier()).test(
      'omits X-Firebase-AppCheck header when FirebaseAppCheck service is null',
      (applier) async {
        final app = mocks.mockFirebaseApp();
        when(app.getService<FirebaseAppCheck>()).thenReturn(null);
        final (firebaseSql, recordingHttpClient) = _firebaseSqlWithApp(
          firebaseApp: app,
          headers: applier.headers,
        );
        try {
          await applier.apply(firebaseSql);

          recordingHttpClient.expectAllRequestsOmitHeader(
            'X-Firebase-AppCheck',
            expectedCount: 1,
          );
        } finally {
          await firebaseSql.terminate();
        }
      },
    );

    glados.Glados(glados.any.firebaseSqlOperationsApplier()).test(
      'omits X-Firebase-AppCheck header when getToken() returns null',
      (applier) async {
        final app = mocks.mockFirebaseApp();
        final appCheck = MockFirebaseAppCheck();
        when(appCheck.getToken(any)).thenAnswer((_) async => null);
        when(app.getService<FirebaseAppCheck>()).thenReturn(appCheck);

        final (firebaseSql, recordingHttpClient) = _firebaseSqlWithApp(
          firebaseApp: app,
          headers: applier.headers,
        );
        try {
          await applier.apply(firebaseSql);

          recordingHttpClient.expectAllRequestsOmitHeader(
            'X-Firebase-AppCheck',
            expectedCount: 1,
          );
        } finally {
          await firebaseSql.terminate();
        }
      },
    );

    test(
      'omits X-Firebase-AppCheck header without failing request when getToken() throws',
      () async {
        final app = mocks.mockFirebaseApp();
        final appCheck = MockFirebaseAppCheck();
        when(appCheck.getToken(any)).thenThrow(Exception('AppCheck not setup'));
        when(app.getService<FirebaseAppCheck>()).thenReturn(appCheck);

        final (firebaseSql, recordingHttpClient) = _firebaseSqlWithApp(
          firebaseApp: app,
        );
        try {
          await firebaseSql.from('users').select();

          recordingHttpClient.expectAllRequestsOmitHeader(
            'X-Firebase-AppCheck',
            expectedCount: 1,
          );
        } finally {
          await firebaseSql.terminate();
        }
      },
    );

    glados.Glados2(
      glados.any.firebaseSqlOperationsApplier(),
      glados.any.nonEmptyLetters,
    ).test(
      'includes X-Firebase-AppCheck header when getToken() returns non-null',
      (applier, token) async {
        final app = mocks.mockFirebaseApp();
        final appCheck = MockFirebaseAppCheck();
        when(appCheck.getToken(any)).thenAnswer((_) async => token);
        when(app.getService<FirebaseAppCheck>()).thenReturn(appCheck);

        final (firebaseSql, recordingHttpClient) = _firebaseSqlWithApp(
          firebaseApp: app,
          headers: applier.headers,
        );
        try {
          await applier.apply(firebaseSql);

          recordingHttpClient.expectAllRequestsIncludeHeader(
            'X-Firebase-AppCheck',
            token,
            expectedCount: 1,
          );
        } finally {
          await firebaseSql.terminate();
        }
      },
    );
  });
}

(FirebaseSql, RecordingHttpClient) _firebaseSqlWithApp({
  required FirebaseApp firebaseApp,
  Map<String, String>? headers,
}) {
  final recordingHttpClient = RecordingHttpClient();
  final firebaseSql = FirebaseSql.instanceFor(
    app: firebaseApp,
    config: const ServiceConfig(
      serviceId: 'test-service',
      location: 'us-central1',
    ),
    settings: FirebaseSqlSettings(
      headers: headers ?? const {},
      httpClientFactory: () => recordingHttpClient,
    ),
  );

  return (firebaseSql, recordingHttpClient);
}
