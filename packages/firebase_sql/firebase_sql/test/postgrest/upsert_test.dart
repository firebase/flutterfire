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
  group('UPSERT & onConflict tests', () {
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

    test('upsert with List values and onConflict parameter', () async {
      // Clean up the imported_data table before starting the test
      await firebaseSql.from('imported_data').delete().neq('id', 0);

      // Test data - 3 rows with unique constraint on external_id + source_system
      final testData = [
        {
          'external_id': 'ext_001',
          'source_system': 'system_a',
          'data': {'name': 'Test Item 1', 'value': 100},
          'status': 'active',
        },
        {
          'external_id': 'ext_002',
          'source_system': 'system_a',
          'data': {'name': 'Test Item 2', 'value': 200},
          'status': 'active',
        },
        {
          'external_id': 'ext_003',
          'source_system': 'system_b',
          'data': {'name': 'Test Item 3', 'value': 300},
          'status': 'active',
        },
      ];

      // Step 1: INSERT 3 rows (without onConflict)
      final insertResult = await firebaseSql
          .from('imported_data')
          .insert(testData)
          .select();

      expect(insertResult.length, 3);
      expect(insertResult[0]['external_id'], 'ext_001');
      expect(insertResult[1]['external_id'], 'ext_002');
      expect(insertResult[2]['external_id'], 'ext_003');

      // Step 2: UPSERT with first row from test data (without onConflict) - should fail
      final duplicateData = [
        {
          'external_id': 'ext_001',
          'source_system': 'system_a',
          'data': {'name': 'Updated Item 1', 'value': 150},
          'status': 'updated',
        },
      ];

      await expectLater(
        () => firebaseSql.from('imported_data').upsert(duplicateData).select(),
        throwsA(
          isA<FirebaseSqlException>().having((e) => e.code, 'code', '23505'),
        ),
      );

      // Step 3: UPSERT with first row from test data (with onConflict) - should succeed
      final updatedData = [
        {
          'external_id': 'ext_001',
          'source_system': 'system_a',
          'data': {'name': 'Successfully Updated Item 1', 'value': 175},
          'status': 'updated_via_upsert',
        },
      ];

      final upsertResult = await firebaseSql
          .from('imported_data')
          .upsert(updatedData, onConflict: 'external_id,source_system')
          .select();

      expect(upsertResult.length, 1);
      expect(upsertResult[0]['external_id'], 'ext_001');
      expect(upsertResult[0]['source_system'], 'system_a');
      expect(upsertResult[0]['status'], 'updated_via_upsert');
      expect(upsertResult[0]['data']['name'], 'Successfully Updated Item 1');
      expect(upsertResult[0]['data']['value'], 175);

      // Step 4: GET to confirm the UPSERT updated the row
      final verifyResult = await firebaseSql
          .from('imported_data')
          .select()
          .eq('external_id', 'ext_001')
          .eq('source_system', 'system_a');

      expect(verifyResult.length, 1);
      expect(verifyResult[0]['status'], 'updated_via_upsert');
      expect(verifyResult[0]['data']['name'], 'Successfully Updated Item 1');
      expect(verifyResult[0]['data']['value'], 175);

      // Verify total count is still 3 (no new rows added, just updated)
      final allRows = await firebaseSql.from('imported_data').select();
      expect(allRows.length, 3);
    });

    test(
      'upsert with List values and onConflict - multiple rows update',
      () async {
        // Clean up the imported_data table before starting the test
        await firebaseSql.from('imported_data').delete().neq('id', 0);

        // Test the fix with multiple rows in a single upsert operation
        final initialData = [
          {
            'external_id': 'batch_001',
            'source_system': 'batch_system',
            'data': {'batch': 1, 'initial': true},
            'status': 'initial',
          },
          {
            'external_id': 'batch_002',
            'source_system': 'batch_system',
            'data': {'batch': 1, 'initial': true},
            'status': 'initial',
          },
        ];

        // Insert initial data
        await firebaseSql.from('imported_data').insert(initialData).select();

        // Update both rows in a single upsert operation
        final updateData = [
          {
            'external_id': 'batch_001',
            'source_system': 'batch_system',
            'data': {'batch': 1, 'updated': true},
            'status': 'batch_updated',
          },
          {
            'external_id': 'batch_002',
            'source_system': 'batch_system',
            'data': {'batch': 1, 'updated': true},
            'status': 'batch_updated',
          },
        ];

        final batchUpsertResult = await firebaseSql
            .from('imported_data')
            .upsert(updateData, onConflict: 'external_id,source_system')
            .select();

        expect(batchUpsertResult.length, 2);
        expect(batchUpsertResult[0]['status'], 'batch_updated');
        expect(batchUpsertResult[1]['status'], 'batch_updated');
        expect(batchUpsertResult[0]['data']['updated'], isTrue);
        expect(batchUpsertResult[1]['data']['updated'], isTrue);
      },
    );
  });
}
