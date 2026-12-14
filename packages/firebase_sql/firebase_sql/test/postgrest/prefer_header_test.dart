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

import 'package:firebase_sql/firebase_sql.dart';
import 'package:flutter_test/flutter_test.dart';

import 'custom_http_client.dart';
import 'test_utils.dart';

/// `insert()`, `update()` and `delete()` used to seed the `Prefer` header
/// with an empty string. Anything that later appended to `Prefer`
/// (`select()`, `count()`, `maxAffected()`) treated that empty seed as a
/// real value and produced a malformed header with a leading comma, e.g.
/// `Prefer: ,return=representation`. The fix removes the `Prefer` key
/// entirely instead of seeding it with `''`, and hardens every append site
/// to also ignore an empty value.
void main() {
  late CustomHttpClient customHttpClient;
  late FirebaseSql firebaseSql;

  setUp(() {
    customHttpClient = CustomHttpClient();
    firebaseSql = createLocalFirebaseSql(
      settings: FirebaseSqlSettings(httpClientFactory: () => customHttpClient),
    );
  });

  tearDown(() async {
    await firebaseSql.terminate();
  });

  String? sentPrefer() => customHttpClient.lastRequest!.headers['Prefer'];

  test('insert() does not send an empty Prefer header', () async {
    try {
      await firebaseSql.from('users').insert({'username': 'foo'});
    } catch (_) {}

    expect(sentPrefer(), isNull);
  });

  test('insert(defaultToNull: false) sends missing=default', () async {
    try {
      await firebaseSql.from('users').insert({
        'username': 'foo',
      }, defaultToNull: false);
    } catch (_) {}

    expect(sentPrefer(), 'missing=default');
  });

  test('update() does not send an empty Prefer header', () async {
    try {
      await firebaseSql
          .from('users')
          .update({'status': 'INACTIVE'})
          .eq('id', 1);
    } catch (_) {}

    expect(sentPrefer(), isNull);
  });

  test('delete() does not send an empty Prefer header', () async {
    try {
      await firebaseSql.from('users').delete().eq('id', 1);
    } catch (_) {}

    expect(sentPrefer(), isNull);
  });

  test('insert().select() sends a clean Prefer header', () async {
    try {
      await firebaseSql.from('users').insert({'username': 'foo'}).select();
    } catch (_) {}

    expect(sentPrefer(), 'return=representation');
  });

  test('update().select() sends a clean Prefer header', () async {
    try {
      await firebaseSql
          .from('users')
          .update({'status': 'INACTIVE'})
          .eq('id', 1)
          .select();
    } catch (_) {}

    expect(sentPrefer(), 'return=representation');
  });

  test('delete().select() sends a clean Prefer header', () async {
    try {
      await firebaseSql.from('users').delete().eq('id', 1).select();
    } catch (_) {}

    expect(sentPrefer(), 'return=representation');
  });

  test('upsert().select() keeps its existing Prefer preferences', () async {
    try {
      await firebaseSql.from('users').upsert({
        'id': 1,
        'username': 'foo',
      }).select();
    } catch (_) {}

    final prefer = sentPrefer()!;
    expect(prefer, isNot(startsWith(',')));
    expect(prefer, contains('resolution=merge-duplicates'));
    expect(prefer, contains('return=representation'));
  });

  test('insert().select().count() sends a clean Prefer header', () async {
    try {
      await firebaseSql
          .from('users')
          .insert({'username': 'foo'})
          .select()
          .count(CountOption.exact);
    } catch (_) {}

    final prefer = sentPrefer()!;
    expect(prefer, isNot(startsWith(',')));
    expect(prefer, 'return=representation,count=exact');
  });

  test('delete().count() sends a clean Prefer header', () async {
    try {
      await firebaseSql
          .from('users')
          .delete()
          .eq('id', 1)
          .count(CountOption.exact);
    } catch (_) {}

    expect(sentPrefer(), isNot(startsWith(',')));
    expect(sentPrefer(), 'count=exact');
  });

  test('update().maxAffected() sends a clean Prefer header', () async {
    try {
      await firebaseSql
          .from('users')
          .update({'status': 'INACTIVE'})
          .eq('id', 1)
          .maxAffected(5);
    } catch (_) {}

    final prefer = sentPrefer()!;
    expect(prefer, isNot(startsWith(',')));
    expect(prefer, 'handling=strict,max-affected=5');
  });

  test('delete().maxAffected() sends a clean Prefer header', () async {
    try {
      await firebaseSql.from('users').delete().eq('id', 1).maxAffected(5);
    } catch (_) {}

    final prefer = sentPrefer()!;
    expect(prefer, isNot(startsWith(',')));
    expect(prefer, 'handling=strict,max-affected=5');
  });
}
