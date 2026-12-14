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

import 'package:flutter_test/flutter_test.dart';

Matcher containsHeader(String expected) => _ContainsHeader(expected);

final class _ContainsHeader extends Matcher {
  final String _expected;

  const _ContainsHeader(this._expected);

  @override
  bool matches(Object? item, Map matchState) {
    if (item is Map) {
      return _matches(item);
    }
    return false;
  }

  bool _matches(Map item) {
    final expectedLowercase = _expected.toLowerCase();
    for (final key in item.keys) {
      if (key is String && key.toLowerCase() == expectedLowercase) {
        return true;
      }
    }
    return false;
  }

  @override
  Description describe(Description description) =>
      description.add('contains header ').addDescriptionOf(_expected);

  @override
  Description describeMismatch(
    Object? item,
    Description mismatchDescription,
    Map matchState,
    bool verbose,
  ) {
    if (item is Map) {
      super.describeMismatch(item, mismatchDescription, matchState, verbose);
      mismatchDescription
          .add('does not contain header ')
          .addDescriptionOf(_expected);
      return mismatchDescription;
    } else {
      return mismatchDescription.add('is not a map');
    }
  }
}
