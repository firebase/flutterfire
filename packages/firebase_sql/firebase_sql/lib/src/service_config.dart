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

import 'package:flutter/foundation.dart' show immutable;

const Object _sentinel = Object();

/// Configuration identifying a Firebase SQL service endpoint and schema.
@immutable
final class ServiceConfig {
  /// The Firebase SQL service identifier (e.g., "movies-review-service").
  final String serviceId;

  /// The deployment location / region identifier (e.g., "us-central1").
  final String location;

  /// Optional PostgreSQL schema name. If `null`, uses the server-configured
  /// default.
  final String? schemaName;

  /// Hostname of the backend server. Defaults to
  /// `'firebasedataconnect.googleapis.com'`.
  final String host;

  /// Port number (defaults to 443 for HTTPS).
  final int? port;

  /// Whether communication uses SSL/TLS (HTTPS). Defaults to `true`.
  ///
  /// Cannot be `false` when using the default production host.
  final bool sslEnabled;

  /// Creates a [ServiceConfig] for a Firebase SQL service.
  const ServiceConfig({
    required this.serviceId,
    required this.location,
    this.schemaName,
    this.host = 'firebasedataconnect.googleapis.com',
    this.port,
    this.sslEnabled = true,
  });

  /// Returns a copy of this config with the given fields replaced.
  ServiceConfig copyWith({
    String? serviceId,
    String? location,
    Object? schemaName = _sentinel,
    String? host,
    Object? port = _sentinel,
    bool? sslEnabled,
  }) => ServiceConfig(
    serviceId: serviceId ?? this.serviceId,
    location: location ?? this.location,
    schemaName: identical(schemaName, _sentinel)
        ? this.schemaName
        : schemaName as String?,
    host: host ?? this.host,
    port: identical(port, _sentinel) ? this.port : port as int?,
    sslEnabled: sslEnabled ?? this.sslEnabled,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServiceConfig &&
          serviceId == other.serviceId &&
          location == other.location &&
          schemaName == other.schemaName &&
          host == other.host &&
          port == other.port &&
          sslEnabled == other.sslEnabled;

  @override
  int get hashCode =>
      Object.hash(serviceId, location, schemaName, host, port, sslEnabled);

  @override
  String toString() =>
      'ServiceConfig(serviceId: $serviceId, location: $location, '
      'schemaName: $schemaName, host: $host, port: $port, '
      'sslEnabled: $sslEnabled)';
}
