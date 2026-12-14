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

  test('embedded select', () async {
    final response = await firebaseSql.from('users').select('messages(*)');
    expect(response[0]['messages']!.length, 3);
    expect(response[1]['messages']!.length, 0);
  });

  test('embedded eq', () async {
    final response = await firebaseSql
        .from('users')
        .select('messages(*)')
        .eq('messages.channel_id', 1);
    expect(response[0]['messages']!.length, 2);
    expect(response[1]['messages']!.length, 0);
    expect(response[2]['messages']!.length, 0);
    expect(response[3]['messages']!.length, 0);
  });

  test('embedded order', () async {
    final response = await firebaseSql
        .from('users')
        .select('messages(*)')
        .order('channel_id', referencedTable: 'messages');
    expect(response[0]['messages']!.length, 3);
    expect(response[1]['messages']!.length, 0);
    expect(response[0]['messages']![0]['id'], 1);
  });

  test('embedded order on multiple columns', () async {
    final response = await firebaseSql
        .from('users')
        .select('username, messages(*)')
        .order('username', ascending: true)
        .order('channel_id', referencedTable: 'messages');
    expect(response[0]['username'], 'awailas');
    expect(response[3]['username'], 'supabot');
    expect((response[0]['messages'] as List).length, 0);
    expect((response[3]['messages'] as List).length, 3);
    expect((response[3]['messages'] as List)[0]['id'], 1);
  });

  test('embedded limit', () async {
    final response = await firebaseSql
        .from('users')
        .select('messages(*)')
        .limit(1, referencedTable: 'messages');
    expect(response[0]['messages']!.length, 1);
    expect(response[1]['messages']!.length, 0);
    expect(response[2]['messages']!.length, 0);
    expect(response[3]['messages']!.length, 0);
  });

  test('embedded range', () async {
    final response = await firebaseSql
        .from('users')
        .select('messages(*)')
        .range(1, 1, referencedTable: 'messages');
    expect(response[0]['messages']!.length, 1);
    expect(response[1]['messages']!.length, 0);
    expect(response[2]['messages']!.length, 0);
    expect(response[3]['messages']!.length, 0);
  });
}
