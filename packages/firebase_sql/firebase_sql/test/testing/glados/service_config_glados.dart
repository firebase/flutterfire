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

import 'package:firebase_sql/firebase_sql.dart'
    show FirebaseSqlHttpClientFactory, FirebaseSqlSettings, ServiceConfig;
import 'package:firebase_sql/src/core/firebase_sql_headers.dart'
    show FirebaseSqlHeaders;
import 'package:glados/glados.dart' as g;

import 'http_glados.dart';

extension ServiceConfigAny on g.Any {
  g.Generator<ServiceConfig> get serviceConfig =>
      serviceConfigConstructorArguments.map(
        (args) => ServiceConfig(
          serviceId: args.serviceId,
          location: args.location,
          schemaName: args.schemaName,
          host: args.host,
          port: args.port,
          sslEnabled: args.sslEnabled,
        ),
      );

  g.Generator<ServiceConfigConstructorArguments>
  get serviceConfigConstructorArguments => combine6(
    letters,
    letters,
    either(null_, letters),
    letters,
    either(null_, positiveInt),
    this.bool,
    (serviceId, location, schemaName, host, port, sslEnabled) => (
      serviceId: serviceId,
      location: location,
      schemaName: schemaName,
      host: host,
      port: port,
      sslEnabled: sslEnabled,
    ),
  );

  g.Generator<FirebaseSqlSettings> get firebaseSqlSettings =>
      firebaseSqlSettingsConstructorArguments.map(
        (args) => FirebaseSqlSettings(
          headers: args.headers,
          httpClientFactory: args.httpClientFactory,
        ),
      );

  g.Generator<FirebaseSqlSettingsConstructorArguments>
  get firebaseSqlSettingsConstructorArguments => combine2(
    map(letters, letters).map(
      (m) => <String, String>{
        for (final entry in m.entries)
          if (!FirebaseSqlHeaders.contains(entry.key)) entry.key: entry.value,
      },
    ),
    either(null_, httpClientFactory),
    (headers, httpClientFactory) =>
        (headers: headers, httpClientFactory: httpClientFactory),
  );
}

typedef ServiceConfigConstructorArguments = ({
  String serviceId,
  String location,
  String? schemaName,
  String host,
  int? port,
  bool sslEnabled,
});

typedef FirebaseSqlSettingsConstructorArguments = ({
  Map<String, String> headers,
  FirebaseSqlHttpClientFactory? httpClientFactory,
});
