// Copyright 2024 Google LLC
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

import 'package:firebase_ai/src/schema.dart';
import 'package:firebase_ai/src/tool.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Tool Tests', () {
    test('AutoFunctionDeclaration basic properties and toJson', () async {
      // Define a simple callable function
      Future<Map<String, Object?>> myFunction(Map<String, Object?> args) async {
        return {
          'result': 'Hello, ${args['name']}!',
          'age_plus_ten': (args['age']! as int) + 10,
        };
      }

      // Define the schema for the function's parameters
      final parametersSchema = {
        'name': Schema.string(description: 'The name to greet'),
        'age': Schema.integer(description: 'The age of the person'),
      };

      // Create an AutoFunctionDeclaration
      final autoDeclaration = AutoFunctionDeclaration(
        name: 'greetUser',
        description:
            'Greets a user with their name and calculates age plus ten.',
        parameters: parametersSchema,
        callable: myFunction,
      );

      // Verify properties
      expect(autoDeclaration.name, 'greetUser');
      expect(
        autoDeclaration.description,
        'Greets a user with their name and calculates age plus ten.',
      );
      expect(autoDeclaration.callable, myFunction);

      // Verify toJson output (should match FunctionDeclaration's toJson)
      expect(autoDeclaration.toJson(), {
        'name': 'greetUser',
        'description':
            'Greets a user with their name and calculates age plus ten.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'name': {'type': 'STRING', 'description': 'The name to greet'},
            'age': {'type': 'INTEGER', 'description': 'The age of the person'},
          },
          'required': ['name', 'age'],
        },
      });

      // Optionally, test invoking the callable directly (simulating client execution)
      final result = await autoDeclaration.callable({
        'name': 'Alice',
        'age': 30,
      });
      expect(result, {'result': 'Hello, Alice!', 'age_plus_ten': 40});
    });

    test('AutoFunctionDeclaration with optional parameters', () async {
      Future<Map<String, Object?>> optionalParamFunction(
        Map<String, Object?> args,
      ) async {
        final greeting = args['name'] != null
            ? 'Hello, ${args['name']}!'
            : 'Hello!';

        return {'message': greeting};
      }

      final parametersSchema = {
        'name': Schema.string(description: 'An optional name'),
      };

      final autoDeclaration = AutoFunctionDeclaration(
        name: 'optionalGreet',
        description: 'Greets a user, optionally by name.',
        parameters: parametersSchema,
        optionalParameters: const ['name'],
        callable: optionalParamFunction,
      );

      expect(autoDeclaration.name, 'optionalGreet');
      expect(autoDeclaration.description, 'Greets a user, optionally by name.');
      expect(autoDeclaration.callable, optionalParamFunction);
      expect(autoDeclaration.toJson(), {
        'name': 'optionalGreet',
        'description': 'Greets a user, optionally by name.',
        'parameters': {
          'type': 'OBJECT',

          'properties': {
            'name': {'type': 'STRING', 'description': 'An optional name'},
          },

          'required': [], // 'name' is optional, so 'required' is empty
        },
      });

      final resultWithoutName = await autoDeclaration.callable({});
      expect(resultWithoutName, {'message': 'Hello!'});
      final resultWithName = await autoDeclaration.callable({'name': 'Bob'});
      expect(resultWithName, {'message': 'Hello, Bob!'});
    });

    test('AutoFunctionDeclaration with JSONSchema', () async {
      final parametersSchema = {'count': JSONSchema.integer()};

      final autoDeclaration = AutoFunctionDeclaration(
        name: 'testSchema',
        description: 'Tests JSON Schema output.',
        parameters: parametersSchema,
        callable: (args) async => {'result': args['count']},
      );

      expect(autoDeclaration.toJson(), {
        'name': 'testSchema',
        'description': 'Tests JSON Schema output.',
        'parametersJsonSchema': {
          'type': 'object',
          'properties': {
            'count': {'type': 'integer'},
          },
          'required': ['count'],
        },
      });
    });

    test('FunctionDeclaration with JSONSchema', () {
      final parametersSchema = {'count': JSONSchema.integer()};

      final declaration = FunctionDeclaration(
        'testSchema',
        'Tests JSON Schema output.',
        parameters: parametersSchema,
      );

      expect(declaration.toJson(), {
        'name': 'testSchema',
        'description': 'Tests JSON Schema output.',
        'parametersJsonSchema': {
          'type': 'object',
          'properties': {
            'count': {'type': 'integer'},
          },
          'required': ['count'],
        },
      });
    });

    test(
      'FunctionDeclaration mixing Schema and JSONSchema throws TypeError on toJson',
      () {
        final mixedParametersSchema = {
          'count': Schema.integer(),
          'mixed': JSONSchema.string(),
        };

        final declaration = FunctionDeclaration(
          'testMixedSchema',
          'Tests mixed schemas.',
          parameters: mixedParametersSchema,
        );

        expect(declaration.toJson, throwsA(isA<TypeError>()));
      },
    );

    test('FunctionDeclaration with JSONSchema defs and ref', () {
      final parametersSchema = {
        'metadataContainer': JSONSchema.object(
          properties: {'metadata': JSONSchema.ref('#/metadata_schema')},
          defs: {
            'metadata_schema': JSONSchema.object(
              properties: {'id': JSONSchema.string()},
            ),
          },
        ),
      };

      final declaration = FunctionDeclaration(
        'testDefsRef',
        'Tests defs and ref.',
        parameters: parametersSchema,
      );

      expect(declaration.toJson(), {
        'name': 'testDefsRef',
        'description': 'Tests defs and ref.',
        'parametersJsonSchema': {
          'type': 'object',
          'properties': {
            'metadataContainer': {
              'type': 'object',
              'properties': {
                'metadata': {r'$ref': '#/metadata_schema'},
              },
              'required': ['metadata'],
              r'$defs': {
                'metadata_schema': {
                  'type': 'object',
                  'properties': {
                    'id': {'type': 'string'},
                  },
                  'required': ['id'],
                },
              },
            },
          },
          'required': ['metadataContainer'],
        },
      });
    });

    // Test FunctionCallingConfig
    test('FunctionCallingConfig.auto()', () {
      final config = FunctionCallingConfig.auto();
      expect(config.mode, FunctionCallingMode.auto);
      expect(config.allowedFunctionNames, isNull);
      expect(config.toJson(), {'mode': 'AUTO'});
    });

    test('FunctionCallingConfig.any()', () {
      final allowedNames = {'func1', 'func2'};
      final config = FunctionCallingConfig.any(allowedNames);
      expect(config.mode, FunctionCallingMode.any);
      expect(config.allowedFunctionNames, allowedNames);
      expect(config.toJson(), {
        'mode': 'ANY',
        'allowedFunctionNames': ['func1', 'func2'],
      });
    });

    test('FunctionCallingConfig.none()', () {
      final config = FunctionCallingConfig.none();
      expect(config.mode, FunctionCallingMode.none);
      expect(config.allowedFunctionNames, isNull);
      expect(config.toJson(), {'mode': 'NONE'});
    });

    // Test FunctionCallingMode.toJson()
    test('FunctionCallingMode.toJson()', () {
      expect(FunctionCallingMode.auto.toJson(), 'AUTO');
      expect(FunctionCallingMode.any.toJson(), 'ANY');
      expect(FunctionCallingMode.none.toJson(), 'NONE');
    });

    // Test Tool.functionDeclarations()
    test('Tool.functionDeclarations()', () {
      final functionDeclaration = AutoFunctionDeclaration(
        name: 'myFunction',
        description: 'Does something.',
        parameters: {'param1': Schema.string()},
        callable: (args) async => {'result': 'Success'},
      );

      final tool = Tool.functionDeclarations([functionDeclaration]);

      expect(tool.toJson(), {
        'functionDeclarations': [
          {
            'name': 'myFunction',
            'description': 'Does something.',
            'parameters': {
              'type': 'OBJECT',
              'properties': {
                'param1': {'type': 'STRING'},
              },
              'required': ['param1'],
            },
          },
        ],
      });
    });

    // Test Tool.googleSearch()

    test('Tool.googleSearch()', () {
      final tool = Tool.googleSearch();
      expect(tool.toJson(), {'googleSearch': {}});
    });

    // Test Tool.codeExecution()

    test('Tool.codeExecution()', () {
      final tool = Tool.codeExecution();
      expect(tool.toJson(), {'codeExecution': {}});
    });

    // Test Tool.urlContext()
    test('Tool.urlContext()', () {
      final tool = Tool.urlContext();
      expect(tool.toJson(), {'urlContext': {}});
    });

    // Test Tool.googleMaps()
    test('Tool.googleMaps()', () {
      final tool = Tool.googleMaps();
      expect(tool.toJson(), {'googleMaps': {}});
    });

    // Test ToolConfig
    test('ToolConfig with FunctionCallingConfig', () {
      final config = ToolConfig(
        functionCallingConfig: FunctionCallingConfig.auto(),
      );
      expect(config.toJson(), {
        'functionCallingConfig': {'mode': 'AUTO'},
      });
    });

    test('ToolConfig with null FunctionCallingConfig', () {
      final config = ToolConfig();
      expect(config.toJson(), {});
    });

    test('ToolConfig with RetrievalConfig', () {
      final config = ToolConfig(
        retrievalConfig: RetrievalConfig(
          latLng: LatLng(latitude: 37.422, longitude: -122.084),
          languageCode: 'en-US',
        ),
      );
      expect(config.toJson(), {
        'retrievalConfig': {
          'latLng': {'latitude': 37.422, 'longitude': -122.084},
          'languageCode': 'en-US',
        },
      });
    });

    // Test LatLng and RetrievalConfig
    test('LatLng.toJson()', () {
      final latLng = LatLng(latitude: 37.42, longitude: -122.08);
      expect(latLng.toJson(), {'latitude': 37.42, 'longitude': -122.08});
    });

    test('RetrievalConfig.toJson() with all fields', () {
      final config = RetrievalConfig(
        latLng: LatLng(latitude: 1.2, longitude: 2.1),
        languageCode: 'fr',
      );
      expect(config.toJson(), {
        'latLng': {'latitude': 1.2, 'longitude': 2.1},
        'languageCode': 'fr',
      });
    });

    test('RetrievalConfig.toJson() with partial fields', () {
      final config1 = RetrievalConfig(
        latLng: LatLng(latitude: 1.2, longitude: 2.1),
      );
      expect(config1.toJson(), {
        'latLng': {'latitude': 1.2, 'longitude': 2.1},
      });

      final config2 = RetrievalConfig(languageCode: 'fr');
      expect(config2.toJson(), {'languageCode': 'fr'});
    });

    // Test GoogleSearch, CodeExecution, UrlContext, GoogleMaps toJson()
    test('GoogleSearch.toJson()', () {
      const search = GoogleSearch();
      expect(search.toJson(), {});
    });

    test('CodeExecution.toJson()', () {
      const execution = CodeExecution();
      expect(execution.toJson(), {});
    });

    test('UrlContext.toJson()', () {
      const context = UrlContext();
      expect(context.toJson(), {});
    });

    test('GoogleMaps.toJson()', () {
      const maps = GoogleMaps();
      expect(maps.toJson(), {});
    });

    test('LiveFunctionBehavior.toJson() returns expected wire strings', () {
      expect(LiveFunctionBehavior.blocking.toJson(), 'BLOCKING');
      expect(LiveFunctionBehavior.nonBlocking.toJson(), 'NON_BLOCKING');
    });

    test('FunctionDeclaration omits behavior when null', () {
      final declaration = FunctionDeclaration(
        'get_weather',
        'Gets the weather.',
        parameters: {'city': Schema.string()},
      );

      expect(declaration.behavior, isNull);
      final json = declaration.toJson();
      expect(json.containsKey('behavior'), isFalse);
    });

    test('FunctionDeclaration serializes behavior when set', () {
      for (final entry in {
        LiveFunctionBehavior.blocking: 'BLOCKING',
        LiveFunctionBehavior.nonBlocking: 'NON_BLOCKING',
      }.entries) {
        final declaration = FunctionDeclaration(
          'get_weather',
          'Gets the weather.',
          parameters: {'city': Schema.string()},
          behavior: entry.key,
        );

        expect(declaration.behavior, entry.key);
        expect(declaration.toJson()['behavior'], entry.value);
      }

      final jsonSchemaDeclaration = FunctionDeclaration(
        'get_weather_json',
        'Gets the weather.',
        parameters: {'city': JSONSchema.string()},
        behavior: LiveFunctionBehavior.nonBlocking,
      );
      expect(jsonSchemaDeclaration.toJson()['behavior'], 'NON_BLOCKING');
      expect(
        jsonSchemaDeclaration.toJson().containsKey('parametersJsonSchema'),
        isTrue,
      );
    });

    test('AutoFunctionDeclaration handles behavior when null and when set', () {
      final withoutBehavior = AutoFunctionDeclaration(
        name: 'sync_fn',
        description: 'Default behavior.',
        parameters: {'arg': Schema.string()},
        callable: (args) async => {'ok': true},
      );
      expect(withoutBehavior.behavior, isNull);
      expect(withoutBehavior.toJson().containsKey('behavior'), isFalse);

      final nonBlocking = AutoFunctionDeclaration(
        name: 'async_fn',
        description: 'Async behavior.',
        parameters: {'arg': Schema.string()},
        callable: (args) async => {'ok': true},
        behavior: LiveFunctionBehavior.nonBlocking,
      );
      expect(nonBlocking.behavior, LiveFunctionBehavior.nonBlocking);
      expect(nonBlocking.toJson()['behavior'], 'NON_BLOCKING');

      final blocking = AutoFunctionDeclaration(
        name: 'blocking_fn',
        description: 'Blocking behavior.',
        parameters: {'arg': Schema.string()},
        callable: (args) async => {'ok': true},
        behavior: LiveFunctionBehavior.blocking,
      );
      expect(blocking.behavior, LiveFunctionBehavior.blocking);

      final toolJson = Tool.functionDeclarations([
        nonBlocking,
        blocking,
        withoutBehavior,
      ]).toJson();
      final declarations = toolJson['functionDeclarations']! as List<Object?>;
      expect((declarations[0]! as Map)['behavior'], 'NON_BLOCKING');
      expect((declarations[1]! as Map)['behavior'], 'BLOCKING');
      expect((declarations[2]! as Map).containsKey('behavior'), isFalse);
    });
  });
}
