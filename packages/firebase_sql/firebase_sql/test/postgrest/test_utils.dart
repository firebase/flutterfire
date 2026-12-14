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

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_sql/firebase_sql.dart';
import 'package:firebase_sql/src/core/zone_overrides.dart' show runWithRestUrl;
import 'package:mockito/mockito.dart';

const localStackPort = 12802;
const localStackHost = '127.0.0.1';
const localStackUrl = 'http://$localStackHost:$localStackPort';
const localStackRestUrl = localStackUrl;
final localStackRestUri = Uri.parse(localStackRestUrl);

const Map<String, String> apiHeaders = {};

const localServiceConfig = ServiceConfig(
  serviceId: 'local-service',
  location: 'us-central1',
  host: localStackHost,
  port: localStackPort,
  sslEnabled: false,
);

FirebaseSql createLocalFirebaseSql({
  ServiceConfig config = localServiceConfig,
  FirebaseSqlSettings? settings,
  FirebaseApp? app,
  Uri? restUrlOverride,
}) {
  return runWithRestUrl(
    restUrlOverride ?? localStackRestUri,
    () => FirebaseSql.instanceFor(
      config: config,
      settings: settings,
      app: app ?? MockFirebaseApp(),
    ),
  );
}

// ignore: avoid_implementing_value_types
class MockFirebaseApp extends Mock implements FirebaseApp {
  MockFirebaseApp([String? name]) : name = name ?? 'mock-app-${_nextId++}';

  static int _nextId = 0;

  @override
  final String name;

  @override
  FirebaseOptions get options => const FirebaseOptions(
    apiKey: 'apiKey',
    appId: 'appId',
    messagingSenderId: 'messagingSenderId',
    projectId: 'mock-project',
  );
}
