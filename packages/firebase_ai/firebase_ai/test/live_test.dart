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

import 'package:firebase_ai/firebase_ai.dart' as public_api;
import 'package:firebase_ai/src/api.dart';
import 'package:firebase_ai/src/content.dart';
import 'package:firebase_ai/src/error.dart';
import 'package:firebase_ai/src/live_api.dart';
import 'package:firebase_ai/src/speech_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LiveAPI Tests', () {
    test('setup completion can be identified through the public API', () {
      final public_api.LiveServerResponse response = parseServerResponse({
        'setupComplete': {},
      });

      expect(response.message, isA<public_api.LiveServerSetupComplete>());
    });

    test('SpeechConfig toJson() returns correct JSON', () {
      final speechConfigWithVoice = SpeechConfig(voiceName: 'Aoede');
      expect(speechConfigWithVoice.toJson(), {
        'voice_config': {
          'prebuilt_voice_config': {'voice_name': 'Aoede'},
        },
      });

      final speechConfigWithoutVoice = SpeechConfig();
      expect(speechConfigWithoutVoice.toJson(), {});
    });

    test('SpeechConfig with languageCode toJson() returns correct JSON', () {
      final speechConfigWithLanguage = SpeechConfig(
        voiceName: 'Aoede',
        languageCode: 'en-US',
      );
      expect(speechConfigWithLanguage.toJson(), {
        'voice_config': {
          'prebuilt_voice_config': {'voice_name': 'Aoede'},
        },
        'language_code': 'en-US',
      });

      final speechConfigLanguageOnly = SpeechConfig(languageCode: 'fr-FR');
      expect(speechConfigLanguageOnly.toJson(), {'language_code': 'fr-FR'});
    });

    test('SpeechConfig.multiSpeaker toJson() returns correct JSON', () {
      final multiSpeechConfig = SpeechConfig.multiSpeaker(
        multiSpeakerVoiceConfig: MultiSpeakerVoiceConfig(
          speakerVoiceConfigs: [
            SpeakerVoiceConfig(speaker: 'Joe', voiceName: 'Kore'),
            SpeakerVoiceConfig(speaker: 'Jane', voiceName: 'Puck'),
          ],
        ),
        languageCode: 'en-US',
      );

      expect(multiSpeechConfig.toJson(), {
        'multi_speaker_voice_config': {
          'speaker_voice_configs': [
            {
              'speaker': 'Joe',
              'voice_config': {
                'prebuilt_voice_config': {'voice_name': 'Kore'},
              },
            },
            {
              'speaker': 'Jane',
              'voice_config': {
                'prebuilt_voice_config': {'voice_name': 'Puck'},
              },
            },
          ],
        },
        'language_code': 'en-US',
      });
    });

    test('SpeechMetadata toJson() returns correct JSON', () {
      const metadataFull = SpeechMetadata(speaker: 'Alice', style: 'excitedly');
      expect(metadataFull.toJson(), {'speaker': 'Alice', 'style': 'excitedly'});

      const metadataSpeakerOnly = SpeechMetadata(speaker: 'Bob');
      expect(metadataSpeakerOnly.toJson(), {'speaker': 'Bob'});

      const metadataStyleOnly = SpeechMetadata(style: 'whispering');
      expect(metadataStyleOnly.toJson(), {'style': 'whispering'});

      const metadataEmpty = SpeechMetadata();
      expect(metadataEmpty.toJson(), <String, Object?>{});
    });

    test('ResponseModalities enum toJson() returns correct value', () {
      expect(ResponseModalities.text.toJson(), 'TEXT');
      expect(ResponseModalities.image.toJson(), 'IMAGE');
      expect(ResponseModalities.audio.toJson(), 'AUDIO');
    });

    test('LiveGenerationConfig toJson() returns correct JSON', () {
      final liveGenerationConfig = LiveGenerationConfig(
        speechConfig: SpeechConfig(voiceName: 'Charon'),
        responseModalities: [ResponseModalities.text, ResponseModalities.audio],
        maxOutputTokens: 100,
        temperature: 0.8,
        topP: 0.95,
        topK: 40,
        mediaResolution: MediaResolution.low,
      );

      expect(liveGenerationConfig.toJson(), {
        'maxOutputTokens': 100,
        'temperature': 0.8,
        'topP': 0.95,
        'topK': 40,
        'speechConfig': {
          'voice_config': {
            'prebuilt_voice_config': {'voice_name': 'Charon'},
          },
        },
        'responseModalities': ['TEXT', 'AUDIO'],
        'mediaResolution': 'MEDIA_RESOLUTION_LOW',
      });

      final liveGenerationConfigWithoutOptionals = LiveGenerationConfig();
      expect(liveGenerationConfigWithoutOptionals.toJson(), {});
    });

    test(
      'GenerationConfig with SpeechConfig toJson() returns correct JSON',
      () {
        final config = GenerationConfig(
          speechConfig: SpeechConfig(voiceName: 'Aoede', languageCode: 'en-US'),
        );

        expect(config.toJson(), {
          'speechConfig': {
            'voice_config': {
              'prebuilt_voice_config': {'voice_name': 'Aoede'},
            },
            'language_code': 'en-US',
          },
        });

        final multiConfig = GenerationConfig(
          speechConfig: SpeechConfig.multiSpeaker(
            multiSpeakerVoiceConfig: MultiSpeakerVoiceConfig(
              speakerVoiceConfigs: [
                SpeakerVoiceConfig(speaker: 'Joe', voiceName: 'Kore'),
              ],
            ),
          ),
        );

        expect(multiConfig.toJson(), {
          'speechConfig': {
            'multi_speaker_voice_config': {
              'speaker_voice_configs': [
                {
                  'speaker': 'Joe',
                  'voice_config': {
                    'prebuilt_voice_config': {'voice_name': 'Kore'},
                  },
                },
              ],
            },
          },
        });
      },
    );

    test('SessionResumptionConfig toJson() returns correct JSON', () {
      final resumableConfig = SessionResumptionConfig();
      expect(resumableConfig.toJson(), {});

      final resumeConfig = SessionResumptionConfig.resume('some_handle');
      expect(resumeConfig.toJson(), {'handle': 'some_handle'});
    });

    test('LiveServerContent constructor and properties', () {
      final content = Content.text('Hello, world!');
      final message = LiveServerContent(
        modelTurn: content,
        turnComplete: true,
        interrupted: false,
      );
      expect(message.modelTurn, content);
      expect(message.turnComplete, true);
      expect(message.interrupted, false);

      final message2 = LiveServerContent();
      expect(message2.modelTurn, null);
      expect(message2.turnComplete, null);
      expect(message2.interrupted, null);
    });

    test('LiveServerToolCall constructor and properties', () {
      const functionCall = FunctionCall('test', {});
      final message = LiveServerToolCall(functionCalls: [functionCall]);
      expect(message.functionCalls, [functionCall]);

      final message2 = LiveServerToolCall();
      expect(message2.functionCalls, null);
    });

    test('LiveServerToolCallCancellation constructor and properties', () {
      final message = LiveServerToolCallCancellation(functionIds: ['1', '2']);
      expect(message.functionIds, ['1', '2']);

      final message2 = LiveServerToolCallCancellation();
      expect(message2.functionIds, null);
    });

    test('LiveClientContent toJson() returns correct JSON', () {
      final content = Content.text('some test input');
      final message = LiveClientContent(turns: [content], turnComplete: true);
      expect(message.toJson(), {
        'client_content': {
          'turns': [
            {
              'role': 'user',
              'parts': [
                {'text': 'some test input'},
              ],
            },
          ],
          'turn_complete': true,
        },
      });

      final message2 = LiveClientContent();
      expect(message2.toJson(), {
        'client_content': {'turns': null, 'turn_complete': null},
      });
    });

    test('LiveClientToolResponse toJson() returns correct JSON', () {
      const response = FunctionResponse('test', {});
      final message = LiveClientToolResponse(functionResponses: [response]);
      expect(message.toJson(), {
        'toolResponse': {
          'functionResponses': [
            {'name': 'test', 'response': {}},
          ],
        },
      });

      final message2 = LiveClientToolResponse();
      expect(message2.toJson(), {
        'toolResponse': {'functionResponses': null},
      });
    });

    test('parseServerMessage parses serverContent message correctly', () {
      final jsonObject = {
        'serverContent': {
          'modelTurn': {
            'parts': [
              {'text': 'Hello, world!'},
            ],
          },
          'turnComplete': true,
        },
      };
      final response = parseServerResponse(jsonObject);
      expect(response.message, isA<LiveServerContent>());
      final contentMessage = response.message as LiveServerContent;
      expect(contentMessage.turnComplete, true);
      expect(contentMessage.modelTurn, isA<Content>());
    });

    test('parseServerMessage parses toolCall message correctly', () {
      final jsonObject = {
        'toolCall': {
          'functionCalls': [
            {
              'name': 'test1',
              'args': {'foo1': 'bar1'},
            },
            {
              'name': 'test2',
              'args': {'foo2': 'bar2'},
            },
          ],
        },
      };
      final response = parseServerResponse(jsonObject);
      expect(response.message, isA<LiveServerToolCall>());
      final toolCallMessage = response.message as LiveServerToolCall;
      expect(toolCallMessage.functionCalls, isA<List<FunctionCall>>());
    });

    test(
      'parseServerMessage parses toolCallCancellation message correctly',
      () {
        final jsonObject =
            jsonDecode('''
        {
          "toolCallCancellation": {
            "ids": ["1", "2"]
          }
        }
        ''')
                as Map<String, dynamic>;
        final response = parseServerResponse(jsonObject);
        expect(response.message, isA<LiveServerToolCallCancellation>());
        final cancellationMessage =
            response.message as LiveServerToolCallCancellation;
        expect(cancellationMessage.functionIds, ['1', '2']);
      },
    );

    test('parseServerMessage parses setupComplete message correctly', () {
      final jsonObject = {'setupComplete': {}};
      final response = parseServerResponse(jsonObject);
      expect(response.message, isA<LiveServerSetupComplete>());
    });

    test('parseServerMessage parses goAway message correctly', () {
      final jsonObject = {
        'goAway': {'timeLeft': '50s'},
      };
      final response = parseServerResponse(jsonObject);
      expect(response.message, isA<GoingAwayNotice>());
      final goAwayMessage = response.message as GoingAwayNotice;
      expect(goAwayMessage.timeLeft, '50s');
    });

    test('parseServerMessage throws VertexAIException for error message', () {
      final jsonObject = {'error': {}};
      expect(
        () => parseServerResponse(jsonObject),
        throwsA(isA<FirebaseAISdkException>()),
      );
    });

    test(
      'parseServerMessage returns an unknown message for unhandled format',
      () {
        final response = parseServerResponse({'unknown': {}});
        expect(
          response.message,
          isNot(
            anyOf(
              isA<LiveServerContent>(),
              isA<LiveServerToolCall>(),
              isA<LiveServerToolCallCancellation>(),
              isA<LiveServerSetupComplete>(),
              isA<GoingAwayNotice>(),
              isA<SessionResumptionUpdate>(),
              isA<LiveServerVoiceActivity>(),
            ),
          ),
        );
      },
    );

    group('parseServerMessage voiceActivity', () {
      late void Function(String message) previousLog;
      late List<String> logs;

      setUp(() {
        previousLog = liveServerVoiceActivityLog;
        logs = <String>[];
        liveServerVoiceActivityLog = logs.add;
      });

      tearDown(() {
        liveServerVoiceActivityLog = previousLog;
      });

      LiveServerVoiceActivity parseVoiceActivity(Map<String, Object?> fields) {
        final response = parseServerResponse({'voiceActivity': fields});
        expect(response.message, isA<LiveServerVoiceActivity>());
        return response.message as LiveServerVoiceActivity;
      }

      test('parses speech start and end with the documented offset', () {
        const witnesses = <String, Duration>{
          '2.520s': Duration(microseconds: 2520000),
          ' 2s': Duration(microseconds: 2000000),
          '2s ': Duration(microseconds: 2000000),
          '1.5s': Duration(microseconds: 1500000),
          '3s': Duration(microseconds: 3000000),
          '0.0000014s': Duration(microseconds: 1),
          '0.0000015s': Duration(microseconds: 2),
          '2e1s': Duration(microseconds: 20000000),
          '+2s': Duration(microseconds: 2000000),
        };

        for (final entry in witnesses.entries) {
          for (final type in ['ACTIVITY_START', 'ACTIVITY_END']) {
            logs.clear();
            final message = parseVoiceActivity({
              'type': type,
              'audioOffset': entry.key,
            });
            expect(
              message.type,
              type == 'ACTIVITY_START'
                  ? VoiceActivityType.activityStart
                  : VoiceActivityType.activityEnd,
            );
            expect(message.audioOffset, entry.value);
            expect(logs, isEmpty);
          }
        }
      });

      test('keeps the speech type when the offset is missing or rejected', () {
        for (final type in ['ACTIVITY_START', 'ACTIVITY_END']) {
          final expected = type == 'ACTIVITY_START'
              ? VoiceActivityType.activityStart
              : VoiceActivityType.activityEnd;

          logs.clear();
          final missing = parseVoiceActivity({'type': type});
          expect(missing.type, expected);
          expect(missing.audioOffset, isNull);
          expect(logs, isEmpty);

          for (final offset in ['nope', 'foo', '1e308s', '-1e308s']) {
            logs.clear();
            final rejected = parseVoiceActivity({
              'type': type,
              'audioOffset': offset,
            });
            expect(rejected.type, expected);
            expect(rejected.audioOffset, isNull);
            expect(logs, isEmpty);
          }
        }
      });

      test('unknown types keep a valid offset and log only when present', () {
        logs.clear();
        final missingType = parseVoiceActivity({'audioOffset': '2.520s'});
        expect(missingType.type, VoiceActivityType.unknown);
        expect(missingType.audioOffset, const Duration(microseconds: 2520000));
        expect(logs, isEmpty);

        logs.clear();
        final unspecified = parseVoiceActivity({
          'type': 'TYPE_UNSPECIFIED',
          'audioOffset': '2.520s',
        });
        expect(unspecified.type, VoiceActivityType.unknown);
        expect(unspecified.audioOffset, const Duration(microseconds: 2520000));
        expect(logs, isEmpty);

        logs.clear();
        final garbage = parseVoiceActivity({
          'type': 'GARBAGE',
          'audioOffset': '2.520s',
        });
        expect(garbage.type, VoiceActivityType.unknown);
        expect(garbage.audioOffset, const Duration(microseconds: 2520000));
        expect(logs, ['Ignoring unrecognized VoiceActivityType: GARBAGE']);

        logs.clear();
        final garbageNope = parseVoiceActivity({
          'type': 'GARBAGE',
          'audioOffset': 'nope',
        });
        expect(garbageNope.type, VoiceActivityType.unknown);
        expect(garbageNope.audioOffset, isNull);
        expect(logs, ['Ignoring unrecognized VoiceActivityType: GARBAGE']);
      });

      test('non-string types map to unknown without logging', () {
        for (final rawType in <Object?>[1, true, null]) {
          logs.clear();
          final message = parseVoiceActivity({
            'type': rawType,
            'audioOffset': '2.520s',
          });
          expect(message.type, VoiceActivityType.unknown);
          expect(message.audioOffset, const Duration(microseconds: 2520000));
          expect(logs, isEmpty);
        }
      });

      test('throws when audioOffset is not a string', () {
        expect(
          () => parseServerResponse({
            'voiceActivity': {'type': 'ACTIVITY_START', 'audioOffset': 1},
          }),
          throwsA(isA<TypeError>()),
        );
        expect(logs, isEmpty);
      });
    });

    test(
      'LiveGenerationConfig with transcriptions toJson() returns correct JSON',
      () {
        final liveGenerationConfig = LiveGenerationConfig(
          inputAudioTranscription: AudioTranscriptionConfig(),
          outputAudioTranscription: AudioTranscriptionConfig(),
        );
        // Explicitly, these two config should not exist in the toJson()
        expect(liveGenerationConfig.toJson(), {});
      },
    );

    test('parseServerMessage parses serverContent with transcriptions', () {
      final jsonObject = {
        'serverContent': {
          'modelTurn': {
            'parts': [
              {'text': 'Hello, world!'},
            ],
          },
          'turnComplete': true,
          'inputTranscription': {'text': 'input', 'finished': true},
          'outputTranscription': {'text': 'output', 'finished': false},
        },
      };
      final response = parseServerResponse(jsonObject);
      expect(response.message, isA<LiveServerContent>());
      final contentMessage = response.message as LiveServerContent;
      expect(contentMessage.turnComplete, true);
      expect(contentMessage.modelTurn, isA<Content>());
      expect(contentMessage.inputTranscription, isA<Transcription>());
      expect(contentMessage.inputTranscription?.text, 'input');
      expect(contentMessage.inputTranscription?.finished, true);
      expect(contentMessage.outputTranscription, isA<Transcription>());
      expect(contentMessage.outputTranscription?.text, 'output');
      expect(contentMessage.outputTranscription?.finished, false);
    });

    test('ActivityDetectionConfig toJson() returns correct JSON', () {
      final config = ActivityDetectionConfig(
        startSensitivity: Sensitivity.low,
        endSensitivity: Sensitivity.high,
        prefixPaddingMS: 100,
        silenceDurationMS: 500,
      );
      expect(config.toJson(), {
        'start_of_speech_sensitivity': 'START_SENSITIVITY_LOW',
        'end_of_speech_sensitivity': 'END_SENSITIVITY_HIGH',
        'prefix_padding_ms': 100,
        'silence_duration_ms': 500,
      });

      final disabledConfig = ActivityDetectionConfig.disabled();
      expect(disabledConfig.toJson(), {'disabled': true});

      final emptyConfig = ActivityDetectionConfig();
      expect(emptyConfig.toJson(), {});
    });

    test('RealtimeInputConfig toJson() returns correct JSON', () {
      final config = RealtimeInputConfig(
        automaticActivityDetection: ActivityDetectionConfig.disabled(),
        activityHandling: ActivityHandling.interrupt,
        turnCoverage: TurnCoverage.onlyActivity,
      );
      expect(config.toJson(), {
        'automatic_activity_detection': {'disabled': true},
        'activity_handling': 'START_OF_ACTIVITY_INTERRUPTS',
        'turn_coverage': 'TURN_INCLUDES_ONLY_ACTIVITY',
      });

      final emptyConfig = RealtimeInputConfig();
      expect(emptyConfig.toJson(), {});
    });

    test(
      'LiveGenerationConfig with realtimeInputConfig toJson() returns correct JSON',
      () {
        final liveGenerationConfig = LiveGenerationConfig(
          realtimeInputConfig: RealtimeInputConfig(
            automaticActivityDetection: ActivityDetectionConfig.disabled(),
          ),
        );
        // Explicitly, realtimeInputConfig should not exist in generation_config toJson() directly
        expect(liveGenerationConfig.toJson(), {});
      },
    );

    test('LiveClientRealtimeInput activityStart and activityEnd toJson()', () {
      final startMessage = LiveClientRealtimeInput.activityStart();
      expect(startMessage.toJson(), {
        'realtime_input': {'activity_start': {}},
      });

      final stopMessage = LiveClientRealtimeInput.activityEnd();
      expect(stopMessage.toJson(), {
        'realtime_input': {'activity_end': {}},
      });
    });

    test('parseServerResponse parses usage metadata', () {
      final response = parseServerResponse({
        'serverContent': {'turnComplete': true},
        'usageMetadata': {
          'promptTokenCount': 10,
          'candidatesTokenCount': 25,
          'totalTokenCount': 35,
          'promptTokensDetails': [
            {'modality': 'TEXT', 'tokenCount': 10},
          ],
          'candidatesTokensDetails': [
            {'modality': 'AUDIO', 'tokenCount': 25},
          ],
        },
      });

      final usageMetadata = response.usageMetadata;
      expect(usageMetadata, isNotNull);
      expect(usageMetadata?.promptTokenCount, 10);
      expect(usageMetadata?.candidatesTokenCount, 25);
      expect(usageMetadata?.totalTokenCount, 35);
      expect(
        usageMetadata?.promptTokensDetails?.single.modality,
        ContentModality.text,
      );
      expect(usageMetadata?.promptTokensDetails?.single.tokenCount, 10);
      final outputTokens = usageMetadata?.candidatesTokensDetails?.single;
      expect(outputTokens?.modality, ContentModality.audio);
      expect(outputTokens?.tokenCount, 25);
    });

    test('parseServerResponse parses Gemini Developer API output tokens', () {
      final response = parseServerResponse({
        'serverContent': {'turnComplete': true},
        'usageMetadata': {
          'responseTokenCount': 25,
          'responseTokensDetails': [
            {'modality': 'AUDIO', 'tokenCount': 25},
          ],
        },
      });

      final usageMetadata = response.usageMetadata;
      expect(usageMetadata?.candidatesTokenCount, 25);
      final outputTokens = usageMetadata?.candidatesTokensDetails?.single;
      expect(outputTokens?.modality, ContentModality.audio);
      expect(outputTokens?.tokenCount, 25);
    });

    test('usage metadata is optional', () {
      final response = parseServerResponse({'setupComplete': {}});
      expect(response.message, isA<LiveServerSetupComplete>());
      expect(response.usageMetadata, isNull);
    });

    test('usage metadata survives an unrecognized server message', () {
      final response = parseServerResponse({
        'unknown': {},
        'usageMetadata': {'totalTokenCount': 35},
      });
      expect(response.usageMetadata?.totalTokenCount, 35);
    });

    test('usage metadata can arrive without a server message', () {
      final response = parseServerResponse({
        'usageMetadata': {'totalTokenCount': 35},
      });
      expect(response.usageMetadata?.totalTokenCount, 35);
    });

    test('explicitly null usage metadata is optional', () {
      final response = parseServerResponse({
        'serverContent': {'turnComplete': true},
        'usageMetadata': null,
      });
      expect(response.message, isA<LiveServerContent>());
      expect(response.usageMetadata, isNull);
    });

    test('usage metadata defaults to null for constructed responses', () {
      final response = LiveServerResponse(message: LiveServerContent());
      expect(response.usageMetadata, isNull);
    });

    test('usage metadata modality types are publicly exported', () {
      final public_api.ModalityTokenCount tokenCount =
          public_api.ModalityTokenCount(public_api.ContentModality.text, 1);
      expect(tokenCount.modality, public_api.ContentModality.text);
      expect(tokenCount.tokenCount, 1);
    });

    test(
      'Live 3.8 types are exported from package:firebase_ai/firebase_ai.dart',
      () {
        final declaration = public_api.FunctionDeclaration(
          'get_weather',
          'Gets weather.',
          parameters: {'city': public_api.Schema.string()},
          behavior: public_api.LiveFunctionBehavior.nonBlocking,
        );
        final autoDeclaration = public_api.AutoFunctionDeclaration(
          name: 'auto_weather',
          description: 'Gets weather.',
          parameters: {'city': public_api.Schema.string()},
          callable: (args) async => {'ok': true},
          behavior: public_api.LiveFunctionBehavior.blocking,
        );
        const functionResponse = public_api.FunctionResponse(
          'get_weather',
          {'forecast': 'Sunny'},
          id: 'call_1',
          scheduling: public_api.FunctionResponseScheduling.whenIdle,
        );
        final liveConfig = public_api.LiveGenerationConfig(
          responseModalities: [public_api.ResponseModalities.audio],
          thinkingConfig: public_api.ThinkingConfig.withThinkingLevel(
            public_api.ThinkingLevel.medium,
            includeThoughts: true,
          ),
        );
        final serverContent = public_api.LiveServerContent(
          turnComplete: true,
          interactionStatus: public_api.InteractionStatus.idle,
        );

        expect(
          declaration.behavior,
          public_api.LiveFunctionBehavior.nonBlocking,
        );
        expect(
          autoDeclaration.behavior,
          public_api.LiveFunctionBehavior.blocking,
        );
        expect(
          functionResponse.scheduling,
          public_api.FunctionResponseScheduling.whenIdle,
        );
        expect(
          liveConfig.thinkingConfig?.thinkingLevel,
          public_api.ThinkingLevel.medium,
        );
        expect(
          serverContent.interactionStatus,
          public_api.InteractionStatus.idle,
        );
        expect(
          public_api.InteractionStatus.fromJson('IN_PROGRESS'),
          public_api.InteractionStatus.inProgress,
        );
      },
    );

    test(
      'LiveGenerationConfig serializes thinkingConfig only when non-null',
      () {
        final withThinking = LiveGenerationConfig(
          responseModalities: [ResponseModalities.audio],
          thinkingConfig: ThinkingConfig.withThinkingLevel(
            ThinkingLevel.medium,
            includeThoughts: true,
          ),
        );
        expect(withThinking.toJson(), {
          'responseModalities': ['AUDIO'],
          'thinkingConfig': {
            'thinkingLevel': 'MEDIUM',
            'includeThoughts': true,
          },
        });

        final withoutThinking = LiveGenerationConfig(
          responseModalities: [ResponseModalities.audio],
        );
        final withoutJson = withoutThinking.toJson();
        expect(withoutJson, {
          'responseModalities': ['AUDIO'],
        });
        expect(withoutJson.containsKey('thinkingConfig'), isFalse);
      },
    );

    test('LiveClientToolResponse serializes scheduling only when non-null', () {
      for (final entry in {
        FunctionResponseScheduling.silent: 'SILENT',
        FunctionResponseScheduling.whenIdle: 'WHEN_IDLE',
        FunctionResponseScheduling.interrupt: 'INTERRUPT',
      }.entries) {
        final response = FunctionResponse(
          'get_weather',
          {'forecast': 'Sunny, 68F'},
          id: 'call_42',
          scheduling: entry.key,
        );
        final message = LiveClientToolResponse(functionResponses: [response]);
        final encoded = jsonDecode(jsonEncode(message.toJson())) as Map;
        final toolResponse = encoded['toolResponse'] as Map;
        final responses = toolResponse['functionResponses'] as List;
        final serialized = responses.single as Map;
        expect(serialized, {
          'name': 'get_weather',
          'response': {'forecast': 'Sunny, 68F'},
          'id': 'call_42',
          'scheduling': entry.value,
        });
        expect(
          serialized,
          (response.toJson() as Map<String, Object?>)['functionResponse'],
        );
      }

      const unscheduled = FunctionResponse('get_weather', {
        'forecast': 'Rain',
      }, id: 'call_99');
      final unscheduledJson = LiveClientToolResponse(
        functionResponses: [unscheduled],
      ).toJson();
      final unscheduledList =
          (unscheduledJson['toolResponse'] as Map)['functionResponses'] as List;
      final unscheduledItem = unscheduledList.single as Map;
      expect(unscheduledItem, {
        'name': 'get_weather',
        'response': {'forecast': 'Rain'},
        'id': 'call_99',
      });
      expect(unscheduledItem.containsKey('scheduling'), isFalse);
    });

    group('InteractionStatus and LiveServerContent.interactionStatus', () {
      test(
        'InteractionStatus excludes deprecated REQUIRES_ACTION and converts to/from JSON',
        () {
          expect(InteractionStatus.values, [
            InteractionStatus.unspecified,
            InteractionStatus.inProgress,
            InteractionStatus.idle,
          ]);
          expect(
            InteractionStatus.unspecified.toJson(),
            'INTERACTION_STATUS_UNSPECIFIED',
          );
          expect(InteractionStatus.inProgress.toJson(), 'IN_PROGRESS');
          expect(InteractionStatus.idle.toJson(), 'IDLE');

          expect(
            InteractionStatus.fromJson('INTERACTION_STATUS_UNSPECIFIED'),
            InteractionStatus.unspecified,
          );
          expect(
            InteractionStatus.fromJson('IN_PROGRESS'),
            InteractionStatus.inProgress,
          );
          expect(InteractionStatus.fromJson('IDLE'), InteractionStatus.idle);
          expect(
            InteractionStatus.fromJson('REQUIRES_ACTION'),
            InteractionStatus.unspecified,
          );
          expect(
            InteractionStatus.fromJson('UNKNOWN_STATUS'),
            InteractionStatus.unspecified,
          );
          expect(
            InteractionStatus.fromJson(null),
            InteractionStatus.unspecified,
          );
        },
      );

      test('parses absent and null interactionStatus as null', () {
        final absent =
            parseServerResponse({
                  'serverContent': {'turnComplete': true},
                }).message
                as LiveServerContent;
        expect(absent.interactionStatus, isNull);

        final explicitNull =
            parseServerResponse({
                  'serverContent': {
                    'turnComplete': true,
                    'interactionStatus': null,
                  },
                }).message
                as LiveServerContent;
        expect(explicitNull.interactionStatus, isNull);
      });

      test(
        'parses known, deprecated, unknown, and non-string interactionStatus',
        () {
          const cases = <Object?, InteractionStatus>{
            'INTERACTION_STATUS_UNSPECIFIED': InteractionStatus.unspecified,
            'IN_PROGRESS': InteractionStatus.inProgress,
            'IDLE': InteractionStatus.idle,
            'REQUIRES_ACTION': InteractionStatus.unspecified,
            'FUTURE_INTERACTION_STATUS': InteractionStatus.unspecified,
            123: InteractionStatus.unspecified,
            true: InteractionStatus.unspecified,
          };

          for (final entry in cases.entries) {
            final content =
                parseServerResponse({
                      'serverContent': {
                        'turnComplete': true,
                        'interactionStatus': entry.key,
                      },
                    }).message
                    as LiveServerContent;
            expect(content.turnComplete, isTrue);
            expect(content.interactionStatus, entry.value);
          }
        },
      );
    });
  });
}
