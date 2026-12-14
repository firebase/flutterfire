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
import 'dart:convert' show jsonEncode, utf8;

import 'package:firebase_sql/firebase_sql.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show BaseClient, BaseRequest, StreamedResponse;

import 'testing/mockito/mocks.dart' as mocks;

final class _CallbackHttpClient extends BaseClient {
  final Future<StreamedResponse> Function(BaseRequest request) _handler;
  final List<BaseRequest> requests = [];

  _CallbackHttpClient(this._handler);

  @override
  Future<StreamedResponse> send(BaseRequest request) async {
    requests.add(request);
    return _handler(request);
  }
}

StreamedResponse _jsonResponse(
  BaseRequest request,
  Object body, {
  int statusCode = 200,
  Map<String, String> headers = const {
    'content-type': 'application/json',
    'content-range': '0-0/1',
  },
}) {
  return StreamedResponse(
    Stream.value(utf8.encode(jsonEncode(body))),
    statusCode,
    headers: headers,
    request: request,
  );
}

StreamedResponse _textResponse(
  BaseRequest request,
  String body, {
  int statusCode = 200,
  Map<String, String> headers = const {
    'content-type': 'text/plain',
    'content-range': '0-0/1',
  },
}) {
  return StreamedResponse(
    Stream.value(utf8.encode(body)),
    statusCode,
    headers: headers,
    request: request,
  );
}

FirebaseSql _createTestClient(BaseClient httpClient) {
  return FirebaseSql.instanceFor(
    app: mocks.mockFirebaseApp(),
    config: const ServiceConfig(
      serviceId: 'test-service',
      location: 'us-central1',
    ),
    settings: FirebaseSqlSettings(httpClientFactory: () => httpClient),
  );
}

void main() {
  group('Filter & transform builder alignment', () {
    test('notInFilter produces not.in query parameter', () async {
      final client = _CallbackHttpClient((req) async {
        await req.finalize().drain<void>();
        return _jsonResponse(req, const []);
      });
      final sql = _createTestClient(client);
      addTearDown(sql.terminate);

      await sql.from('users').select().notInFilter('id', [1, 2, 3]);

      expect(client.requests, hasLength(1));
      expect(
        client.requests.single.url.queryParameters['id'],
        'not.in.(1,2,3)',
      );
    });

    test('order() defaults to ascending and nullsFirst = !ascending', () async {
      final client = _CallbackHttpClient((req) async {
        await req.finalize().drain<void>();
        return _jsonResponse(req, const []);
      });
      final sql = _createTestClient(client);
      addTearDown(sql.terminate);

      await sql.from('users').select().order('name');
      expect(
        client.requests.last.url.queryParameters['order'],
        'name.asc.nullslast',
      );

      await sql.from('users').select().order('name', ascending: false);
      expect(
        client.requests.last.url.queryParameters['order'],
        'name.desc.nullsfirst',
      );

      await sql
          .from('users')
          .select()
          .order('name', ascending: true, nullsFirst: true)
          .order(
            'created_at',
            ascending: false,
            nullsFirst: false,
            referencedTable: 'posts',
          );
      expect(
        client.requests.last.url.queryParameters['order'],
        'name.asc.nullsfirst',
      );
      expect(
        client.requests.last.url.queryParameters['posts.order'],
        'created_at.desc.nullslast',
      );
    });

    test('abortSignal() and retry() preserve builder subtype', () async {
      final client = _CallbackHttpClient((req) async {
        await req.finalize().drain<void>();
        return _jsonResponse(req, const []);
      });
      final sql = _createTestClient(client);
      addTearDown(sql.terminate);

      final abort = Completer<void>();

      // FilterBuilder keeps FilterBuilder methods after abortSignal / retry.
      final filterResult = await sql
          .from('users')
          .select()
          .abortSignal(abort.future)
          .retry(enabled: true)
          .eq('status', 'ACTIVE');
      expect(filterResult, isEmpty);
      expect(client.requests.last.url.queryParameters['status'], 'eq.ACTIVE');

      // TransformBuilder keeps TransformBuilder methods after abortSignal / retry.
      await sql
          .from('users')
          .insert(const {'name': 'ada'})
          .abortSignal(abort.future)
          .retry(enabled: false)
          .limit(5);
      expect(client.requests.last.url.queryParameters['limit'], '5');

      // FirebaseSqlBuilder keeps FirebaseSqlBuilder methods after abortSignal / retry.
      final terminalResult = await sql
          .from('users')
          .select()
          .csv()
          .abortSignal(abort.future)
          .retry(enabled: true)
          .withConverter((csv) => 'converted:$csv');
      expect(terminalResult, 'converted:[]');
    });

    test(
      'TransformBuilder.select() returns FirebaseSqlFilterBuilder',
      () async {
        final client = _CallbackHttpClient((req) async {
          await req.finalize().drain<void>();
          return _jsonResponse(req, const [
            {'id': 1},
          ]);
        });
        final sql = _createTestClient(client);
        addTearDown(sql.terminate);

        final FirebaseSqlFilterBuilder<FirebaseSqlList> inserted = sql
            .from('users')
            .insert(const {'name': 'ada'})
            .select('id');
        final rows = await inserted.eq('id', 1).order('id');

        expect(rows, const [
          {'id': 1},
        ]);
        expect(client.requests.single.url.queryParameters['select'], 'id');
        expect(client.requests.single.url.queryParameters['id'], 'eq.1');
        expect(
          client.requests.single.url.queryParameters['order'],
          'id.asc.nullslast',
        );

        final FirebaseSqlFilterBuilder<FirebaseSqlList> upserted = sql
            .from('users')
            .upsert(const {'name': 'ada'})
            .select();
        await upserted.neq('id', 2);
        expect(client.requests.last.url.queryParameters['id'], 'neq.2');
      },
    );

    test(
      'maxAffected() allowed on update/delete/rpc and throws on others',
      () async {
        final client = _CallbackHttpClient((req) async {
          await req.finalize().drain<void>();
          return _jsonResponse(req, const []);
        });
        final sql = _createTestClient(client);
        addTearDown(sql.terminate);

        await sql.from('users').update(const {'a': 1}).maxAffected(5);
        expect(
          client.requests.last.headers['Prefer'],
          contains('max-affected=5'),
        );

        await sql.from('users').delete().eq('id', 1).maxAffected(3);
        expect(
          client.requests.last.headers['Prefer'],
          contains('max-affected=3'),
        );

        await sql.rpc<dynamic>('fn').maxAffected(2);
        expect(
          client.requests.last.headers['Prefer'],
          contains('max-affected=2'),
        );

        final unsupportedVerbMatcher = throwsA(
          isA<FirebaseSqlException>()
              .having(
                (e) => e.code,
                'code',
                FirebaseSqlErrorCode.invalidArgument,
              )
              .having(
                (e) => e.category,
                'category',
                FirebaseSqlExceptionCategory.sqlClient,
              ),
        );
        expect(
          () => sql.from('users').select().maxAffected(1),
          unsupportedVerbMatcher,
        );
        expect(
          () => sql.from('users').insert(const {'a': 1}).maxAffected(1),
          unsupportedVerbMatcher,
        );
        expect(
          () => sql.from('users').upsert(const {'a': 1}).maxAffected(1),
          unsupportedVerbMatcher,
        );
        expect(
          () => sql.from('users').count().maxAffected(1),
          unsupportedVerbMatcher,
        );
      },
    );
  });

  group('stripNulls()', () {
    test(
      'sets array+json / object+json nulls=stripped and rejects csv combined with stripNulls in either order',
      () async {
        final client = _CallbackHttpClient((req) async {
          await req.finalize().drain<void>();
          final accept = req.headers['Accept'] ?? '';
          if (accept.contains('object+json')) {
            return _jsonResponse(req, const {'id': 1});
          }
          if (accept == 'text/csv') {
            return _textResponse(req, 'id\n1');
          }
          return _jsonResponse(req, const [
            {'id': 1},
          ]);
        });
        final sql = _createTestClient(client);
        addTearDown(sql.terminate);

        await sql.from('users').select().stripNulls();
        expect(
          client.requests.last.headers['Accept'],
          'application/vnd.pgrst.array+json;nulls=stripped',
        );

        await sql.from('users').select().single().stripNulls();
        expect(
          client.requests.last.headers['Accept'],
          'application/vnd.pgrst.object+json;nulls=stripped',
        );

        await sql.from('users').select().stripNulls().single();
        expect(
          client.requests.last.headers['Accept'],
          'application/vnd.pgrst.object+json;nulls=stripped',
        );

        final invalidArgMatcher = throwsA(
          isA<FirebaseSqlException>()
              .having(
                (e) => e.code,
                'code',
                FirebaseSqlErrorCode.invalidArgument,
              )
              .having(
                (e) => e.category,
                'category',
                FirebaseSqlExceptionCategory.sqlClient,
              ),
        );
        expect(
          () => sql.from('users').select().csv().stripNulls(),
          invalidArgMatcher,
        );
        expect(
          () => sql.from('users').select().stripNulls().csv(),
          invalidArgMatcher,
        );
        expect(
          () => sql
              .from('users')
              .insert(const {'name': 'ada'})
              .stripNulls()
              .csv(),
          invalidArgMatcher,
        );
      },
    );
  });

  group('Client-side maybeSingle()', () {
    test(
      'handles 0 rows, 1 row, and >1 rows across GET, POST, PATCH, and DELETE',
      () async {
        Object nextBody = const [];
        final client = _CallbackHttpClient((req) async {
          await req.finalize().drain<void>();
          return _jsonResponse(req, nextBody);
        });
        final sql = _createTestClient(client);
        addTearDown(sql.terminate);

        final builders =
            <
              String,
              ({
                String method,
                FirebaseSqlBuilder<FirebaseSqlMap?> Function() build,
              })
            >{
              'GET': (
                method: 'GET',
                build: () => sql.from('users').select().maybeSingle(),
              ),
              'POST': (
                method: 'POST',
                build: () => sql
                    .from('users')
                    .insert(const {'name': 'ada'})
                    .select()
                    .maybeSingle(),
              ),
              'PATCH': (
                method: 'PATCH',
                build: () => sql
                    .from('users')
                    .update(const {'name': 'ada'})
                    .select()
                    .maybeSingle(),
              ),
              'DELETE': (
                method: 'DELETE',
                build: () => sql.from('users').delete().select().maybeSingle(),
              ),
            };

        for (final entry in builders.entries) {
          // 0 rows -> null
          nextBody = const [];
          expect(await entry.value.build(), isNull, reason: entry.key);
          expect(client.requests.last.method, entry.value.method);
          expect(
            client.requests.last.headers['Accept'],
            isNot('application/vnd.pgrst.object+json'),
          );

          // 1 row -> map
          nextBody = const [
            {'id': 42},
          ];
          expect(await entry.value.build(), const {
            'id': 42,
          }, reason: entry.key);
          expect(
            client.requests.last.headers['Accept'],
            isNot('application/vnd.pgrst.object+json'),
          );

          // >1 rows -> FirebaseSqlException(PGRST116, status: 406)
          nextBody = const [
            {'id': 1},
            {'id': 2},
          ];
          await expectLater(
            entry.value.build,
            throwsA(
              isA<FirebaseSqlException>()
                  .having((e) => e.code, 'code', 'PGRST116')
                  .having((e) => e.status, 'status', 406)
                  .having(
                    (e) => e.category,
                    'category',
                    FirebaseSqlExceptionCategory.sqlPostgrest,
                  ),
            ),
            reason: entry.key,
          );
        }
      },
    );
  });

  group('from() and rpc() validation & parameters', () {
    test('rejects empty, whitespace, and dot segments synchronously', () {
      final client = _CallbackHttpClient((req) async {
        await req.finalize().drain<void>();
        return _jsonResponse(req, const []);
      });
      final sql = _createTestClient(client);
      addTearDown(sql.terminate);

      for (final invalid in const ['', '   ', '\t', '.', '..']) {
        expect(
          () => sql.from(invalid),
          throwsA(
            isA<FirebaseSqlException>()
                .having(
                  (e) => e.code,
                  'code',
                  FirebaseSqlErrorCode.invalidArgument,
                )
                .having(
                  (e) => e.category,
                  'category',
                  FirebaseSqlExceptionCategory.sqlClient,
                ),
          ),
        );
        expect(
          () => sql.rpc<dynamic>(invalid),
          throwsA(
            isA<FirebaseSqlException>()
                .having(
                  (e) => e.code,
                  'code',
                  FirebaseSqlErrorCode.invalidArgument,
                )
                .having(
                  (e) => e.category,
                  'category',
                  FirebaseSqlExceptionCategory.sqlClient,
                ),
          ),
        );
      }
      expect(client.requests, isEmpty);
    });

    test('percent-encodes special characters in table and rpc names', () async {
      final client = _CallbackHttpClient((req) async {
        await req.finalize().drain<void>();
        return _jsonResponse(req, const []);
      });
      final sql = _createTestClient(client);
      addTearDown(sql.terminate);

      await sql.from('my table/v1?a#b%c').select();
      expect(
        client.requests.last.url.path,
        endsWith('/my%20table%2Fv1%3Fa%23b%25c'),
      );

      await sql.rpc<dynamic>('my fn/v1?x');
      expect(client.requests.last.url.path, endsWith('/rpc/my%20fn%2Fv1%3Fx'));
    });

    test(
      'rpc(get: true) uses GET for null/scalar/list params and POST for Map params',
      () async {
        final client = _CallbackHttpClient((req) async {
          await req.finalize().drain<void>();
          return _jsonResponse(req, const []);
        });
        final sql = _createTestClient(client);
        addTearDown(sql.terminate);

        await sql.rpc<dynamic>('fn_no_args', get: true);
        expect(client.requests.last.method, 'GET');

        await sql.rpc<dynamic>(
          'fn_scalars',
          params: const {
            'a': 1,
            'b': 'hi',
            'c': [1, 2],
          },
          get: true,
        );
        expect(client.requests.last.method, 'GET');
        expect(client.requests.last.url.queryParameters['a'], '1');

        await sql.rpc<dynamic>(
          'fn_nested_map',
          params: const {
            'payload': {'k': 'v'},
          },
          get: true,
        );
        expect(client.requests.last.method, 'POST');

        await sql.rpc<dynamic>(
          'fn_list_with_map',
          params: const {
            'items': [
              {'k': 'v'},
            ],
          },
          get: true,
        );
        expect(client.requests.last.method, 'POST');
      },
    );

    test(
      'rpc(head: true, count:) sends HEAD with precedence over get and falls back to POST return=minimal for Map params',
      () async {
        final client = _CallbackHttpClient((req) async {
          await req.finalize().drain<void>();
          return _jsonResponse(req, const []);
        });
        final sql = _createTestClient(client);
        addTearDown(sql.terminate);

        await sql.rpc<dynamic>(
          'fn_head',
          params: const {'a': 1},
          get: true,
          head: true,
          count: CountOption.exact,
        );
        expect(client.requests.last.method, 'HEAD');
        expect(client.requests.last.url.queryParameters['a'], '1');
        expect(client.requests.last.headers['Prefer'], contains('count=exact'));

        await sql.rpc<dynamic>(
          'fn_head_map',
          params: const {
            'payload': {'k': 'v'},
          },
          head: true,
          count: CountOption.planned,
        );
        expect(client.requests.last.method, 'POST');
        expect(
          client.requests.last.headers['Prefer'],
          equals('return=minimal,count=planned'),
        );

        await sql.rpc<dynamic>('fn_post_count', count: CountOption.estimated);
        expect(client.requests.last.method, 'POST');
        expect(
          client.requests.last.headers['Prefer'],
          equals('count=estimated'),
        );
      },
    );
  });

  group('withConverter() and count() composition', () {
    test('works in both orders and on all terminal builders', () async {
      final client = _CallbackHttpClient((req) async {
        await req.finalize().drain<void>();
        if (req.method == 'HEAD') {
          return _textResponse(
            req,
            '',
            headers: const {'content-range': '*/9'},
          );
        }
        final accept = req.headers['Accept'] ?? '';
        if (accept.contains('vnd.pgrst.plan')) {
          return _textResponse(
            req,
            'Seq Scan on users',
            headers: const {
              'content-type': 'application/vnd.pgrst.plan+text',
              'content-range': '0-0/4',
            },
          );
        }
        if (accept.contains('object+json') || accept.contains('geo+json')) {
          return _jsonResponse(req, const {'id': 7});
        }
        return _jsonResponse(
          req,
          const [
            {'id': 7},
          ],
          headers: const {
            'content-type': 'application/json',
            'content-range': '0-0/5',
          },
        );
      });
      final sql = _createTestClient(client);
      addTearDown(sql.terminate);

      // withConverter().count()
      final a = await sql
          .from('users')
          .select()
          .withConverter((rows) => rows.length)
          .count(CountOption.estimated);
      expect(a, isA<OperationResult<int>>());
      expect(a.data, 1);
      expect(a.count, 5);
      expect(a.toJson(), const {'data': 1, 'count': 5});
      final roundTrip = OperationResult<int>.fromJson(a.toJson());
      expect(roundTrip.data, 1);
      expect(roundTrip.count, 5);
      expect(
        client.requests.last.headers['Prefer'],
        contains('count=estimated'),
      );

      // count().withConverter()
      final b = await sql
          .from('users')
          .select()
          .count()
          .withConverter((res) => '${res.data.length}/${res.count}');
      expect(b, '1/5');

      // single().count()
      final s = await sql.from('users').select().single().count();
      expect(s.data, const {'id': 7});
      expect(s.count, 1);

      // maybeSingle().count()
      final m = await sql.from('users').select().maybeSingle().count();
      expect(m.data, const {'id': 7});
      expect(m.count, 5);

      // geojson().count()
      final g = await sql.from('users').select().geojson().count();
      expect(g.data, const {'id': 7});
      expect(g.count, 1);

      // explain().count()
      final e = await sql.from('users').select().explain().count();
      expect(e.data, 'Seq Scan on users');
      expect(e.count, 4);

      // head().count()
      final h = await sql.from('users').select().head().count();
      expect(h.count, 9);
      expect(client.requests.last.method, 'HEAD');
    });
  });
}
