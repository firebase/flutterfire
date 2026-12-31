// Copyright 2025 Google LLC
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

import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_ai/src/base_model.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'mock.dart';

// A response for generateContent and generateContentStream.
final _arbitraryGenerateContentResponse = {
  'candidates': [
    {
      'content': {
        'role': 'model',
        'parts': [
          {'text': 'Some response'},
        ],
      },
    },
  ],
};

void main() {
  setupFirebaseVertexAIMocks();
  late FirebaseApp app;
  setUpAll(() async {
    app = await Firebase.initializeApp();
  });

  group('TemplateGenerativeModel', () {
    const templateId = 'my-template';
    const location = 'us-central1';

    TemplateGenerativeModel createModel(
      http.Client client, {
      bool useAgentPlatform = true,
    }) {
      // ignore: invalid_use_of_internal_member
      return createTestTemplateGenerativeModel(
        app: app,
        location: location,
        useAgentPlatform: useAgentPlatform,
        client: client,
      );
    }

    test('generateContent can make successful request', () async {
      final mockHttp = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, Object?>;
        expect(
          request.url.path,
          endsWith('/templates/$templateId:templateGenerateContent'),
        );
        expect(body['inputs'], {'prompt': 'Some prompt'});
        return http.Response(
          jsonEncode(_arbitraryGenerateContentResponse),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final model = createModel(mockHttp);
      final response = await model.generateContent(
        templateId,
        inputs: {'prompt': 'Some prompt'},
      );
      expect(response.text, 'Some response');
    });

    test('generateContent serializes inline image inputs', () async {
      final mockHttp = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, Object?>;
        expect(body['inputs'], {
          'screenshot': {
            'isInline': true,
            'mimeType': 'image/jpeg',
            'contents': base64Encode([1, 2, 3]),
          },
        });
        return http.Response(
          jsonEncode(_arbitraryGenerateContentResponse),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final model = createModel(mockHttp);
      final response = await model.generateContent(
        templateId,
        inputs: {
          'screenshot': InlineDataPart(
            'image/jpeg',
            Uint8List.fromList([1, 2, 3]),
          ),
        },
      );
      expect(response.text, 'Some response');
    });

    test(
      'generateContent with TemplateToolConfig passes retrievalConfig',
      () async {
        final mockHttp = MockClient((request) async {
          final body = jsonDecode(request.body) as Map<String, Object?>;
          expect(
            request.url.path,
            endsWith('/templates/$templateId:templateGenerateContent'),
          );
          expect(body['inputs'], {'prompt': 'Some prompt'});
          expect(body['toolConfig'], {
            'retrievalConfig': {
              'latLng': {'latitude': 1.0, 'longitude': 2.0},
              'languageCode': 'en',
            },
          });
          return http.Response(
            jsonEncode(_arbitraryGenerateContentResponse),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final model = createModel(mockHttp);
        final response = await model.generateContent(
          templateId,
          inputs: {'prompt': 'Some prompt'},
          toolConfig: TemplateToolConfig(
            retrievalConfig: RetrievalConfig(
              latLng: LatLng(latitude: 1, longitude: 2),
              languageCode: 'en',
            ),
          ),
        );
        expect(response.text, 'Some response');
      },
    );

    test('generateContentStream can make successful request', () async {
      final mockHttp = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, Object?>;
        expect(
          request.url.path,
          endsWith('/templates/$templateId:templateStreamGenerateContent'),
        );
        expect(body['inputs'], {'prompt': 'Some prompt'});
        final responsePayload = jsonEncode(_arbitraryGenerateContentResponse);
        final stream = Stream.value(utf8.encode('data: $responsePayload'));
        final streamedResponse = http.StreamedResponse(
          stream,
          200,
          headers: {'content-type': 'application/json'},
        );
        return http.Response.fromStream(streamedResponse);
      });

      final model = createModel(mockHttp);
      final responseStream = model.generateContentStream(
        templateId,
        inputs: {'prompt': 'Some prompt'},
      );
      final response = await responseStream.first;
      expect(response.text, 'Some response');
    });

    test(
      'generateContentStream with TemplateToolConfig passes retrievalConfig',
      () async {
        final mockHttp = MockClient((request) async {
          final body = jsonDecode(request.body) as Map<String, Object?>;
          expect(
            request.url.path,
            endsWith('/templates/$templateId:templateStreamGenerateContent'),
          );
          expect(body['inputs'], {'prompt': 'Some prompt'});
          expect(body['toolConfig'], {
            'retrievalConfig': {
              'latLng': {'latitude': 1.0, 'longitude': 2.0},
              'languageCode': 'en',
            },
          });
          final responsePayload = jsonEncode(_arbitraryGenerateContentResponse);
          final stream = Stream.value(utf8.encode('data: $responsePayload'));
          final streamedResponse = http.StreamedResponse(
            stream,
            200,
            headers: {'content-type': 'application/json'},
          );
          return http.Response.fromStream(streamedResponse);
        });

        final model = createModel(mockHttp);
        final responseStream = model.generateContentStream(
          templateId,
          inputs: {'prompt': 'Some prompt'},
          toolConfig: TemplateToolConfig(
            retrievalConfig: RetrievalConfig(
              latLng: LatLng(latitude: 1, longitude: 2),
              languageCode: 'en',
            ),
          ),
        );
        final response = await responseStream.first;
        expect(response.text, 'Some response');
      },
    );

    test(
      'sendMessage retains auto-executed function turns in history',
      () async {
        var requestCount = 0;
        final mockHttp = MockClient((request) async {
          requestCount++;
          final body = requestCount == 1
              ? {
                  'candidates': [
                    {
                      'content': {
                        'role': 'model',
                        'parts': [
                          {
                            'functionCall': {'name': 'getValue', 'args': {}},
                          },
                        ],
                      },
                    },
                  ],
                }
              : _arbitraryGenerateContentResponse;
          return http.Response(
            jsonEncode(body),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final model = createModel(mockHttp);
        final chat = model.startChat(
          templateId,
          inputs: {'prompt': 'Some prompt'},
          tools: [
            TemplateTool.functionDeclarations([
              TemplateAutoFunctionDeclaration(
                name: 'getValue',
                callable: (args) async => {'value': 42},
              ),
            ]),
          ],
        );

        await chat.sendMessage(Content.text('Call getValue.'));

        final history = chat.history.toList();
        expect(history, hasLength(4));
        expect(
          history[0].parts.whereType<TextPart>().single.text,
          'Call getValue.',
        );
        expect(
          history[1].parts.whereType<FunctionCall>().single.name,
          'getValue',
        );
        expect(
          history[2].parts.whereType<FunctionResponse>().single.name,
          'getValue',
        );
        expect(
          history[3].parts.whereType<TextPart>().single.text,
          'Some response',
        );
      },
    );
    http.Client streamingClient(List<Map<String, Object?>> chunks) {
      return MockClient((request) async {
        final payload = chunks
            .map((chunk) => 'data: ${jsonEncode(chunk)}\n\n')
            .join();
        return http.Response.fromStream(
          http.StreamedResponse(
            Stream.value(utf8.encode(payload)),
            200,
            headers: {'content-type': 'text/event-stream'},
          ),
        );
      });
    }

    test('chat ignores a blocked prompt when streaming', () async {
      final model = createModel(
        streamingClient([
          {
            'promptFeedback': {'blockReason': 'SAFETY', 'safetyRatings': []},
          },
        ]),
      );
      final chat = model.startChat(
        templateId,
        inputs: {'prompt': 'Some prompt'},
      );

      final received = await chat
          .sendMessageStream(Content.text('Some prompt'))
          .toList();

      expect(received, hasLength(1));
      expect(received.single.candidates, isEmpty);
      expect(chat.history, isEmpty);
    });

    test('chat skips streamed chunks without a candidate in history', () async {
      final model = createModel(
        streamingClient([
          _arbitraryGenerateContentResponse,
          {
            'usageMetadata': {
              'promptTokenCount': 2,
              'candidatesTokenCount': 2,
              'totalTokenCount': 4,
            },
          },
        ]),
      );
      final chat = model.startChat(
        templateId,
        inputs: {'prompt': 'Some prompt'},
      );

      await chat.sendMessageStream(Content.text('Some prompt')).drain<void>();

      final history = chat.history.toList();
      expect(history, hasLength(2));
      expect(history[0].parts.whereType<TextPart>().single.text, 'Some prompt');
      expect(
        history[1].parts.whereType<TextPart>().single.text,
        'Some response',
      );
    });

    for (final stream in [false, true]) {
      test('auto function responses keep the function call ids '
          '(stream: $stream)', () async {
        var requestCount = 0;
        final mockHttp = MockClient((request) async {
          requestCount++;
          final body = jsonEncode(
            requestCount == 1
                ? {
                    'candidates': [
                      {
                        'content': {
                          'role': 'model',
                          'parts': [
                            for (final id in ['call-1', 'call-2'])
                              {
                                'functionCall': {
                                  'id': id,
                                  'name': 'getValue',
                                  'args': <String, Object?>{},
                                },
                              },
                          ],
                        },
                      },
                    ],
                  }
                : _arbitraryGenerateContentResponse,
          );
          return http.Response(
            stream ? 'data: $body' : body,
            200,
            headers: {'content-type': 'application/json'},
          );
        });
        final chat = createModel(mockHttp).startChat(
          templateId,
          inputs: {'prompt': 'Some prompt'},
          tools: [
            TemplateTool.functionDeclarations([
              TemplateAutoFunctionDeclaration(
                name: 'getValue',
                callable: (args) async => {'value': 42},
              ),
            ]),
          ],
        );
        final message = Content.text('Call getValue twice.');

        if (stream) {
          await chat.sendMessageStream(message).drain<void>();
        } else {
          await chat.sendMessage(message);
        }

        expect(
          chat.history
              .expand((content) => content.parts)
              .whereType<FunctionResponse>()
              .map((response) => response.id),
          ['call-1', 'call-2'],
        );
      });
    }
  });
}
