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

import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart';

class CustomHttpClient extends BaseClient {
  BaseRequest? lastRequest;
  Uint8List? lastBody;
  @override
  Future<StreamedResponse> send(BaseRequest request) async {
    lastRequest = request;
    final bodyStream = request.finalize();
    lastBody = await bodyStream.toBytes();

    if (request.url.path.endsWith('empty-succ')) {
      return StreamedResponse(const Stream.empty(), 200, request: request);
    }

    if (request.url.path.endsWith('non-json-succ')) {
      return StreamedResponse(
        Stream.value(utf8.encode('<html><body>502 Bad Gateway</body></html>')),
        200,
        request: request,
        reasonPhrase: 'OK',
      );
    }
    //Return custom status code to check for usage of this client.
    return StreamedResponse(Stream.value(lastBody!), 420, request: request);
  }
}
