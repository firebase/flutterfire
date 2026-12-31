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

import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart' as public_api;
import 'package:firebase_ai/src/api.dart';
import 'package:firebase_ai/src/content.dart';
import 'package:firebase_ai/src/error.dart';
import 'package:firebase_ai/src/speech_config.dart';
import 'package:flutter_test/flutter_test.dart';

import 'utils/matchers.dart';

// Mock google_ai classes (if needed)
// ...

void main() {
  group('Content tests', () {
    test('constructor', () {
      final content = Content('user', [
        const TextPart('Test'),
        InlineDataPart('image/png', Uint8List(0)),
      ]);
      expect(content.role, 'user');
      expect(content.parts[0], isA<TextPart>());
      expect((content.parts[0] as TextPart).text, 'Test');
      expect(content.parts[1], isA<InlineDataPart>());
      expect((content.parts[1] as InlineDataPart).mimeType, 'image/png');
      expect((content.parts[1] as InlineDataPart).bytes.length, 0);
    });

    test('text()', () {
      final content = Content('user', [const TextPart('Test')]);
      expect(content.role, 'user');
      expect(content.parts[0], isA<TextPart>());
    });

    test('data()', () {
      final content = Content('user', [
        InlineDataPart('image/png', Uint8List(0)),
      ]);
      expect(content.parts[0], isA<InlineDataPart>());
    });

    test('inlineData() accepts mediaResolution', () {
      final content = Content.inlineData(
        'image/png',
        Uint8List(0),
        mediaResolution: MediaResolution.high,
      );

      expect(content.toJson(), {
        'role': 'user',
        'parts': [
          {
            'inlineData': {'mimeType': 'image/png', 'data': ''},
            'mediaResolution': {'level': 'MEDIA_RESOLUTION_HIGH'},
          },
        ],
      });
    });

    test('multi()', () {
      final content = Content('user', [
        const TextPart('Test'),
        InlineDataPart('image/png', Uint8List(0)),
      ]);
      expect(content.parts.length, 2);
      expect(content.parts[0], isA<TextPart>());
      expect(content.parts[1], isA<InlineDataPart>());
    });

    test('functionResponse() has role user', () {
      final content = Content.functionResponse('testFunc', {'result': 'ok'});
      expect(content.role, 'user');
      expect(content.parts.length, 1);
      expect(content.parts[0], isA<FunctionResponse>());
      final json = content.toJson();
      expect(json['role'], 'user');
      expect(
        (json['parts']! as List)[0]['functionResponse']['name'],
        'testFunc',
      );
    });

    test('functionResponses() has role user', () {
      final content = Content.functionResponses([
        const FunctionResponse('testFunc1', {'result': 1}),
        const FunctionResponse('testFunc2', {'result': 2}),
      ]);
      expect(content.role, 'user');
      expect(content.parts.length, 2);
      final json = content.toJson();
      expect(json['role'], 'user');
    });

    test('toJson sanitizes legacy function role to user', () {
      final content = Content('function', [
        const FunctionResponse('legacyFunc', {}),
      ]);
      expect(content.role, 'function');
      final json = content.toJson();
      expect(json['role'], 'user');
    });

    test('toJson', () {
      final content = Content('user', [
        const TextPart('Test'),
        InlineDataPart('image/png', Uint8List(0)),
      ]);
      final json = content.toJson();
      expect(json['role'], 'user');
      expect((json['parts']! as List).length, 2);
      expect((json['parts']! as List)[0]['text'], 'Test');
      expect(
        (json['parts']! as List)[1]['inlineData']['mimeType'],
        'image/png',
      );
      expect((json['parts']! as List)[1]['inlineData']['data'].length, 0);
    });

    test('parseContent', () {
      final json = {
        'role': 'user',
        'parts': [
          {'text': 'Hello'},
        ],
      };
      final content = parseContent(json);
      expect(content.role, 'user');
      expect(content.parts.length, 1);
      expect(content.parts[0], isA<TextPart>());
      expect(reason: 'TextPart', (content.parts[0] as TextPart).text, 'Hello');
    });
  });

  group('Part tests', () {
    test('TextPart with isThought and thoughtSignature toJson', () {
      const part = TextPart('Test', isThought: true, thoughtSignature: 'sig');
      expect(part.thoughtSignature, 'sig');
      final json = part.toJson() as Map;
      expect(json['text'], 'Test');
      expect(json['thought'], true);
      expect(json['thoughtSignature'], 'sig');
      expect(json.containsKey('speechMetadata'), false);
    });

    test('TextPart with SpeechMetadata toJson', () {
      const part = TextPart(
        'Hello there!',
        speechMetadata: SpeechMetadata(speaker: 'Alice', style: 'excitedly'),
      );
      expect(part.toJson(), {
        'text': 'Hello there!',
        'speechMetadata': {'speaker': 'Alice', 'style': 'excitedly'},
      });

      const speakerOnlyPart = TextPart(
        'Hi!',
        speechMetadata: SpeechMetadata(speaker: 'Bob'),
      );
      expect(speakerOnlyPart.toJson(), {
        'text': 'Hi!',
        'speechMetadata': {'speaker': 'Bob'},
      });

      const styleOnlyPart = TextPart(
        'Shh...',
        speechMetadata: SpeechMetadata(style: 'whispering'),
      );
      expect(styleOnlyPart.toJson(), {
        'text': 'Shh...',
        'speechMetadata': {'style': 'whispering'},
      });

      const emptyMetadataPart = TextPart(
        'Plain',
        speechMetadata: SpeechMetadata(),
      );
      expect(emptyMetadataPart.toJson(), {
        'text': 'Plain',
        'speechMetadata': <String, Object?>{},
      });
    });

    test('DataPart with isThought and thoughtSignature toJson', () {
      final part = InlineDataPart(
        'image/png',
        Uint8List(0),
        isThought: true,
        thoughtSignature: 'sig',
      );
      expect(part.thoughtSignature, 'sig');
      final json = part.toJson() as Map;
      final inlineData = json['inlineData'] as Map;
      expect(inlineData['mimeType'], 'image/png');
      expect(inlineData['data'], '');
      expect(json.containsKey('willContinue'), false);
      expect(json['thought'], true);
      expect(json['thoughtSignature'], 'sig');
    });

    test('DataPart with false willContinue toJson', () {
      final part = InlineDataPart(
        'image/png',
        Uint8List(0),
        willContinue: false,
      );
      final json = part.toJson() as Map;
      final inlineData = json['inlineData'] as Map;
      expect(inlineData['mimeType'], 'image/png');
      expect(inlineData['data'], '');
      expect(inlineData.containsKey('willContinue'), true);
      expect(inlineData['willContinue'], false);
    });

    test('DataPart with true willContinue toJson', () {
      final part = InlineDataPart(
        'image/png',
        Uint8List(0),
        willContinue: true,
      );
      final json = part.toJson() as Map;
      final inlineData = json['inlineData'] as Map;
      expect(inlineData['mimeType'], 'image/png');
      expect(inlineData['data'], '');
      expect(inlineData.containsKey('willContinue'), true);
      expect(inlineData['willContinue'], true);
    });

    test('InlineDataPart serializes mediaResolution', () {
      final part = InlineDataPart(
        'image/png',
        Uint8List(0),
        mediaResolution: MediaResolution.ultraHigh,
      );

      expect(part.toJson(), {
        'inlineData': {'mimeType': 'image/png', 'data': ''},
        'mediaResolution': {'level': 'MEDIA_RESOLUTION_ULTRA_HIGH'},
      });
    });

    test('FunctionCall with isThought and thoughtSignature toJson', () {
      const part = FunctionCall(
        'myFunction',
        {
          'arguments': [
            {'text': 'Test'},
          ],
        },
        id: 'myFunctionId',
        isThought: true,
        thoughtSignature: 'sig',
      );
      expect(part.thoughtSignature, 'sig');
      final json = part.toJson() as Map;
      final functionCall = json['functionCall'] as Map;
      expect(functionCall['name'], 'myFunction');
      final args = functionCall['args'] as Map;
      expect(args.length, 1);
      final arguments = args['arguments'] as List;
      expect(arguments.length, 1);
      final text = arguments[0] as Map;
      expect(text['text'], 'Test');
      expect(functionCall['id'], 'myFunctionId');
      expect(json['thought'], true);
      expect(json['thoughtSignature'], 'sig');
    });

    test('FunctionResponse with isThought', () {
      final part = FunctionResponse(
        'myFunction',
        {
          'inlineData': {
            'mimeType': 'application/octet-stream',
            'data': Uint8List(0),
          },
        },
        id: 'myFunctionId',
        isThought: true,
      );
      final json = part.toJson() as Map;
      final functionResponse = json['functionResponse'] as Map;
      expect(functionResponse['name'], 'myFunction');
      final response = functionResponse['response'] as Map;
      final inlineData = response['inlineData'] as Map;
      expect(inlineData['mimeType'], 'application/octet-stream');
      expect(inlineData['data'], Uint8List(0));
      expect(functionResponse['id'], 'myFunctionId');
      expect(functionResponse.containsKey('scheduling'), isFalse);
      expect(json['thought'], true);
    });

    test(
      'FunctionResponseScheduling.toJson() returns expected wire strings',
      () {
        expect(FunctionResponseScheduling.silent.toJson(), 'SILENT');
        expect(FunctionResponseScheduling.whenIdle.toJson(), 'WHEN_IDLE');
        expect(FunctionResponseScheduling.interrupt.toJson(), 'INTERRUPT');
      },
    );

    test('FunctionResponse omits scheduling when null', () {
      const part = FunctionResponse('get_weather', {
        'forecast': 'Sunny',
      }, id: 'call_1');
      expect(part.scheduling, isNull);
      final json = part.toJson() as Map<String, Object?>;
      final functionResponse =
          json['functionResponse']! as Map<String, Object?>;
      expect(functionResponse, {
        'name': 'get_weather',
        'response': {'forecast': 'Sunny'},
        'id': 'call_1',
      });
      expect(functionResponse.containsKey('scheduling'), isFalse);
    });

    test('FunctionResponse serializes scheduling when set', () {
      for (final entry in {
        FunctionResponseScheduling.silent: 'SILENT',
        FunctionResponseScheduling.whenIdle: 'WHEN_IDLE',
        FunctionResponseScheduling.interrupt: 'INTERRUPT',
      }.entries) {
        final part = FunctionResponse(
          'get_weather',
          {'forecast': 'Sunny'},
          id: 'call_1',
          scheduling: entry.key,
        );
        expect(part.scheduling, entry.key);
        final json = part.toJson() as Map<String, Object?>;
        expect(json, {
          'functionResponse': {
            'name': 'get_weather',
            'response': {'forecast': 'Sunny'},
            'id': 'call_1',
            'scheduling': entry.value,
          },
        });
      }

      const withoutId = FunctionResponse('get_weather', {
        'forecast': 'Cloudy',
      }, scheduling: FunctionResponseScheduling.silent);
      expect(withoutId.toJson(), {
        'functionResponse': {
          'name': 'get_weather',
          'response': {'forecast': 'Cloudy'},
          'scheduling': 'SILENT',
        },
      });
    });

    test('FileData with isThought and thoughtSignature toJson', () {
      const part = FileData(
        'image/png',
        'gs://bucket-name/path',
        isThought: true,
        thoughtSignature: 'sig',
      );
      expect(part.thoughtSignature, 'sig');
      final json = part.toJson() as Map;
      final fileData = json['file_data'] as Map;
      expect(fileData['mime_type'], 'image/png');
      expect(fileData['file_uri'], 'gs://bucket-name/path');
      expect(json['thought'], true);
      expect(json['thoughtSignature'], 'sig');
    });

    test('FileData serializes mediaResolution', () {
      const part = FileData(
        'image/png',
        'gs://bucket-name/path',
        mediaResolution: MediaResolution.high,
      );

      expect(part.toJson(), {
        'file_data': {
          'mime_type': 'image/png',
          'file_uri': 'gs://bucket-name/path',
        },
        'mediaResolution': {'level': 'MEDIA_RESOLUTION_HIGH'},
      });
    });

    test(
      'public thoughtSignature getter and round-trip across model-signed parts',
      () {
        final parts = <Part>[
          const TextPart('hello', thoughtSignature: 'sig-text'),
          InlineDataPart(
            'image/png',
            Uint8List.fromList([1, 2, 3]),
            thoughtSignature: 'sig-inline',
          ),
          const FileData(
            'image/jpeg',
            'gs://bucket/img.jpg',
            thoughtSignature: 'sig-file',
          ),
          const FunctionCall(
            'lookupWeather',
            {'city': 'MTV'},
            id: 'call-1',
            thoughtSignature: 'sig-fc',
          ),
          ExecutableCodePart(
            language: CodeLanguage.python,
            code: 'print(42)',
            thoughtSignature: 'sig-exec',
          ),
          CodeExecutionResultPart(
            outcome: Outcome.ok,
            output: '42',
            thoughtSignature: 'sig-result',
          ),
        ];

        final expectedSignatures = [
          'sig-text',
          'sig-inline',
          'sig-file',
          'sig-fc',
          'sig-exec',
          'sig-result',
        ];

        for (var i = 0; i < parts.length; i++) {
          final part = parts[i];
          expect(part.thoughtSignature, expectedSignatures[i]);
          final serialized = part.toJson() as Map<String, Object?>;
          expect(serialized['thoughtSignature'], expectedSignatures[i]);
          final roundTripped = parsePart(serialized);
          expect(roundTripped, matchesPart(part));
          expect(roundTripped.thoughtSignature, expectedSignatures[i]);
        }

        const fnResponse = FunctionResponse('lookupWeather', {'temp': 72});
        expect(fnResponse.thoughtSignature, isNull);
        expect(
          (fnResponse.toJson() as Map<String, Object?>).containsKey(
            'thoughtSignature',
          ),
          isFalse,
        );
      },
    );

    test('deprecated forTest constructors preserve thoughtSignature', () {
      // ignore: deprecated_member_use_from_same_package
      const text = TextPart.forTest('hi', thoughtSignature: 'sig-1');
      // ignore: deprecated_member_use_from_same_package
      final inline = InlineDataPart.forTest(
        'image/png',
        Uint8List(0),
        thoughtSignature: 'sig-2',
      );
      // ignore: deprecated_member_use_from_same_package
      const fnCall = FunctionCall.forTest('fn', {}, thoughtSignature: 'sig-3');
      // ignore: deprecated_member_use_from_same_package
      const file = FileData.forTest(
        'image/png',
        'gs://b/p',
        thoughtSignature: 'sig-4',
      );
      expect(text.thoughtSignature, 'sig-1');
      expect(inline.thoughtSignature, 'sig-2');
      expect(fnCall.thoughtSignature, 'sig-3');
      expect(file.thoughtSignature, 'sig-4');
    });

    test(
      'omits null thoughtSignature and passes through empty string on signed parts',
      () {
        List<Part> buildSignedParts(String? signature) => [
          TextPart('hello', thoughtSignature: signature),
          InlineDataPart(
            'image/png',
            Uint8List.fromList([1, 2, 3]),
            thoughtSignature: signature,
          ),
          FileData(
            'image/jpeg',
            'gs://bucket/img.jpg',
            thoughtSignature: signature,
          ),
          FunctionCall(
            'lookupWeather',
            const {'city': 'MTV'},
            id: 'call-1',
            thoughtSignature: signature,
          ),
          ExecutableCodePart(
            language: CodeLanguage.python,
            code: 'print(42)',
            thoughtSignature: signature,
          ),
          CodeExecutionResultPart(
            outcome: Outcome.ok,
            output: '42',
            thoughtSignature: signature,
          ),
        ];

        for (final part in buildSignedParts(null)) {
          expect(part.thoughtSignature, isNull);
          final json = part.toJson() as Map<String, Object?>;
          expect(json.containsKey('thoughtSignature'), isFalse);
          final roundTripped = parsePart(json);
          expect(roundTripped, matchesPart(part));
          expect(roundTripped.thoughtSignature, isNull);
        }

        for (final part in buildSignedParts('')) {
          expect(part.thoughtSignature, '');
          final json = part.toJson() as Map<String, Object?>;
          expect(json.containsKey('thoughtSignature'), isTrue);
          expect(json['thoughtSignature'], '');
          final roundTripped = parsePart(json);
          expect(roundTripped, matchesPart(part));
          expect(roundTripped.thoughtSignature, '');
        }
      },
    );

    test(
      'constructs all model-signed parts with thoughtSignature through the public API',
      () {
        final parts = <public_api.Part>[
          const public_api.TextPart('hello', thoughtSignature: 'sig-text'),
          public_api.InlineDataPart(
            'image/png',
            Uint8List.fromList([1, 2, 3]),
            thoughtSignature: 'sig-inline',
          ),
          const public_api.FileData(
            'image/jpeg',
            'gs://bucket/img.jpg',
            thoughtSignature: 'sig-file',
          ),
          const public_api.FunctionCall(
            'lookupWeather',
            {'city': 'MTV'},
            id: 'call-1',
            thoughtSignature: 'sig-call',
          ),
          public_api.ExecutableCodePart(
            language: public_api.CodeLanguage.python,
            code: 'print(42)',
            thoughtSignature: 'sig-code',
          ),
          public_api.CodeExecutionResultPart(
            outcome: public_api.Outcome.ok,
            output: '42',
            thoughtSignature: 'sig-result',
          ),
        ];

        expect(parts.map((part) => part.thoughtSignature).toList(), [
          'sig-text',
          'sig-inline',
          'sig-file',
          'sig-call',
          'sig-code',
          'sig-result',
        ]);
      },
    );
  });

  group('parsePart', () {
    test('parses explicit null thoughtSignature as null', () {
      final part = parsePart({'text': 'hello', 'thoughtSignature': null});
      expect(part, matchesPart(const TextPart('hello')));
      expect(part.thoughtSignature, isNull);
    });

    test('parses TextPart correctly', () {
      final json = {'text': 'Hello, world!'};
      final result = parsePart(json);
      expect(result, isA<TextPart>());
      final textPart = result as TextPart;
      expect(textPart.text, 'Hello, world!');
      expect(textPart.speechMetadata, isNull);
    });

    test('parses TextPart with SpeechMetadata correctly', () {
      final json = {
        'text': 'Hello there!',
        'speechMetadata': {'speaker': 'Alice', 'style': 'excitedly'},
      };
      final result = parsePart(json);
      expect(result, isA<TextPart>());
      final textPart = result as TextPart;
      expect(textPart.text, 'Hello there!');
      expect(
        textPart.speechMetadata,
        matchesSpeechMetadata(
          const SpeechMetadata(speaker: 'Alice', style: 'excitedly'),
        ),
      );
    });

    test('parses TextPart with partial SpeechMetadata correctly', () {
      final speakerOnlyJson = {
        'text': 'Hi!',
        'speechMetadata': {'speaker': 'Bob'},
      };
      final speakerOnlyResult = parsePart(speakerOnlyJson) as TextPart;
      expect(speakerOnlyResult.text, 'Hi!');
      expect(
        speakerOnlyResult.speechMetadata,
        matchesSpeechMetadata(const SpeechMetadata(speaker: 'Bob')),
      );

      final styleOnlyJson = {
        'text': 'Shh...',
        'speechMetadata': {'style': 'whispering'},
      };
      final styleOnlyResult = parsePart(styleOnlyJson) as TextPart;
      expect(styleOnlyResult.text, 'Shh...');
      expect(
        styleOnlyResult.speechMetadata,
        matchesSpeechMetadata(const SpeechMetadata(style: 'whispering')),
      );
    });

    test('parses FunctionCall correctly', () {
      final json = {
        'functionCall': {
          'name': 'myFunction',
          'args': {'arg1': 1, 'arg2': 'value'},
          'id': '123',
        },
      };
      final result = parsePart(json);
      expect(result, isA<FunctionCall>());
      final functionCall = result as FunctionCall;
      expect(functionCall.name, 'myFunction');
      expect(functionCall.args, {'arg1': 1, 'arg2': 'value'});
      expect(functionCall.id, '123');
    });

    test('parses FileData correctly', () {
      final json = {
        'file_data': {
          'file_uri': 'file:///path/to/file.txt',
          'mime_type': 'text/plain',
        },
      };
      final result = parsePart(json);
      expect(result, isA<FileData>());
      final fileData = result as FileData;
      expect(fileData.fileUri, 'file:///path/to/file.txt');
      expect(fileData.mimeType, 'text/plain');
    });

    test('parses camelCase fileData correctly', () {
      final json = {
        'fileData': {
          'fileUri': 'gs://bucket/image.png',
          'mimeType': 'image/png',
        },
      };
      final result = parsePart(json);
      expect(result, isA<FileData>());
      final fileData = result as FileData;
      expect(fileData.fileUri, 'gs://bucket/image.png');
      expect(fileData.mimeType, 'image/png');
      expect(fileData.isThought, false);
      expect((fileData.toJson() as Map).containsKey('thoughtSignature'), false);
    });

    test('parses camelCase fileData with thought and thoughtSignature', () {
      final json = {
        'thought': true,
        'thoughtSignature': 'sig',
        'fileData': {
          'fileUri': 'gs://bucket/image.png',
          'mimeType': 'image/png',
        },
      };
      final result = parsePart(json);
      expect(result, isA<FileData>());
      final fileData = result as FileData;
      expect(fileData.fileUri, 'gs://bucket/image.png');
      expect(fileData.mimeType, 'image/png');
      expect(fileData.isThought, true);
      expect((fileData.toJson() as Map)['thoughtSignature'], 'sig');
    });

    test('parses camelCase fileData with mediaResolution', () {
      final json = {
        'fileData': {
          'fileUri': 'gs://bucket/image.png',
          'mimeType': 'image/png',
        },
        'mediaResolution': {'level': 'MEDIA_RESOLUTION_HIGH'},
      };
      final result = parsePart(json);
      expect(result, isA<FileData>());
      expect((result as FileData).mediaResolution, MediaResolution.high);
    });

    test('parses InlineDataPart correctly', () {
      final json = {
        'inlineData': {
          'mimeType': 'image/png',
          'data': base64Encode([1, 2, 3]),
          'willContinue': true,
        },
      };
      final result = parsePart(json);
      expect(result, isA<InlineDataPart>());
      final inlineData = result as InlineDataPart;
      expect(inlineData.mimeType, 'image/png');
      expect(inlineData.bytes, [1, 2, 3]);
      expect(inlineData.willContinue, true);
    });

    test('parses InlineDataPart with false willContinue', () {
      final json = {
        'inlineData': {
          'mimeType': 'image/png',
          'data': base64Encode([1, 2, 3]),
          'willContinue': false,
        },
      };
      final result = parsePart(json);
      expect(result, isA<InlineDataPart>());
      final inlineData = result as InlineDataPart;
      expect(inlineData.mimeType, 'image/png');
      expect(inlineData.bytes, [1, 2, 3]);
      expect(inlineData.willContinue, false);
    });

    test('parses InlineDataPart without willContinue', () {
      final json = {
        'inlineData': {
          'mimeType': 'image/png',
          'data': base64Encode([1, 2, 3]),
        },
      };
      final result = parsePart(json);
      expect(result, isA<InlineDataPart>());
      final inlineData = result as InlineDataPart;
      expect(inlineData.mimeType, 'image/png');
      expect(inlineData.bytes, [1, 2, 3]);
      expect(inlineData.willContinue, null);
    });

    test('returns UnknownPart for functionResponse', () {
      final json = {
        'functionResponse': {'name': 'test', 'response': {}},
      };
      final result = parsePart(json);
      expect(result, isA<UnknownPart>());
      final unknownPart = result as UnknownPart;
      expect(unknownPart.data, json);
    });

    test('returns UnknownPart for invalid JSON', () {
      final json = {'invalid': 'data'};
      final result = parsePart(json);
      expect(result, isA<UnknownPart>());
      final unknownPart = result as UnknownPart;
      expect(unknownPart.data, json);
    });

    test('returns UnknownPart for null input', () {
      final result = parsePart(null);
      expect(result, isA<UnknownPart>());
      final unknownPart = result as UnknownPart;
      expect(unknownPart.data, {'unhandled': null});
    });

    test('returns UnknownPart for empty map', () {
      final result = parsePart({});
      expect(result, isA<UnknownPart>());
      final unknownPart = result as UnknownPart;
      expect(unknownPart.data, {'unhandled': {}});
    });

    test('parses a code execution result that omits output', () {
      final result = parsePart({
        'thought': true,
        'thoughtSignature': 'sig',
        'codeExecutionResult': {'outcome': 'OUTCOME_OK'},
      });
      expect(result, isA<CodeExecutionResultPart>());
      final part = result as CodeExecutionResultPart;
      expect(part.outcome, Outcome.ok);
      expect(part.output, isEmpty);
      expect(part.isThought, true);
      final json = part.toJson() as Map;
      expect(json['thoughtSignature'], 'sig');
      expect(json['codeExecutionResult'], {
        'outcome': 'OUTCOME_OK',
        'output': '',
      });
    });

    test('parses a null code execution output as an empty string', () {
      final result =
          parsePart({
                'codeExecutionResult': {
                  'outcome': 'OUTCOME_FAILED',
                  'output': null,
                },
              })
              as CodeExecutionResultPart;
      expect(result.outcome, Outcome.failed);
      expect(result.output, isEmpty);
    });

    test('parses a code execution result that includes output', () {
      final result =
          parsePart({
                'codeExecutionResult': {
                  'outcome': 'OUTCOME_OK',
                  'output': 'hello world',
                },
              })
              as CodeExecutionResultPart;
      expect(result.outcome, Outcome.ok);
      expect(result.output, 'hello world');
    });

    test('throws when a code execution result has no outcome', () {
      expect(
        () => parsePart({
          'codeExecutionResult': {'output': 'hello world'},
        }),
        throwsA(isA<FirebaseAISdkException>()),
      );
    });

    test('throws when a code execution output is not a string', () {
      expect(
        () => parsePart({
          'codeExecutionResult': {'outcome': 'OUTCOME_OK', 'output': 1},
        }),
        throwsA(isA<FirebaseAISdkException>()),
      );
    });
  });
}
