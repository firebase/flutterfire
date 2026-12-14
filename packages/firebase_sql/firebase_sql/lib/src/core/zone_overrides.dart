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

import 'dart:async' show runZoned, Zone;

import 'package:meta/meta.dart' show visibleForTesting;

final Object _retryDelayZoneKey = Object();
final Object _restUrlZoneKey = Object();

typedef RetryDelayFunction = Duration Function(int attempt);

extension RetryDelayZoneOverride on Zone {
  RetryDelayFunction? get retryDelayOverride =>
      this[_retryDelayZoneKey] as RetryDelayFunction?;
}

extension RestUrlZoneOverride on Zone {
  Uri? get restUrlOverride => this[_restUrlZoneKey] as Uri?;
}

/// Runs [body] in a new [Zone] where Firebase SQL REST retries use [retryDelay].
///
/// Any REST operations executed within [body] that trigger a retry will use
/// this delay function instead of the default exponential backoff.
@visibleForTesting
R runWithRetryDelay<R>(RetryDelayFunction retryDelay, R Function() body) {
  return runZoned(body, zoneValues: {_retryDelayZoneKey: retryDelay});
}

/// Runs [body] in a new [Zone] where [FirebaseSql.instanceFor] uses [restUrl]
/// instead of constructing the REST endpoint URL from [ServiceConfig].
@visibleForTesting
R runWithRestUrl<R>(Uri restUrl, R Function() body) {
  return runZoned(body, zoneValues: {_restUrlZoneKey: restUrl});
}
