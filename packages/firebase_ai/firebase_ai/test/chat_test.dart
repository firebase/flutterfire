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

import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_ai/src/base_model.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mock.dart';
import 'utils/matchers.dart';
import 'utils/stub_client.dart';

void main() {
  setupFirebaseVertexAIMocks();
  // ignore: unused_local_variable
  late FirebaseApp app;

  group('Chat', () {
    const defaultModelName = 'some-model';
    setUpAll(() async {
      // Initialize Firebase
      app = await Firebase.initializeApp();
    });

    (ClientController, GenerativeModel) createModel([
      String modelName = defaultModelName,
    ]) {
      final client = ClientController();
      final model = createModelWithClient(
        app: app,
        useAgentPlatform: true,
        model: modelName,
        client: client.client,
        location: 'us-central1',
      );
      return (client, model);
    }

    test('includes chat history in prompt', () async {
      final (client, model) = createModel('models/$defaultModelName');
      final chat = model.startChat(
        history: [
          Content.text('Hi!'),
          Content.model([const TextPart('Hello, how can I help you today?')]),
        ],
      );
      const prompt = 'Some prompt';
      final response = await client.checkRequest(
        () => chat.sendMessage(Content.text(prompt)),
        verifyRequest: (_, request) {
          final contents = request['contents'];
          expect(contents, hasLength(3));
        },
        response: arbitraryGenerateContentResponse,
      );
      expect(
        chat.history.last,
        matchesContent(response.candidates.first.content),
      );
    });

    test('forwards safety settings', () async {
      final (client, model) = createModel('models/$defaultModelName');
      final chat = model.startChat(
        safetySettings: [
          SafetySetting(
            HarmCategory.dangerousContent,
            HarmBlockThreshold.high,
            HarmBlockMethod.severity,
          ),
        ],
      );
      const prompt = 'Some prompt';
      await client.checkRequest(
        () => chat.sendMessage(Content.text(prompt)),
        verifyRequest: (_, request) {
          expect(request['safetySettings'], [
            {
              'category': 'HARM_CATEGORY_DANGEROUS_CONTENT',
              'threshold': 'BLOCK_ONLY_HIGH',
              'method': 'SEVERITY',
            },
          ]);
        },
        response: arbitraryGenerateContentResponse,
      );
    });

    test('forwards safety settings and config when streaming', () async {
      final (client, model) = createModel('models/$defaultModelName');
      final chat = model.startChat(
        safetySettings: [
          SafetySetting(
            HarmCategory.dangerousContent,
            HarmBlockThreshold.high,
            HarmBlockMethod.probability,
          ),
        ],
        generationConfig: GenerationConfig(stopSequences: ['a']),
      );
      const prompt = 'Some prompt';
      final responses = await client.checkStreamRequest(
        () async => chat.sendMessageStream(Content.text(prompt)),
        verifyRequest: (_, request) {
          expect(request['safetySettings'], [
            {
              'category': 'HARM_CATEGORY_DANGEROUS_CONTENT',
              'threshold': 'BLOCK_ONLY_HIGH',
              'method': 'PROBABILITY',
            },
          ]);
        },
        responses: [arbitraryGenerateContentResponse],
      );
      await responses.drain<void>();
    });

    test('ignores a blocked prompt when streaming', () async {
      final (client, model) = createModel('models/$defaultModelName');
      final chat = model.startChat();
      final responses = await client.checkStreamRequest(
        () async => chat.sendMessageStream(Content.text('Some prompt')),
        verifyRequest: (_, __) {},
        responses: [
          {
            'promptFeedback': {'blockReason': 'SAFETY', 'safetyRatings': []},
          },
        ],
      );
      final received = await responses.toList();

      expect(received, hasLength(1));
      expect(received.single.candidates, isEmpty);
      expect(received.single.promptFeedback?.blockReason, BlockReason.safety);
      expect(chat.history, isEmpty);
    });

    test('skips streamed chunks without a candidate in history', () async {
      final (client, model) = createModel('models/$defaultModelName');
      final chat = model.startChat();
      final responses = await client.checkStreamRequest(
        () async => chat.sendMessageStream(Content.text('Some prompt')),
        verifyRequest: (_, __) {},
        responses: [
          {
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
          },
          {
            'usageMetadata': {
              'promptTokenCount': 2,
              'candidatesTokenCount': 2,
              'totalTokenCount': 4,
            },
          },
        ],
      );
      await responses.drain<void>();

      expect(chat.history, hasLength(2));
      expect(
        chat.history.last,
        matchesContent(Content.model([const TextPart('Some response')])),
      );
    });

    test('completes without an error when the stream is empty', () async {
      final (client, model) = createModel('models/$defaultModelName');
      final chat = model.startChat();
      final responses = await client.checkStreamRequest(
        () async => chat.sendMessageStream(Content.text('Some prompt')),
        verifyRequest: (_, __) {},
        responses: [],
      );

      expect(await responses.toList(), isEmpty);
      expect(chat.history, isEmpty);
    });

    test('forwards generation config', () async {
      final (client, model) = createModel('models/$defaultModelName');
      final chat = model.startChat(
        generationConfig: GenerationConfig(stopSequences: ['a']),
      );
      const prompt = 'Some prompt';
      await client.checkRequest(
        () => chat.sendMessage(Content.text(prompt)),
        verifyRequest: (_, request) {
          expect(request['generationConfig'], {
            'stopSequences': ['a'],
          });
        },
        response: arbitraryGenerateContentResponse,
      );
    });

    test(
      'does not combine streamed TextParts with SpeechMetadata in history',
      () async {
        final (client, model) = createModel('models/$defaultModelName');
        final chat = model.startChat();
        final responses = await client.checkStreamRequest(
          () async => chat.sendMessageStream(Content.text('Generate dialogue')),
          verifyRequest: (_, __) {},
          responses: [
            {
              'candidates': [
                {
                  'content': {
                    'role': 'model',
                    'parts': [
                      {'text': 'Hello'},
                    ],
                  },
                },
              ],
            },
            {
              'candidates': [
                {
                  'content': {
                    'role': 'model',
                    'parts': [
                      {'text': ' world!'},
                    ],
                  },
                },
              ],
            },
            {
              'candidates': [
                {
                  'content': {
                    'role': 'model',
                    'parts': [
                      {
                        'text': 'How are you?',
                        'speechMetadata': {
                          'speaker': 'Alice',
                          'style': 'excitedly',
                        },
                      },
                    ],
                  },
                },
              ],
            },
            {
              'candidates': [
                {
                  'content': {
                    'role': 'model',
                    'parts': [
                      {'text': 'Goodbye'},
                    ],
                  },
                },
              ],
            },
            {
              'candidates': [
                {
                  'content': {
                    'role': 'model',
                    'parts': [
                      {'text': ' now.'},
                    ],
                  },
                },
              ],
            },
          ],
        );
        await responses.drain<void>();

        expect(chat.history, hasLength(2));
        expect(
          chat.history.last,
          matchesContent(
            Content.model([
              const TextPart('Hello world!'),
              const TextPart(
                'How are you?',
                speechMetadata: SpeechMetadata(
                  speaker: 'Alice',
                  style: 'excitedly',
                ),
              ),
              const TextPart('Goodbye now.'),
            ]),
          ),
        );
      },
    );

    for (final stream in [false, true]) {
      test('auto function responses keep the function call ids '
          '(stream: $stream)', () async {
        final client = ClientController();
        final model = createModelWithClient(
          app: app,
          useAgentPlatform: true,
          model: defaultModelName,
          client: client.client,
          location: 'us-central1',
          tools: [
            Tool.functionDeclarations([
              AutoFunctionDeclaration(
                name: 'getValue',
                description: 'Returns a value.',
                parameters: {},
                callable: (args) async => {'value': 42},
              ),
            ]),
          ],
        );
        final chat = model.startChat();
        final functionCalls = <String, Object?>{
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
        };
        final message = Content.text('Call getValue twice.');
        List<Object?>? sentIds;
        void verifyFollowUp(Uri _, Map<String, Object?> request) {
          if (request case {'contents': [..., {'parts': final List parts}]}) {
            sentIds = [
              for (final part in parts)
                if (part case {'functionResponse': {'id': final id}}) id,
            ];
          }
        }

        if (stream) {
          await client.checkStreamRequest(
            () => client.checkStreamRequest(
              () => chat.sendMessageStream(message).drain<void>(),
              responses: [arbitraryGenerateContentResponse],
              verifyRequest: verifyFollowUp,
            ),
            responses: [functionCalls],
          );
        } else {
          await client.checkRequest(
            () => client.checkRequest(
              () => chat.sendMessage(message),
              response: arbitraryGenerateContentResponse,
              verifyRequest: verifyFollowUp,
            ),
            response: functionCalls,
          );
        }

        expect(sentIds, ['call-1', 'call-2']);
      });
    }
  });
}
