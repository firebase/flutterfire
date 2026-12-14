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

import 'dart:convert' show jsonEncode;
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:glados/glados.dart' as g;

import 'json_encodeable_glados.dart' show JsonEncodeableAny;

void main() {
  group('JsonEncodeableAny.jsonEncodeableScalarNotNull', () {
    g.Glados(g.any.jsonEncodeableScalarNotNull).test(
      'generates values that can be successfully encoded by jsonEncode',
      (value) {
        expect(() => jsonEncode(value), returnsNormally);
      },
    );

    g.Glados(g.any.jsonEncodeableScalarNotNull).test(
      'generates only non-null scalar values',
      (value) {
        expect(value, isNotNull);
        expect(value, isNot(isA<List<dynamic>>()));
        expect(value, isNot(isA<Map<dynamic, dynamic>>()));
        expect(_measureTreeDepth(value), equals(1));
      },
    );

    test('generates int, double, bool, and String values', () {
      final generator = g.any.jsonEncodeableScalarNotNull;
      final random = math.Random(42);

      var hasInt = false;
      var hasDouble = false;
      var hasBool = false;
      var hasString = false;

      for (var i = 0; i < 1000; i++) {
        final value = generator(random, 20).value;
        if (value is int) {
          hasInt = true;
        } else if (value is double) {
          hasDouble = true;
        } else if (value is bool) {
          hasBool = true;
        } else if (value is String) {
          hasString = true;
        }
        if (hasInt && hasDouble && hasBool && hasString) {
          break;
        }
      }

      expect(hasInt, isTrue, reason: 'Should generate int');
      expect(hasDouble, isTrue, reason: 'Should generate double');
      expect(hasBool, isTrue, reason: 'Should generate bool');
      expect(hasString, isTrue, reason: 'Should generate String');
    });
  });

  group('JsonEncodeableAny.jsonEncodeableScalarOrNull', () {
    g.Glados(g.any.jsonEncodeableScalarOrNull).test(
      'generates values that can be successfully encoded by jsonEncode',
      (value) {
        expect(() => jsonEncode(value), returnsNormally);
      },
    );

    g.Glados(g.any.jsonEncodeableScalarOrNull).test(
      'generates only scalar values',
      (value) {
        expect(value, isNot(isA<List<dynamic>>()));
        expect(value, isNot(isA<Map<dynamic, dynamic>>()));
        expect(_measureTreeDepth(value), equals(1));
      },
    );

    test('generates int, double, bool, String, and null values', () {
      final generator = g.any.jsonEncodeableScalarOrNull;
      final random = math.Random(42);

      var hasInt = false;
      var hasDouble = false;
      var hasBool = false;
      var hasString = false;
      var hasNull = false;

      for (var i = 0; i < 1000; i++) {
        final value = generator(random, 20).value;
        if (value == null) {
          hasNull = true;
        } else if (value is int) {
          hasInt = true;
        } else if (value is double) {
          hasDouble = true;
        } else if (value is bool) {
          hasBool = true;
        } else if (value is String) {
          hasString = true;
        }
        if (hasInt && hasDouble && hasBool && hasString && hasNull) {
          break;
        }
      }

      expect(hasInt, isTrue, reason: 'Should generate int');
      expect(hasDouble, isTrue, reason: 'Should generate double');
      expect(hasBool, isTrue, reason: 'Should generate bool');
      expect(hasString, isTrue, reason: 'Should generate String');
      expect(hasNull, isTrue, reason: 'Should generate null');
    });
  });

  group('JsonEncodeableAny.jsonEncodeableMap', () {
    g.Glados(g.any.jsonEncodeableMap()).test(
      'generates maps that can be successfully encoded by jsonEncode',
      (value) {
        expect(() => jsonEncode(value), returnsNormally);
      },
    );

    g.Glados(g.any.jsonEncodeableMap()).test('generates Map<String, dynamic>', (
      value,
    ) {
      expect(value, isA<Map<String, dynamic>>());
    });

    g.Glados(g.any.jsonEncodeableMap()).test(
      'generates values with tree depth at most 3 by default',
      (value) {
        expect(_measureTreeDepth(value), lessThanOrEqualTo(3));
      },
    );

    g.Glados(g.any.jsonEncodeableMap(maxDepth: 2)).test(
      'generates values with tree depth at most 2 when maxDepth is 2',
      (value) {
        expect(_measureTreeDepth(value), lessThanOrEqualTo(2));
      },
    );

    g.Glados(g.any.jsonEncodeableMap(maxDepth: 2)).test(
      'generates maps containing only scalar values when maxDepth is 2',
      (value) {
        for (final mapValue in value.values) {
          expect(mapValue, isNot(isA<List<dynamic>>()));
          expect(mapValue, isNot(isA<Map<dynamic, dynamic>>()));
          expect(_measureTreeDepth(mapValue), equals(1));
        }
      },
    );

    test('throws ArgumentError when maxDepth is less than 2', () {
      expect(() => g.any.jsonEncodeableMap(maxDepth: 1), throwsArgumentError);
      expect(() => g.any.jsonEncodeableMap(maxDepth: 0), throwsArgumentError);
      expect(() => g.any.jsonEncodeableMap(maxDepth: -1), throwsArgumentError);
    });

    test('generates nested maps and lists when maxDepth is 3', () {
      final generator = g.any.jsonEncodeableMap();
      final random = math.Random(42);

      var hasListInMap = false;
      var hasMapInMap = false;
      var hasScalarInMap = false;

      for (var i = 0; i < 2000; i++) {
        final value = generator(random, 20).value;
        for (final mapValue in value.values) {
          if (mapValue is List) hasListInMap = true;
          if (mapValue is Map) hasMapInMap = true;
          if (mapValue is! List && mapValue is! Map) hasScalarInMap = true;
        }
        if (hasListInMap && hasMapInMap && hasScalarInMap) {
          break;
        }
      }

      expect(hasListInMap, isTrue, reason: 'Should generate list in map');
      expect(hasMapInMap, isTrue, reason: 'Should generate map in map');
      expect(hasScalarInMap, isTrue, reason: 'Should generate scalar in map');
    });
  });

  group('JsonEncodeableAny.jsonEncodeableList', () {
    g.Glados(g.any.jsonEncodeableList()).test(
      'generates lists that can be successfully encoded by jsonEncode',
      (value) {
        expect(() => jsonEncode(value), returnsNormally);
      },
    );

    g.Glados(g.any.jsonEncodeableList()).test('generates List<dynamic>', (
      value,
    ) {
      expect(value, isA<List<dynamic>>());
    });

    g.Glados(g.any.jsonEncodeableList()).test(
      'generates values with tree depth at most 3 by default',
      (value) {
        expect(_measureTreeDepth(value), lessThanOrEqualTo(3));
      },
    );

    g.Glados(g.any.jsonEncodeableList(maxDepth: 2)).test(
      'generates values with tree depth at most 2 when maxDepth is 2',
      (value) {
        expect(_measureTreeDepth(value), lessThanOrEqualTo(2));
      },
    );

    g.Glados(g.any.jsonEncodeableList(maxDepth: 2)).test(
      'generates lists containing only scalar elements when maxDepth is 2',
      (value) {
        for (final element in value) {
          expect(element, isNot(isA<List<dynamic>>()));
          expect(element, isNot(isA<Map<dynamic, dynamic>>()));
          expect(_measureTreeDepth(element), equals(1));
        }
      },
    );

    test('throws ArgumentError when maxDepth is less than 2', () {
      expect(() => g.any.jsonEncodeableList(maxDepth: 1), throwsArgumentError);
      expect(() => g.any.jsonEncodeableList(maxDepth: 0), throwsArgumentError);
      expect(() => g.any.jsonEncodeableList(maxDepth: -1), throwsArgumentError);
    });

    test('generates nested lists and maps when maxDepth is 3', () {
      final generator = g.any.jsonEncodeableList();
      final random = math.Random(42);

      var hasListInList = false;
      var hasMapInList = false;
      var hasScalarInList = false;

      for (var i = 0; i < 2000; i++) {
        final value = generator(random, 20).value;
        for (final element in value) {
          if (element is List) hasListInList = true;
          if (element is Map) hasMapInList = true;
          if (element is! List && element is! Map) hasScalarInList = true;
        }
        if (hasListInList && hasMapInList && hasScalarInList) {
          break;
        }
      }

      expect(hasListInList, isTrue, reason: 'Should generate list in list');
      expect(hasMapInList, isTrue, reason: 'Should generate map in list');
      expect(hasScalarInList, isTrue, reason: 'Should generate scalar in list');
    });
  });

  group('JsonEncodeableAny.jsonEncodeableNotNull', () {
    g.Glados(g.any.jsonEncodeableNotNull()).test(
      'generates values that can be successfully encoded by jsonEncode',
      (value) {
        expect(value, isNotNull);
        expect(() => jsonEncode(value), returnsNormally);
      },
    );

    g.Glados(g.any.jsonEncodeableNotNull()).test(
      'generates values with tree depth at most 3 by default',
      (value) {
        expect(value, isNotNull);
        expect(_measureTreeDepth(value), lessThanOrEqualTo(3));
      },
    );

    g.Glados(g.any.jsonEncodeableNotNull(maxDepth: 1)).test(
      'generates only non-null primitives when maxDepth is 1',
      (value) {
        expect(value, isNotNull);
        expect(value, isNot(isA<List<dynamic>>()));
        expect(value, isNot(isA<Map<dynamic, dynamic>>()));
        expect(_measureTreeDepth(value), equals(1));
      },
    );

    g.Glados(g.any.jsonEncodeableNotNull(maxDepth: 2)).test(
      'generates values with tree depth at most 2 when maxDepth is 2',
      (value) {
        expect(value, isNotNull);
        expect(_measureTreeDepth(value), lessThanOrEqualTo(2));
      },
    );

    test('throws ArgumentError when maxDepth is less than 1', () {
      expect(
        () => g.any.jsonEncodeableNotNull(maxDepth: 0),
        throwsArgumentError,
      );
      expect(
        () => g.any.jsonEncodeableNotNull(maxDepth: -1),
        throwsArgumentError,
      );
    });

    test(
      'generates nested maps in lists, maps in maps, lists in lists, and lists in maps',
      () {
        final generator = g.any.jsonEncodeableNotNull();
        final random = math.Random(42);

        var hasListInList = false;
        var hasMapInList = false;
        var hasListInMap = false;
        var hasMapInMap = false;
        var hasTopLevelPrimitive = false;

        for (var i = 0; i < 2000; i++) {
          final value = generator(random, 20).value;

          if (value is List) {
            for (final element in value) {
              if (element is List) hasListInList = true;
              if (element is Map) hasMapInList = true;
            }
          } else if (value is Map) {
            for (final mapValue in value.values) {
              if (mapValue is List) hasListInMap = true;
              if (mapValue is Map) hasMapInMap = true;
            }
          } else {
            hasTopLevelPrimitive = true;
          }

          if (hasListInList &&
              hasMapInList &&
              hasListInMap &&
              hasMapInMap &&
              hasTopLevelPrimitive) {
            break;
          }
        }

        expect(hasListInList, isTrue, reason: 'Should generate list in list');
        expect(hasMapInList, isTrue, reason: 'Should generate map in list');
        expect(hasListInMap, isTrue, reason: 'Should generate list in map');
        expect(hasMapInMap, isTrue, reason: 'Should generate map in map');
        expect(
          hasTopLevelPrimitive,
          isTrue,
          reason: 'Should generate top level primitive',
        );
      },
    );
  });

  group('JsonEncodeableAny.jsonEncodeableOrNull', () {
    g.Glados(g.any.jsonEncodeableOrNull()).test(
      'generates values that can be successfully encoded by jsonEncode',
      (value) {
        expect(() => jsonEncode(value), returnsNormally);
      },
    );

    g.Glados(g.any.jsonEncodeableOrNull()).test(
      'generates values with tree depth at most 3 by default',
      (value) {
        expect(_measureTreeDepth(value), lessThanOrEqualTo(3));
      },
    );

    g.Glados(g.any.jsonEncodeableOrNull(maxDepth: 1)).test(
      'generates only primitives when maxDepth is 1',
      (value) {
        expect(value, isNot(isA<List<dynamic>>()));
        expect(value, isNot(isA<Map<dynamic, dynamic>>()));
        expect(_measureTreeDepth(value), equals(1));
      },
    );

    g.Glados(g.any.jsonEncodeableOrNull(maxDepth: 2)).test(
      'generates values with tree depth at most 2 when maxDepth is 2',
      (value) {
        expect(_measureTreeDepth(value), lessThanOrEqualTo(2));
      },
    );

    test('throws ArgumentError when maxDepth is less than 1', () {
      expect(
        () => g.any.jsonEncodeableOrNull(maxDepth: 0),
        throwsArgumentError,
      );
      expect(
        () => g.any.jsonEncodeableOrNull(maxDepth: -1),
        throwsArgumentError,
      );
    });

    test(
      'generates nested maps in lists, maps in maps, lists in lists, and lists in maps',
      () {
        final generator = g.any.jsonEncodeableOrNull();
        final random = math.Random(42);

        var hasListInList = false;
        var hasMapInList = false;
        var hasListInMap = false;
        var hasMapInMap = false;
        var hasTopLevelNull = false;
        var hasTopLevelNonNullScalar = false;

        for (var i = 0; i < 2000; i++) {
          final value = generator(random, 20).value;

          if (value == null) {
            hasTopLevelNull = true;
          } else if (value is List) {
            for (final element in value) {
              if (element is List) hasListInList = true;
              if (element is Map) hasMapInList = true;
            }
          } else if (value is Map) {
            for (final mapValue in value.values) {
              if (mapValue is List) hasListInMap = true;
              if (mapValue is Map) hasMapInMap = true;
            }
          } else {
            hasTopLevelNonNullScalar = true;
          }

          if (hasListInList &&
              hasMapInList &&
              hasListInMap &&
              hasMapInMap &&
              hasTopLevelNull &&
              hasTopLevelNonNullScalar) {
            break;
          }
        }

        expect(hasListInList, isTrue, reason: 'Should generate list in list');
        expect(hasMapInList, isTrue, reason: 'Should generate map in list');
        expect(hasListInMap, isTrue, reason: 'Should generate list in map');
        expect(hasMapInMap, isTrue, reason: 'Should generate map in map');
        expect(
          hasTopLevelNull,
          isTrue,
          reason: 'Should generate top level null',
        );
        expect(
          hasTopLevelNonNullScalar,
          isTrue,
          reason: 'Should generate top level non-null scalar',
        );
      },
    );
  });
}

int _measureTreeDepth(value) {
  if (value is List) {
    if (value.isEmpty) return 1;
    return 1 + value.map(_measureTreeDepth).fold(0, math.max);
  } else if (value is Map) {
    if (value.isEmpty) return 1;
    return 1 + value.values.map(_measureTreeDepth).fold(0, math.max);
  } else {
    return 1;
  }
}
