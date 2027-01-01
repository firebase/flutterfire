// Copyright 2023, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

#include "flutter_window.h"

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <memory>
#include <optional>
#include <string>
#include <variant>

#include "firebase/app.h"
#include "firebase/firestore.h"
#include "flutter/generated_plugin_registrant.h"

namespace {

// Registers a test-only channel used by the integration tests.
void RegisterFirestoreSettingsChannel(flutter::BinaryMessenger* messenger) {
  // The messenger keeps the handler after the channel object is destroyed.
  flutter::MethodChannel<> channel(
      messenger, "tests/firestore_settings",
      &flutter::StandardMethodCodec::GetInstance());
  channel.SetMethodCallHandler(
      [](const flutter::MethodCall<>& call,
         std::unique_ptr<flutter::MethodResult<>> result) {
        // Returns the cache size the SDK instance of a database is configured
        // with. The plugin must have created the instance before.
        if (call.method_name() != "cacheSizeBytes") {
          result->NotImplemented();
          return;
        }
        const auto& arguments =
            std::get<flutter::EncodableMap>(*call.arguments());
        const auto& app_name = std::get<std::string>(
            arguments.at(flutter::EncodableValue("appName")));
        const auto& database_id = std::get<std::string>(
            arguments.at(flutter::EncodableValue("databaseId")));
        // GetInstance returns the instance the plugin created. The plugin owns
        // it, so it must not be deleted here.
        const firebase::firestore::Firestore* firestore =
            firebase::firestore::Firestore::GetInstance(
                firebase::App::GetInstance(app_name.c_str()),
                database_id.c_str());
        result->Success(
            flutter::EncodableValue(firestore->settings().cache_size_bytes()));
      });
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  RegisterFirestoreSettingsChannel(flutter_controller_->engine()->messenger());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() { this->Show(); });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
