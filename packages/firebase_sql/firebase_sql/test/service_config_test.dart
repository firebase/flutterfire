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
import 'package:firebase_sql/src/core/rest_url_calculator.dart'
    show ServiceConfigRestUrl;
import 'package:flutter_test/flutter_test.dart';
import 'package:glados/glados.dart' as g;

import 'testing/equals_by_hash_code.dart';
import 'testing/glados/distinct_glados.dart';
import 'testing/glados/service_config_glados.dart';
import 'testing/regexp.dart';

void main() {
  group('ServiceConfig', () {
    group('constructor', () {
      g.Glados(g.any.serviceConfigConstructorArguments).test(
        'explicit arguments',
        (args) {
          final config = ServiceConfig(
            serviceId: args.serviceId,
            location: args.location,
            schemaName: args.schemaName,
            host: args.host,
            port: args.port,
            sslEnabled: args.sslEnabled,
          );
          expect(config.serviceId, equals(args.serviceId));
          expect(config.location, equals(args.location));
          expect(config.schemaName, equals(args.schemaName));
          expect(config.host, equals(args.host));
          expect(config.port, equals(args.port));
          expect(config.sslEnabled, equals(args.sslEnabled));
        },
      );

      test('default arguments', () {
        const config = ServiceConfig(
          serviceId: 'my-service',
          location: 'us-central1',
        );
        expect(config.serviceId, equals('my-service'));
        expect(config.location, equals('us-central1'));
        expect(config.schemaName, isNull);
        expect(config.host, equals('firebasedataconnect.googleapis.com'));
        expect(config.port, isNull);
        expect(config.sslEnabled, isTrue);
      });
    });

    group('copyWith', () {
      g.Glados2(g.any.serviceConfig, g.any.letters).test('serviceId', (
        config,
        serviceId,
      ) {
        final updated = config.copyWith(serviceId: serviceId);
        expect(updated.serviceId, equals(serviceId));
        expect(updated.location, equals(config.location));
        expect(updated.schemaName, equals(config.schemaName));
        expect(updated.host, equals(config.host));
        expect(updated.port, equals(config.port));
        expect(updated.sslEnabled, equals(config.sslEnabled));
      });

      g.Glados2(g.any.serviceConfig, g.any.letters).test('location', (
        config,
        location,
      ) {
        final updated = config.copyWith(location: location);
        expect(updated.serviceId, equals(config.serviceId));
        expect(updated.location, equals(location));
        expect(updated.schemaName, equals(config.schemaName));
        expect(updated.host, equals(config.host));
        expect(updated.port, equals(config.port));
        expect(updated.sslEnabled, equals(config.sslEnabled));
      });

      g.Glados2(
        g.any.serviceConfig,
        g.any.either(g.any.null_, g.any.letters),
      ).test('schemaName', (config, schemaName) {
        final updated = config.copyWith(schemaName: schemaName);
        expect(updated.serviceId, equals(config.serviceId));
        expect(updated.location, equals(config.location));
        expect(updated.schemaName, equals(schemaName));
        expect(updated.host, equals(config.host));
        expect(updated.port, equals(config.port));
        expect(updated.sslEnabled, equals(config.sslEnabled));
      });

      g.Glados2(g.any.serviceConfig, g.any.letters).test('host', (
        config,
        host,
      ) {
        final updated = config.copyWith(host: host);
        expect(updated.serviceId, equals(config.serviceId));
        expect(updated.location, equals(config.location));
        expect(updated.schemaName, equals(config.schemaName));
        expect(updated.host, equals(host));
        expect(updated.port, equals(config.port));
        expect(updated.sslEnabled, equals(config.sslEnabled));
      });

      g.Glados2(
        g.any.serviceConfig,
        g.any.either(g.any.null_, g.any.positiveInt),
      ).test('port', (config, port) {
        final updated = config.copyWith(port: port);
        expect(updated.serviceId, equals(config.serviceId));
        expect(updated.location, equals(config.location));
        expect(updated.schemaName, equals(config.schemaName));
        expect(updated.host, equals(config.host));
        expect(updated.port, equals(port));
        expect(updated.sslEnabled, equals(config.sslEnabled));
      });

      g.Glados2(g.any.serviceConfig, g.any.bool).test('sslEnabled', (
        config,
        sslEnabled,
      ) {
        final updated = config.copyWith(sslEnabled: sslEnabled);
        expect(updated.serviceId, equals(config.serviceId));
        expect(updated.location, equals(config.location));
        expect(updated.schemaName, equals(config.schemaName));
        expect(updated.host, equals(config.host));
        expect(updated.port, equals(config.port));
        expect(updated.sslEnabled, equals(sslEnabled));
      });

      g.Glados(g.any.serviceConfig).test(
        'default arguments preserves all properties',
        (config) {
          final updated = config.copyWith();
          expect(updated, equals(config));
        },
      );

      g.Glados2(
        g.any.serviceConfig,
        g.any.serviceConfigConstructorArguments,
      ).test('all arguments explicit', (config, args) {
        final updated = config.copyWith(
          serviceId: args.serviceId,
          location: args.location,
          schemaName: args.schemaName,
          host: args.host,
          port: args.port,
          sslEnabled: args.sslEnabled,
        );
        expect(updated.serviceId, equals(args.serviceId));
        expect(updated.location, equals(args.location));
        expect(updated.schemaName, equals(args.schemaName));
        expect(updated.host, equals(args.host));
        expect(updated.port, equals(args.port));
        expect(updated.sslEnabled, equals(args.sslEnabled));
      });
    });

    group('operator ==', () {
      g.Glados(g.any.serviceConfig).test('equal to itself', (config) {
        expect(config == config, isTrue);
      });

      g.Glados(g.any.serviceConfigConstructorArguments).test(
        'equal to distinct instance with same properties',
        (args) {
          final c1 = ServiceConfig(
            serviceId: args.serviceId,
            location: args.location,
            schemaName: args.schemaName,
            host: args.host,
            port: args.port,
            sslEnabled: args.sslEnabled,
          );
          final c2 = ServiceConfig(
            serviceId: args.serviceId,
            location: args.location,
            schemaName: args.schemaName,
            host: args.host,
            port: args.port,
            sslEnabled: args.sslEnabled,
          );
          expect(c1 == c2, isTrue);
        },
      );

      g.Glados(g.any.serviceConfig).test(
        'unequal to objects of different type',
        (config) {
          // ignore: unrelated_type_equality_checks
          expect(config == Object(), isFalse);
          // ignore: unrelated_type_equality_checks
          expect(config == config.toString(), isFalse);
        },
      );

      g.Glados2(g.any.serviceConfig, g.any.distinctPair(g.any.letters)).test(
        'unequal when serviceId differs',
        (config, values) {
          expect(
            config.copyWith(serviceId: values.$1) ==
                config.copyWith(serviceId: values.$2),
            isFalse,
          );
        },
      );

      g.Glados2(g.any.serviceConfig, g.any.distinctPair(g.any.letters)).test(
        'unequal when location differs',
        (config, values) {
          expect(
            config.copyWith(location: values.$1) ==
                config.copyWith(location: values.$2),
            isFalse,
          );
        },
      );

      g.Glados2(
        g.any.serviceConfig,
        g.any.distinctPair(g.any.either(g.any.null_, g.any.letters)),
      ).test('unequal when schemaName differs', (config, values) {
        expect(
          config.copyWith(schemaName: values.$1) ==
              config.copyWith(schemaName: values.$2),
          isFalse,
        );
      });

      g.Glados2(
        g.any.serviceConfig,
        g.any.distinctPair(g.any.letters),
      ).test('unequal when host differs', (config, values) {
        expect(
          config.copyWith(host: values.$1) == config.copyWith(host: values.$2),
          isFalse,
        );
      });

      g.Glados2(
        g.any.serviceConfig,
        g.any.distinctPair(g.any.either(g.any.null_, g.any.positiveInt)),
      ).test('unequal when port differs', (config, values) {
        expect(
          config.copyWith(port: values.$1) == config.copyWith(port: values.$2),
          isFalse,
        );
      });

      g.Glados2(
        g.any.serviceConfig,
        g.any.bool,
      ).test('unequal when sslEnabled differs', (config, ssl) {
        expect(
          config.copyWith(sslEnabled: ssl) == config.copyWith(sslEnabled: !ssl),
          isFalse,
        );
      });
    });

    group('hashCode', () {
      g.Glados(g.any.serviceConfig).test('repeated invocations', (config) {
        expect(config.hashCode, equals(config.hashCode));
      });

      g.Glados(g.any.serviceConfig).test('equal but distinct instances', (c1) {
        final c2 = ServiceConfig(
          serviceId: c1.serviceId,
          location: c1.location,
          schemaName: c1.schemaName,
          host: c1.host,
          port: c1.port,
          sslEnabled: c1.sslEnabled,
        );
        expect(c1.hashCode, equals(c2.hashCode));
      });

      g.Glados2(
        g.any.serviceConfig,
        g.any.distinctPair(g.any.letters, equals: equalsByHashCode),
      ).test('serviceId differs', (config, values) {
        expect(
          config.copyWith(serviceId: values.$1).hashCode,
          isNot(equals(config.copyWith(serviceId: values.$2).hashCode)),
        );
      });

      g.Glados2(
        g.any.serviceConfig,
        g.any.distinctPair(g.any.letters, equals: equalsByHashCode),
      ).test('location differs', (config, values) {
        expect(
          config.copyWith(location: values.$1).hashCode,
          isNot(equals(config.copyWith(location: values.$2).hashCode)),
        );
      });

      g.Glados2(
        g.any.serviceConfig,
        g.any.distinctPair(
          g.any.either(g.any.null_, g.any.letters),
          equals: equalsByHashCode,
        ),
      ).test('schemaName differs', (config, values) {
        expect(
          config.copyWith(schemaName: values.$1).hashCode,
          isNot(equals(config.copyWith(schemaName: values.$2).hashCode)),
        );
      });

      g.Glados2(
        g.any.serviceConfig,
        g.any.distinctPair(g.any.letters, equals: equalsByHashCode),
      ).test('host differs', (config, values) {
        expect(
          config.copyWith(host: values.$1).hashCode,
          isNot(equals(config.copyWith(host: values.$2).hashCode)),
        );
      });

      g.Glados2(
        g.any.serviceConfig,
        g.any.distinctPair(
          g.any.either(g.any.null_, g.any.positiveInt),
          equals: equalsByHashCode,
        ),
      ).test('port differs', (config, values) {
        expect(
          config.copyWith(port: values.$1).hashCode,
          isNot(equals(config.copyWith(port: values.$2).hashCode)),
        );
      });

      g.Glados2(g.any.serviceConfig, g.any.bool).test('sslEnabled differs', (
        config,
        ssl,
      ) {
        expect(
          config.copyWith(sslEnabled: ssl).hashCode,
          isNot(equals(config.copyWith(sslEnabled: !ssl).hashCode)),
        );
      });
    });

    group('toString', () {
      g.Glados(g.any.serviceConfig).test('includes type name and fields', (
        config,
      ) {
        final str = config.toString();
        expect(str, startsWith('ServiceConfig('));
        expect(str, endsWith(')'));
        expect(
          str,
          containsWithNonAbuttingText('serviceId: ${config.serviceId}'),
        );
        expect(
          str,
          containsWithNonAbuttingText('location: ${config.location}'),
        );
        expect(
          str,
          containsWithNonAbuttingText('schemaName: ${config.schemaName}'),
        );
        expect(str, containsWithNonAbuttingText('host: ${config.host}'));
        expect(str, containsWithNonAbuttingText('port: ${config.port}'));
        expect(
          str,
          containsWithNonAbuttingText('sslEnabled: ${config.sslEnabled}'),
        );
      });
    });

    group('calculateRestUrl', () {
      g.Glados2(g.any.serviceConfig, g.any.letters).test(
        'constructs Uri matching pattern',
        (config, projectId) {
          final expected = Uri(
            scheme: config.sslEnabled ? 'https' : 'http',
            host: config.host,
            port: config.port,
            pathSegments: [
              'v1',
              'projects',
              projectId,
              'locations',
              config.location,
              'services',
              config.serviceId,
              'postgrest',
            ],
          );
          expect(config.calculateRestUrl(projectId), equals(expected));
        },
      );

      test('sslEnabled true uses https', () {
        const config = ServiceConfig(
          serviceId: 'my-service',
          location: 'us-central1',
        );
        final uri = config.calculateRestUrl('my-project');
        expect(uri.scheme, equals('https'));
        expect(uri.host, equals('firebasedataconnect.googleapis.com'));
        expect(uri.port, equals(443));
        expect(
          uri.path,
          equals(
            '/v1/projects/my-project/locations/us-central1/services/my-service/postgrest',
          ),
        );
      });

      test('sslEnabled false uses http on custom host', () {
        const config = ServiceConfig(
          serviceId: 'my-service',
          location: 'us-central1',
          host: 'localhost',
          port: 9399,
          sslEnabled: false,
        );
        final uri = config.calculateRestUrl('my-project');
        expect(uri.scheme, equals('http'));
        expect(uri.host, equals('localhost'));
        expect(uri.port, equals(9399));
      });

      test('sslEnabled false throws on default production host', () {
        for (final host in const [
          'firebasedataconnect.googleapis.com',
          'FirebaseDataConnect.GoogleAPIs.com',
        ]) {
          final config = ServiceConfig(
            serviceId: 'my-service',
            location: 'us-central1',
            host: host,
            sslEnabled: false,
          );
          expect(
            () => config.calculateRestUrl('my-project'),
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
      });
    });
  });
}
