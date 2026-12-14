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

// ignore_for_file: avoid_redundant_argument_values

@Tags(['postgrest'])
library;

import 'dart:async';
import 'dart:io';

import 'package:firebase_sql/firebase_sql.dart';
import 'package:flutter_test/flutter_test.dart';

import 'custom_http_client.dart';
import 'reset_helper.dart';

import 'test_utils.dart';

void main() {
  group('Default http client', () {
    final resetHelper = ResetHelper();
    late FirebaseSql globalFirebaseSql;
    late FirebaseSql firebaseSql;

    setUpAll(() async {
      globalFirebaseSql = createLocalFirebaseSql();
      await resetHelper.initialize(globalFirebaseSql);
    });

    tearDownAll(() async {
      await globalFirebaseSql.terminate();
    });

    setUp(() {
      firebaseSql = createLocalFirebaseSql();
    });

    tearDown(() async {
      await firebaseSql.terminate();
    });

    tearDown(resetHelper.reset);

    test('basic select table', () async {
      final response = await firebaseSql.from('users').select();
      expect(response.length, 4);
    });

    test('stored procedure', () async {
      final result = await firebaseSql.rpc<String>(
        'get_status',
        params: {'name_param': 'supabot'},
      );
      expect(result, 'ONLINE');
    });

    test('select on stored procedure', () async {
      final response = await firebaseSql
          .rpc('get_username_and_status', params: {'name_param': 'supabot'})
          .select('status');
      expect(response.first['status'], 'ONLINE');
    });

    test('stored procedure returns void', () async {
      final result = await firebaseSql.rpc('void_func');
      expect(result, isNull);
    });

    test('stored procedure returns int', () async {
      final result = await firebaseSql.rpc<int>('get_integer');
      expect(result, isA<int>());
    });

    test('stored procedure with array parameter', () async {
      final result = await firebaseSql.rpc<int>(
        'get_array_element',
        params: {
          'arr': [37, 420, 64],
          'index': 2,
        },
      );
      expect(result, 420);
    });

    test('stored procedure with read-only access mode', () async {
      final result = await firebaseSql.rpc<int>(
        'get_array_element',
        params: {
          'arr': [37, 420, 64],
          'index': 2,
        },
        get: true,
      );
      expect(result, 420);
    });

    test('custom headers', () async {
      final httpClient = CustomHttpClient();
      final firebaseSql = createLocalFirebaseSql(
        settings: FirebaseSqlSettings(
          headers: const {'apikey': 'foo'},
          httpClientFactory: () => httpClient,
        ),
      );
      await firebaseSql.from('empty-succ').select().head();
      expect(httpClient.lastRequest!.headers, containsPair('apikey', 'foo'));
      await firebaseSql.terminate();
    });

    test('override X-Client-Info', () async {
      final httpClient = CustomHttpClient();
      final firebaseSql = createLocalFirebaseSql(
        settings: FirebaseSqlSettings(
          headers: const {'X-Client-Info': 'firebasesql-dart/0.0.0'},
          httpClientFactory: () => httpClient,
        ),
      );
      await firebaseSql.from('empty-succ').select().head();
      expect(
        httpClient.lastRequest!.headers,
        containsPair('X-Client-Info', 'firebasesql-dart/0.0.0'),
      );
      await firebaseSql.terminate();
    });

    test('set header on rpc', () async {
      final httpClient = CustomHttpClient();
      final firebaseSql = createLocalFirebaseSql(
        settings: FirebaseSqlSettings(httpClientFactory: () => httpClient),
      );

      await firebaseSql
          .rpc('empty-succ')
          .setHeader('myKey', 'myValue')
          .select()
          .head();
      expect(httpClient.lastRequest!.headers, containsPair('myKey', 'myValue'));

      // Other following requests should not have the header
      await firebaseSql.rpc('empty-succ').select().head();
      expect(
        httpClient.lastRequest!.headers,
        isNot(containsPair('myKey', 'myValue')),
      );

      await firebaseSql.terminate();
    });

    test('set header on query builder', () async {
      final httpClient = CustomHttpClient();
      final firebaseSql = createLocalFirebaseSql(
        settings: FirebaseSqlSettings(httpClientFactory: () => httpClient),
      );

      await firebaseSql
          .from('empty-succ')
          .select()
          .setHeader('myKey', 'myValue')
          .head();
      expect(httpClient.lastRequest!.headers, containsPair('myKey', 'myValue'));

      // Other following requests should not have the header
      await firebaseSql.from('empty-succ').select().head();
      expect(
        httpClient.lastRequest!.headers,
        isNot(containsPair('myKey', 'myValue')),
      );

      await firebaseSql.terminate();
    });

    test('switch schema', () async {
      final customSchemaConfig = localServiceConfig.copyWith(
        schemaName: 'personal',
      );
      final firebaseSql = createLocalFirebaseSql(config: customSchemaConfig);
      final response = await firebaseSql.from('users').select();
      expect(response.length, 5);
      await firebaseSql.terminate();
    });

    test('on_conflict upsert', () async {
      final response = await firebaseSql.from('users').upsert({
        'username': 'dragarcia',
        'status': 'OFFLINE',
      }, onConflict: 'username').select();
      expect(response.first['status'], 'OFFLINE');
    });

    test('upsert', () async {
      final response = await firebaseSql.from('messages').upsert({
        'id': 3,
        'message': 'foo',
        'username': 'supabot',
        'channel_id': 2,
      }).select();

      expect(response.first['id'], 3);

      final messagesResponse = await firebaseSql.from('messages').select();
      expect(messagesResponse.length, 3);
    });

    test('ignoreDuplicates upsert', () async {
      final response = await firebaseSql
          .from('users')
          .upsert(
            {'username': 'dragarcia'},
            onConflict: 'username',
            ignoreDuplicates: true,
          )
          .select();
      expect(response, isEmpty);
    });

    test('insert', () async {
      final response = await firebaseSql.from('users').insert({
        'username': 'bot',
        'status': 'OFFLINE',
      }).select();
      expect(response.length, 1);
      expect(response.first['status'], 'OFFLINE');
    });

    test('insert uses default value', () async {
      final response = await firebaseSql.from('users').insert({
        'username': 'bot',
      }).select();
      expect(response.length, 1);
      expect(response.first['status'], 'ONLINE');
    });

    test('bulk insert', () async {
      final response = await firebaseSql.from('messages').insert([
        {'id': 4, 'message': 'foo', 'username': 'supabot', 'channel_id': 2},
        {'id': 5, 'message': 'foo', 'username': 'supabot', 'channel_id': 1},
      ]).select();
      expect(response.length, 2);
    });

    test('bulk insert without column defaults', () async {
      final response = await firebaseSql.from('users').insert([
        {'username': 'bot', 'status': 'OFFLINE'},
        {'username': 'crazy bot'},
      ]).select();
      expect(response.length, 2);
      expect(response.first['status'], 'OFFLINE');
      expect(response.last['status'], null);
    });

    test('bulk insert with column defaults', () async {
      final response = await firebaseSql.from('users').insert([
        {'username': 'bot', 'status': 'OFFLINE'},
        {'username': 'crazy bot'},
      ], defaultToNull: false).select();
      expect(response.length, 2);
      expect(response.first['status'], 'OFFLINE');
      expect(response.last['status'], 'ONLINE');
    });

    test('basic update', () async {
      final response = await firebaseSql
          .from('messages')
          .update({'channel_id': 2})
          .isFilter('data', null)
          .select();
      expect(response, isNotEmpty);
      expect(response, everyElement(containsPair('channel_id', 2)));

      final messages = await firebaseSql.from('messages').select();
      for (final record in messages) {
        expect(record['channel_id'], 2);
      }
    });

    test('basic delete', () async {
      final response = await firebaseSql
          .from('messages')
          .delete()
          .eq('message', 'Supabase Launch Week is on fire')
          .select();
      expect(response, [
        {
          'id': 3,
          'data': null,
          'message': 'Supabase Launch Week is on fire',
          'username': 'supabot',
          'channel_id': 1,
          'inserted_at': '2021-06-20T04:28:21.598+00:00',
        },
      ]);

      final messagesResponse = await firebaseSql
          .from('messages')
          .select()
          .eq('message', 'Supabase Launch Week is on fire');
      expect(messagesResponse, isEmpty);
    });

    test('missing table', () async {
      await expectLater(
        () => firebaseSql.from('missing_table').select(),
        throwsA(
          isA<FirebaseSqlException>().having((e) => e.code, 'code', 'PGRST205'),
        ),
      );
    });

    test('connection error', () async {
      const invalidRestUrlConfig = ServiceConfig(
        serviceId: 'my-service',
        location: 'us-central1',
        host: 'this.url.does.not.exist',
        sslEnabled: false,
      );
      final firebaseSql = FirebaseSql.instanceFor(
        config: invalidRestUrlConfig,
        app: MockFirebaseApp(),
      );
      await expectLater(
        () => firebaseSql.from('user').select(),
        throwsA(isA<SocketException>()),
      );
      await firebaseSql.terminate();
    });

    test('Prefer: return=minimal completes successfully', () async {
      await firebaseSql.from('users').insert({'username': 'bar'});
    });

    test('select with head:true completes successfully', () async {
      await firebaseSql.from('users').select('*').head();
    });

    test('count with head: true, filters', () async {
      final int count = await firebaseSql
          .from('users')
          .count(CountOption.exact)
          .eq('status', 'ONLINE');
      expect(count, 3);
    });

    test('select with head:true, count: exact', () async {
      final int count = await firebaseSql
          .from('users')
          .count(CountOption.exact);
      expect(count, 4);
    });

    test('select with count: planned', () async {
      final response = await firebaseSql
          .from('users')
          .select('*')
          .count(CountOption.planned);
      final int count = response.count;
      expect(count, greaterThanOrEqualTo(0));
    });

    test('select with head:true, count: estimated', () async {
      final int count = await firebaseSql
          .from('users')
          .count(CountOption.estimated);
      expect(count, isA<int>());
    });

    test('select with csv', () async {
      final result = await firebaseSql.from('users').select().csv();
      expect(result, isA<String>());
    });

    test('stored procedure with count: exact', () async {
      final response = await firebaseSql
          .rpc<String>('get_status', params: {'name_param': 'supabot'})
          .count(CountOption.exact);
      expect(response.count, greaterThanOrEqualTo(0));
    });

    test('insert with count: exact', () async {
      final response = await firebaseSql
          .from('users')
          .upsert({
            'username': 'countexact',
            'status': 'OFFLINE',
          }, onConflict: 'username')
          .select()
          .count(CountOption.exact);
      expect(response.count, 1);
    });

    test('update with count: exact', () async {
      final response = await firebaseSql
          .from('users')
          .update({'status': 'ONLINE'})
          .eq('username', 'kiwicopple')
          .select()
          .count(CountOption.exact);
      expect(response.count, 1);
    });

    test('delete with count: exact', () async {
      final response = await firebaseSql
          .from('users')
          .delete()
          .eq('username', 'kiwicopple')
          .select()
          .count(CountOption.exact);

      expect(response.count, 1);
    });

    test('select from uppercase table name', () async {
      final response = await firebaseSql.from('TestTable').select();
      expect(response.length, 2);
    });

    test('insert from uppercase table name', () async {
      final response = await firebaseSql.from('TestTable').insert([
        {'slug': 'new slug'},
      ]).select();
      expect(response.first['slug'], 'new slug');
    });

    test('delete from uppercase table name', () async {
      final response = await firebaseSql
          .from('TestTable')
          .delete()
          .eq('slug', 'new slug')
          .select()
          .count(CountOption.exact);
      expect(response.count, 1);
    });

    test('withConverter', () async {
      final response = await firebaseSql
          .from('users')
          .select()
          .withConverter((data) => [data]);
      expect(response, isNotEmpty);
      expect(response.first, isNotEmpty);
      expect(response.first, isA<List<dynamic>>());
    });

    test('withConverter and count', () async {
      final response = await firebaseSql
          .from('users')
          .select()
          .withConverter((data) => [data])
          .count(CountOption.exact);
      expect(response.data.first, isNotEmpty);
      expect(response.data.first, isA<List<dynamic>>());
      expect(response.count, greaterThan(3));
    });

    test('aborts long-running function call', () async {
      final startTime = DateTime.now();

      final completer = Completer<void>();
      // Abort after 1 second (before the 10-second function completes)
      Timer(const Duration(seconds: 1), completer.complete);

      await expectLater(
        () => firebaseSql
            .rpc('long_running_task')
            .select()
            .abortSignal(completer.future),
        throwsA(isA<RequestAbortedException>()),
      );

      final elapsedTime = DateTime.now().difference(startTime);

      expect(elapsedTime.inSeconds, lessThan(5));
      expect(elapsedTime.inSeconds, greaterThanOrEqualTo(1));
    });
  });
  group('Custom http client', () {
    CustomHttpClient customHttpClient = CustomHttpClient();
    late FirebaseSql firebaseSqlCustomHttpClient;

    setUp(() {
      customHttpClient = CustomHttpClient();
      firebaseSqlCustomHttpClient = createLocalFirebaseSql(
        settings: FirebaseSqlSettings(
          httpClientFactory: () => customHttpClient,
        ),
      );
    });

    tearDown(() async {
      await firebaseSqlCustomHttpClient.terminate();
    });

    test('basic select table', () async {
      await expectLater(
        () => firebaseSqlCustomHttpClient.from('users').select(),
        throwsA(
          isA<FirebaseSqlException>()
              .having((e) => e.code, 'code', FirebaseSqlErrorCode.other)
              .having(
                (e) => e.category,
                'category',
                FirebaseSqlExceptionCategory.sqlPlatform,
              )
              .having((e) => e.status, 'status', 420),
        ),
      );
    });
    test(
      'select() builds a valid Prefer header without a preceding Prefer',
      () async {
        await firebaseSqlCustomHttpClient.rpc('empty-succ').select().head();

        expect(
          customHttpClient.lastRequest!.headers['Prefer'],
          'return=representation',
        );
      },
    );
    test('basic select table with converter', () async {
      await expectLater(
        () => firebaseSqlCustomHttpClient
            .from('users')
            .select()
            .withConverter((data) => data),
        throwsA(
          isA<FirebaseSqlException>()
              .having((e) => e.code, 'code', FirebaseSqlErrorCode.other)
              .having(
                (e) => e.category,
                'category',
                FirebaseSqlExceptionCategory.sqlPlatform,
              )
              .having((e) => e.status, 'status', 420),
        ),
      );
    });
    test('basic stored procedure call', () async {
      await expectLater(
        () => firebaseSqlCustomHttpClient.rpc<String>(
          'get_status',
          params: {'name_param': 'supabot'},
        ),
        throwsA(
          isA<FirebaseSqlException>()
              .having((e) => e.code, 'code', FirebaseSqlErrorCode.other)
              .having(
                (e) => e.category,
                'category',
                FirebaseSqlExceptionCategory.sqlPlatform,
              )
              .having((e) => e.status, 'status', 420),
        ),
      );
      expect(customHttpClient.lastRequest?.method, 'POST');
    });

    test('stored procedure call in read-only access mode', () async {
      await expectLater(
        () => firebaseSqlCustomHttpClient.rpc<String>(
          'get_status',
          params: {'name_param': 'supabot'},
          get: true,
        ),
        throwsA(
          isA<FirebaseSqlException>()
              .having((e) => e.code, 'code', FirebaseSqlErrorCode.other)
              .having(
                (e) => e.category,
                'category',
                FirebaseSqlExceptionCategory.sqlPlatform,
              )
              .having((e) => e.status, 'status', 420),
        ),
      );
      expect(customHttpClient.lastRequest?.method, 'GET');
      expect(customHttpClient.lastBody, isEmpty);
    });

    test('non-JSON body on 2xx response throws a structured error', () async {
      await expectLater(
        () => firebaseSqlCustomHttpClient.from('non-json-succ').select(),
        throwsA(
          isA<FirebaseSqlException>()
              .having((e) => e.code, 'code', FirebaseSqlErrorCode.other)
              .having(
                (e) => e.category,
                'category',
                FirebaseSqlExceptionCategory.sqlPlatform,
              )
              .having((e) => e.status, 'status', 200)
              .having(
                (e) => e.message,
                'message',
                '<html><body>502 Bad Gateway</body></html>',
              ),
        ),
      );
    });

    test('non-JSON body on 2xx response with maybeSingle throws', () async {
      await expectLater(
        () => firebaseSqlCustomHttpClient
            .from('non-json-succ')
            .select()
            .maybeSingle(),
        throwsA(
          isA<FirebaseSqlException>()
              .having((e) => e.code, 'code', FirebaseSqlErrorCode.other)
              .having(
                (e) => e.category,
                'category',
                FirebaseSqlExceptionCategory.sqlPlatform,
              )
              .having((e) => e.status, 'status', 200),
        ),
      );
    });
  });
}
