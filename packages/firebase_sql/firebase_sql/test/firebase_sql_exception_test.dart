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

void main() {
  group('FirebaseSqlExceptionCategory', () {
    test('predefined categories expose expected raw string values', () {
      expect(
        FirebaseSqlExceptionCategory.sqlPostgrest,
        equals('sql-postgrest'),
      );
      expect(
        FirebaseSqlExceptionCategory.sqlPostgrest.rawValue,
        equals('sql-postgrest'),
      );
      expect(FirebaseSqlExceptionCategory.sqlPlatform, equals('sql-platform'));
      expect(
        FirebaseSqlExceptionCategory.sqlPlatform.rawValue,
        equals('sql-platform'),
      );
      expect(FirebaseSqlExceptionCategory.sqlClient, equals('sql-client'));
      expect(
        FirebaseSqlExceptionCategory.sqlClient.rawValue,
        equals('sql-client'),
      );
    });

    test('implements String', () {
      const category = FirebaseSqlExceptionCategory('custom-category');
      expect(category, isA<String>());
      expect(category.rawValue, equals('custom-category'));
    });
  });

  group('FirebaseSqlException', () {
    test('extends FirebaseException with plugin firebase_sql and defaults', () {
      final exception = FirebaseSqlException(message: 'Failed');
      expect(exception, isA<FirebaseException>());
      expect(exception.plugin, equals('firebase_sql'));
      expect(exception.message, equals('Failed'));
      expect(exception.code, equals('unknown'));
      expect(exception.details, isNull);
      expect(exception.hint, isNull);
      expect(exception.stackTrace, isNull);
      expect(
        exception.category,
        equals(FirebaseSqlExceptionCategory.sqlPostgrest),
      );
    });

    test('stores explicit fields including category and stackTrace', () {
      final trace = StackTrace.fromString('#0 main');
      final exception = FirebaseSqlException(
        message: 'Platform failure',
        code: 'ERR_PLATFORM',
        details: '{"info":123}',
        hint: 'Check configuration',
        category: FirebaseSqlExceptionCategory.sqlPlatform,
        stackTrace: trace,
      );
      expect(exception.plugin, equals('firebase_sql'));
      expect(exception.message, equals('Platform failure'));
      expect(exception.code, equals('ERR_PLATFORM'));
      expect(exception.details, equals('{"info":123}'));
      expect(exception.hint, equals('Check configuration'));
      expect(exception.stackTrace, same(trace));
      expect(
        exception.category,
        equals(FirebaseSqlExceptionCategory.sqlPlatform),
      );
    });

    group('fromJson', () {
      test('parses PostgREST JSON and defaults category to sqlPostgrest', () {
        final exception = FirebaseSqlException.fromJson(const {
          'message': 'schema must be one of the following',
          'code': 'PGRST106',
          'details': 'invalid schema',
          'hint': 'use public',
        });

        expect(
          exception.message,
          equals('schema must be one of the following'),
        );
        expect(exception.code, equals('PGRST106'));
        expect(exception.details, equals('invalid schema'));
        expect(exception.hint, equals('use public'));
        expect(
          exception.category,
          equals(FirebaseSqlExceptionCategory.sqlPostgrest),
        );
      });

      test(
        'defaults code to unknown instead of "null" when code is omitted',
        () {
          final exception = FirebaseSqlException.fromJson(const {
            'message': 'Error without code',
          });

          expect(exception.code, equals('unknown'));
          expect(exception.code, isNot(equals('null')));
        },
      );

      test('falls back to numeric code parameter when json omits code', () {
        final exception = FirebaseSqlException.fromJson(const {
          'message': 'Not found',
        }, code: 404);

        expect(exception.code, equals('404'));
      });

      test('parses category from json when provided', () {
        final exception = FirebaseSqlException.fromJson(const {
          'message': 'Client error',
          'code': 'CLIENT_ERR',
          'category': 'sql-client',
        });

        expect(
          exception.category,
          equals(FirebaseSqlExceptionCategory.sqlClient),
        );
      });

      test('explicit category argument overrides json category', () {
        final exception = FirebaseSqlException.fromJson(const {
          'message': 'Error',
          'category': 'sql-postgrest',
        }, category: FirebaseSqlExceptionCategory.sqlPlatform);

        expect(
          exception.category,
          equals(FirebaseSqlExceptionCategory.sqlPlatform),
        );
      });

      test('normalizes structured or non-string details to String', () {
        final fromMap = FirebaseSqlException.fromJson(const {
          'message': 'Error',
          'details': {'key': 'value'},
        });
        expect(fromMap.details, equals('{"key":"value"}'));

        final fromList = FirebaseSqlException.fromJson(const {
          'message': 'Error',
          'details': ['a', 1],
        });
        expect(fromList.details, equals('["a",1]'));

        final fromInt = FirebaseSqlException.fromJson(const {
          'message': 'Error',
          'details': 42,
        });
        expect(fromInt.details, equals('42'));
      });
    });

    test('toJson includes message, code, details, hint, and category', () {
      final exception = FirebaseSqlException(
        message: 'Bad request',
        code: 'PGRST100',
        details: 'syntax error',
        hint: 'check filter',
      );

      expect(
        exception.toJson(),
        equals({
          'message': 'Bad request',
          'code': 'PGRST100',
          'details': 'syntax error',
          'hint': 'check filter',
          'category': 'sql-postgrest',
        }),
      );
    });

    test('equality and hashCode compare FirebaseSqlException fields', () {
      final a = FirebaseSqlException(
        message: 'Bad request',
        code: 'PGRST100',
        details: 'syntax error',
        hint: 'check filter',
      );
      final b = FirebaseSqlException(
        message: 'Bad request',
        code: 'PGRST100',
        details: 'syntax error',
        hint: 'check filter',
      );
      final c = FirebaseSqlException(
        message: 'Bad request',
        code: 'PGRST100',
        details: 'syntax error',
        hint: 'check filter',
        category: FirebaseSqlExceptionCategory.sqlClient,
      );

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
    });

    test('toString includes category', () {
      final exception = FirebaseSqlException(
        message: 'Bad request',
        code: 'PGRST100',
      );

      expect(exception.toString(), contains('category: sql-postgrest'));
    });

    test(
      'stores optional status and includes it in serialization/equality',
      () {
        final a = FirebaseSqlException(
          message: 'Unauthorized',
          code: FirebaseSqlErrorCode.unauthenticated,
          category: FirebaseSqlExceptionCategory.sqlPlatform,
          status: 401,
        );
        final b = FirebaseSqlException.fromJson(
          const {'message': 'Unauthorized', 'code': 'unauthenticated'},
          category: FirebaseSqlExceptionCategory.sqlPlatform,
          status: 401,
        );
        final c = FirebaseSqlException(
          message: 'Unauthorized',
          code: FirebaseSqlErrorCode.unauthenticated,
          category: FirebaseSqlExceptionCategory.sqlPlatform,
          status: 403,
        );

        expect(a.status, equals(401));
        expect(a, equals(b));
        expect(a.hashCode, equals(b.hashCode));
        expect(a, isNot(equals(c)));
        expect(a.toJson()['status'], equals(401));
        expect(a.toString(), contains('status: 401'));
      },
    );

    test('FirebaseSqlErrorCode exposes canonical error code values', () {
      expect(FirebaseSqlErrorCode.other, equals('other'));
      expect(
        FirebaseSqlErrorCode.alreadyInitialized,
        equals('already-initialized'),
      );
      expect(FirebaseSqlErrorCode.terminated, equals('terminated'));
      expect(FirebaseSqlErrorCode.notSupported, equals('not-supported'));
      expect(FirebaseSqlErrorCode.invalidArgument, equals('invalid-argument'));
      expect(FirebaseSqlErrorCode.reservedHeader, equals('reserved-header'));
      expect(FirebaseSqlErrorCode.unauthenticated, equals('unauthenticated'));
      expect(
        FirebaseSqlErrorCode.permissionDenied,
        equals('permission-denied'),
      );
      expect(FirebaseSqlErrorCode.notFound, equals('not-found'));
      expect(
        FirebaseSqlErrorCode.resourceExhausted,
        equals('resource-exhausted'),
      );
      expect(
        FirebaseSqlErrorCode.failedPrecondition,
        equals('failed-precondition'),
      );
      expect(FirebaseSqlErrorCode.unimplemented, equals('unimplemented'));
      expect(FirebaseSqlErrorCode.internal, equals('internal'));
      expect(FirebaseSqlErrorCode.unavailable, equals('unavailable'));
      expect(
        FirebaseSqlErrorCode.deadlineExceeded,
        equals('deadline-exceeded'),
      );
    });
  });
}
