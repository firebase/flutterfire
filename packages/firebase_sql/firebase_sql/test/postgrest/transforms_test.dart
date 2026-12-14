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

import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:firebase_sql/firebase_sql.dart';
import 'package:flutter_test/flutter_test.dart';

import 'custom_http_client.dart';
import 'reset_helper.dart';
import 'test_utils.dart';

void main() {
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

  test('order', () async {
    final response = await firebaseSql.from('users').select().order('username');
    expect(response[0]['username'], 'awailas');
    expect(response[1]['username'], 'dragarcia');
    expect(response[3]['username'], 'supabot');
  });

  test('order on multiple columns', () async {
    final response = await firebaseSql
        .from('users')
        .select()
        .order('status', ascending: true)
        .order('username');
    expect(response.map((row) => row['status']), const [
      'ONLINE',
      'ONLINE',
      'ONLINE',
      'OFFLINE',
    ]);
    expect(response.map((row) => row['username']), const [
      'awailas',
      'dragarcia',
      'supabot',
      'kiwicopple',
    ]);
  });

  test('order with filters on the same column', () async {
    final response = await firebaseSql
        .from('users')
        .select()
        .gt('username', 'b')
        .lt('username', 'r')
        .order('username');
    expect(response.map((row) => row['username']), const [
      'dragarcia',
      'kiwicopple',
    ]);
  });

  test('order on referenced table', () async {
    final data = await firebaseSql
        .from('users')
        .select('''
          username,
          messages(
            id,
            reactions(
              emoji,
              created_at
            )
          )
        ''')
        .eq('username', 'supabot')
        .order('created_at', referencedTable: 'messages.reactions')
        .single();

    final messages = data['messages'] as List;
    expect(messages, isNotEmpty);

    for (final message in messages) {
      final reactions = (message as Map)['reactions'] as List;
      final isSorted = reactions.isSorted((a, b) {
        final aCreatedAt = DateTime.parse((a as Map)['created_at'].toString());
        final bCreatedAt = DateTime.parse((b as Map)['created_at'].toString());
        return aCreatedAt.compareTo(bCreatedAt);
      });
      expect(isSorted, isTrue);
    }
  });

  test('limit', () async {
    final response = await firebaseSql.from('users').select().limit(1);
    expect(response.length, 1);
  });

  test('limit on referenced table', () async {
    final data = await firebaseSql
        .from('users')
        .select('''
            username,
            messages(
              id,
              reactions(
                emoji,
                created_at
              )
            )
          ''')
        .eq('username', 'supabot')
        .limit(1, referencedTable: 'messages.reactions')
        .single();

    final messages = data['messages'] as List;
    expect(messages, isNotEmpty);

    for (final message in messages) {
      final reactions = (message as Map)['reactions'] as List;
      if (reactions.isNotEmpty) {
        expect(reactions.length, 1);
      }
    }
  });

  test('range', () async {
    const from = 1;
    const to = 2;
    final response = await firebaseSql.from('users').select().range(from, to);
    //from -1 so that the index is included
    expect(response.length, to - (from - 1));
    expect(response[0]['username'], 'kiwicopple');
    expect(response[1]['username'], 'awailas');
  });

  test('range 1-1', () async {
    const from = 1;
    const to = 1;
    final response = await firebaseSql.from('users').select().range(from, to);
    //from -1 so that the index is included
    expect(response.length, to - (from - 1));
  });

  test('range on referenced table', () async {
    const from = 0;
    const to = 2;
    final data = await firebaseSql
        .from('users')
        .select('''
            username,
            messages(
              id,
              reactions(
                emoji,
                created_at
              )
            )
          ''')
        .eq('username', 'supabot')
        .eq('messages.id', 1)
        .range(from, to, referencedTable: 'messages.reactions')
        .single();
    final message = (data['messages'] as List)[0];
    final reactions = (message as Map)['reactions'] as List;
    expect(reactions.length, to - (from - 1));
  });

  test('range 1-1 on referenced table', () async {
    const from = 1;
    const to = 1;
    final data = await firebaseSql
        .from('users')
        .select('''
            username,
            messages(
              id,
              reactions(
                emoji,
                created_at
              )
            )
          ''')
        .eq('username', 'supabot')
        .eq('messages.id', 1)
        .range(from, to, referencedTable: 'messages.reactions')
        .single();

    final message = (data['messages'] as List)[0];
    final reactions = (message as Map)['reactions'] as List;
    expect(reactions.length, to - (from - 1));
  });

  group('limit and range query params', () {
    late CustomHttpClient customHttpClient;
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

    test('a later limit() replaces the earlier one', () async {
      try {
        await firebaseSqlCustomHttpClient.from('t').select().limit(1).limit(2);
      } catch (_) {
        // Expected to fail with custom client, we just want to check the url
      }

      expect(
        customHttpClient.lastRequest!.url.queryParametersAll['limit'],
        const ['2'],
      );
    });

    test(
      'range() overrides a preceding limit() instead of duplicating it',
      () async {
        try {
          await firebaseSqlCustomHttpClient
              .from('t')
              .select()
              .limit(5)
              .range(0, 9);
        } catch (_) {
          // Expected to fail with custom client, we just want to check the url
        }

        expect(
          customHttpClient.lastRequest!.url.queryParametersAll['limit'],
          const ['10'],
        );
        expect(
          customHttpClient.lastRequest!.url.queryParametersAll['offset'],
          const ['0'],
        );
      },
    );

    test('a later range() replaces the earlier one', () async {
      try {
        await firebaseSqlCustomHttpClient
            .from('t')
            .select()
            .range(0, 9)
            .range(10, 19);
      } catch (_) {
        // Expected to fail with custom client, we just want to check the url
      }

      expect(
        customHttpClient.lastRequest!.url.queryParametersAll['offset'],
        const ['10'],
      );
      expect(
        customHttpClient.lastRequest!.url.queryParametersAll['limit'],
        const ['10'],
      );
    });

    test('referencedTable limit is scoped and single-valued', () async {
      try {
        await firebaseSqlCustomHttpClient
            .from('t')
            .select('messages(*)')
            .limit(1, referencedTable: 'messages')
            .limit(2, referencedTable: 'messages');
      } catch (_) {
        // Expected to fail with custom client, we just want to check the url
      }

      expect(
        customHttpClient.lastRequest!.url.queryParametersAll['messages.limit'],
        const ['2'],
      );
    });

    test(
      'referencedTable range overrides a preceding limit and range',
      () async {
        try {
          await firebaseSqlCustomHttpClient
              .from('t')
              .select('messages(*)')
              .limit(5, referencedTable: 'messages')
              .range(0, 9, referencedTable: 'messages');
        } catch (_) {
          // Expected to fail with custom client, we just want to check the url
        }

        expect(
          customHttpClient
              .lastRequest!
              .url
              .queryParametersAll['messages.limit'],
          const ['10'],
        );
        expect(
          customHttpClient
              .lastRequest!
              .url
              .queryParametersAll['messages.offset'],
          const ['0'],
        );
      },
    );
  });

  test('single', () async {
    final response = await firebaseSql
        .from('users')
        .select()
        .eq('username', 'supabot')
        .single();
    expect(response['username'], 'supabot');
    expect(response['status'], 'ONLINE');
  });

  test('single with count', () async {
    final response = await firebaseSql
        .from('users')
        .select()
        .limit(1)
        .single()
        .count(CountOption.exact);
    expect(response.data, isA<Map<dynamic, dynamic>>());
    expect(response.count, greaterThan(3));
  });

  group('maybe single', () {
    test('maybeSingle with 1 row', () async {
      final user = await firebaseSql
          .from('users')
          .select()
          .eq('username', 'dragarcia')
          .maybeSingle();
      expect(user, isNotNull);
      expect(user?['username'], 'dragarcia');
    });

    test('maybeSingle with 0 row', () async {
      final user = await firebaseSql
          .from('users')
          .select('*')
          .eq('username', 'xxxxx')
          .maybeSingle();
      expect(user, isNull);
    });

    test('maybeSingle with 0 rows', () async {
      final user = await firebaseSql
          .from('users')
          .select()
          .eq('username', 'xxxxx')
          .maybeSingle();
      expect(user, isNull);
    });

    test('maybeSingle with multiple rows throws', () async {
      await expectLater(
        () => firebaseSql.from('users').select().maybeSingle(),
        throwsA(
          isA<FirebaseSqlException>()
              .having((e) => e.code, 'code', 'PGRST116')
              .having((e) => e.status, 'status', 406),
        ),
      );
    });
    test('maybeSingle with multiple inserts throws', () async {
      await expectLater(
        () => firebaseSql
            .from('channels')
            .insert(const [
              {'data': {}, 'slug': 'channel1'},
              {'data': {}, 'slug': 'channel2'},
            ])
            .select()
            .maybeSingle(),
        throwsA(
          isA<FirebaseSqlException>()
              .having((e) => e.code, 'code', 'PGRST116')
              .having((e) => e.status, 'status', 406),
        ),
      );
    });

    test(
      'limit followed by maybeSingle preserves the maybeSingle behavior',
      () async {
        await expectLater(
          () => firebaseSql.from('channels').select().limit(2).maybeSingle(),
          throwsA(
            isA<FirebaseSqlException>()
                .having((e) => e.code, 'code', 'PGRST116')
                .having((e) => e.status, 'status', 406),
          ),
        );
      },
    );

    test(
      'maybeSingle with converter throws if more than 1 rows were returned',
      () async {
        await expectLater(
          () => firebaseSql
              .from('channels')
              .select()
              .maybeSingle()
              .withConverter((data) => data?.entries.length),
          throwsA(
            isA<FirebaseSqlException>()
                .having((e) => e.code, 'code', 'PGRST116')
                .having((e) => e.status, 'status', 406),
          ),
        );
      },
    );
  });

  test('explain', () async {
    final response = await firebaseSql.from('users').select().explain();
    final regex = RegExp(r'Aggregate  \(cost=.*');
    expect(regex.hasMatch(response), isTrue);
  });

  test('explain with options', () async {
    final response = await firebaseSql
        .from('users')
        .select()
        .explain(analyze: true, verbose: true);
    final regex = RegExp(r'Aggregate  \(cost=.*');
    expect(regex.hasMatch(response), isTrue);
  });

  test('explain with json format returns a parseable JSON plan', () async {
    final response = await firebaseSql
        .from('users')
        .select()
        .explain(format: ExplainFormat.json);

    final decoded = jsonDecode(response);
    expect(decoded, isA<List<dynamic>>());
    expect((decoded as List).first, contains('Plan'));
  });

  test('geojson', () async {
    final response = await firebaseSql.from('addresses').select().geojson();
    expect(response['type'], 'FeatureCollection');
  });

  group('maxAffected integration', () {
    late CustomHttpClient customHttpClient;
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

    test('maxAffected sets correct headers for update', () async {
      try {
        await firebaseSqlCustomHttpClient
            .from('users')
            .update(const {'status': 'INACTIVE'})
            .eq('id', 1)
            .maxAffected(5);
      } catch (_) {
        // Expected to fail with custom client, we just want to check headers
      }

      expect(customHttpClient.lastRequest, isNotNull);
      expect(customHttpClient.lastRequest!.headers['Prefer'], isNotNull);
      expect(
        customHttpClient.lastRequest!.headers['Prefer'],
        contains('handling=strict'),
      );
      expect(
        customHttpClient.lastRequest!.headers['Prefer'],
        contains('max-affected=5'),
      );
    });

    test('maxAffected sets correct headers for delete', () async {
      try {
        await firebaseSqlCustomHttpClient
            .from('users')
            .delete()
            .eq('id', 1)
            .maxAffected(10);
      } catch (_) {
        // Expected to fail with custom client, we just want to check headers
      }

      expect(customHttpClient.lastRequest, isNotNull);
      expect(customHttpClient.lastRequest!.headers['Prefer'], isNotNull);
      expect(
        customHttpClient.lastRequest!.headers['Prefer'],
        contains('handling=strict'),
      );
      expect(
        customHttpClient.lastRequest!.headers['Prefer'],
        contains('max-affected=10'),
      );
    });

    test('maxAffected preserves existing Prefer headers', () async {
      try {
        await firebaseSqlCustomHttpClient
            .from('users')
            .update(const {'status': 'INACTIVE'})
            .eq('id', 1)
            .select()
            .maxAffected(3);
      } catch (_) {
        // Expected to fail with custom client, we just want to check headers
      }

      expect(customHttpClient.lastRequest, isNotNull);
      final preferHeader = customHttpClient.lastRequest!.headers['Prefer']!;
      expect(preferHeader, contains('return=representation'));
      expect(preferHeader, contains('handling=strict'));
      expect(preferHeader, contains('max-affected=3'));
    });

    test(
      'maxAffected throws FirebaseSqlException(invalid-argument) on select operations',
      () {
        expect(
          () =>
              firebaseSqlCustomHttpClient.from('users').select().maxAffected(2),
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
      },
    );
  });

  group('stripNulls', () {
    late CustomHttpClient customHttpClient;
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

    test('appends nulls=stripped to the Accept header', () async {
      try {
        await firebaseSqlCustomHttpClient.from('users').select().stripNulls();
      } catch (_) {}

      expect(
        customHttpClient.lastRequest!.headers['Accept'],
        'application/vnd.pgrst.array+json;nulls=stripped',
      );
    });

    test('omits null-valued properties from the response', () async {
      final response = await firebaseSql
          .from('users')
          .select()
          .eq('username', 'supabot')
          .single()
          .stripNulls();
      expect(response.containsKey('username'), isTrue);
      expect(response.containsKey('data'), isFalse);
    });
  });
}
