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

import '../firebase_sql_exception.dart'
    show
        FirebaseSqlErrorCode,
        FirebaseSqlException,
        FirebaseSqlExceptionCategory;
import '../service_config.dart' show ServiceConfig;

const String _defaultProductionHost = 'firebasedataconnect.googleapis.com';

extension ServiceConfigRestUrl on ServiceConfig {
  /// Validates [ServiceConfig] constraints enforced at initialization time.
  void validate() {
    if (!sslEnabled && host.toLowerCase() == _defaultProductionHost) {
      throw FirebaseSqlException(
        code: FirebaseSqlErrorCode.invalidArgument,
        message:
            'ServiceConfig.sslEnabled cannot be false when using the default '
            'production host "$_defaultProductionHost".',
        category: FirebaseSqlExceptionCategory.sqlClient,
      );
    }
  }

  /// Calculates the resolved PostgREST base [Uri] for [projectId].
  Uri calculateRestUrl(String projectId) {
    validate();
    return Uri(
      scheme: sslEnabled ? 'https' : 'http',
      host: host,
      port: port,
      pathSegments: [
        'v1',
        'projects',
        projectId,
        'locations',
        location,
        'services',
        serviceId,
        'postgrest',
      ],
    );
  }
}
