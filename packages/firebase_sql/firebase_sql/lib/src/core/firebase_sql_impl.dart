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

import 'dart:async' show Completer;
import 'dart:developer' show log;

import 'package:firebase_app_check/firebase_app_check.dart'
    show FirebaseAppCheck;
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:firebase_core/firebase_core.dart' show FirebaseApp;
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart'
    show FirebasePlugin;
import 'package:firebase_sql/firebase_sql.dart';
import 'package:http/http.dart' show Client;
import 'package:postgrest/postgrest.dart' show PostgrestClient;

import 'firebase_sql_builder_context.dart'
    show FirebaseSqlQueryVerb, FirebaseSqlResponseFormat;
import 'firebase_sql_filter_builder_impl.dart'
    show FirebaseSqlFilterBuilderImpl;
import 'firebase_sql_http_client.dart' show FirebaseSqlHttpClient;
import 'firebase_sql_query_builder_impl.dart' show FirebaseSqlQueryBuilderImpl;
import 'instance_cache.dart' show InstanceCacheOnTerminate;
import 'zone_overrides.dart' show RetryDelayFunction;

final class FirebaseSqlImpl extends FirebasePlugin implements FirebaseSql {
  @override
  final FirebaseApp app;
  @override
  final Uri restUrl;
  @override
  final String? schemaName;

  final InstanceCacheOnTerminate _onTerminate;
  final Completer<void> _terminationCompleter = Completer<void>();
  late final FirebaseSqlHttpClient _httpClient;
  late final PostgrestClient _postgrestClient;

  FirebaseSqlImpl(
    this.app, {
    required ServiceConfig config,
    required FirebaseSqlSettings settings,
    required this.restUrl,
    required this._onTerminate,
    RetryDelayFunction? retryDelay,
  }) : schemaName = config.schemaName,
       super(app.name, 'plugins.flutter.io/firebase_sql') {
    _httpClient = FirebaseSqlHttpClient(
      innerClient: (settings.httpClientFactory ?? Client.new)(),
      ownsInnerClient: true,
      appId: app.options.appId,
      authTokenProvider: _getAuthToken,
      appCheckTokenProvider: _getAppCheckToken,
      isTerminated: () => _isTerminated,
      terminationSignal: _terminationCompleter.future,
      retryDelay: retryDelay,
    );
    _postgrestClient = PostgrestClient(
      restUrl.toString(),
      headers: settings.headers,
      schema: config.schemaName,
      httpClient: _httpClient,
      retryEnabled: false,
    );
  }

  bool get _isTerminated => _terminationCompleter.isCompleted;

  void _assertNotTerminated() {
    if (_isTerminated) {
      throw FirebaseSqlException(
        code: FirebaseSqlErrorCode.terminated,
        message: 'The Firebase SQL client has been terminated.',
        category: FirebaseSqlExceptionCategory.sqlClient,
      );
    }
  }

  static String _encodePathSegment(
    String segment, {
    required String resourceType,
  }) {
    if (segment.trim().isEmpty) {
      throw FirebaseSqlException(
        code: FirebaseSqlErrorCode.invalidArgument,
        message:
            'Invalid $resourceType name: $resourceType name must be a non-empty string.',
        category: FirebaseSqlExceptionCategory.sqlClient,
      );
    }
    if (segment == '.' || segment == '..') {
      throw FirebaseSqlException(
        code: FirebaseSqlErrorCode.invalidArgument,
        message: 'Invalid $resourceType name "$segment".',
        category: FirebaseSqlExceptionCategory.sqlClient,
      );
    }
    return Uri.encodeComponent(segment);
  }

  static bool _canUseRpcGet(Map<String, dynamic>? params) {
    if (params == null) {
      return true;
    }
    for (final value in params.values) {
      if (_containsMap(value)) {
        return false;
      }
    }
    return true;
  }

  static bool _containsMap(Object? value) {
    if (value is Map) {
      return true;
    }
    if (value is List) {
      for (final item in value) {
        if (_containsMap(item)) {
          return true;
        }
      }
    }
    return false;
  }

  @override
  Future<void> terminate() async {
    if (_terminationCompleter.isCompleted) {
      throw StateError('FirebaseSql instance has already been terminated.');
    }
    _terminationCompleter.complete();
    _onTerminate(this);
    _httpClient.close();
    await _postgrestClient.dispose();
  }

  @override
  FirebaseSqlFilterBuilder<T> rpc<T>(
    String fn, {
    Map<String, dynamic>? params,
    bool get = false,
    bool head = false,
    CountOption? count,
  }) {
    _assertNotTerminated();
    final encodedFn = _encodePathSegment(fn, resourceType: 'function');
    final canUseQueryParams = _canUseRpcGet(params);
    final useGetOrHead = (head || get) && canUseQueryParams;
    final useHead = head && canUseQueryParams;
    final useHeadPostFallback = head && !canUseQueryParams;
    var builder = _postgrestClient.rpc<T>(
      encodedFn,
      params: useGetOrHead ? (params ?? const {}) : params,
      get: useGetOrHead,
    );
    if (useHeadPostFallback) {
      builder = builder.setHeader('Prefer', 'return=minimal');
    }
    return FirebaseSqlFilterBuilderImpl<T>((
      builder: builder,
      verb: FirebaseSqlQueryVerb.rpc,
      responseFormat: useHead
          ? FirebaseSqlResponseFormat.head
          : FirebaseSqlResponseFormat.json,
      stripNulls: false,
      countOption: count,
      retryEnabled: true,
      abortSignal: null,
      isTerminated: () => _isTerminated,
    ));
  }

  @override
  FirebaseSqlQueryBuilder from(String table) {
    _assertNotTerminated();
    final encodedTable = _encodePathSegment(table, resourceType: 'relation');
    final builder = _postgrestClient.from(encodedTable);
    return FirebaseSqlQueryBuilderImpl((
      builder: builder,
      verb: FirebaseSqlQueryVerb.select,
      responseFormat: FirebaseSqlResponseFormat.json,
      stripNulls: false,
      countOption: null,
      retryEnabled: true,
      abortSignal: null,
      isTerminated: () => _isTerminated,
    ));
  }

  Future<String?> _getAuthToken({bool forceRefresh = false}) async {
    final auth = app.getService<FirebaseAuth>();
    return auth?.currentUser?.getIdToken(forceRefresh);
  }

  Future<String?> _getAppCheckToken() async {
    final appCheck = app.getService<FirebaseAppCheck>();
    try {
      return await appCheck?.getToken();
    } catch (e) {
      log('Unable to get app check token: $e', name: 'firebase_sql');
      return null;
    }
  }
}
