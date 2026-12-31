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

import 'dart:async';

import 'schema.dart';

/// Tool details that the model may use to generate a response.
///
/// A `Tool` is a piece of code that enables the system to interact with
/// external systems to perform an action, or set of actions, outside of
/// knowledge and scope of the model.
final class Tool {
  // ignore: public_member_api_docs
  Tool._(
    this._functionDeclarations,
    this._googleSearch,
    this._codeExecution,
    this._urlContext,
    this._googleMaps,
  );

  /// Returns a [Tool] instance with list of [FunctionDeclaration].
  ///
  /// **Note:** Some models do not accept function declarations in the same
  /// request as other tools, such as [googleSearch]. Which combinations a
  /// model accepts depends on the model and can change with new model
  /// versions. If a request is rejected, send the function declarations and
  /// the other tools in separate requests.
  static Tool functionDeclarations(
    List<FunctionDeclaration> functionDeclarations,
  ) {
    return Tool._(functionDeclarations, null, null, null, null);
  }

  /// Creates a tool that allows the model to use Grounding with Google Search.
  ///
  /// Grounding with Google Search can be used to allow the model to connect to
  /// Google Search to access and incorporate up-to-date information from the
  /// web into it's responses.
  ///
  /// When using this feature, you are required to comply with the
  /// "Grounding with Google Search" usage requirements for your chosen API
  /// provider:
  /// [Gemini Developer API](https://ai.google.dev/gemini-api/terms#grounding-with-google-search)
  /// or Vertex AI Gemini API (see [Service Terms](https://cloud.google.com/terms/service-terms)
  /// section within the Service Specific Terms).
  ///
  /// Some models do not accept this tool in the same request as function
  /// declarations. See [functionDeclarations] for details.
  ///
  /// - [googleSearch]: An empty [GoogleSearch] object. The presence of this
  ///   object in the list of tools enables the model to use Google Search.
  ///
  /// Returns a `Tool` configured for Google Search.
  static Tool googleSearch({GoogleSearch googleSearch = const GoogleSearch()}) {
    return Tool._(null, googleSearch, null, null, null);
  }

  /// Returns a [Tool] instance that enables the model to use Code Execution.
  static Tool codeExecution({
    CodeExecution codeExecution = const CodeExecution(),
  }) {
    return Tool._(null, null, codeExecution, null, null);
  }

  /// Creates a tool that allows you to provide additional context to the models
  /// in the form of public web URLs.
  ///
  /// By including URLs in your request, the Gemini model will access the
  /// content from those pages to inform and enhance its response.
  ///
  /// - [urlContext]: Specifies the URL context configuration.
  ///
  /// Returns a `Tool` configured for URL context.
  ///
  /// > Warning: For Firebase AI Logic, URL Context
  /// is in Public Preview, which means that the feature is not subject to any SLA
  /// or deprecation policy and could change in backwards-incompatible ways.
  static Tool urlContext({UrlContext urlContext = const UrlContext()}) {
    return Tool._(null, null, null, urlContext, null);
  }

  /// Creates a tool that allows the model to use Grounding with Google Maps.
  ///
  /// Grounding with Google Maps can be used to allow the model to connect to
  /// Google Maps to access and incorporate location-based information into its
  /// responses.
  ///
  /// When using this feature, you are required to comply with the
  /// "Grounding with Google Maps" usage requirements for your chosen API
  /// provider:
  /// [Gemini Developer API](https://ai.google.dev/gemini-api/terms#grounding-with-google-maps)
  /// or Vertex AI Gemini API (see [Service Terms](https://cloud.google.com/terms/service-terms)
  /// section within the Service Specific Terms).
  ///
  /// - [googleMaps]: An empty [GoogleMaps] object.
  ///
  /// Returns a `Tool` configured for Google Maps.
  static Tool googleMaps({GoogleMaps googleMaps = const GoogleMaps()}) {
    return Tool._(null, null, null, null, googleMaps);
  }

  /// A list of `FunctionDeclarations` available to the model that can be used
  /// for function calling.
  ///
  /// The model or system does not execute the function. Instead the defined
  /// function may be returned as a [FunctionCall] with arguments to the client
  /// side for execution. The next conversation turn may contain a
  /// [FunctionResponse]
  /// with the role "function" generation context for the next model turn.
  final List<FunctionDeclaration>? _functionDeclarations;

  /// A tool that allows the generative model to connect to Google Search to
  /// access and incorporate up-to-date information from the web into its
  /// responses.
  final GoogleSearch? _googleSearch;

  /// A tool that allows the model to use Code Execution.
  final CodeExecution? _codeExecution;

  /// A tool that allows providing URL context to the model.
  final UrlContext? _urlContext;

  /// A tool that allows the model to connect to Google Maps to access
  /// location-based information.
  final GoogleMaps? _googleMaps;

  /// Returns a list of all [AutoFunctionDeclaration] objects
  /// found within the [_functionDeclarations] list.
  List<AutoFunctionDeclaration> get autoFunctionDeclarations {
    return _functionDeclarations
            ?.whereType<AutoFunctionDeclaration>()
            .toList() ??
        [];
  }

  /// Convert to json object.
  Map<String, Object> toJson() => {
    if (_functionDeclarations case final _functionDeclarations?)
      'functionDeclarations': _functionDeclarations
          .map((f) => f.toJson())
          .toList(),
    if (_googleSearch case final _googleSearch?)
      'googleSearch': _googleSearch.toJson(),
    if (_codeExecution case final _codeExecution?)
      'codeExecution': _codeExecution.toJson(),
    if (_urlContext case final _urlContext?) 'urlContext': _urlContext.toJson(),
    if (_googleMaps case final _googleMaps?) 'googleMaps': _googleMaps.toJson(),
  };
}

/// A tool that allows the generative model to connect to Google Search to
/// access and incorporate up-to-date information from the web into its
/// responses.
///
/// When using this feature, you are required to comply with the
/// "Grounding with Google Search" usage requirements for your chosen API
/// provider:
/// [Gemini Developer API](https://ai.google.dev/gemini-api/terms#grounding-with-google-search)
/// or Vertex AI Gemini API (see [Service Terms](https://cloud.google.com/terms/service-terms)
/// section within the Service Specific Terms).
final class GoogleSearch {
  // ignore: public_member_api_docs
  const GoogleSearch();

  /// Convert to json object.
  Map<String, Object> toJson() => {};
}

/// A tool that allows a Gemini model to connect to Google Maps to access and
/// incorporate location-based information into its responses.
///
/// Important: If using Grounding with Google Maps, you are required to comply
/// with the "Grounding with Google Maps" usage requirements for your chosen API
/// provider:
/// [Gemini Developer API](https://ai.google.dev/gemini-api/terms#grounding-with-google-maps)
/// or Vertex AI Gemini API (see [Service Terms](https://cloud.google.com/terms/service-terms)
/// section within the Service Specific Terms).
final class GoogleMaps {
  // ignore: public_member_api_docs
  const GoogleMaps();

  /// Convert to json object.
  Map<String, Object> toJson() => {};
}

/// A tool that allows you to provide additional context to the models in the
/// form of public web URLs. By including URLs in your request, the Gemini
/// model will access the content from those pages to inform and enhance its
/// response.
///
/// > Warning: For Firebase AI Logic, URL Context
/// is in Public Preview, which means that the feature is not subject to any SLA
/// or deprecation policy and could change in backwards-incompatible ways.
final class UrlContext {
  // ignore: public_member_api_docs
  const UrlContext();

  /// Convert to json object.
  Map<String, Object> toJson() => {};
}

/// A tool that allows the model to use Code Execution.
final class CodeExecution {
  // ignore: public_member_api_docs
  const CodeExecution();

  /// Convert to json object.
  Map<String, Object> toJson() => {};
}

/// Defines the execution behavior of a [FunctionDeclaration] in a Live API
/// session.
///
/// Applies only to Live API sessions. When [FunctionDeclaration.behavior] is
/// omitted (`null`), the server uses the model's default behavior.
///
/// > Warning: For Firebase AI Logic, non-blocking function calling in the Live
/// API is in Public Preview, which means that the feature is not subject to any
/// SLA or deprecation policy and could change in backwards-incompatible ways.
enum LiveFunctionBehavior {
  /// The model waits to receive the [FunctionResponse] before continuing the
  /// conversation.
  ///
  /// Not supported by all models.
  blocking('BLOCKING'),

  /// The model does not wait to receive the [FunctionResponse] and handles
  /// responses asynchronously as they become available while maintaining the
  /// conversation.
  nonBlocking('NON_BLOCKING');

  const LiveFunctionBehavior(this._jsonString);
  final String _jsonString;

  /// Convert to json object.
  String toJson() => _jsonString;
}

/// Structured representation of a function declaration as defined by the
/// [OpenAPI 3.03 specification](https://spec.openapis.org/oas/v3.0.3).
///
/// Included in this declaration are the function name and parameters. This
/// FunctionDeclaration is a representation of a block of code that can be used
/// as a `Tool` by the model and executed by the client.
class FunctionDeclaration {
  // ignore: public_member_api_docs
  FunctionDeclaration(
    this.name,
    this.description, {
    required Map<String, Schema> parameters,
    List<String> optionalParameters = const [],
    this.behavior,
  }) : _schemaObject = parameters.values.any((s) => s is JSONSchema)
           ? JSONSchema.object(
               properties: parameters.cast<String, JSONSchema>(),
               optionalProperties: optionalParameters,
             )
           : Schema.object(
               properties: parameters,
               optionalProperties: optionalParameters,
             );

  /// The name of the function.
  ///
  /// Must be a-z, A-Z, 0-9, or contain underscores and dashes, with a maximum
  /// length of 63.
  final String name;

  /// A brief description of the function.
  final String description;

  /// Optional execution behavior for Live API sessions
  /// ([LiveFunctionBehavior.blocking] or [LiveFunctionBehavior.nonBlocking]).
  ///
  /// When omitted (`null`), the server uses the model's default behavior.
  /// Applies only to Live API sessions.
  ///
  /// This feature is in Public Preview.
  final LiveFunctionBehavior? behavior;

  final Schema _schemaObject;

  /// Convert to json object.
  Map<String, Object?> toJson() => {
    'name': name,
    'description': description,
    if (_schemaObject is JSONSchema)
      'parametersJsonSchema': _schemaObject.toJson()
    else
      'parameters': _schemaObject.toJson(),
    if (behavior case final behavior?) 'behavior': behavior.toJson(),
  };
}

/// A [FunctionDeclaration] for auto function calling.
final class AutoFunctionDeclaration extends FunctionDeclaration {
  /// Creates an [AutoFunctionDeclaration].
  ///
  /// - [name]: The name of the function.
  /// - [description]: A brief description of the function.
  /// - [parameters]: The parameters of the function as a map of names to
  ///   [Schema] objects.
  /// - [optionalParameters]: Parameter names that are optional.
  /// - [callable]: The actual function implementation.
  /// - [behavior]: Optional execution behavior for Live API sessions. When
  ///   omitted (`null`), the server uses the model's default behavior. This
  ///   feature is in Public Preview.
  AutoFunctionDeclaration({
    required String name,
    required String description,
    required Map<String, Schema> parameters,
    List<String> optionalParameters = const [],
    required this.callable,
    super.behavior,
  }) : super(
         name,
         description,
         parameters: parameters,
         optionalParameters: optionalParameters,
       );

  /// The callable function that this declaration represents.
  final FutureOr<Map<String, Object?>> Function(Map<String, Object?> args)
  callable;
}

/// Config for tools to use with model.
final class ToolConfig {
  // ignore: public_member_api_docs
  ToolConfig({this.functionCallingConfig, this.retrievalConfig});

  /// Config for function calling.
  final FunctionCallingConfig? functionCallingConfig;

  /// Config that specifies information which can be used by tools during inference calls.
  final RetrievalConfig? retrievalConfig;

  /// Convert to json object.
  Map<String, Object?> toJson() => {
    if (functionCallingConfig case final config?)
      'functionCallingConfig': config.toJson(),
    if (retrievalConfig case final config?) 'retrievalConfig': config.toJson(),
  };
}

/// An object that represents a latitude/longitude pair.
final class LatLng {
  // ignore: public_member_api_docs
  LatLng({required this.latitude, required this.longitude});

  /// The latitude in degrees. It must be in the range [-90.0, +90.0].
  final double latitude;

  /// The longitude in degrees. It must be in the range [-180.0, +180.0].
  final double longitude;

  /// Convert to json object.
  Map<String, Object?> toJson() => {
    'latitude': latitude,
    'longitude': longitude,
  };
}

/// The configuration that specifies information which can be used by tools
/// during inference calls.
final class RetrievalConfig {
  // ignore: public_member_api_docs
  RetrievalConfig({this.latLng, this.languageCode});

  /// A latitude/longitude pair.
  final LatLng? latLng;

  /// The language code.
  final String? languageCode;

  /// Convert to json object.
  Map<String, Object?> toJson() => {
    if (latLng case final latLng?) 'latLng': latLng.toJson(),
    if (languageCode case final languageCode?) 'languageCode': languageCode,
  };
}

/// Configuration specifying how the model should use the functions provided as
/// tools.
final class FunctionCallingConfig {
  // ignore: public_member_api_docs
  FunctionCallingConfig._({this.mode, this.allowedFunctionNames});

  /// The mode in which function calling should execute.
  ///
  /// If null, the default behavior will match [FunctionCallingMode.auto].
  final FunctionCallingMode? mode;

  /// A set of function names that, when provided, limits the functions the
  /// model will call.
  ///
  /// This should only be set when the Mode is [FunctionCallingMode.any].
  /// Function names should match [FunctionDeclaration.name]. With mode set to
  /// `any`, model will predict a function call from the set of function names
  /// provided.
  final Set<String>? allowedFunctionNames;

  /// Returns a [FunctionCallingConfig] instance with mode of [FunctionCallingMode.auto].
  static FunctionCallingConfig auto() {
    return FunctionCallingConfig._(mode: FunctionCallingMode.auto);
  }

  /// Returns a [FunctionCallingConfig] instance with mode of [FunctionCallingMode.any].
  static FunctionCallingConfig any(Set<String> allowedFunctionNames) {
    return FunctionCallingConfig._(
      mode: FunctionCallingMode.any,
      allowedFunctionNames: allowedFunctionNames,
    );
  }

  /// Returns a [FunctionCallingConfig] instance with mode of [FunctionCallingMode.none].
  static FunctionCallingConfig none() {
    return FunctionCallingConfig._(mode: FunctionCallingMode.none);
  }

  /// Convert to json object.
  Object toJson() => {
    if (mode case final mode?) 'mode': mode.toJson(),
    if (allowedFunctionNames case final allowedFunctionNames?)
      'allowedFunctionNames': allowedFunctionNames.toList(),
  };
}

/// The mode in which the model should use the functions provided as tools.
enum FunctionCallingMode {
  /// The mode with default model behavior.
  ///
  /// Model decides to predict either a function call or a natural language
  /// response.
  auto,

  /// A mode where the Model is constrained to always predicting a function
  /// call only.
  any,

  /// A mode where the model will not predict any function call.
  ///
  /// Model behavior is same as when not passing any function declarations.
  none;

  /// Convert to json object.
  String toJson() => switch (this) {
    auto => 'AUTO',
    any => 'ANY',
    none => 'NONE',
  };
}
