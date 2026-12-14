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

import 'dart:convert' show base64Url, jsonDecode, utf8;

/// Extracts the `sub` claim (user UID) from a JWT ID token without verifying
/// its signature, or returns `null` if the token is missing or malformed.
String? getAuthUidFromToken(String? token) {
  if (token == null || token.isEmpty) {
    return null;
  }
  try {
    final parts = token.split('.');
    if (parts.length != 3) {
      return null;
    }
    final payloadBytes = base64Url.decode(base64Url.normalize(parts[1]));
    final decoded = jsonDecode(utf8.decode(payloadBytes));
    if (decoded is Map<String, dynamic>) {
      final sub = decoded['sub'];
      return sub is String && sub.isNotEmpty ? sub : null;
    }
    return null;
  } catch (_) {
    return null;
  }
}
