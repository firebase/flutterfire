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

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:firebase_sql/firebase_sql.dart';
import 'package:firebase_sql/src/core/rest_url_calculator.dart'
    show ServiceConfigRestUrl;
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:glados/glados.dart' as g;
import 'package:http/http.dart'
    show BaseClient, BaseRequest, Client, StreamedResponse;

import 'testing/glados/distinct_glados.dart';
import 'testing/glados/service_config_glados.dart';
import 'testing/recording_http_client.dart';

final class _TrackingClient extends BaseClient {
  int closeCount = 0;

  @override
  Future<StreamedResponse> send(BaseRequest request) {
    throw UnimplementedError();
  }

  @override
  void close() {
    closeCount++;
  }
}

Matcher _throwsAlreadyInitialized() => throwsA(
  isA<FirebaseSqlException>()
      .having((e) => e.code, 'code', FirebaseSqlErrorCode.alreadyInitialized)
      .having(
        (e) => e.category,
        'category',
        FirebaseSqlExceptionCategory.sqlClient,
      ),
);

Matcher _throwsInvalidArgument() => throwsA(
  isA<FirebaseSqlException>()
      .having((e) => e.code, 'code', FirebaseSqlErrorCode.invalidArgument)
      .having(
        (e) => e.category,
        'category',
        FirebaseSqlExceptionCategory.sqlClient,
      ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  group('FirebaseSql', () {
    late FirebaseApp defaultApp;
    late FirebaseApp app2;
    late FirebaseApp app3;

    setUpAll(() async {
      defaultApp = await Firebase.initializeApp();
      app2 = await Firebase.initializeApp(
        name: 'app2',
        options: const FirebaseOptions(
          apiKey: 'apiKey2',
          appId: 'appId2',
          messagingSenderId: 'messagingSenderId2',
          projectId: 'projectId2',
        ),
      );
      app3 = await Firebase.initializeApp(
        name: 'app3',
        options: const FirebaseOptions(
          apiKey: 'apiKey3',
          appId: 'appId3',
          messagingSenderId: 'messagingSenderId3',
          projectId: 'projectId3',
        ),
      );
    });

    group('instanceFor', () {
      g.Glados(g.any.serviceConfig).test('default app', (config) async {
        final firebaseSql = FirebaseSql.instanceFor(config: config);

        expect(firebaseSql.app, equals(defaultApp));
        expect(
          firebaseSql.restUrl,
          equals(config.calculateRestUrl(defaultApp.options.projectId)),
        );
        expect(firebaseSql.schemaName, equals(config.schemaName));
        await firebaseSql.terminate();
      });

      g.Glados(g.any.serviceConfig).test('explicit app', (config) async {
        final firebaseSql = FirebaseSql.instanceFor(config: config, app: app2);

        expect(firebaseSql.app, equals(app2));
        expect(
          firebaseSql.restUrl,
          equals(config.calculateRestUrl(app2.options.projectId)),
        );
        expect(firebaseSql.schemaName, equals(config.schemaName));
        await firebaseSql.terminate();
      });

      g.Glados2(g.any.serviceConfig, g.any.firebaseSqlSettings).test(
        'returns cached instance without invoking httpClientFactory again',
        (config, settings) async {
          var invocations = 0;
          Client factory() {
            invocations++;
            return _TrackingClient();
          }

          final settingsWithFactory = FirebaseSqlSettings(
            headers: settings.headers,
            httpClientFactory: factory,
          );
          final firebaseSql1 = FirebaseSql.instanceFor(
            config: config,
            settings: settingsWithFactory,
          );
          final firebaseSql2 = FirebaseSql.instanceFor(
            config: config,
            settings: settingsWithFactory,
          );

          expect(firebaseSql1, same(firebaseSql2));
          expect(invocations, equals(1));
          await firebaseSql1.terminate();
        },
      );

      test(
        'omitted settings returns cached instance regardless of initialized settings',
        () async {
          const config = ServiceConfig(
            serviceId: 'cached-service',
            location: 'us-central1',
          );
          final created = <_TrackingClient>[];
          Client factory() {
            final client = _TrackingClient();
            created.add(client);
            return client;
          }

          final sql1 = FirebaseSql.instanceFor(
            config: config,
            settings: FirebaseSqlSettings(
              headers: const {'X-App': 'flutter'},
              httpClientFactory: factory,
            ),
          );
          try {
            final sql2 = FirebaseSql.instanceFor(config: config);
            expect(sql2, same(sql1));
            expect(created, hasLength(1));

            // Explicit empty settings is NOT equivalent to omitted settings.
            expect(
              () => FirebaseSql.instanceFor(
                config: config,
                settings: const FirebaseSqlSettings(),
              ),
              _throwsAlreadyInitialized(),
            );
          } finally {
            await sql1.terminate();
          }
          expect(created.single.closeCount, equals(1));
        },
      );

      test(
        'omitted initial settings defaults to const FirebaseSqlSettings()',
        () async {
          const config = ServiceConfig(
            serviceId: 'default-settings-service',
            location: 'us-central1',
          );
          final sql1 = FirebaseSql.instanceFor(config: config);
          try {
            expect(
              FirebaseSql.instanceFor(
                config: config,
                settings: const FirebaseSqlSettings(),
              ),
              same(sql1),
            );
            expect(FirebaseSql.instanceFor(config: config), same(sql1));
            expect(
              () => FirebaseSql.instanceFor(
                config: config,
                settings: const FirebaseSqlSettings(headers: {'X-A': '1'}),
              ),
              _throwsAlreadyInitialized(),
            );
          } finally {
            await sql1.terminate();
          }
        },
      );

      test(
        'mutating caller headers map after initialization does not affect cached settings',
        () async {
          const config = ServiceConfig(
            serviceId: 'immutable-headers-service',
            location: 'us-central1',
          );
          final recording = RecordingHttpClient();
          Client factory() => recording;
          final headers = {'X-Mutable': 'initial'};
          final sql1 = FirebaseSql.instanceFor(
            config: config,
            settings: FirebaseSqlSettings(
              headers: headers,
              httpClientFactory: factory,
            ),
          );
          try {
            headers['X-Mutable'] = 'mutated';
            expect(
              () => FirebaseSql.instanceFor(
                config: config,
                settings: FirebaseSqlSettings(
                  headers: const {'X-Mutable': 'mutated'},
                  httpClientFactory: factory,
                ),
              ),
              _throwsAlreadyInitialized(),
            );
            expect(
              FirebaseSql.instanceFor(
                config: config,
                settings: FirebaseSqlSettings(
                  headers: const {'X-Mutable': 'initial'},
                  httpClientFactory: factory,
                ),
              ),
              same(sql1),
            );
            await sql1.from('items').select();
            recording.expectLastRequestHeaderValue(
              'X-Mutable',
              expectedValue: 'initial',
            );
          } finally {
            await sql1.terminate();
          }
        },
      );

      test(
        'rejects sslEnabled: false with default production host without invoking factory',
        () {
          var invocations = 0;
          Client factory() {
            invocations++;
            return _TrackingClient();
          }

          expect(
            () => FirebaseSql.instanceFor(
              config: const ServiceConfig(
                serviceId: 'prod-service',
                location: 'us-central1',
                sslEnabled: false,
              ),
              settings: FirebaseSqlSettings(httpClientFactory: factory),
            ),
            _throwsInvalidArgument(),
          );
          expect(invocations, equals(0));
        },
      );

      g.Glados2(g.any.serviceConfig, g.any.distinctPair(g.any.letters)).test(
        'distinct cached instance for distinct serviceId',
        (config, services) async {
          final config1 = config.copyWith(serviceId: services.$1);
          final config2 = config.copyWith(serviceId: services.$2);

          final firebaseSql1 = FirebaseSql.instanceFor(config: config1);
          final firebaseSql2 = FirebaseSql.instanceFor(config: config2);

          expect(firebaseSql1, isNot(same(firebaseSql2)));
          await firebaseSql1.terminate();
          await firebaseSql2.terminate();
        },
      );

      g.Glados2(g.any.serviceConfig, g.any.distinctPair(g.any.letters)).test(
        'distinct cached instance for distinct location',
        (config, locations) async {
          final config1 = config.copyWith(location: locations.$1);
          final config2 = config.copyWith(location: locations.$2);

          final firebaseSql1 = FirebaseSql.instanceFor(config: config1);
          final firebaseSql2 = FirebaseSql.instanceFor(config: config2);

          expect(firebaseSql1, isNot(same(firebaseSql2)));
          await firebaseSql1.terminate();
          await firebaseSql2.terminate();
        },
      );

      g.Glados2(g.any.serviceConfig, g.any.distinctPair(g.any.letters)).test(
        'distinct cached instance for distinct host',
        (config, hosts) async {
          final config1 = config.copyWith(host: hosts.$1);
          final config2 = config.copyWith(host: hosts.$2);

          final firebaseSql1 = FirebaseSql.instanceFor(config: config1);
          final firebaseSql2 = FirebaseSql.instanceFor(config: config2);

          expect(firebaseSql1, isNot(same(firebaseSql2)));
          await firebaseSql1.terminate();
          await firebaseSql2.terminate();
        },
      );

      g.Glados2(
        g.any.serviceConfig,
        g.any.distinctPair(g.any.either(g.any.null_, g.any.letters)),
      ).test('distinct cached instance for distinct schemaName', (
        config,
        schemas,
      ) async {
        final config1 = config.copyWith(schemaName: schemas.$1);
        final config2 = config.copyWith(schemaName: schemas.$2);

        final firebaseSql1 = FirebaseSql.instanceFor(config: config1);
        final firebaseSql2 = FirebaseSql.instanceFor(config: config2);

        expect(firebaseSql1.schemaName, equals(schemas.$1));
        expect(firebaseSql2.schemaName, equals(schemas.$2));
        expect(firebaseSql1, isNot(same(firebaseSql2)));
        await firebaseSql1.terminate();
        await firebaseSql2.terminate();
      });

      g.Glados(
        g.any.serviceConfig,
      ).test('distinct cached instance for distinct app', (config) async {
        final firebaseSql1 = FirebaseSql.instanceFor(config: config, app: app2);
        final firebaseSql2 = FirebaseSql.instanceFor(config: config, app: app3);

        expect(firebaseSql1.app, equals(app2));
        expect(firebaseSql2.app, equals(app3));
        expect(firebaseSql1, isNot(same(firebaseSql2)));
        await firebaseSql1.terminate();
        await firebaseSql2.terminate();
      });
    });

    g.Glados2(
      g.any.serviceConfig,
      g.any.distinctPair(
        g.any.map(g.any.letters, g.any.letters),
        equals: mapEquals,
      ),
    ).test(
      'throws FirebaseSqlException(already-initialized) for distinct headers on cached instance',
      (config, headersValues) async {
        final settings1 = FirebaseSqlSettings(headers: headersValues.$1);
        final settings2 = FirebaseSqlSettings(headers: headersValues.$2);

        final firebaseSql1 = FirebaseSql.instanceFor(
          config: config,
          settings: settings1,
        );
        try {
          expect(
            () => FirebaseSql.instanceFor(config: config, settings: settings2),
            _throwsAlreadyInitialized(),
          );
        } finally {
          await firebaseSql1.terminate();
        }

        final firebaseSql2 = FirebaseSql.instanceFor(
          config: config,
          settings: settings2,
        );
        expect(firebaseSql2, isNot(same(firebaseSql1)));
        await firebaseSql2.terminate();
      },
    );

    test(
      'throws FirebaseSqlException(already-initialized) for distinct httpClientFactory without invoking it',
      () async {
        const config = ServiceConfig(
          serviceId: 'factory-mismatch-service',
          location: 'us-central1',
        );
        var factory2Calls = 0;
        Client factory2() {
          factory2Calls++;
          return _TrackingClient();
        }

        final settings2 = FirebaseSqlSettings(httpClientFactory: factory2);
        final firebaseSql1 = FirebaseSql.instanceFor(config: config);
        try {
          expect(
            () => FirebaseSql.instanceFor(config: config, settings: settings2),
            _throwsAlreadyInitialized(),
          );
          expect(factory2Calls, equals(0));
        } finally {
          await firebaseSql1.terminate();
        }

        final firebaseSql2 = FirebaseSql.instanceFor(
          config: config,
          settings: settings2,
        );
        expect(factory2Calls, equals(1));
        await firebaseSql2.terminate();
      },
    );

    g.Glados(g.any.serviceConfig).test('FirebasePlugin integration', (
      config,
    ) async {
      final firebaseSql = FirebaseSql.instanceFor(
        config: config,
        app: defaultApp,
      );

      expect(firebaseSql, isA<FirebasePlugin>());
      expect(firebaseSql.app.name, defaultFirebaseAppName);
      expect(firebaseSql.pluginConstants, isA<Map<dynamic, dynamic>>());
      await firebaseSql.terminate();
    });

    group('terminate', () {
      test(
        'evicts instance from cache and closes factory-created client',
        () async {
          const config = ServiceConfig(
            serviceId: 'service1',
            location: 'us-central1',
            schemaName: 'public',
          );
          final created = <_TrackingClient>[];
          Client factory() {
            final client = _TrackingClient();
            created.add(client);
            return client;
          }

          final settings = FirebaseSqlSettings(httpClientFactory: factory);
          final firebaseSql1 = FirebaseSql.instanceFor(
            config: config,
            settings: settings,
          );
          expect(
            FirebaseSql.instanceFor(config: config, settings: settings),
            same(firebaseSql1),
          );
          expect(created, hasLength(1));

          await firebaseSql1.terminate();
          expect(created[0].closeCount, equals(1));

          final firebaseSql2 = FirebaseSql.instanceFor(
            config: config,
            settings: settings,
          );
          expect(firebaseSql2, isNot(same(firebaseSql1)));
          expect(created, hasLength(2));
          await firebaseSql2.terminate();
          expect(created[1].closeCount, equals(1));
        },
      );

      test(
        'evicts instance from cache so next call creates new instance (explicit app)',
        () async {
          const config = ServiceConfig(
            serviceId: 'service1',
            location: 'us-central1',
            schemaName: 'public',
          );
          final firebaseSql1 = FirebaseSql.instanceFor(
            config: config,
            app: app2,
          );
          await firebaseSql1.terminate();

          final firebaseSql2 = FirebaseSql.instanceFor(
            config: config,
            app: app2,
          );
          expect(firebaseSql2, isNot(same(firebaseSql1)));
          expect(firebaseSql2.app, equals(app2));
          expect(firebaseSql2.schemaName, equals('public'));
          await firebaseSql2.terminate();
        },
      );

      g.Glados(g.any.serviceConfig).test(
        'evicts instance from cache for any config',
        (config) async {
          final firebaseSql1 = FirebaseSql.instanceFor(config: config);
          await firebaseSql1.terminate();

          final firebaseSql2 = FirebaseSql.instanceFor(config: config);
          expect(firebaseSql2, isNot(same(firebaseSql1)));
          await firebaseSql2.terminate();
        },
      );

      test(
        'does not evict cached instance with distinct calculated URL',
        () async {
          const config1 = ServiceConfig(
            serviceId: 'service1',
            location: 'us-central1',
            schemaName: 'public',
          );
          const config2 = ServiceConfig(
            serviceId: 'service2',
            location: 'us-central1',
            schemaName: 'public',
          );

          final firebaseSql1 = FirebaseSql.instanceFor(config: config1);
          final firebaseSql2 = FirebaseSql.instanceFor(config: config2);

          await firebaseSql1.terminate();

          expect(FirebaseSql.instanceFor(config: config2), same(firebaseSql2));
          final firebaseSql1New = FirebaseSql.instanceFor(config: config1);
          expect(firebaseSql1New, isNot(same(firebaseSql1)));

          await firebaseSql2.terminate();
          await firebaseSql1New.terminate();
        },
      );

      test('does not evict cached instance with distinct schemaName', () async {
        const config1 = ServiceConfig(
          serviceId: 'service1',
          location: 'us-central1',
          schemaName: 'schema1',
        );
        const config2 = ServiceConfig(
          serviceId: 'service1',
          location: 'us-central1',
          schemaName: 'schema2',
        );

        final firebaseSql1 = FirebaseSql.instanceFor(config: config1);
        final firebaseSql2 = FirebaseSql.instanceFor(config: config2);

        await firebaseSql1.terminate();

        expect(FirebaseSql.instanceFor(config: config2), same(firebaseSql2));
        final firebaseSql1New = FirebaseSql.instanceFor(config: config1);
        expect(firebaseSql1New, isNot(same(firebaseSql1)));

        await firebaseSql2.terminate();
        await firebaseSql1New.terminate();
      });

      test('does not evict cached instance with distinct app', () async {
        const config = ServiceConfig(
          serviceId: 'service1',
          location: 'us-central1',
          schemaName: 'public',
        );

        final firebaseSql1 = FirebaseSql.instanceFor(
          config: config,
          app: defaultApp,
        );
        final firebaseSql2 = FirebaseSql.instanceFor(config: config, app: app2);

        await firebaseSql1.terminate();

        expect(
          FirebaseSql.instanceFor(config: config, app: app2),
          same(firebaseSql2),
        );
        final firebaseSql1New = FirebaseSql.instanceFor(
          config: config,
          app: defaultApp,
        );
        expect(firebaseSql1New, isNot(same(firebaseSql1)));

        await firebaseSql2.terminate();
        await firebaseSql1New.terminate();
      });

      test(
        'terminating stale instance does not evict newer replacement instance',
        () async {
          const config = ServiceConfig(
            serviceId: 'service1',
            location: 'us-central1',
            schemaName: 'public',
          );

          final firebaseSql1 = FirebaseSql.instanceFor(config: config);
          await firebaseSql1.terminate();

          final firebaseSql2 = FirebaseSql.instanceFor(config: config);
          expect(firebaseSql2, isNot(same(firebaseSql1)));

          try {
            await firebaseSql1.terminate();
          } catch (_) {}

          final firebaseSql3 = FirebaseSql.instanceFor(config: config);
          expect(firebaseSql3, same(firebaseSql2));

          await firebaseSql2.terminate();
        },
      );

      test(
        'app, restUrl, and schemaName remain accessible after terminate',
        () async {
          const config = ServiceConfig(
            serviceId: 'service1',
            location: 'us-central1',
            schemaName: 'public',
          );
          final firebaseSql = FirebaseSql.instanceFor(config: config);
          await firebaseSql.terminate();

          expect(firebaseSql.app, equals(defaultApp));
          expect(
            firebaseSql.restUrl,
            equals(config.calculateRestUrl(defaultApp.options.projectId)),
          );
          expect(firebaseSql.schemaName, equals('public'));
        },
      );

      test('calling terminate twice throws StateError', () async {
        const config = ServiceConfig(
          serviceId: 'service1',
          location: 'us-central1',
          schemaName: 'public',
        );
        final firebaseSql = FirebaseSql.instanceFor(config: config);
        await firebaseSql.terminate();

        expect(firebaseSql.terminate, throwsStateError);
      });

      test('calling terminate concurrently throws StateError', () async {
        const config = ServiceConfig(
          serviceId: 'service1',
          location: 'us-central1',
          schemaName: 'public',
        );
        final firebaseSql = FirebaseSql.instanceFor(config: config);

        expect(
          () => Future.wait([firebaseSql.terminate(), firebaseSql.terminate()]),
          throwsStateError,
        );
      });
    });
  });
}
