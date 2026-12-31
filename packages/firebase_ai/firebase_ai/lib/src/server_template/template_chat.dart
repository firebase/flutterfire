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
import 'dart:async';

import '../api.dart';
import '../base_model.dart';
import '../content.dart';
import '../utils/chat_utils.dart';
import '../utils/mutex.dart';
import 'template_tool.dart';

/// A back-and-forth chat with a server template.
///
/// Records messages sent and received in [history]. The history will always
/// record the content from the first candidate in the
/// [GenerateContentResponse], other candidates may be available on the returned
/// response. The history reflects the most current state of the chat session.
final class TemplateChatSession {
  TemplateChatSession._(
    this._templateHistoryGenerateContent,
    this._templateHistoryGenerateContentStream,
    this._templateId,
    this._inputs,
    this._history,
    this._tools,
    this._toolConfig,
    this._maxTurns,
  ) : _autoFunctions = _tools
          ?.expand((tool) => tool.templateAutoFunctionDeclarations)
          .fold(<String, TemplateAutoFunctionDeclaration>{}, (map, function) {
            map?[function.name] = function;
            return map;
          });

  final Future<GenerateContentResponse> Function(
    Iterable<Content> content,
    String templateId, {
    required Map<String, Object?> inputs,
    List<TemplateTool>? tools,
    TemplateToolConfig? toolConfig,
  })
  _templateHistoryGenerateContent;

  final Stream<GenerateContentResponse> Function(
    Iterable<Content> content,
    String templateId, {
    required Map<String, Object?> inputs,
    List<TemplateTool>? tools,
    TemplateToolConfig? toolConfig,
  })
  _templateHistoryGenerateContentStream;

  final String _templateId;
  final Map<String, Object?> _inputs;
  final List<Content> _history;
  final List<TemplateTool>? _tools;
  final TemplateToolConfig? _toolConfig;
  final Map<String, TemplateAutoFunctionDeclaration>? _autoFunctions;
  final int _maxTurns;

  final _mutex = Mutex();

  /// The content that has been successfully sent to, or received from, the
  /// generative model.
  ///
  /// If there are outstanding requests from calls to [sendMessage],
  /// these will not be reflected in the history.
  /// Messages without a candidate in the response are not recorded in history,
  /// including the message sent to the model.
  Iterable<Content> get history => _history.skip(0);

  /// Sends [message] to the server template as a continuation of the chat [history].
  ///
  /// Prepends the history to the request and uses the provided model to
  /// generate new content, providing the session's initialized inputs.
  ///
  /// When there are no candidates in the response, the [message] and response
  /// are ignored and will not be recorded in the [history].
  Future<GenerateContentResponse> sendMessage(Content message) async {
    final lock = await _mutex.acquire();
    try {
      final requestHistory = <Content>[message];
      var turn = 0;
      while (turn < _maxTurns) {
        final response = await _templateHistoryGenerateContent(
          _history.followedBy(requestHistory),
          _templateId,
          inputs: _inputs,
          tools: _tools,
          toolConfig: _toolConfig,
        );

        final functionCalls = response.functionCalls;
        final shouldAutoExecute =
            _autoFunctions != null &&
            _autoFunctions.isNotEmpty &&
            functionCalls.isNotEmpty &&
            functionCalls.every((c) => _autoFunctions.containsKey(c.name));

        if (!shouldAutoExecute) {
          // Standard handling: Update history and return the response to the user.
          if (response.candidates case [final candidate, ...]) {
            _history.addAll(requestHistory);
            final normalizedContent = candidate.content.role == null
                ? Content('model', candidate.content.parts)
                : candidate.content;
            _history.add(normalizedContent);
          }
          return response;
        }

        // Auto function execution
        requestHistory.add(response.candidates.first.content);
        final functionResponses = <Part>[];
        for (final functionCall in functionCalls) {
          final function = _autoFunctions[functionCall.name];

          Object? result;
          try {
            result = await function!.callable(functionCall.args);
          } catch (e) {
            result = e.toString();
          }
          functionResponses.add(
            FunctionResponse(functionCall.name, {
              'result': result,
            }, id: functionCall.id),
          );
        }
        requestHistory.add(Content('user', functionResponses));
        turn++;
      }
      throw Exception('Max turns of $_maxTurns reached.');
    } finally {
      lock.release();
    }
  }

  /// Sends [message] to the server template as a continuation of the chat
  /// [history].
  ///
  /// Returns a stream of responses, which may be chunks of a single aggregate
  /// response.
  ///
  /// Prepends the history to the request and uses the provided model to
  /// generate new content, providing the session's initialized inputs.
  ///
  /// When there are no candidates in the response, the [message] and response
  /// are ignored and will not be recorded in the [history].
  Stream<GenerateContentResponse> sendMessageStream(Content message) {
    final controller = StreamController<GenerateContentResponse>();
    _mutex.acquire().then((lock) async {
      try {
        final requestHistory = <Content>[message];
        var turn = 0;
        while (turn < _maxTurns) {
          final responses = _templateHistoryGenerateContentStream(
            _history.followedBy(requestHistory),
            _templateId,
            inputs: _inputs,
            tools: _tools,
            toolConfig: _toolConfig,
          );

          final turnContent = <Content>[];
          await for (final response in responses) {
            if (response.candidates case [final candidate, ...]) {
              turnContent.add(candidate.content);
            }
            controller.add(response);
          }
          // Chunks without a candidate, such as a blocked prompt or a chunk
          // that only carries usage metadata, are not recorded in the
          // history. If no chunk had one, the message is not recorded either.
          if (turnContent.isEmpty) return;
          final aggregatedContent = historyAggregate(turnContent);

          final functionCalls = aggregatedContent.parts
              .whereType<FunctionCall>()
              .toList();

          final shouldAutoExecute =
              _autoFunctions != null &&
              _autoFunctions.isNotEmpty &&
              functionCalls.isNotEmpty &&
              functionCalls.every((c) => _autoFunctions.containsKey(c.name));

          if (!shouldAutoExecute) {
            _history.addAll(requestHistory);
            _history.add(aggregatedContent);
            return;
          }

          requestHistory.add(aggregatedContent);
          final functionResponseFutures = functionCalls.map((
            functionCall,
          ) async {
            final function = _autoFunctions[functionCall.name];

            Object? result;
            try {
              result = await function!.callable(functionCall.args);
            } catch (e) {
              result = e.toString();
            }
            return FunctionResponse(functionCall.name, {
              'result': result,
            }, id: functionCall.id);
          });
          final functionResponseParts = await Future.wait(
            functionResponseFutures,
          );
          requestHistory.add(Content.functionResponses(functionResponseParts));
          turn++;
        }
        throw Exception('Max turns of $_maxTurns reached.');
      } catch (e, s) {
        controller.addError(e, s);
      } finally {
        lock.release();
        unawaited(controller.close());
      }
    });
    return controller.stream;
  }
}

/// An extension on [TemplateGenerativeModel] that provides a `startChat` method.
extension StartTemplateChatExtension on TemplateGenerativeModel {
  /// Starts a [TemplateChatSession] that will use this model to respond to messages.
  ///
  /// ```dart
  /// final chat = model.startChat('my_template', inputs: {'language': 'en'});
  /// final response = await chat.sendMessage(Content.text('Hello there.'));
  /// print(response.text);
  /// ```
  TemplateChatSession startChat(
    String templateId, {
    required Map<String, Object?> inputs,
    List<Content>? history,
    List<TemplateTool>? tools,
    TemplateToolConfig? toolConfig,
    int? maxTurns,
  }) => TemplateChatSession._(
    templateGenerateContentWithHistory,
    templateGenerateContentWithHistoryStream,
    templateId,
    inputs,
    history ?? [],
    tools ?? [],
    toolConfig,
    maxTurns ?? 5,
  );
}
