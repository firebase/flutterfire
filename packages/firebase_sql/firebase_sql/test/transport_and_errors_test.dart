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

import 'dart:async' show Completer;
import 'dart:convert' show base64Url, jsonEncode, utf8;

import 'package:firebase_app_check/firebase_app_check.dart'
    show FirebaseAppCheck;
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:firebase_sql/firebase_sql.dart';
import 'package:firebase_sql/src/core/error_mapper.dart'
    show mapHttpErrorToFirebaseSqlException;
import 'package:firebase_sql/src/core/firebase_sql_headers.dart'
    show FirebaseSqlHeaders;
import 'package:firebase_sql/src/core/firebase_sql_http_client.dart'
    show FirebaseSqlHttpClient;
import 'package:firebase_sql/src/core/zone_overrides.dart'
    show runWithRetryDelay;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart'
    show BaseClient, BaseRequest, Request, StreamedResponse;
import 'package:mockito/mockito.dart' show any, when;

import 'testing/mockito/mocks.dart' as mocks;
import 'testing/mockito/mocks.mocks.dart'
    show MockFirebaseAppCheck, MockFirebaseAuth, MockUser;

String _fakeJwt({required String sub, String jti = '1'}) {
  final header = base64Url
      .encode(utf8.encode('{"alg":"none","typ":"JWT"}'))
      .replaceAll('=', '');
  final payload = base64Url
      .encode(utf8.encode(jsonEncode({'sub': sub, 'jti': jti})))
      .replaceAll('=', '');
  return '$header.$payload.sig';
}

final class _InspectingHttpClient extends BaseClient {
  final Future<StreamedResponse> Function(
    BaseRequest request,
    List<int> bodyBytes,
  )
  _handler;
  final List<({BaseRequest request, String body})> captured = [];

  _InspectingHttpClient(this._handler);

  @override
  Future<StreamedResponse> send(BaseRequest request) async {
    final bytes = await request.finalize().toBytes();
    captured.add((
      request: request,
      body: utf8.decode(bytes, allowMalformed: true),
    ));
    return _handler(request, bytes);
  }
}

StreamedResponse _streamJson(
  BaseRequest request,
  Object body, {
  int statusCode = 200,
  Map<String, String> headers = const {'content-type': 'application/json'},
}) {
  return StreamedResponse(
    Stream.value(utf8.encode(jsonEncode(body))),
    statusCode,
    headers: headers,
    request: request,
  );
}

FirebaseSql _buildClientWithAuth({
  required BaseClient httpClient,
  required Future<String?> Function(bool? forceRefresh) onGetIdToken,
  String? appCheckToken,
  Duration Function(int)? retryDelay,
}) {
  final app = mocks.mockFirebaseApp(
    options: const FirebaseOptions(
      apiKey: 'test-api-key',
      appId: '1:1234567890:ios:abcdef',
      messagingSenderId: '1234567890',
      projectId: 'test-project',
    ),
  );
  final auth = MockFirebaseAuth();
  final user = MockUser();
  when(user.getIdToken(any)).thenAnswer(
    (invocation) => onGetIdToken(invocation.positionalArguments.first as bool?),
  );
  when(auth.currentUser).thenReturn(user);
  when(app.getService<FirebaseAuth>()).thenReturn(auth);

  if (appCheckToken != null) {
    final appCheck = MockFirebaseAppCheck();
    when(appCheck.getToken()).thenAnswer((_) async => appCheckToken);
    when(app.getService<FirebaseAppCheck>()).thenReturn(appCheck);
  }

  FirebaseSql create() => FirebaseSql.instanceFor(
    app: app,
    config: const ServiceConfig(
      serviceId: 'test-service',
      location: 'us-central1',
    ),
    settings: FirebaseSqlSettings(httpClientFactory: () => httpClient),
  );

  return retryDelay == null ? create() : runWithRetryDelay(retryDelay, create);
}

void main() {
  group('401 auth token refresh & single retry', () {
    test('retries once when forceRefresh: false yields a new token', () async {
      final token1 = _fakeJwt(sub: 'user-1', jti: 'a');
      final token2 = _fakeJwt(sub: 'user-1', jti: 'b');
      final refreshCalls = <bool?>[];

      final httpClient = _InspectingHttpClient((req, _) async {
        final auth = req.headers[FirebaseSqlHeaders.authToken];
        if (auth == token1) {
          return _streamJson(req, const {
            'message': 'expired',
          }, statusCode: 401);
        }
        return _streamJson(req, const [
          {'ok': true},
        ]);
      });

      final sql = _buildClientWithAuth(
        httpClient: httpClient,
        onGetIdToken: (forceRefresh) async {
          refreshCalls.add(forceRefresh);
          return refreshCalls.length == 1 ? token1 : token2;
        },
      );
      addTearDown(sql.terminate);

      final result = await sql.from('items').select();
      expect(result, const [
        {'ok': true},
      ]);
      expect(refreshCalls, const [false, false]);
      expect(httpClient.captured, hasLength(2));
      expect(
        httpClient.captured[0].request.headers[FirebaseSqlHeaders.authToken],
        token1,
      );
      expect(
        httpClient.captured[1].request.headers[FirebaseSqlHeaders.authToken],
        token2,
      );
    });

    test(
      'falls back to forceRefresh: true when cached token is unchanged and replays body on POST/PATCH/DELETE',
      () async {
        final token1 = _fakeJwt(sub: 'user-1', jti: 'a');
        final token2 = _fakeJwt(sub: 'user-1', jti: 'b');

        for (final verb in const ['POST', 'PATCH', 'DELETE']) {
          final refreshCalls = <bool?>[];
          final httpClient = _InspectingHttpClient((req, _) async {
            if (req.headers[FirebaseSqlHeaders.authToken] == token1) {
              return _streamJson(req, const {
                'message': 'expired',
              }, statusCode: 401);
            }
            return _streamJson(req, const [
              {'verb': 'ok'},
            ]);
          });

          final sql = _buildClientWithAuth(
            httpClient: httpClient,
            onGetIdToken: (forceRefresh) async {
              refreshCalls.add(forceRefresh);
              return (forceRefresh ?? false) ? token2 : token1;
            },
          );

          final builder = switch (verb) {
            'POST' => sql.from('items').insert(const {'name': 'ada'}).select(),
            'PATCH' => sql.from('items').update(const {'name': 'ada'}).select(),
            _ => sql.from('items').delete().eq('id', 1).select(),
          };
          final result = await builder;
          expect(result, const [
            {'verb': 'ok'},
          ]);
          expect(refreshCalls, const [false, false, true]);
          expect(httpClient.captured, hasLength(2));
          expect(httpClient.captured[0].request.method, verb);
          expect(httpClient.captured[1].request.method, verb);
          expect(httpClient.captured[1].body, httpClient.captured[0].body);

          await sql.terminate();
        }
      },
    );

    test('does not retry when refreshed token has a different UID', () async {
      final tokenUser1 = _fakeJwt(sub: 'user-1', jti: 'a');
      final tokenUser2 = _fakeJwt(sub: 'user-2', jti: 'b');
      final refreshCalls = <bool?>[];

      final httpClient = _InspectingHttpClient((req, _) async {
        return _streamJson(req, const {
          'message': 'unauthorized',
        }, statusCode: 401);
      });

      final sql = _buildClientWithAuth(
        httpClient: httpClient,
        onGetIdToken: (forceRefresh) async {
          refreshCalls.add(forceRefresh);
          return refreshCalls.length == 1 ? tokenUser1 : tokenUser2;
        },
      );
      addTearDown(sql.terminate);

      await expectLater(
        () => sql.from('items').select(),
        throwsA(
          isA<FirebaseSqlException>().having((e) => e.status, 'status', 401),
        ),
      );
      expect(refreshCalls, const [false, false]);
      expect(httpClient.captured, hasLength(1));
    });

    test('caps 401 retry to a single retry attempt', () async {
      final token1 = _fakeJwt(sub: 'user-1', jti: 'a');
      final token2 = _fakeJwt(sub: 'user-1', jti: 'b');
      var calls = 0;

      final httpClient = _InspectingHttpClient((req, _) async {
        return _streamJson(req, const {
          'message': 'still 401',
        }, statusCode: 401);
      });

      final sql = _buildClientWithAuth(
        httpClient: httpClient,
        onGetIdToken: (_) async {
          calls++;
          return calls == 1 ? token1 : token2;
        },
      );
      addTearDown(sql.terminate);

      await expectLater(
        () => sql.from('items').select(),
        throwsA(
          isA<FirebaseSqlException>().having((e) => e.status, 'status', 401),
        ),
      );
      expect(httpClient.captured, hasLength(2));
    });
  });

  group('Wire headers & forbidden header stripping', () {
    test(
      'strips all forbidden headers directly in FirebaseSqlHttpClient',
      () async {
        final inner = _InspectingHttpClient(
          (req, _) async => _streamJson(req, const []),
        );
        final transport = FirebaseSqlHttpClient(
          innerClient: inner,
          ownsInnerClient: true,
          appId: 'app-id-123',
          authTokenProvider: ({bool forceRefresh = false}) async => null,
          appCheckTokenProvider: () async => null,
          isTerminated: () => false,
          terminationSignal: Completer<void>().future,
        );
        addTearDown(transport.close);

        final req = Request('GET', Uri.parse('https://example.com/items'));
        for (final forbidden in FirebaseSqlHeaders.forbidden) {
          req.headers[forbidden.toUpperCase()] = 'injected';
        }
        req.headers['X-Custom-User-Header'] = 'keep-me';

        final resp = await transport.send(req);
        await resp.stream.drain<void>();

        final sentHeaders = inner.captured.single.request.headers;
        final sentLower = {
          for (final e in sentHeaders.entries) e.key.toLowerCase(): e.value,
        };
        for (final forbidden in FirebaseSqlHeaders.forbidden) {
          expect(sentLower.containsKey(forbidden), isFalse, reason: forbidden);
        }
        expect(sentLower['x-custom-user-header'], 'keep-me');
        expect(sentLower[FirebaseSqlHeaders.gmpId], 'app-id-123');
        expect(
          sentLower[FirebaseSqlHeaders.googApiClient],
          FirebaseSqlHeaders.googApiClientValue,
        );
        expect(
          sentLower[FirebaseSqlHeaders.clientVersion],
          FirebaseSqlHeaders.clientVersionValue,
        );
      },
    );

    test(
      'FirebaseSql attaches transport headers and omits x-firebase-client',
      () async {
        final inner = _InspectingHttpClient(
          (req, _) async => _streamJson(req, const []),
        );
        final sql = _buildClientWithAuth(
          httpClient: inner,
          onGetIdToken: (_) async => _fakeJwt(sub: 'u1'),
          appCheckToken: 'app-check-tok',
        );
        addTearDown(sql.terminate);

        await sql.from('items').select();

        final sentLower = {
          for (final e in inner.captured.single.request.headers.entries)
            e.key.toLowerCase(): e.value,
        };
        expect(sentLower.containsKey('x-firebase-client'), isFalse);
        expect(sentLower[FirebaseSqlHeaders.appCheck], 'app-check-tok');
        expect(sentLower[FirebaseSqlHeaders.authToken], isNotEmpty);
        expect(
          sentLower[FirebaseSqlHeaders.googApiClient],
          FirebaseSqlHeaders.googApiClientValue,
        );
        expect(
          sentLower[FirebaseSqlHeaders.clientVersion],
          FirebaseSqlHeaders.clientVersionValue,
        );
        expect(sentLower[FirebaseSqlHeaders.gmpId], '1:1234567890:ios:abcdef');
      },
    );
  });

  group('terminate() and abortSignal lifecycle', () {
    test(
      'terminate() rejects subsequent calls, pre-existing unexecuted builders, and in-flight requests',
      () async {
        final requestStarted = Completer<void>();
        final neverCompletingHttp = _InspectingHttpClient((req, _) async {
          if (!requestStarted.isCompleted) {
            requestStarted.complete();
          }
          await Completer<void>().future;
          return _streamJson(req, const []);
        });

        final sql = FirebaseSql.instanceFor(
          app: mocks.mockFirebaseApp(),
          config: const ServiceConfig(
            serviceId: 'term-test',
            location: 'us-central1',
          ),
          settings: FirebaseSqlSettings(
            httpClientFactory: () => neverCompletingHttp,
          ),
        );

        final preExisting = sql.from('items').select();
        final inFlightFuture = () async {
          await sql.from('items').select();
        }();
        final inFlightExpectation = expectLater(
          inFlightFuture,
          throwsA(
            isA<FirebaseSqlException>()
                .having((e) => e.code, 'code', FirebaseSqlErrorCode.terminated)
                .having(
                  (e) => e.category,
                  'category',
                  FirebaseSqlExceptionCategory.sqlClient,
                ),
          ),
        );

        await requestStarted.future;
        await sql.terminate();
        await inFlightExpectation;

        await expectLater(
          () => preExisting,
          throwsA(
            isA<FirebaseSqlException>().having(
              (e) => e.code,
              'code',
              FirebaseSqlErrorCode.terminated,
            ),
          ),
        );

        expect(
          () => sql.from('items'),
          throwsA(
            isA<FirebaseSqlException>().having(
              (e) => e.code,
              'code',
              FirebaseSqlErrorCode.terminated,
            ),
          ),
        );
        expect(
          () => sql.rpc<dynamic>('fn'),
          throwsA(
            isA<FirebaseSqlException>().having(
              (e) => e.code,
              'code',
              FirebaseSqlErrorCode.terminated,
            ),
          ),
        );
      },
    );

    test('terminate() aborts an in-flight auth token fetch', () async {
      final tokenStarted = Completer<void>();
      final httpClient = _InspectingHttpClient(
        (req, _) async => _streamJson(req, const []),
      );
      final sql = _buildClientWithAuth(
        httpClient: httpClient,
        onGetIdToken: (_) {
          if (!tokenStarted.isCompleted) {
            tokenStarted.complete();
          }
          return Completer<String?>().future;
        },
      );

      final future = () async {
        await sql.from('items').select();
      }();
      final expectation = expectLater(
        future,
        throwsA(
          isA<FirebaseSqlException>().having(
            (e) => e.code,
            'code',
            FirebaseSqlErrorCode.terminated,
          ),
        ),
      );
      await tokenStarted.future;
      await sql.terminate();
      await expectation;
      expect(httpClient.captured, isEmpty);
    });

    test(
      'abortSignal aborts during token fetch and during retry backoff',
      () async {
        final tokenStarted = Completer<void>();
        final abort1 = Completer<void>();
        final sql1 = _buildClientWithAuth(
          httpClient: _InspectingHttpClient(
            (req, _) async => _streamJson(req, const []),
          ),
          onGetIdToken: (_) {
            if (!tokenStarted.isCompleted) {
              tokenStarted.complete();
            }
            return Completer<String?>().future;
          },
        );
        addTearDown(sql1.terminate);

        final future1 = () async {
          await sql1.from('items').select().abortSignal(abort1.future);
        }();
        final expectation1 = expectLater(
          future1,
          throwsA(isA<RequestAbortedException>()),
        );
        await tokenStarted.future;
        abort1.complete();
        await expectation1;

        // Abort during retry backoff delay (large delay so it must cancel immediately).
        final abort2 = Completer<void>();
        final sql2 = _buildClientWithAuth(
          httpClient: _InspectingHttpClient(
            (req, _) async => _streamJson(req, const {}, statusCode: 503),
          ),
          onGetIdToken: (_) async => null,
          retryDelay: (_) => const Duration(seconds: 30),
        );
        addTearDown(sql2.terminate);

        final future2 = () async {
          await sql2
              .from('items')
              .select()
              .retry(enabled: true)
              .abortSignal(abort2.future);
        }();
        final expectation2 = expectLater(
          future2,
          throwsA(isA<RequestAbortedException>()),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        abort2.complete();
        await expectation2;
      },
    );
  });

  group('3-tier error mapper', () {
    test(
      'maps OnePlatform/ESF, OAuth, PostgREST, fallback, and 2xx errors',
      () {
        // Tier 2a: OnePlatform/ESF object
        final esf = mapHttpErrorToFirebaseSqlException(
          statusCode: 403,
          rawBody: jsonEncode(const {
            'error': {
              'code': 403,
              'message': 'Caller does not have permission',
              'status': 'PERMISSION_DENIED',
              'details': [
                {'@type': 'type.googleapis.com/google.rpc.ErrorInfo'},
              ],
            },
          }),
        );
        expect(esf.category, FirebaseSqlExceptionCategory.sqlPlatform);
        expect(esf.code, FirebaseSqlErrorCode.permissionDenied);
        expect(esf.status, 403);
        expect(esf.message, 'Caller does not have permission');
        expect(esf.details, isNotNull);

        // Tier 2a: Array-wrapped OnePlatform envelope
        final wrappedEsf = mapHttpErrorToFirebaseSqlException(
          statusCode: 503,
          rawBody: jsonEncode(const [
            {
              'error': {'message': 'Service down', 'status': 'UNAVAILABLE'},
            },
          ]),
        );
        expect(wrappedEsf.category, FirebaseSqlExceptionCategory.sqlPlatform);
        expect(wrappedEsf.code, FirebaseSqlErrorCode.unavailable);
        expect(wrappedEsf.status, 503);

        // Tier 2b: OAuth error
        final oauth = mapHttpErrorToFirebaseSqlException(
          statusCode: 401,
          rawBody: jsonEncode(const {
            'error': 'invalid_token',
            'error_description': 'Token expired',
          }),
        );
        expect(oauth.category, FirebaseSqlExceptionCategory.sqlPlatform);
        expect(oauth.code, FirebaseSqlErrorCode.unauthenticated);
        expect(oauth.message, 'Token expired');
        expect(oauth.status, 401);

        // Tier 3: PostgREST / PostgreSQL error envelope
        final pgrst = mapHttpErrorToFirebaseSqlException(
          statusCode: 400,
          rawBody: jsonEncode(const {
            'code': '23505',
            'message': 'duplicate key value violates unique constraint',
            'details': 'Key (id)=(1) already exists.',
            'hint': 'Use upsert',
          }),
        );
        expect(pgrst.category, FirebaseSqlExceptionCategory.sqlPostgrest);
        expect(pgrst.code, '23505');
        expect(pgrst.status, 400);
        expect(pgrst.hint, 'Use upsert');

        // 2xx parse/proxy error -> sqlPlatform / other
        final bad2xx = mapHttpErrorToFirebaseSqlException(
          statusCode: 200,
          reasonPhrase: 'OK',
          fallbackMessage: '<html>502</html>',
        );
        expect(bad2xx.category, FirebaseSqlExceptionCategory.sqlPlatform);
        expect(bad2xx.code, FirebaseSqlErrorCode.other);
        expect(bad2xx.status, 200);
        expect(bad2xx.message, '<html>502</html>');

        // Fallback status mapping
        final expectedStatusCodes = <int, String>{
          400: FirebaseSqlErrorCode.invalidArgument,
          401: FirebaseSqlErrorCode.unauthenticated,
          403: FirebaseSqlErrorCode.permissionDenied,
          404: FirebaseSqlErrorCode.notFound,
          429: FirebaseSqlErrorCode.resourceExhausted,
          500: FirebaseSqlErrorCode.internal,
          501: FirebaseSqlErrorCode.unimplemented,
          503: FirebaseSqlErrorCode.unavailable,
          504: FirebaseSqlErrorCode.deadlineExceeded,
          418: FirebaseSqlErrorCode.other,
        };
        for (final entry in expectedStatusCodes.entries) {
          final mapped = mapHttpErrorToFirebaseSqlException(
            statusCode: entry.key,
            rawBody: 'plain error',
          );
          expect(mapped.code, entry.value, reason: 'status ${entry.key}');
          expect(mapped.category, FirebaseSqlExceptionCategory.sqlPlatform);
          expect(mapped.status, entry.key);
        }
      },
    );
  });
}
