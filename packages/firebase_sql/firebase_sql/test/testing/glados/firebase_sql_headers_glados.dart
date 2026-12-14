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

import 'package:firebase_sql/src/core/firebase_sql_headers.dart'
    show FirebaseSqlHeaders;
import 'package:glados/glados.dart' as g;

extension FirebaseSqlHeadersAny on g.Any {
  g.Generator<String> get reservedHeaderName =>
      choose(FirebaseSqlHeaders.all.toList()).bind(
        (header) => listWithLength(header.length, this.bool).map((uppers) {
          final buffer = StringBuffer();
          for (var i = 0; i < header.length; i++) {
            final char = header[i];
            buffer.write(uppers[i] ? char.toUpperCase() : char.toLowerCase());
          }
          return buffer.toString();
        }),
      );

  g.Generator<MapEntry<String, String>> get reservedHeaderEntry =>
      combine2(reservedHeaderName, letters, MapEntry.new);

  g.Generator<List<MapEntry<String, String>>> reservedHeaderEntries({
    int min = 1,
    int max = 3,
  }) => listWithLengthInRange(min, max, reservedHeaderEntry);
}
