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

import 'package:firebase_core/firebase_core.dart' show FirebaseApp;
import 'package:firebase_sql/firebase_sql.dart'
    show
        FirebaseSql,
        FirebaseSqlErrorCode,
        FirebaseSqlException,
        FirebaseSqlExceptionCategory,
        FirebaseSqlSettings,
        ServiceConfig;
import 'package:flutter/foundation.dart' show immutable;

typedef InstanceCacheOnTerminate = void Function(FirebaseSql);

typedef InstanceCacheCreateInstance =
    FirebaseSql Function(
      FirebaseSqlSettings effectiveSettings,
      InstanceCacheOnTerminate onTerminate,
    );

typedef _CacheEntry = ({FirebaseSql instance, FirebaseSqlSettings settings});

final class InstanceCache {
  InstanceCache();

  final Map<_InstanceKey, _CacheEntry> _instanceByKey = {};

  FirebaseSql getOrCreate(
    FirebaseApp app, {
    required String restUrl,
    required ServiceConfig config,
    required FirebaseSqlSettings? settings,
    required InstanceCacheCreateInstance createInstance,
  }) {
    final instanceKey = _InstanceKey(
      app.name,
      restUrl: restUrl,
      schemaName: config.schemaName,
    );
    final existing = _instanceByKey[instanceKey];
    if (existing != null) {
      if (settings != null && existing.settings != settings) {
        throw FirebaseSqlException(
          code: FirebaseSqlErrorCode.alreadyInitialized,
          message:
              'FirebaseSql has already been initialized for app "${app.name}", '
              'serviceId "${config.serviceId}", location "${config.location}", '
              'and schema "${config.schemaName}" with different settings.',
          category: FirebaseSqlExceptionCategory.sqlClient,
        );
      }
      return existing.instance;
    }

    final effectiveSettings = settings == null
        ? const FirebaseSqlSettings()
        : FirebaseSqlSettings(
            headers: Map<String, String>.unmodifiable(settings.headers),
            httpClientFactory: settings.httpClientFactory,
          );
    final onTerminate = (firebaseSql) => _remove(instanceKey, firebaseSql);
    final instance = createInstance(effectiveSettings, onTerminate);
    _instanceByKey[instanceKey] = (
      instance: instance,
      settings: effectiveSettings,
    );
    return instance;
  }

  void _remove(_InstanceKey key, FirebaseSql firebaseSql) {
    final existing = _instanceByKey[key];
    if (existing != null && identical(existing.instance, firebaseSql)) {
      _instanceByKey.remove(key);
    }
  }
}

@immutable
final class _InstanceKey {
  const _InstanceKey(
    this.appName, {
    required this.restUrl,
    required this.schemaName,
  });

  final String appName;
  final String restUrl;
  final String? schemaName;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _InstanceKey &&
          appName == other.appName &&
          restUrl == other.restUrl &&
          schemaName == other.schemaName;

  @override
  int get hashCode => Object.hash(appName, restUrl, schemaName);

  @override
  String toString() =>
      '_InstanceKey(appName: $appName, restUrl: $restUrl, schemaName: $schemaName)';
}
