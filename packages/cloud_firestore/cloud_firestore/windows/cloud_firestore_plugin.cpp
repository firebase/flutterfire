// Copyright 2023, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

// This target is built with _HAS_EXCEPTIONS=0. That makes std::exception here
// a different type from the std::invalid_argument the Firebase C++ SDK throws,
// so a catch in this file would not match. messages.g.cpp undefines it first.
#undef _HAS_EXCEPTIONS

#pragma comment(lib, \
                "rpcrt4.lib")  // UuidCreate - Minimum supported OS Win 2000

#include "cloud_firestore_plugin.h"

// This must be included before many other Windows headers.
#include <flutter/event_channel.h>
#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>
#include <flutter/standard_method_codec.h>
#include <windows.h>

#include <atomic>
#include <condition_variable>
#include <functional>
#include <future>
#include <memory>
#include <mutex>
#include <optional>
#include <queue>
#include <sstream>
#include <stdexcept>
#include <typeinfo>
#include <vector>

#include "cloud_firestore/plugin_version.h"
#include "firebase/app.h"
#include "firebase/firestore.h"
#include "firebase/firestore/filter.h"
#include "firebase/log.h"
#include "firebase_core/firebase_core_plugin_c_api.h"
#include "messages.g.h"

using namespace firebase::firestore;
using firebase::App;
using firebase::firestore::DocumentSnapshot;
using firebase::firestore::Firestore;
using flutter::CustomEncodableValue;
using flutter::EncodableList;
using flutter::EncodableMap;
using flutter::EncodableValue;

namespace cloud_firestore_windows {

static std::string kLibraryName = "flutter-fire-fst";

void TransactionResponse::Reset() {
  std::lock_guard<std::mutex> lock(mutex_);
  response_received_ = false;
  commands_.clear();
}

void TransactionResponse::Complete(
    InternalTransactionResult result,
    std::vector<InternalTransactionCommand> commands) {
  {
    std::lock_guard<std::mutex> lock(mutex_);
    result_ = result;
    commands_ = std::move(commands);
    response_received_ = true;
  }
  condition_.notify_one();
}

TransactionResponseStatus TransactionResponse::WaitFor(
    std::chrono::milliseconds timeout, InternalTransactionResult& result,
    std::vector<InternalTransactionCommand>& commands) {
  std::unique_lock<std::mutex> lock(mutex_);
  if (!condition_.wait_for(
          lock, timeout, [this] { return response_received_ || cancelled_; })) {
    return TransactionResponseStatus::kTimedOut;
  }
  if (cancelled_) {
    return TransactionResponseStatus::kCancelled;
  }
  result = result_;
  commands = std::move(commands_);
  return TransactionResponseStatus::kReceived;
}

void TransactionResponse::Cancel() {
  {
    std::lock_guard<std::mutex> lock(mutex_);
    cancelled_ = true;
  }
  condition_.notify_one();
}

namespace {

constexpr wchar_t kTaskRunnerWindowClassName[] =
    L"CloudFirestoreWindowsTaskRunnerWindow";
constexpr UINT kTaskRunnerWindowMessage = WM_APP + 0x4673;

class PlatformThreadDispatcher {
 public:
  static PlatformThreadDispatcher& GetInstance() {
    static PlatformThreadDispatcher instance;
    return instance;
  }

  void Initialize() {
    std::lock_guard<std::mutex> lock(mutex_);
    if (window_ != nullptr) {
      return;
    }

    platform_thread_id_ = GetCurrentThreadId();

    WNDCLASSW window_class = {};
    window_class.lpfnWndProc = PlatformThreadDispatcher::WindowProc;
    window_class.hInstance = GetModuleHandle(nullptr);
    window_class.lpszClassName = kTaskRunnerWindowClassName;

    RegisterClassW(&window_class);
    window_ =
        CreateWindowExW(0, kTaskRunnerWindowClassName, L"", 0, 0, 0, 0, 0,
                        HWND_MESSAGE, nullptr, window_class.hInstance, this);
  }

  void Post(std::function<void()> task) {
    if (GetCurrentThreadId() == platform_thread_id_) {
      task();
      return;
    }

    {
      std::lock_guard<std::mutex> lock(mutex_);
      tasks_.push(std::move(task));
    }
    PostMessageW(window_, kTaskRunnerWindowMessage, 0, 0);
  }

 private:
  static LRESULT CALLBACK WindowProc(HWND window, UINT message, WPARAM wparam,
                                     LPARAM lparam) {
    if (message == WM_NCCREATE) {
      auto create_struct = reinterpret_cast<CREATESTRUCT*>(lparam);
      SetWindowLongPtr(
          window, GWLP_USERDATA,
          reinterpret_cast<LONG_PTR>(create_struct->lpCreateParams));
      return TRUE;
    }

    auto dispatcher = reinterpret_cast<PlatformThreadDispatcher*>(
        GetWindowLongPtr(window, GWLP_USERDATA));
    if (dispatcher != nullptr && message == kTaskRunnerWindowMessage) {
      dispatcher->ProcessTasks();
      return 0;
    }

    return DefWindowProc(window, message, wparam, lparam);
  }

  void ProcessTasks() {
    std::queue<std::function<void()>> tasks;
    {
      std::lock_guard<std::mutex> lock(mutex_);
      tasks.swap(tasks_);
    }

    while (!tasks.empty()) {
      tasks.front()();
      tasks.pop();
    }
  }

  PlatformThreadDispatcher() = default;

  HWND window_ = nullptr;
  DWORD platform_thread_id_ = 0;
  std::mutex mutex_;
  std::queue<std::function<void()>> tasks_;
};

template <typename T>
void ReplyOnPlatformThread(std::function<void(ErrorOr<T>)> result,
                           ErrorOr<T> reply) {
  PlatformThreadDispatcher::GetInstance().Post(
      [result = std::move(result), reply = std::move(reply)]() mutable {
        result(std::move(reply));
      });
}

struct EventSinkState {
  std::mutex mutex;
  std::unique_ptr<flutter::EventSink<flutter::EncodableValue>> events;
  bool active = true;
};

void SendSuccessOnPlatformThread(std::shared_ptr<EventSinkState> state,
                                 flutter::EncodableValue value) {
  if (!state) {
    return;
  }

  PlatformThreadDispatcher::GetInstance().Post(
      [state, value = std::move(value)]() mutable {
        std::lock_guard<std::mutex> lock(state->mutex);
        if (state->active && state->events) {
          state->events->Success(value);
        }
      });
}

void SendErrorOnPlatformThread(std::shared_ptr<EventSinkState> state,
                               const std::string& code,
                               const std::string& message,
                               flutter::EncodableValue details,
                               bool end_stream = false) {
  if (!state) {
    return;
  }

  PlatformThreadDispatcher::GetInstance().Post(
      [state, code, message, details = std::move(details), end_stream]() {
        std::lock_guard<std::mutex> lock(state->mutex);
        if (!state->active || !state->events) {
          return;
        }

        state->events->Error(code, message, details);
        if (end_stream) {
          state->events->EndOfStream();
          state->active = false;
        }
      });
}

void EndStreamOnPlatformThread(std::shared_ptr<EventSinkState> state) {
  if (!state) {
    return;
  }

  PlatformThreadDispatcher::GetInstance().Post([state]() {
    std::lock_guard<std::mutex> lock(state->mutex);
    if (state->active && state->events) {
      state->events->EndOfStream();
      state->active = false;
    }
  });
}

}  // namespace

// static
void CloudFirestorePlugin::RegisterWithRegistrar(
    flutter::PluginRegistrarWindows* registrar) {
  PlatformThreadDispatcher::GetInstance().Initialize();

  auto channel =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          registrar->messenger(), "cloud_firestore",
          &flutter::StandardMethodCodec::GetInstance());

  auto plugin = std::make_unique<CloudFirestorePlugin>();

  plugin->messenger_ = registrar->messenger();

  FirebaseFirestoreHostApi::SetUp(registrar->messenger(), plugin.get());

  registrar->AddPlugin(std::move(plugin));

  // Register for platform logging
  App::RegisterLibrary(kLibraryName.c_str(), getPluginVersion().c_str(),
                       nullptr);
}

firebase::firestore::FieldValue CloudFirestorePlugin::ConvertToFieldValue(
    const flutter::EncodableValue& variant) {
  if (std::holds_alternative<std::monostate>(variant)) {
    return firebase::firestore::FieldValue::Null();
  } else if (std::holds_alternative<bool>(variant)) {
    return firebase::firestore::FieldValue::Boolean(std::get<bool>(variant));
  } else if (std::holds_alternative<int32_t>(variant)) {
    return firebase::firestore::FieldValue::Integer(std::get<int32_t>(variant));
  } else if (std::holds_alternative<int64_t>(variant)) {
    return firebase::firestore::FieldValue::Integer(std::get<int64_t>(variant));
  } else if (std::holds_alternative<double>(variant)) {
    return firebase::firestore::FieldValue::Double(std::get<double>(variant));
  } else if (std::holds_alternative<std::string>(variant)) {
    return firebase::firestore::FieldValue::String(
        std::get<std::string>(variant));
  } else if (std::holds_alternative<flutter::EncodableList>(variant)) {
    const flutter::EncodableList& list =
        std::get<flutter::EncodableList>(variant);
    std::vector<firebase::firestore::FieldValue> convertedList;
    for (const auto& item : list) {
      convertedList.push_back(ConvertToFieldValue(item));
    }
    return firebase::firestore::FieldValue::Array(convertedList);
  } else if (std::holds_alternative<flutter::EncodableMap>(variant)) {
    const flutter::EncodableMap& map = std::get<flutter::EncodableMap>(variant);
    firebase::firestore::MapFieldValue convertedMap =
        ConvertToMapFieldValue(map);
    return firebase::firestore::FieldValue::Map(convertedMap);
  } else if (std::holds_alternative<flutter::CustomEncodableValue>(variant)) {
    const CustomEncodableValue& custom_value =
        std::get<CustomEncodableValue>(variant);

    using firebase::Timestamp;

    if (custom_value.type() ==
        typeid(firebase::firestore::FieldValue::Timestamp)) {
      const firebase::firestore::FieldValue& timestamp =
          std::any_cast<firebase::firestore::FieldValue>(custom_value);
      return timestamp;
    } else if (custom_value.type() ==
               typeid(firebase::firestore::DocumentReference)) {
      const firebase::firestore::DocumentReference& documentReference =
          std::any_cast<firebase::firestore::DocumentReference>(custom_value);
      return firebase::firestore::FieldValue::Reference(documentReference);
    }
    // check if nan and store it in number
    else if (custom_value.type() == typeid(double)) {
      const double& number = std::any_cast<double>(custom_value);
      return firebase::firestore::FieldValue::Double(number);
    }

    if (custom_value.type() == typeid(InvalidWriteData)) {
      throw std::invalid_argument(
          std::any_cast<const InvalidWriteData&>(custom_value).message);
    }

    const firebase::firestore::FieldValue& anyField =
        std::any_cast<firebase::firestore::FieldValue>(custom_value);
    return anyField;
  } else {
    // Add more types as needed
    // You may throw an exception or handle this some other way
    throw std::runtime_error("Unsupported EncodableValue type");
  }
}

std::map<std::string,
         std::unique_ptr<flutter::EventChannel<flutter::EncodableValue>>>
    event_channels_;
std::map<std::string, std::unique_ptr<flutter::StreamHandler<>>>
    stream_handlers_;
std::map<std::string, flutter::StreamHandler<flutter::EncodableValue>*>
    cloud_firestore_windows::CloudFirestorePlugin::transaction_handlers_;
std::map<std::string, std::shared_ptr<CloudFirestorePlugin::TransactionEntry>>
    cloud_firestore_windows::CloudFirestorePlugin::transactions_;
std::mutex cloud_firestore_windows::CloudFirestorePlugin::transactions_mutex_;
std::map<std::string, std::unique_ptr<firebase::firestore::Firestore>>
    cloud_firestore_windows::CloudFirestorePlugin::firestoreInstances_;

std::string RegisterEventChannelWithUUID(
    flutter::BinaryMessenger* messenger, std::string prefix, std::string uuid,
    std::unique_ptr<flutter::StreamHandler<flutter::EncodableValue>> handler) {
  std::string channelName = prefix + uuid;
  event_channels_[channelName] =
      std::make_unique<flutter::EventChannel<flutter::EncodableValue>>(
          messenger, channelName,
          &flutter::StandardMethodCodec::GetInstance(
              &FirebaseFirestoreHostApiCodecSerializer::GetInstance()));

  stream_handlers_[channelName] = std::move(handler);

  event_channels_[channelName]->SetStreamHandler(
      std::move(stream_handlers_[channelName]));

  return channelName;
}

std::string RegisterEventChannel(
    flutter::BinaryMessenger* messenger, std::string prefix,
    std::unique_ptr<flutter::StreamHandler<flutter::EncodableValue>> handler) {
  UUID uuid;
  UuidCreate(&uuid);
  char* str;
  UuidToStringA(&uuid, (RPC_CSTR*)&str);

  std::string channelName = prefix + str;
  event_channels_[channelName] =
      std::make_unique<flutter::EventChannel<flutter::EncodableValue>>(
          messenger, channelName,
          &flutter::StandardMethodCodec::GetInstance(
              &FirebaseFirestoreHostApiCodecSerializer::GetInstance()));
  stream_handlers_[channelName] = std::move(handler);

  event_channels_[channelName]->SetStreamHandler(
      std::move(stream_handlers_[channelName]));

  return str;
}

CloudFirestorePlugin::CloudFirestorePlugin() {}

CloudFirestorePlugin::~CloudFirestorePlugin() {}

Firestore* GetFirestoreFromPigeon(const FirestorePigeonFirebaseApp& pigeonApp) {
  std::string cacheKey =
      pigeonApp.app_name() + "-" + pigeonApp.database_u_r_l();

  if (CloudFirestorePlugin::firestoreInstances_.find(cacheKey) !=
      CloudFirestorePlugin::firestoreInstances_.end()) {
    return CloudFirestorePlugin::firestoreInstances_[cacheKey].get();
  }

  App* app = App::GetInstance(pigeonApp.app_name().c_str());

  Firestore* firestore =
      Firestore::GetInstance(app, pigeonApp.database_u_r_l().c_str());

  firebase::firestore::Settings settings;

  if (pigeonApp.settings().persistence_enabled()) {
    // The getter returns `const bool*` (null when unset); dereference to read
    // the actual value rather than testing pointer presence.
    bool persistEnabled = *pigeonApp.settings().persistence_enabled();
    settings.set_persistence_enabled(persistEnabled);

    // This is the maximum amount of cache allowed. We use the same number on
    // android.
    int64_t size = 104857600;

    if (pigeonApp.settings().cache_size_bytes()) {
      const int64_t* cacheSizeBytes = pigeonApp.settings().cache_size_bytes();
      if (*cacheSizeBytes != -1) {
        size = *cacheSizeBytes;
      }
    }

    if (persistEnabled) {
      settings.set_cache_size_bytes(size);
    }
  }

  if (pigeonApp.settings().host()) {
    settings.set_host(*pigeonApp.settings().host());

    // Only allow changing ssl if host is also specified.
    settings.set_ssl_enabled(false);
  }

  firestore->set_settings(settings);

  CloudFirestorePlugin::firestoreInstances_[cacheKey] =
      std::unique_ptr<firebase::firestore::Firestore>(firestore);

  return firestore;
}

std::string CloudFirestorePlugin::GetErrorCode(
    firebase::firestore::Error error) {
  switch (error) {
    case kErrorOk:
      return "ok";
    case kErrorCancelled:
      return "cancelled";
    case kErrorUnknown:
      return "unknown";
    case kErrorInvalidArgument:
      return "invalid-argument";
    case kErrorDeadlineExceeded:
      return "deadline-exceeded";
    case kErrorNotFound:
      return "not-found";
    case kErrorAlreadyExists:
      return "already-exists";
    case kErrorPermissionDenied:
      return "permission-denied";
    case kErrorResourceExhausted:
      return "resource-exhausted";
    case kErrorFailedPrecondition:
      return "failed-precondition";
    case kErrorAborted:
      return "aborted";
    case kErrorOutOfRange:
      return "out-of-range";
    case kErrorUnimplemented:
      return "unimplemented";
    case kErrorInternal:
      return "internal";
    case kErrorUnavailable:
      return "unavailable";
    case kErrorDataLoss:
      return "data-loss";
    case kErrorUnauthenticated:
      return "unauthenticated";
    default:
      return "unknown-error";
  }
}

FlutterError CloudFirestorePlugin::ParseError(
    const firebase::FutureBase& completed_future) {
  const firebase::firestore::Error errorCode =
      static_cast<const firebase::firestore::Error>(completed_future.error());

  EncodableMap details;
  details[EncodableValue("code")] =
      EncodableValue(CloudFirestorePlugin::GetErrorCode(errorCode));
  details[EncodableValue("message")] =
      EncodableValue(completed_future.error_message());

  return FlutterError("firebase_firestore", completed_future.error_message(),
                      details);
}

firebase::firestore::Source GetSourceFromPigeon(const Source& pigeonSource) {
  switch (pigeonSource) {
    case Source::kServerAndCache:
    default:
      return firebase::firestore::Source::kDefault;
    case Source::kServer:
      return firebase::firestore::Source::kServer;
    case Source::kCache:
      return firebase::firestore::Source::kCache;
  }
}

firebase::firestore::DocumentSnapshot::ServerTimestampBehavior
GetServerTimestampBehaviorFromPigeon(
    const ServerTimestampBehavior& pigeonServerTimestampBehavior) {
  switch (pigeonServerTimestampBehavior) {
    case ServerTimestampBehavior::kEstimate:
      return firebase::firestore::DocumentSnapshot::ServerTimestampBehavior::
          kEstimate;
    case ServerTimestampBehavior::kPrevious:
      return firebase::firestore::DocumentSnapshot::ServerTimestampBehavior::
          kPrevious;
    case ServerTimestampBehavior::kNone:
    default:
      return firebase::firestore::DocumentSnapshot::ServerTimestampBehavior::
          kNone;
  }
}

EncodableValue CloudFirestorePlugin::ConvertFieldValueToEncodableValue(
    const FieldValue& fieldValue) {
  switch (fieldValue.type()) {
    case FieldValue::Type::kNull:
      return EncodableValue();

    case FieldValue::Type::kBoolean:
      return EncodableValue(fieldValue.boolean_value());

    case FieldValue::Type::kInteger:
      return EncodableValue(static_cast<int64_t>(fieldValue.integer_value()));

    case FieldValue::Type::kDouble:
      return EncodableValue(fieldValue.double_value());

    case FieldValue::Type::kTimestamp:
      // Assuming timestamp can be converted to int64_t or some other type that
      // EncodableValue accepts
      return CustomEncodableValue(fieldValue.timestamp_value());

    case FieldValue::Type::kString:
      return EncodableValue(fieldValue.string_value());

    case FieldValue::Type::kBlob: {
      std::vector<uint8_t> bytes;
      if (fieldValue.blob_size() > 0) {
        bytes.assign(fieldValue.blob_value(),
                     fieldValue.blob_value() + fieldValue.blob_size());
      }
      return CustomEncodableValue(bytes);
    }

    case FieldValue::Type::kMap: {
      EncodableMap encodableMap;
      for (const auto& [key, val] : fieldValue.map_value()) {
        encodableMap[EncodableValue(key)] =
            ConvertFieldValueToEncodableValue(val);
      }
      return EncodableValue(encodableMap);
    }

    case FieldValue::Type::kArray: {
      flutter::EncodableList encodableList;
      for (const auto& val : fieldValue.array_value()) {
        encodableList.push_back(ConvertFieldValueToEncodableValue(val));
      }
      return encodableList;
    }

    case FieldValue::Type::kGeoPoint: {
      return CustomEncodableValue(fieldValue.geo_point_value());
    }

    case FieldValue::Type::kReference: {
      return CustomEncodableValue(fieldValue.reference_value());
    }

    default:
      return EncodableValue(nullptr);
  }
}

flutter::EncodableMap ConvertToEncodableMap(
    const firebase::firestore::MapFieldValue& originalMap) {
  EncodableMap convertedMap;
  for (const auto& kv : originalMap) {
    EncodableValue key = EncodableValue(kv.first);
    EncodableValue value =
        CloudFirestorePlugin::ConvertFieldValueToEncodableValue(
            kv.second);         // convert FieldValue to EncodableValue
    convertedMap[key] = value;  // insert into the new map
  }
  return convertedMap;
}

InternalSnapshotMetadata ParseSnapshotMetadata(
    const firebase::firestore::SnapshotMetadata& metadata) {
  InternalSnapshotMetadata pigeonSnapshotMetadata = InternalSnapshotMetadata(
      metadata.has_pending_writes(), metadata.is_from_cache());
  return pigeonSnapshotMetadata;
}

InternalDocumentSnapshot ParseDocumentSnapshot(
    DocumentSnapshot document,
    DocumentSnapshot::ServerTimestampBehavior serverTimestampBehavior) {
  flutter::EncodableMap tempMap =
      ConvertToEncodableMap(document.GetData(serverTimestampBehavior));

  if (tempMap.empty()) {
    return InternalDocumentSnapshot(document.reference().path(), nullptr,
                                    ParseSnapshotMetadata(document.metadata()));
  }

  InternalDocumentSnapshot pigeonDocumentSnapshot =
      InternalDocumentSnapshot(document.reference().path(), &tempMap,
                               ParseSnapshotMetadata(document.metadata()));
  return pigeonDocumentSnapshot;
}

flutter::EncodableList ParseDocumentSnapshots(
    std::vector<DocumentSnapshot> documents,
    DocumentSnapshot::ServerTimestampBehavior serverTimestampBehavior) {
  flutter::EncodableList pigeonDocumentSnapshot = flutter::EncodableList();

  for (const auto& document : documents) {
    pigeonDocumentSnapshot.push_back(CustomEncodableValue(
        ParseDocumentSnapshot(document, serverTimestampBehavior)));
  }
  return pigeonDocumentSnapshot;
}

DocumentChangeType ParseDocumentChangeType(
    const firebase::firestore::DocumentChange::Type& type) {
  switch (type) {
    case firebase::firestore::DocumentChange::Type::kAdded:
      return DocumentChangeType::kAdded;
    case firebase::firestore::DocumentChange::Type::kRemoved:
      return DocumentChangeType::kRemoved;
    case firebase::firestore::DocumentChange::Type::kModified:
      return DocumentChangeType::kModified;
  }

  throw std::invalid_argument("Invalid DocumentChangeType");
}

InternalDocumentChange ParseDocumentChange(
    const firebase::firestore::DocumentChange& document_change,
    DocumentSnapshot::ServerTimestampBehavior serverTimestampBehavior) {
  InternalDocumentChange pigeonDocumentChange = InternalDocumentChange(
      ParseDocumentChangeType(document_change.type()),
      ParseDocumentSnapshot(document_change.document(),
                            serverTimestampBehavior),
      document_change.old_index(), document_change.new_index());
  return pigeonDocumentChange;
}

flutter::EncodableList ParseDocumentChanges(
    std::vector<firebase::firestore::DocumentChange> document_changes,
    DocumentSnapshot::ServerTimestampBehavior serverTimestampBehavior) {
  flutter::EncodableList pigeonDocumentChanges = flutter::EncodableList();
  for (const auto& document_change : document_changes) {
    pigeonDocumentChanges.push_back(CustomEncodableValue(
        ParseDocumentChange(document_change, serverTimestampBehavior)));
  }
  return pigeonDocumentChanges;
}

InternalQuerySnapshot ParseQuerySnapshot(
    const firebase::firestore::QuerySnapshot* query_snapshot,
    DocumentSnapshot::ServerTimestampBehavior serverTimestampBehavior) {
  InternalQuerySnapshot pigeonQuerySnapshot = InternalQuerySnapshot(
      ParseDocumentSnapshots(query_snapshot->documents(),
                             serverTimestampBehavior),
      ParseDocumentChanges(query_snapshot->DocumentChanges(),
                           serverTimestampBehavior),
      ParseSnapshotMetadata(query_snapshot->metadata()));

  return pigeonQuerySnapshot;
}

std::vector<firebase::firestore::FieldValue> ConvertToFieldValueList(
    const flutter::EncodableList& originalList) {
  std::vector<firebase::firestore::FieldValue> convertedList;
  for (const auto& item : originalList) {
    firebase::firestore::FieldValue convertedItem =
        CloudFirestorePlugin::ConvertToFieldValue(item);
    convertedList.push_back(convertedItem);
  }
  return convertedList;
}

std::optional<std::string> RejectedFieldSegment(const std::string& segment) {
  if (segment.empty()) {
    return "Invalid data. Document fields must not be empty";
  }
  if (segment.size() >= 2 && segment.compare(0, 2, "__") == 0 &&
      segment.compare(segment.size() - 2, 2, "__") == 0) {
    return "Invalid data. Document fields cannot begin and end with \"__\"";
  }
  return std::nullopt;
}

std::optional<std::string> RejectedWriteValue(const EncodableValue& value,
                                              bool inside_array,
                                              bool parent_is_array,
                                              const char* delete_rejection);

std::optional<std::string> RejectedFieldValue(const FieldValue& field,
                                              bool inside_array,
                                              bool parent_is_array,
                                              const char* delete_rejection) {
  switch (field.type()) {
    case FieldValue::Type::kDelete:
      if (inside_array) {
        return "Invalid data. Field values are not supported inside arrays";
      }
      if (delete_rejection != nullptr) {
        return delete_rejection;
      }
      return std::nullopt;
    case FieldValue::Type::kServerTimestamp:
    case FieldValue::Type::kIncrementInteger:
    case FieldValue::Type::kIncrementDouble:
    case FieldValue::Type::kArrayUnion:
    case FieldValue::Type::kArrayRemove:
      if (inside_array) {
        return "Invalid data. Field values are not supported inside arrays";
      }
      return std::nullopt;
    case FieldValue::Type::kArray:
      if (parent_is_array) {
        return "Invalid data. Nested arrays are not supported";
      }
      for (const FieldValue& element : field.array_value()) {
        if (auto message =
                RejectedFieldValue(element, true, true, delete_rejection)) {
          return message;
        }
      }
      return std::nullopt;
    case FieldValue::Type::kMap:
      for (const auto& entry : field.map_value()) {
        if (auto message = RejectedFieldSegment(entry.first)) {
          return message;
        }
        if (auto message = RejectedFieldValue(entry.second, inside_array, false,
                                              delete_rejection)) {
          return message;
        }
      }
      return std::nullopt;
    default:
      return std::nullopt;
  }
}

std::optional<std::string> RejectedWriteMap(const EncodableMap& map,
                                            bool inside_array,
                                            const char* delete_rejection) {
  for (const auto& entry : map) {
    if (const auto* key = std::get_if<std::string>(&entry.first)) {
      if (auto message = RejectedFieldSegment(*key)) {
        return message;
      }
    }
    if (auto message = RejectedWriteValue(entry.second, inside_array, false,
                                          delete_rejection)) {
      return message;
    }
  }
  return std::nullopt;
}

std::optional<std::string> RejectedWriteValue(const EncodableValue& value,
                                              bool inside_array,
                                              bool parent_is_array,
                                              const char* delete_rejection) {
  if (const auto* nested = std::get_if<EncodableMap>(&value)) {
    return RejectedWriteMap(*nested, inside_array, delete_rejection);
  }
  if (const auto* list = std::get_if<EncodableList>(&value)) {
    if (parent_is_array) {
      return "Invalid data. Nested arrays are not supported";
    }
    return RejectedArrayElements(*list);
  }
  if (const auto* custom = std::get_if<CustomEncodableValue>(&value)) {
    if (custom->type() == typeid(InvalidWriteData)) {
      return std::any_cast<const InvalidWriteData&>(*custom).message;
    }
    if (custom->type() == typeid(FieldValue)) {
      return RejectedFieldValue(std::any_cast<const FieldValue&>(*custom),
                                inside_array, parent_is_array,
                                delete_rejection);
    }
  }
  return std::nullopt;
}

std::optional<std::string> RejectedArrayElements(
    const EncodableList& elements) {
  for (const EncodableValue& element : elements) {
    if (auto message = RejectedWriteValue(element, true, true, nullptr)) {
      return message;
    }
  }
  return std::nullopt;
}

bool IsDeleteFieldValue(const EncodableValue& value) {
  const auto* custom = std::get_if<CustomEncodableValue>(&value);
  if (custom == nullptr || custom->type() != typeid(FieldValue)) {
    return false;
  }
  return std::any_cast<const FieldValue&>(*custom).type() ==
         FieldValue::Type::kDelete;
}

std::optional<std::string> RejectedUpdateMap(const EncodableMap& map) {
  for (const auto& entry : map) {
    if (const auto* key = std::get_if<std::string>(&entry.first)) {
      if (auto message = RejectedFieldSegment(*key)) {
        return message;
      }
    } else if (const auto* custom =
                   std::get_if<CustomEncodableValue>(&entry.first)) {
      if (custom->type() == typeid(DecodedFieldPath)) {
        const DecodedFieldPath& decoded =
            std::any_cast<const DecodedFieldPath&>(*custom);
        for (const std::string& segment : decoded.segments) {
          if (auto message = RejectedFieldSegment(segment)) {
            return message;
          }
        }
      }
    }
    if (IsDeleteFieldValue(entry.second)) {
      continue;
    }
    if (auto message = RejectedWriteValue(
            entry.second, false, false,
            "Invalid data. FieldValue::Delete() can only appear at the top "
            "level of your update data")) {
      return message;
    }
  }
  return std::nullopt;
}

std::optional<std::string> RejectedMergeFields(const EncodableList& fields) {
  for (const auto& field : fields) {
    const auto& segments = std::get<EncodableList>(field);
    for (const auto& segment : segments) {
      if (auto message = RejectedFieldSegment(std::get<std::string>(segment))) {
        return message;
      }
    }
  }
  return std::nullopt;
}

bool SetAllowsDelete(const InternalDocumentOption* option) {
  if (option == nullptr) {
    return false;
  }
  if (option->merge() != nullptr && *option->merge()) {
    return true;
  }
  return option->merge_fields() != nullptr;
}

std::optional<std::string> RejectedWriteCommand(
    InternalTransactionType type, const EncodableMap* data,
    const InternalDocumentOption* option) {
  if (data != nullptr) {
    std::optional<std::string> message;
    if (type == InternalTransactionType::kUpdate) {
      message = RejectedUpdateMap(*data);
    } else if (type == InternalTransactionType::kSet) {
      const char* delete_rejection = nullptr;
      if (!SetAllowsDelete(option)) {
        delete_rejection =
            "Invalid data. FieldValue::Delete() can only be used with "
            "Update() and Set() with merge == true";
      }
      message = RejectedWriteMap(*data, false, delete_rejection);
    }
    if (message.has_value()) {
      return message;
    }
  }
  if (option != nullptr && option->merge_fields() != nullptr) {
    return RejectedMergeFields(*option->merge_fields());
  }
  return std::nullopt;
}

std::optional<std::string> RejectedQueryValue(const EncodableValue& value);

std::optional<std::string> RejectedQueryMap(const EncodableMap& map) {
  for (const auto& entry : map) {
    if (const auto* key = std::get_if<std::string>(&entry.first)) {
      if (key->empty()) {
        return "Invalid data. Document fields must not be empty";
      }
    }
    if (auto message = RejectedQueryValue(entry.second)) {
      return message;
    }
  }
  return std::nullopt;
}

std::optional<std::string> RejectedQueryValue(const EncodableValue& value) {
  if (const auto* map = std::get_if<EncodableMap>(&value)) {
    return RejectedQueryMap(*map);
  }
  if (const auto* list = std::get_if<EncodableList>(&value)) {
    for (const EncodableValue& element : *list) {
      if (auto message = RejectedQueryValue(element)) {
        return message;
      }
    }
  }
  return std::nullopt;
}

void ThrowIfRejectedQueryValue(const EncodableValue& value) {
  if (auto message = RejectedQueryValue(value)) {
    throw std::invalid_argument(*message);
  }
}

void ThrowIfRejectedQueryValues(const EncodableList& values) {
  for (const EncodableValue& value : values) {
    ThrowIfRejectedQueryValue(value);
  }
}

FlutterError InvalidDocumentField(const std::string& message) {
  EncodableMap details;
  details[EncodableValue("code")] = EncodableValue("invalid-argument");
  details[EncodableValue("message")] = EncodableValue(message);
  return FlutterError("firebase_firestore", message, details);
}

firebase::firestore::FieldPath FieldPathFromEncodable(
    const EncodableValue& value) {
  const CustomEncodableValue& custom = std::get<CustomEncodableValue>(value);
  if (custom.type() == typeid(firebase::firestore::FieldPath)) {
    return std::any_cast<const firebase::firestore::FieldPath&>(custom);
  }

  const DecodedFieldPath& decoded =
      std::any_cast<const DecodedFieldPath&>(custom);
  for (const std::string& segment : decoded.segments) {
    if (segment.empty()) {
      throw std::invalid_argument(
          "Invalid data. Document fields must not be empty");
    }
  }
  return firebase::firestore::FieldPath(decoded.segments);
}

firebase::firestore::MapFieldValue ConvertToMapFieldValue(
    const EncodableMap& originalMap) {
  firebase::firestore::MapFieldValue convertedMap;

  for (const auto& kv : originalMap) {
    if (std::holds_alternative<std::string>(kv.first)) {
      std::string key = std::get<std::string>(kv.first);
      firebase::firestore::FieldValue value =
          CloudFirestorePlugin::ConvertToFieldValue(kv.second);
      convertedMap[key] = value;
    } else {
      // Handle or skip non-string keys
      // You may throw an exception or handle this some other way
      throw std::runtime_error("Unsupported key type");
    }
  }

  return convertedMap;
}

using flutter::CustomEncodableValue;

firebase::firestore::MapFieldPathValue ConvertToMapFieldPathValue(
    const EncodableMap& originalMap) {
  firebase::firestore::MapFieldPathValue convertedMap;

  for (const auto& kv : originalMap) {
    if (std::holds_alternative<std::string>(kv.first)) {
      std::string key = std::get<std::string>(kv.first);
      std::vector<std::string> convertedList;
      convertedList.push_back(key);

      firebase::firestore::FieldValue value =
          CloudFirestorePlugin::ConvertToFieldValue(kv.second);
      convertedMap[FieldPath(convertedList)] = value;
    } else if (std::holds_alternative<CustomEncodableValue>(kv.first)) {
      const firebase::firestore::FieldPath field_path =
          FieldPathFromEncodable(kv.first);
      firebase::firestore::FieldValue value =
          CloudFirestorePlugin::ConvertToFieldValue(kv.second);
      convertedMap[field_path] = value;
    } else {
      // Handle or skip non-string keys
      // You may throw an exception or handle this some other way
      throw std::runtime_error("Unsupported key type");
    }
  }

  return convertedMap;
}

class LoadBundleStreamHandler
    : public flutter::StreamHandler<flutter::EncodableValue> {
 public:
  LoadBundleStreamHandler(Firestore* firestore, std::string bundle) {
    firestore_ = firestore;
    bundle_ = bundle;
  }

  std::unique_ptr<flutter::StreamHandlerError<flutter::EncodableValue>>
  OnListenInternal(
      const flutter::EncodableValue* arguments,
      std::unique_ptr<flutter::EventSink<flutter::EncodableValue>>&& events)
      override {
    events_state_ = std::make_shared<EventSinkState>();
    events_state_->events = std::move(events);
    events.reset();
    firestore_->LoadBundle(
        bundle_,
        [events_state = events_state_](const LoadBundleTaskProgress& progress) {
          flutter::EncodableMap map;
          map[flutter::EncodableValue("bytesLoaded")] =
              flutter::EncodableValue(progress.bytes_loaded());
          map[flutter::EncodableValue("documentsLoaded")] =
              flutter::EncodableValue(progress.documents_loaded());
          map[flutter::EncodableValue("totalBytes")] =
              flutter::EncodableValue(progress.total_bytes());
          map[flutter::EncodableValue("totalDocuments")] =
              flutter::EncodableValue(progress.total_documents());
          switch (progress.state()) {
            case LoadBundleTaskProgress::State::kError: {
              EncodableMap details;
              details[EncodableValue("code")] =
                  EncodableValue("load-bundle-error");
              details[EncodableValue("message")] =
                  EncodableValue("Error loading the bundle");

              SendErrorOnPlatformThread(events_state, "firebase_firestore",
                                        "Error loading the bundle",
                                        EncodableValue(details), true);
              return;
            }
            case LoadBundleTaskProgress::State::kInProgress: {
              std::cout << "Bytes loaded from bundle: "
                        << progress.bytes_loaded() << std::endl;
              map[flutter::EncodableValue("taskState")] =
                  flutter::EncodableValue("running");

              SendSuccessOnPlatformThread(events_state, EncodableValue(map));
              break;
            }
            case LoadBundleTaskProgress::State::kSuccess: {
              std::cout << "Bundle load succeeded" << std::endl;
              map[flutter::EncodableValue("taskState")] =
                  flutter::EncodableValue("success");

              SendSuccessOnPlatformThread(events_state, EncodableValue(map));
              EndStreamOnPlatformThread(events_state);
              break;
            }
          }
        });
    return nullptr;
  }

  std::unique_ptr<flutter::StreamHandlerError<flutter::EncodableValue>>
  OnCancelInternal(const flutter::EncodableValue* arguments) override {
    EndStreamOnPlatformThread(events_state_);
    return nullptr;
  }

 private:
  Firestore* firestore_;
  std::shared_ptr<EventSinkState> events_state_;
  std::string bundle_;
};

void CloudFirestorePlugin::LoadBundle(
    const FirestorePigeonFirebaseApp& app, const std::vector<uint8_t>& bundle,
    std::function<void(ErrorOr<std::string> reply)> result) {
  Firestore* firestore = GetFirestoreFromPigeon(app);

  std::string bundleConverted(bundle.begin(), bundle.end());

  auto handler =
      std::make_unique<LoadBundleStreamHandler>(firestore, bundleConverted);

  std::string channelName = RegisterEventChannel(
      messenger_, "plugins.flutter.io/firebase_firestore/loadBundle/",
      std::move(handler));

  result(channelName);
}

using firebase::Future;
using firebase::firestore::Query;
using firebase::firestore::QuerySnapshot;

void CloudFirestorePlugin::NamedQueryGet(
    const FirestorePigeonFirebaseApp& app, const std::string& name,
    const InternalGetOptions& options,
    std::function<void(ErrorOr<InternalQuerySnapshot> reply)> result) {
  Firestore* firestore = GetFirestoreFromPigeon(app);
  Future<Query> future = firestore->NamedQuery(name.c_str());

  future.OnCompletion([result, options](const Future<Query>& completed_future) {
    const Query* query = completed_future.result();

    if (query == nullptr) {
      result(
          FlutterError("Named query has not been found. Please check it has "
                       "been loaded properly via loadBundle()."));
      return;
    }

    using firebase::firestore::QuerySnapshot;

    query->Get(GetSourceFromPigeon(options.source()))
        .OnCompletion(
            [result, options](const Future<QuerySnapshot>& completed_future) {
              if (completed_future.error() == firebase::firestore::kErrorOk) {
                const QuerySnapshot* query_snapshot = completed_future.result();
                result(ParseQuerySnapshot(
                    query_snapshot, GetServerTimestampBehaviorFromPigeon(
                                        options.server_timestamp_behavior())));
              } else {
                result(CloudFirestorePlugin::ParseError(completed_future));
                return;
              }
            });
  });
}

void CloudFirestorePlugin::ClearPersistence(
    const FirestorePigeonFirebaseApp& app,
    std::function<void(std::optional<FlutterError> reply)> result) {
  Firestore* firestore = GetFirestoreFromPigeon(app);
  firestore->ClearPersistence().OnCompletion(
      [result](const Future<void>& completed_future) {
        if (completed_future.error() == firebase::firestore::kErrorOk) {
          result(std::nullopt);
        } else {
          result(CloudFirestorePlugin::ParseError(completed_future));
          return;
        }
      });
}

void CloudFirestorePlugin::DisableNetwork(
    const FirestorePigeonFirebaseApp& app,
    std::function<void(std::optional<FlutterError> reply)> result) {
  Firestore* firestore = GetFirestoreFromPigeon(app);
  firestore->DisableNetwork().OnCompletion(
      [result](const Future<void>& completed_future) {
        if (completed_future.error() == firebase::firestore::kErrorOk) {
          result(std::nullopt);
        } else {
          result(CloudFirestorePlugin::ParseError(completed_future));
          return;
        }
      });
}

void CloudFirestorePlugin::EnableNetwork(
    const FirestorePigeonFirebaseApp& app,
    std::function<void(std::optional<FlutterError> reply)> result) {
  Firestore* firestore = GetFirestoreFromPigeon(app);
  firestore->EnableNetwork().OnCompletion(
      [result](const Future<void>& completed_future) {
        if (completed_future.error() == firebase::firestore::kErrorOk) {
          result(std::nullopt);
        } else {
          result(CloudFirestorePlugin::ParseError(completed_future));
          return;
        }
      });
}

void CloudFirestorePlugin::Terminate(
    const FirestorePigeonFirebaseApp& app,
    std::function<void(std::optional<FlutterError> reply)> result) {
  std::string cacheKey = app.app_name() + "-" + app.database_u_r_l();
  Firestore* firestore = GetFirestoreFromPigeon(app);
  firestore->Terminate().OnCompletion(
      [result, cacheKey](const Future<void>& completed_future) {
        if (completed_future.error() == firebase::firestore::kErrorOk) {
          CloudFirestorePlugin::firestoreInstances_.erase(cacheKey);
          result(std::nullopt);
        } else {
          result(CloudFirestorePlugin::ParseError(completed_future));
          return;
        }
      });
}

void CloudFirestorePlugin::WaitForPendingWrites(
    const FirestorePigeonFirebaseApp& app,
    std::function<void(std::optional<FlutterError> reply)> result) {
  Firestore* firestore = GetFirestoreFromPigeon(app);
  firestore->WaitForPendingWrites().OnCompletion(
      [result](const Future<void>& completed_future) {
        if (completed_future.error() == firebase::firestore::kErrorOk) {
          result(std::nullopt);
        } else {
          result(CloudFirestorePlugin::ParseError(completed_future));
          return;
        }
      });
}

void CloudFirestorePlugin::SetIndexConfiguration(
    const FirestorePigeonFirebaseApp& app,
    const std::string& index_configuration,
    std::function<void(std::optional<FlutterError> reply)> result) {
  // TODO: not available in C++ SDK
  result(FlutterError("Not available in C++ SDK"));
}

void CloudFirestorePlugin::SetLoggingEnabled(
    bool logging_enabled,
    std::function<void(std::optional<FlutterError> reply)> result) {
  firebase::firestore::Firestore::set_log_level(
      logging_enabled ? firebase::LogLevel::kLogLevelDebug
                      : firebase::LogLevel::kLogLevelError);
  result(std::nullopt);
}

class SnapshotInSyncStreamHandler
    : public flutter::StreamHandler<flutter::EncodableValue> {
 public:
  SnapshotInSyncStreamHandler(Firestore* firestore) { firestore_ = firestore; }

  std::unique_ptr<flutter::StreamHandlerError<flutter::EncodableValue>>
  OnListenInternal(
      const flutter::EncodableValue* arguments,
      std::unique_ptr<flutter::EventSink<flutter::EncodableValue>>&& events)
      override {
    events_state_ = std::make_shared<EventSinkState>();
    events_state_->events = std::move(events);
    events.reset();
    // We do this to bind the event to the main channel
    auto boundSendEvent =
        std::bind(&SnapshotInSyncStreamHandler::SendEvent, this);
    this->SetSendEventFunction(boundSendEvent);

    listener_ = firestore_->AddSnapshotsInSyncListener([this]() {
      if (sendEventFunc_) sendEventFunc_();
    });
    return nullptr;
  }

  std::unique_ptr<flutter::StreamHandlerError<flutter::EncodableValue>>
  OnCancelInternal(const flutter::EncodableValue* arguments) override {
    listener_.Remove();
    EndStreamOnPlatformThread(events_state_);
    return nullptr;
  }

  void SetSendEventFunction(std::function<void()> func) {
    sendEventFunc_ = func;
  }

  void SendEvent() {
    SendSuccessOnPlatformThread(events_state_, flutter::EncodableValue());
  }

 private:
  Firestore* firestore_;
  ListenerRegistration listener_;
  std::shared_ptr<EventSinkState> events_state_;
  std::function<void()> sendEventFunc_;
};

void CloudFirestorePlugin::SnapshotsInSyncSetup(
    const FirestorePigeonFirebaseApp& app,
    std::function<void(ErrorOr<std::string> reply)> result) {
  Firestore* firestore = GetFirestoreFromPigeon(app);

  auto handler = std::make_unique<SnapshotInSyncStreamHandler>(firestore);

  UUID uuid;
  UuidCreate(&uuid);
  char* str;
  UuidToStringA(&uuid, (RPC_CSTR*)&str);
  std::string snapshotInSyncId(str);

  std::string channelName = RegisterEventChannelWithUUID(
      messenger_, "plugins.flutter.io/firebase_firestore/snapshotsInSync/",
      snapshotInSyncId, std::move(handler));
  result(snapshotInSyncId);
}

class TransactionStreamHandler
    : public flutter::StreamHandler<flutter::EncodableValue> {
 public:
  TransactionStreamHandler(Firestore* firestore, long timeout, int maxAttempts,
                           std::string transactionId)
      : firestore_(firestore),
        timeout_(timeout),
        maxAttempts_(maxAttempts),
        transactionId_(transactionId) {}

  void ReceiveTransactionResponse(
      InternalTransactionResult resultType,
      std::vector<InternalTransactionCommand> commands) {
    response_.Complete(resultType, std::move(commands));
  }

  std::unique_ptr<flutter::StreamHandlerError<flutter::EncodableValue>>
  OnListenInternal(
      const flutter::EncodableValue* arguments,
      std::unique_ptr<flutter::EventSink<flutter::EncodableValue>>&& events)
      override {
    events_state_ = std::make_shared<EventSinkState>();
    events_state_->events = std::move(events);
    events.reset();
    TransactionOptions options;
    options.set_max_attempts(maxAttempts_);

    firestore_
        ->RunTransaction(
            options,
            [this](Transaction& transaction, std::string& str) -> Error {
              {
                auto entry =
                    std::make_shared<CloudFirestorePlugin::TransactionEntry>();
                {
                  std::lock_guard<std::mutex> entry_lock(entry->mutex);
                  entry->transaction = &transaction;
                }
                std::lock_guard<std::mutex> lock(
                    CloudFirestorePlugin::transactions_mutex_);
                CloudFirestorePlugin::transactions_[transactionId_] =
                    std::move(entry);
              }

              flutter::EncodableMap map;
              map.emplace("appName", firestore_->app()->name());
              response_.Reset();
              SendSuccessOnPlatformThread(events_state_,
                                          flutter::EncodableValue(map));

              InternalTransactionResult resultType;
              std::vector<InternalTransactionCommand> commands;
              const TransactionResponseStatus status = response_.WaitFor(
                  std::chrono::milliseconds(timeout_), resultType, commands);
              ReleaseTransaction();

              switch (status) {
                case TransactionResponseStatus::kTimedOut:
                  reported_deadline_.store(true);
                  SendDeadlineExceeded();
                  // deadline-exceeded is retryable, so the SDK would try again.
                  return Error::kErrorOutOfRange;
                case TransactionResponseStatus::kCancelled:
                  return Error::kErrorCancelled;
                case TransactionResponseStatus::kReceived:
                  break;
              }

              if (resultType == InternalTransactionResult::kFailure) {
                return Error::kErrorAborted;
              }
              if (commands.empty()) return Error::kErrorOk;

              try {
                for (InternalTransactionCommand& command : commands) {
                  if (auto message = RejectedWriteCommand(
                          command.type(), command.data(), command.option())) {
                    str = *message;
                    return Error::kErrorInvalidArgument;
                  }

                  std::string path = command.path();
                  InternalTransactionType type = command.type();
                  if (path.empty() /* or some other invalid condition */) {
                    std::cerr << "Path is invalid: " << path << std::endl;
                    continue;  // Skip this iteration.
                  }

                  std::cout << "Before: " << path << std::endl;  // Debug print.

                  DocumentReference reference = firestore_->Document(path);
                  std::cout << "After: " << command.path()
                            << std::endl;  // debug print

                  switch (type) {
                    case InternalTransactionType::kSet:
                      std::cout << "Transaction set" << path
                                << std::endl;  // Debug print.

                      if (command.option()->merge() != nullptr &&
                          command.option()->merge()) {
                        transaction.Set(reference,
                                        ConvertToMapFieldValue(*command.data()),
                                        SetOptions::Merge());
                      } else if (command.option()->merge_fields()) {
                        transaction.Set(
                            reference, ConvertToMapFieldValue(*command.data()),
                            SetOptions::MergeFieldPaths(
                                ConvertToFieldPathVector(
                                    *command.option()->merge_fields())));
                      } else {
                        transaction.Set(
                            reference, ConvertToMapFieldValue(*command.data()));
                      }

                      break;
                    case InternalTransactionType::kUpdate:
                      std::cout << "Transaction update" << path
                                << std::endl;  // Debug print.

                      transaction.Update(reference, ConvertToMapFieldPathValue(
                                                        *command.data()));
                      break;
                    case InternalTransactionType::kDeleteType:
                      std::cout << "Transaction delete" << path
                                << std::endl;  // Debug print.

                      transaction.Delete(reference);
                      break;
                  }
                }
              } catch (const std::exception& error) {
                str = error.what();
                return Error::kErrorInvalidArgument;
              }
              return Error::kErrorOk;
            })
        .OnCompletion([this](const Future<void>& completed_future) {
          if (reported_deadline_.load()) {
            EndStreamOnPlatformThread(events_state_);
            return;
          }
          flutter::EncodableMap result;
          if (completed_future.error() == firebase::firestore::kErrorOk) {
            result.insert(std::make_pair(flutter::EncodableValue("complete"),
                                         flutter::EncodableValue(true)));
            SendSuccessOnPlatformThread(events_state_,
                                        flutter::EncodableValue(result));
          } else {
            // runTransaction reads this success payload. An EventChannel
            // error never reaches the transaction future.
            const firebase::firestore::Error errorCode =
                static_cast<firebase::firestore::Error>(
                    completed_future.error());
            EncodableMap error;
            error[EncodableValue("code")] =
                EncodableValue(CloudFirestorePlugin::GetErrorCode(errorCode));
            error[EncodableValue("message")] =
                EncodableValue(completed_future.error_message());
            result[EncodableValue("error")] = EncodableValue(error);
            SendSuccessOnPlatformThread(events_state_,
                                        flutter::EncodableValue(result));
          }
          EndStreamOnPlatformThread(events_state_);
        });

    return nullptr;
  }

  std::unique_ptr<flutter::StreamHandlerError<flutter::EncodableValue>>
  OnCancelInternal(const flutter::EncodableValue* arguments) override {
    response_.Cancel();
    EndStreamOnPlatformThread(events_state_);
    return nullptr;
  }

 private:
  void ReleaseTransaction() {
    std::shared_ptr<CloudFirestorePlugin::TransactionEntry> entry;
    {
      std::lock_guard<std::mutex> lock(
          CloudFirestorePlugin::transactions_mutex_);
      const auto it = CloudFirestorePlugin::transactions_.find(transactionId_);
      if (it == CloudFirestorePlugin::transactions_.end()) {
        return;
      }
      entry = it->second;
      CloudFirestorePlugin::transactions_.erase(it);
    }
    if (entry) {
      std::lock_guard<std::mutex> lock(entry->mutex);
      entry->transaction = nullptr;
    }
  }

  void SendDeadlineExceeded() {
    EncodableMap error;
    error[EncodableValue("code")] = EncodableValue("deadline-exceeded");
    error[EncodableValue("message")] = EncodableValue("Transaction timed out.");
    EncodableMap result;
    result[EncodableValue("error")] = EncodableValue(error);
    SendSuccessOnPlatformThread(events_state_, flutter::EncodableValue(result));
  }

  Firestore* firestore_;
  long timeout_;
  int maxAttempts_;
  std::string transactionId_;
  TransactionResponse response_;
  std::shared_ptr<EventSinkState> events_state_;
  std::atomic<bool> reported_deadline_{false};
};

void CloudFirestorePlugin::TransactionCreate(
    const FirestorePigeonFirebaseApp& app, int64_t timeout,
    int64_t max_attempts,
    std::function<void(ErrorOr<std::string> reply)> result) {
  Firestore* firestore = GetFirestoreFromPigeon(app);

  UUID uuid;
  UuidCreate(&uuid);
  char* str;
  UuidToStringA(&uuid, (RPC_CSTR*)&str);
  std::string transactionId(str);

  auto handler = std::make_unique<TransactionStreamHandler>(
      firestore, static_cast<long>(timeout), static_cast<int>(max_attempts),
      transactionId);
  TransactionStreamHandler* raw_handler = handler.get();
  CloudFirestorePlugin::transaction_handlers_[transactionId] = raw_handler;

  // Register the event channel.
  std::string channelName = RegisterEventChannelWithUUID(
      messenger_, "plugins.flutter.io/firebase_firestore/transaction/",
      transactionId, std::move(handler));

  // Return the result (assumed to be transaction ID in this example).
  result(transactionId);
}

using flutter::CustomEncodableValue;

void CloudFirestorePlugin::TransactionStoreResult(
    const std::string& transaction_id,
    const InternalTransactionResult& result_type,
    const flutter::EncodableList* commands,
    std::function<void(std::optional<FlutterError> reply)> result) {
  auto handler_it =
      CloudFirestorePlugin::transaction_handlers_.find(transaction_id);
  if (handler_it != CloudFirestorePlugin::transaction_handlers_.end() &&
      handler_it->second) {
    TransactionStreamHandler& handler =
        *static_cast<TransactionStreamHandler*>(handler_it->second);
    std::vector<InternalTransactionCommand> commandVector;
    if (commands) {
      for (const auto& element : *commands) {
        const InternalTransactionCommand& command =
            std::any_cast<InternalTransactionCommand>(
                std::get<CustomEncodableValue>(element));
        commandVector.push_back(command);
      }
    }
    handler.ReceiveTransactionResponse(result_type, commandVector);
    result(std::nullopt);

  } else {
    result(std::make_optional(FlutterError(
        "transaction_not_found", "Transaction not found", transaction_id)));
  }
}

void CloudFirestorePlugin::TransactionGet(
    const FirestorePigeonFirebaseApp& app, const std::string& transaction_id,
    const std::string& path,
    std::function<void(ErrorOr<InternalDocumentSnapshot> reply)> result) {
  Firestore* firestore = GetFirestoreFromPigeon(app);
  DocumentReference reference = firestore->Document(path);

  Error error_code = Error::kErrorOk;
  std::string error_message;
  DocumentSnapshot snapshot;
  bool missing = false;
  std::shared_ptr<TransactionEntry> entry;
  {
    std::lock_guard<std::mutex> lock(transactions_mutex_);
    const auto it = transactions_.find(transaction_id);
    if (it != transactions_.end()) {
      entry = it->second;
    }
  }
  if (!entry) {
    missing = true;
  } else {
    // The update callback nulls the pointer under this mutex before it
    // returns, and the SDK destroys the transaction on that return.
    std::lock_guard<std::mutex> lock(entry->mutex);
    if (entry->transaction == nullptr) {
      missing = true;
    } else {
      snapshot =
          entry->transaction->Get(reference, &error_code, &error_message);
    }
  }
  if (missing) {
    result(FlutterError(
        "missing-transaction",
        "An error occurred while getting the native transaction. It could "
        "be caused by a timeout in a preceding transaction operation."));
    return;
  }

  if (error_code != Error::kErrorOk) {
    // The one-argument FlutterError puts error_message in the code slot and
    // sends no details, so Dart reports `unknown` with an empty message.
    EncodableMap details;
    details[EncodableValue("code")] =
        EncodableValue(CloudFirestorePlugin::GetErrorCode(error_code));
    details[EncodableValue("message")] = EncodableValue(error_message);
    result(FlutterError("firebase_firestore", error_message, details));
  } else {
    result(ParseDocumentSnapshot(
        snapshot, DocumentSnapshot::ServerTimestampBehavior::kDefault));
  }
}

using firebase::firestore::DocumentReference;
using firebase::firestore::SetOptions;

std::vector<firebase::firestore::FieldPath> ConvertToFieldPathVector(
    const flutter::EncodableList& encodableList) {
  std::vector<firebase::firestore::FieldPath> fieldVector;

  for (const auto& element : encodableList) {
    flutter::EncodableList fieldPath =
        std::get<flutter::EncodableList>(element);

    std::vector<std::string> convertedList;
    for (const auto& field : fieldPath) {
      convertedList.push_back(std::get<std::string>(field));
    }

    // Was already converted by the Codec
    fieldVector.push_back(firebase::firestore::FieldPath(convertedList));
  }

  return fieldVector;
}

void CloudFirestorePlugin::DocumentReferenceSet(
    const FirestorePigeonFirebaseApp& app,
    const DocumentReferenceRequest& request,
    std::function<void(std::optional<FlutterError> reply)> result) {
  if (auto message = RejectedWriteCommand(InternalTransactionType::kSet,
                                          request.data(), request.option())) {
    result(InvalidDocumentField(*message));
    return;
  }

  try {
    Firestore* firestore = GetFirestoreFromPigeon(app);
    DocumentReference document_reference = firestore->Document(request.path());

    // Get the data
    Future<void> future;

    if (request.option()->merge() != nullptr && request.option()->merge()) {
      future = document_reference.Set(ConvertToMapFieldValue(*request.data()),
                                      SetOptions::Merge());
    } else if (request.option()->merge_fields()) {
      future = document_reference.Set(
          ConvertToMapFieldValue(*request.data()),
          SetOptions::MergeFieldPaths(
              ConvertToFieldPathVector(*request.option()->merge_fields())));
    } else {
      future = document_reference.Set(ConvertToMapFieldValue(*request.data()));
    }

    future.OnCompletion([result](const Future<void>& completed_future) {
      if (completed_future.error() == firebase::firestore::kErrorOk) {
        result(std::nullopt);
      } else {
        result(CloudFirestorePlugin::ParseError(completed_future));
        return;
      }
    });
  } catch (const std::exception& error) {
    result(InvalidDocumentField(error.what()));
  }
}

void CloudFirestorePlugin::DocumentReferenceUpdate(
    const FirestorePigeonFirebaseApp& app,
    const DocumentReferenceRequest& request,
    std::function<void(std::optional<FlutterError> reply)> result) {
  if (auto message = RejectedWriteCommand(InternalTransactionType::kUpdate,
                                          request.data(), nullptr)) {
    result(InvalidDocumentField(*message));
    return;
  }

  try {
    Firestore* firestore = GetFirestoreFromPigeon(app);
    DocumentReference document_reference = firestore->Document(request.path());

    // Get the data
    MapFieldPathValue data = ConvertToMapFieldPathValue(*request.data());
    Future<void> future = document_reference.Update(data);

    future.OnCompletion([result](const Future<void>& completed_future) {
      if (completed_future.error() == firebase::firestore::kErrorOk) {
        result(std::nullopt);
      } else {
        result(CloudFirestorePlugin::ParseError(completed_future));
        return;
      }
    });
  } catch (const std::exception& error) {
    result(InvalidDocumentField(error.what()));
  }
}

void CloudFirestorePlugin::DocumentReferenceGet(
    const FirestorePigeonFirebaseApp& app,
    const DocumentReferenceRequest& request,
    std::function<void(ErrorOr<InternalDocumentSnapshot> reply)> result) {
  Firestore* firestore = GetFirestoreFromPigeon(app);
  DocumentReference document_reference = firestore->Document(request.path());

  firebase::firestore::Source source = GetSourceFromPigeon(*request.source());

  Future<DocumentSnapshot> future = document_reference.Get(source);

  future.OnCompletion(
      [result, request](const Future<DocumentSnapshot>& completed_future) {
        if (completed_future.error() == firebase::firestore::kErrorOk) {
          const DocumentSnapshot* document_snapshot = completed_future.result();
          result(ParseDocumentSnapshot(
              *document_snapshot, GetServerTimestampBehaviorFromPigeon(
                                      *request.server_timestamp_behavior())));
        } else {
          result(CloudFirestorePlugin::ParseError(completed_future));
          return;
        }
      });
}

void CloudFirestorePlugin::DocumentReferenceDelete(
    const FirestorePigeonFirebaseApp& app,
    const DocumentReferenceRequest& request,
    std::function<void(std::optional<FlutterError> reply)> result) {
  Firestore* firestore = GetFirestoreFromPigeon(app);
  DocumentReference document_reference = firestore->Document(request.path());

  Future<void> future = document_reference.Delete();

  future.OnCompletion([result](const Future<void>& completed_future) {
    if (completed_future.error() == firebase::firestore::kErrorOk) {
      result(std::nullopt);
    } else {
      result(CloudFirestorePlugin::ParseError(completed_future));
      return;
    }
  });
}

// Convert EncodableList to std::vector<std::vector<EncodableValue>>
std::vector<std::vector<EncodableValue>> ConvertToConditions(
    const flutter::EncodableList& encodableList) {
  std::vector<std::vector<EncodableValue>> conditions;

  for (const auto& element : encodableList) {
    std::vector<EncodableValue> condition;

    for (const auto& conditionElement :
         std::get<flutter::EncodableList>(element)) {
      condition.push_back(conditionElement);
    }

    conditions.push_back(condition);
  }

  return conditions;
}

using firebase::firestore::Filter;

firebase::firestore::Filter filterFromJson(const EncodableMap& map) {
  if (map.find(EncodableValue("fieldPath")) != map.end()) {
    // Deserialize a FilterQuery
    std::string op = std::get<std::string>(map.at(EncodableValue("op")));
    const firebase::firestore::FieldPath fieldPath =
        FieldPathFromEncodable(map.at(EncodableValue("fieldPath")));

    auto value = map.at(EncodableValue("value"));
    ThrowIfRejectedQueryValue(value);

    // All the operators from Firebase
    if (op == "==") {
      return Filter::EqualTo(fieldPath,
                             CloudFirestorePlugin::ConvertToFieldValue(value));
    } else if (op == "!=") {
      return Filter::NotEqualTo(
          fieldPath, CloudFirestorePlugin::ConvertToFieldValue(value));
    } else if (op == "<") {
      return Filter::LessThan(fieldPath,
                              CloudFirestorePlugin::ConvertToFieldValue(value));
    } else if (op == "<=") {
      return Filter::LessThanOrEqualTo(
          fieldPath, CloudFirestorePlugin::ConvertToFieldValue(value));
    } else if (op == ">") {
      return Filter::GreaterThan(
          fieldPath, CloudFirestorePlugin::ConvertToFieldValue(value));
    } else if (op == ">=") {
      return Filter::GreaterThanOrEqualTo(
          fieldPath, CloudFirestorePlugin::ConvertToFieldValue(value));
    } else if (op == "array-contains") {
      return Filter::ArrayContains(
          fieldPath, CloudFirestorePlugin::ConvertToFieldValue(value));
    } else if (op == "array-contains-any") {
      // Here you should make sure 'value' is the correct type, e.g., a vector
      return Filter::ArrayContainsAny(
          fieldPath,
          ConvertToFieldValueList(std::get<flutter::EncodableList>(value)));
    } else if (op == "in") {
      return Filter::In(
          fieldPath,
          ConvertToFieldValueList(std::get<flutter::EncodableList>(value)));
    } else if (op == "not-in") {
      return Filter::NotIn(
          fieldPath,
          ConvertToFieldValueList(std::get<flutter::EncodableList>(value)));
    } else {
      throw std::runtime_error("Invalid operator");
    }
  }

  // Deserialize a FilterOperator
  std::string op = std::get<std::string>(map.at(EncodableValue("op")));
  // Assuming the queries are a list of maps

  std::vector<EncodableMap> queries;
  for (const auto& query :
       std::get<flutter::EncodableList>(map.at(EncodableValue("queries")))) {
    queries.push_back(std::get<EncodableMap>(query));
  }

  std::vector<Filter> parsedFilters;
  for (const auto& query : queries) {
    parsedFilters.push_back(filterFromJson(query));
  }

  if (op == "OR") {
    return Filter::Or(parsedFilters);
  } else if (op == "AND") {
    return Filter::And(parsedFilters);
  }

  throw std::runtime_error("Invalid operator");
}

firebase::firestore::Query ParseQuery(
    firebase::firestore::Firestore* firestore, const std::string& path,
    bool isCollectionGroup, const InternalQueryParameters& parameters) {
  try {
    firebase::firestore::Query query;

    if (isCollectionGroup) {
      query = firestore->CollectionGroup(path);
    } else {
      query = firestore->Collection(path);
    }

    if (parameters.filters()) {
      Filter filter = filterFromJson(*parameters.filters());
      query = query.Where(filter);
    }

    std::vector<std::vector<EncodableValue>> conditions =
        ConvertToConditions(*parameters.where());

    for (const auto& condition : conditions) {
      const firebase::firestore::FieldPath fieldPath =
          FieldPathFromEncodable(condition[0]);
      const std::string& op = std::get<std::string>(condition[1]);

      auto value = condition[2];
      ThrowIfRejectedQueryValue(value);
      if (op == "==") {
        query = query.WhereEqualTo(
            fieldPath, CloudFirestorePlugin::ConvertToFieldValue(value));
      } else if (op == "!=") {
        query = query.WhereNotEqualTo(
            fieldPath, CloudFirestorePlugin::ConvertToFieldValue(value));
      } else if (op == "<") {
        query = query.WhereLessThan(
            fieldPath, CloudFirestorePlugin::ConvertToFieldValue(value));
      } else if (op == "<=") {
        query = query.WhereLessThanOrEqualTo(
            fieldPath, CloudFirestorePlugin::ConvertToFieldValue(value));
      } else if (op == ">") {
        query = query.WhereGreaterThan(
            fieldPath, CloudFirestorePlugin::ConvertToFieldValue(value));
      } else if (op == ">=") {
        query = query.WhereGreaterThanOrEqualTo(
            fieldPath, CloudFirestorePlugin::ConvertToFieldValue(value));
      } else if (op == "array-contains") {
        query = query.WhereArrayContains(
            fieldPath, CloudFirestorePlugin::ConvertToFieldValue(value));
      } else if (op == "array-contains-any") {
        query = query.WhereArrayContainsAny(
            fieldPath,
            ConvertToFieldValueList(std::get<flutter::EncodableList>(value)));
      } else if (op == "in") {
        query = query.WhereIn(
            fieldPath,
            ConvertToFieldValueList(std::get<flutter::EncodableList>(value)));
      } else if (op == "not-in") {
        query = query.WhereNotIn(
            fieldPath,
            ConvertToFieldValueList(std::get<flutter::EncodableList>(value)));
      } else {
        throw std::runtime_error("Unknown operator");
      }
    }

    if (parameters.limit()) {
      query = query.Limit(static_cast<int32_t>(*parameters.limit()));
    }

    if (parameters.limit_to_last()) {
      query =
          query.LimitToLast(static_cast<int32_t>(*parameters.limit_to_last()));
    }

    if (parameters.order_by() == nullptr) {
      return query;
    }

    std::vector<std::vector<EncodableValue>> order_bys =
        ConvertToConditions(*parameters.order_by());

    for (const auto& order_by : order_bys) {
      const firebase::firestore::FieldPath fieldPath =
          FieldPathFromEncodable(order_by[0]);
      const bool& direction = std::get<bool>(order_by[1]);

      if (direction) {
        query = query.OrderBy(fieldPath, Query::Direction::kDescending);
      } else if (!direction) {
        query = query.OrderBy(fieldPath, Query::Direction::kAscending);
      } else {
        throw std::runtime_error("Unknown direction");
      }
    }

    if (parameters.start_at()) {
      ThrowIfRejectedQueryValues(*parameters.start_at());
      query = query.StartAt(ConvertToFieldValueList(*parameters.start_at()));
    }
    if (parameters.start_after()) {
      ThrowIfRejectedQueryValues(*parameters.start_after());
      query =
          query.StartAfter(ConvertToFieldValueList(*parameters.start_after()));
    }
    if (parameters.end_at()) {
      ThrowIfRejectedQueryValues(*parameters.end_at());
      query = query.EndAt(ConvertToFieldValueList(*parameters.end_at()));
    }
    if (parameters.end_before()) {
      ThrowIfRejectedQueryValues(*parameters.end_before());
      query =
          query.EndBefore(ConvertToFieldValueList(*parameters.end_before()));
    }

    return query;
  } catch (const std::exception& e) {
    std::cerr << "Error: " << e.what() << std::endl;
    throw;
  }
}

void CloudFirestorePlugin::QueryGet(
    const FirestorePigeonFirebaseApp& app, const std::string& path,
    bool is_collection_group, const InternalQueryParameters& parameters,
    const InternalGetOptions& options,
    std::function<void(ErrorOr<InternalQuerySnapshot> reply)> result) {
  Firestore* firestore = GetFirestoreFromPigeon(app);
  firebase::firestore::Query query;
  try {
    query = ParseQuery(firestore, path, is_collection_group, parameters);
  } catch (const std::invalid_argument& error) {
    result(InvalidDocumentField(error.what()));
    return;
  } catch (const std::exception& error) {
    result(FlutterError("unknown", error.what()));
    return;
  }

  firebase::firestore::Source source = GetSourceFromPigeon(options.source());

  Future<firebase::firestore::QuerySnapshot> future = query.Get(source);

  future.OnCompletion(
      [result, options](
          const Future<firebase::firestore::QuerySnapshot>& completed_future) {
        if (completed_future.error() == firebase::firestore::kErrorOk) {
          const firebase::firestore::QuerySnapshot* querySnapshot =
              completed_future.result();
          ReplyOnPlatformThread<InternalQuerySnapshot>(
              result,
              ParseQuerySnapshot(querySnapshot,
                                 GetServerTimestampBehaviorFromPigeon(
                                     options.server_timestamp_behavior())));
        } else {
          ReplyOnPlatformThread<InternalQuerySnapshot>(
              result, CloudFirestorePlugin::ParseError(completed_future));
        }
      });
}

firebase::firestore::AggregateSource GetAggregateSourceFromPigeon(
    const AggregateSource& source) {
  switch (source) {
    case AggregateSource::kServer:
    default:
      return firebase::firestore::AggregateSource::kServer;
  }
}

void CloudFirestorePlugin::AggregateQuery(
    const FirestorePigeonFirebaseApp& app, const std::string& path,
    const InternalQueryParameters& parameters, const AggregateSource& source,
    const flutter::EncodableList& queries, bool is_collection_group,
    std::function<void(ErrorOr<flutter::EncodableList> reply)> result) {
  Firestore* firestore = GetFirestoreFromPigeon(app);
  firebase::firestore::Query query;
  try {
    query = ParseQuery(firestore, path, is_collection_group, parameters);
  } catch (const std::invalid_argument& error) {
    result(InvalidDocumentField(error.what()));
    return;
  } catch (const std::exception& error) {
    result(FlutterError("unknown", error.what()));
    return;
  }

  firebase::firestore::AggregateQuery aggregate_query;

  for (auto& queryRequest : queries) {
    const cloud_firestore_windows::AggregateQuery& queryRequestTyped =
        std::any_cast<cloud_firestore_windows::AggregateQuery>(
            std::get<CustomEncodableValue>(queryRequest));

    switch (queryRequestTyped.type()) {
      case AggregateType::kCount:
        aggregate_query = query.Count();
        break;
      case AggregateType::kSum:
      case AggregateType::kAverage:
        // The Firebase C++ SDK only implements count() aggregations. Reject
        // the request instead of dropping the unsupported aggregations from
        // the response, which left `getSum()` / `getAverage()` returning null
        // as if the query had succeeded.
        result(FlutterError("unimplemented",
                            "Sum and average aggregations are not supported by "
                            "the Firebase C++ SDK on Windows."));
        return;
    }
  }

  Future<AggregateQuerySnapshot> future =
      aggregate_query.Get(GetAggregateSourceFromPigeon(source));

  future.OnCompletion(
      [result,
       queries](const Future<AggregateQuerySnapshot>& completed_future) {
        if (completed_future.error() == firebase::firestore::kErrorOk) {
          const AggregateQuerySnapshot* aggregateQuerySnapshot =
              completed_future.result();
          EncodableList aggregateResponses;

          for (auto& queryRequest : queries) {
            const cloud_firestore_windows::AggregateQuery& queryRequestTyped =
                std::any_cast<cloud_firestore_windows::AggregateQuery>(
                    std::get<CustomEncodableValue>(queryRequest));

            switch (queryRequestTyped.type()) {
              case AggregateType::kCount: {
                double doubleValue =
                    static_cast<double>(aggregateQuerySnapshot->count());
                AggregateQueryResponse aggregateResponse(AggregateType::kCount,
                                                         nullptr, &doubleValue);
                aggregateResponses.push_back(
                    CustomEncodableValue(aggregateResponse));
                break;
              }
              case AggregateType::kSum:
              case AggregateType::kAverage:
                // Unreachable: requests containing these are rejected above.
                break;
            }
          }

          result(aggregateResponses);
        } else {
          result(CloudFirestorePlugin::ParseError(completed_future));
        }
      });
}

void CloudFirestorePlugin::WriteBatchCommit(
    const FirestorePigeonFirebaseApp& app, const flutter::EncodableList& writes,
    std::function<void(std::optional<FlutterError> reply)> result) {
  try {
    Firestore* firestore = GetFirestoreFromPigeon(app);
    firebase::firestore::WriteBatch batch = firestore->batch();

    for (const auto& write : writes) {
      const InternalTransactionCommand& transaction =
          std::any_cast<InternalTransactionCommand>(
              std::get<CustomEncodableValue>(write));

      if (auto message = RejectedWriteCommand(
              transaction.type(), transaction.data(), transaction.option())) {
        result(InvalidDocumentField(*message));
        return;
      }

      InternalTransactionType type = transaction.type();
      std::string path = transaction.path();
      auto data = transaction.data();

      firebase::firestore::DocumentReference documentReference =
          firestore->Document(path);

      switch (type) {
        case InternalTransactionType::kDeleteType:
          batch.Delete(documentReference);
          break;
        case InternalTransactionType::kUpdate:
          batch.Update(documentReference, ConvertToMapFieldPathValue(*data));
          break;
        case InternalTransactionType::kSet:
          const InternalDocumentOption* options = transaction.option();

          if (options->merge()) {
            batch.Set(documentReference, ConvertToMapFieldValue(*data),
                      firebase::firestore::SetOptions::Merge());
          } else if (options->merge_fields()) {
            batch.Set(documentReference, ConvertToMapFieldValue(*data),
                      SetOptions::MergeFieldPaths(
                          ConvertToFieldPathVector(*options->merge_fields())));
          } else {
            batch.Set(documentReference, ConvertToMapFieldValue(*data));
          }
          break;
      }
    }

    batch.Commit().OnCompletion([result](const Future<void>& completed_future) {
      if (completed_future.error() == firebase::firestore::kErrorOk) {
        result(std::nullopt);
      } else {
        result(CloudFirestorePlugin::ParseError(completed_future));
      }
    });

  } catch (const std::exception& e) {
    std::cerr << "Error: " << e.what() << std::endl;
    result(InvalidDocumentField(e.what()));
  }
}

std::string METHOD_CHANNEL_NAME = "cloud_firestore";

using firebase::firestore::ListenerRegistration;

class QuerySnapshotStreamHandler
    : public flutter::StreamHandler<flutter::EncodableValue> {
 public:
  QuerySnapshotStreamHandler(
      std::unique_ptr<Query> query, bool includeMetadataChanges,
      firebase::firestore::DocumentSnapshot::ServerTimestampBehavior
          serverTimestampBehavior) {
    query_ = std::move(query);
    includeMetadataChanges_ = includeMetadataChanges;
    serverTimestampBehavior_ = serverTimestampBehavior;
  }

  std::unique_ptr<flutter::StreamHandlerError<flutter::EncodableValue>>
  OnListenInternal(
      const flutter::EncodableValue* arguments,
      std::unique_ptr<flutter::EventSink<flutter::EncodableValue>>&& events)
      override {
    if (!query_) {
      return std::make_unique<
          flutter::StreamHandlerError<flutter::EncodableValue>>(
          "firebase_firestore",
          "This snapshot listener was cancelled and cannot listen again.",
          nullptr);
    }

    MetadataChanges metadataChanges = includeMetadataChanges_
                                          ? MetadataChanges::kInclude
                                          : MetadataChanges::kExclude;

    events_state_ = std::make_shared<EventSinkState>();
    events_state_->events = std::move(events);
    events.reset();

    listener_ = query_->AddSnapshotListener(
        metadataChanges,
        [events_state = events_state_,
         serverTimestampBehavior = serverTimestampBehavior_,
         metadataChanges](const firebase::firestore::QuerySnapshot& snapshot,
                          firebase::firestore::Error error,
                          const std::string& errorMessage) mutable {
          if (error == firebase::firestore::kErrorOk) {
            // Emit the Pigeon object directly so the Pigeon-aware codec on
            // the EventChannel serializes it end-to-end. Pigeon 26 no longer
            // flattens nested types, so sending a raw list here would cause
            // the Dart side to receive a List<Object?> it can no longer
            // decode into InternalQuerySnapshot.
            SendSuccessOnPlatformThread(
                events_state,
                CustomEncodableValue(InternalQuerySnapshot(
                    ParseDocumentSnapshots(snapshot.documents(),
                                           serverTimestampBehavior),
                    ParseDocumentChanges(
                        snapshot.DocumentChanges(metadataChanges),
                        serverTimestampBehavior),
                    ParseSnapshotMetadata(snapshot.metadata()))));
          } else {
            EncodableMap details;
            details[EncodableValue("code")] =
                EncodableValue(CloudFirestorePlugin::GetErrorCode(error));
            details[EncodableValue("message")] = EncodableValue(errorMessage);

            SendErrorOnPlatformThread(events_state, "firebase_firestore",
                                      errorMessage, EncodableValue(details),
                                      true);
          }
        });
    return nullptr;
  }

  std::unique_ptr<flutter::StreamHandlerError<flutter::EncodableValue>>
  OnCancelInternal(const flutter::EncodableValue* arguments) override {
    listener_.Remove();
    // Each listen gets a new channel, so this handler will not be reused.
    query_.reset();
    EndStreamOnPlatformThread(events_state_);
    return nullptr;
  }

 private:
  ListenerRegistration listener_;
  std::unique_ptr<Query> query_;
  std::shared_ptr<EventSinkState> events_state_;
  bool includeMetadataChanges_;
  firebase::firestore::DocumentSnapshot::ServerTimestampBehavior
      serverTimestampBehavior_;
};

void CloudFirestorePlugin::QuerySnapshot(
    const FirestorePigeonFirebaseApp& app, const std::string& path,
    bool is_collection_group, const InternalQueryParameters& parameters,
    const InternalGetOptions& options, bool include_metadata_changes,
    const ListenSource& source,
    std::function<void(ErrorOr<std::string> reply)> result) {
  if (source == ListenSource::kCache) {
    result(FlutterError("Listening from cache isn't supported on Windows"));
    return;
  }

  Firestore* firestore = GetFirestoreFromPigeon(app);
  std::unique_ptr<Query> query_ptr;
  try {
    query_ptr = std::make_unique<Query>(
        ParseQuery(firestore, path, is_collection_group, parameters));
  } catch (const std::invalid_argument& error) {
    result(InvalidDocumentField(error.what()));
    return;
  } catch (const std::exception& error) {
    result(FlutterError("unknown", error.what()));
    return;
  }

  auto query_snapshot_handler = std::make_unique<QuerySnapshotStreamHandler>(
      std::move(query_ptr), include_metadata_changes,
      GetServerTimestampBehaviorFromPigeon(
          options.server_timestamp_behavior()));

  std::string channelName = RegisterEventChannel(
      messenger_, "plugins.flutter.io/firebase_firestore/query/",
      std::move(query_snapshot_handler));

  result(channelName);
}

class DocumentSnapshotStreamHandler
    : public flutter::StreamHandler<flutter::EncodableValue> {
 public:
  DocumentSnapshotStreamHandler(
      std::unique_ptr<DocumentReference> reference, bool includeMetadataChanges,
      firebase::firestore::DocumentSnapshot::ServerTimestampBehavior
          serverTimestampBehavior) {
    reference_ = std::move(reference);
    includeMetadataChanges_ = includeMetadataChanges;
    serverTimestampBehavior_ = serverTimestampBehavior;
  }

  std::unique_ptr<flutter::StreamHandlerError<flutter::EncodableValue>>
  OnListenInternal(
      const flutter::EncodableValue* arguments,
      std::unique_ptr<flutter::EventSink<flutter::EncodableValue>>&& events)
      override {
    if (!reference_) {
      return std::make_unique<
          flutter::StreamHandlerError<flutter::EncodableValue>>(
          "firebase_firestore",
          "This snapshot listener was cancelled and cannot listen again.",
          nullptr);
    }

    MetadataChanges metadataChanges = includeMetadataChanges_
                                          ? MetadataChanges::kInclude
                                          : MetadataChanges::kExclude;

    events_state_ = std::make_shared<EventSinkState>();
    events_state_->events = std::move(events);
    events.reset();

    listener_ = reference_->AddSnapshotListener(
        metadataChanges,
        [events_state = events_state_,
         serverTimestampBehavior = serverTimestampBehavior_](
            const firebase::firestore::DocumentSnapshot& snapshot,
            firebase::firestore::Error error,
            const std::string& errorMessage) mutable {
          if (error == firebase::firestore::kErrorOk) {
            // Emit the Pigeon object directly so the Pigeon-aware codec on
            // the EventChannel serializes it end-to-end. Pigeon 26 no longer
            // flattens nested types, so sending a raw list here would cause
            // the Dart side to receive a List<Object?> it can no longer
            // decode into InternalDocumentSnapshot.
            SendSuccessOnPlatformThread(
                events_state, CustomEncodableValue(ParseDocumentSnapshot(
                                  snapshot, serverTimestampBehavior)));
          } else {
            EncodableMap details;
            details[EncodableValue("code")] =
                EncodableValue(CloudFirestorePlugin::GetErrorCode(error));
            details[EncodableValue("message")] = EncodableValue(errorMessage);

            SendErrorOnPlatformThread(events_state, "firebase_firestore",
                                      errorMessage, EncodableValue(details),
                                      true);
          }
        });
    return nullptr;
  }

  std::unique_ptr<flutter::StreamHandlerError<flutter::EncodableValue>>
  OnCancelInternal(const flutter::EncodableValue* arguments) override {
    listener_.Remove();
    // Each listen gets a new channel, so this handler will not be reused.
    reference_.reset();
    EndStreamOnPlatformThread(events_state_);
    return nullptr;
  }

 private:
  firebase::firestore::ListenerRegistration listener_;
  std::unique_ptr<DocumentReference> reference_;
  std::shared_ptr<EventSinkState> events_state_;
  bool includeMetadataChanges_;
  firebase::firestore::DocumentSnapshot::ServerTimestampBehavior
      serverTimestampBehavior_;
};

void CloudFirestorePlugin::DocumentReferenceSnapshot(
    const FirestorePigeonFirebaseApp& app,
    const DocumentReferenceRequest& parameters, bool include_metadata_changes,
    const ListenSource& source,
    std::function<void(ErrorOr<std::string> reply)> result) {
  if (source == ListenSource::kCache) {
    result(FlutterError("Listening from cache isn't supported on Windows"));
    return;
  }
  Firestore* firestore = GetFirestoreFromPigeon(app);
  std::unique_ptr<DocumentReference> documentReference =
      std::make_unique<DocumentReference>(
          firestore->Document(parameters.path()));

  auto document_snapshot_handler =
      std::make_unique<DocumentSnapshotStreamHandler>(
          std::move(documentReference), include_metadata_changes,
          GetServerTimestampBehaviorFromPigeon(
              *parameters.server_timestamp_behavior()));

  std::string channelName = RegisterEventChannel(
      messenger_, "plugins.flutter.io/firebase_firestore/document/",
      std::move(document_snapshot_handler));
  result(channelName);
}

void CloudFirestorePlugin::PersistenceCacheIndexManagerRequest(
    const FirestorePigeonFirebaseApp& app,
    const PersistenceCacheIndexManagerRequestEnum& request,
    std::function<void(std::optional<FlutterError> reply)> result) {
  result(FlutterError("Not implemented on Windows"));
}

void CloudFirestorePlugin::ExecutePipeline(
    const FirestorePigeonFirebaseApp& app,
    const ::flutter::EncodableList& stages,
    const ::flutter::EncodableMap* options,
    std::function<void(ErrorOr<InternalPipelineSnapshot> reply)> result) {
  result(FlutterError("Not implemented on Windows"));
}

}  // namespace cloud_firestore_windows
