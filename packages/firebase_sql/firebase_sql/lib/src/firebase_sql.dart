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

import 'dart:async' show Zone;

import 'package:firebase_core/firebase_core.dart' show Firebase, FirebaseApp;
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart'
    show FirebasePlugin;
import 'package:firebase_sql/firebase_sql.dart';

import 'core/firebase_sql_headers.dart' show FirebaseSqlHeaders;
import 'core/firebase_sql_impl.dart' show FirebaseSqlImpl;
import 'core/instance_cache.dart' show InstanceCache;
import 'core/rest_url_calculator.dart' show ServiceConfigRestUrl;
import 'core/zone_overrides.dart'
    show RestUrlZoneOverride, RetryDelayZoneOverride;

abstract class FirebaseSql extends FirebasePlugin {
  // ignore: unused_element
  FirebaseSql._(super.appName, super.pluginChannelName);

  /// The [FirebaseApp] associated with this instance.
  abstract final FirebaseApp app;

  /// The resolved PostgREST base URL, derived from [ServiceConfig] and
  /// [FirebaseApp.options.projectId].
  abstract final Uri restUrl;

  /// The PostgreSQL schema name sent on requests, or `null` for the server
  /// default.
  abstract final String? schemaName;

  /// Returns the [FirebaseSql] instance for [app] (defaulting to
  /// `Firebase.app()`) and [config]:
  ///
  /// - Case 1 (not initialized): Creates and caches a new instance for
  ///   `(app, restUrl, schemaName)`, permanently infusing [settings] (or
  ///   `const FirebaseSqlSettings()` if `null` / omitted).
  /// - Case 2 (already initialized): Returns the cached instance without
  ///   invoking `httpClientFactory`. If [settings] is `null` / omitted, returns
  ///   it regardless of its settings without throwing; otherwise [settings] must
  ///   compare equal (`==`) to the initialized settings, or a
  ///   [FirebaseSqlException] (`already-initialized`) is thrown.
  static FirebaseSql instanceFor({
    FirebaseApp? app,
    required ServiceConfig config,
    FirebaseSqlSettings? settings,
  }) {
    if (settings != null) {
      FirebaseSqlHeaders.validateHeaders(settings.headers);
    }
    config.validate();
    final resolvedApp = app ?? Firebase.app();
    // ignore: invalid_use_of_visible_for_testing_member
    final restUrl =
        Zone.current.restUrlOverride ??
        config.calculateRestUrl(resolvedApp.options.projectId);

    return _instanceCache.getOrCreate(
      resolvedApp,
      restUrl: restUrl.toString(),
      config: config,
      settings: settings,
      createInstance: (effectiveSettings, onTerminate) => FirebaseSqlImpl(
        resolvedApp,
        config: config,
        settings: effectiveSettings,
        restUrl: restUrl,
        onTerminate: onTerminate,
        // ignore: invalid_use_of_visible_for_testing_member
        retryDelay: Zone.current.retryDelayOverride,
      ),
    );
  }

  /// Targets a database table or view by name.
  FirebaseSqlQueryBuilder from(String table);

  /// Calls a PostgREST RPC (stored procedure or PostgreSQL function).
  ///
  /// If both [head] and [get] are `true`, [head] takes precedence.
  FirebaseSqlFilterBuilder<T> rpc<T>(
    String fn, {
    Map<String, dynamic>? params,
    bool get = false,
    bool head = false,
    CountOption? count,
  });

  /// Terminates this instance, cancels in-flight requests, and removes it
  /// from the instance cache.
  ///
  /// Subsequent requests on builders from this instance throw
  /// [FirebaseSqlException] (`terminated`).
  Future<void> terminate();
}

final _instanceCache = InstanceCache();
