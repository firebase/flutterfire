## 0.10.3

 - **FIX**(apple): resolve one Firebase iOS SDK version from firebase_core ([#18987](https://github.com/firebase/flutterfire/issues/18987)). ([3110f179](https://github.com/firebase/flutterfire/commit/3110f1799a1820aa3f2653e443e8a550a4685919))
 - **FEAT**(core): bump Firebase iOS SDK to 13.3.0 ([#19062](https://github.com/firebase/flutterfire/issues/19062)). ([b00891fe](https://github.com/firebase/flutterfire/commit/b00891fedc5ad57317e0a81407069d7865501690))

## 0.10.2

 - **FIX**: pass analyze and format on Flutter 3.50 ([#18950](https://github.com/firebase/flutterfire/issues/18950)). ([e5339880](https://github.com/firebase/flutterfire/commit/e53398808f6d78b293d4ac1455f296b9257a096d))
 - **FIX**(in_app_messaging): keep Android SDK artifacts off the app compile classpath ([#18873](https://github.com/firebase/flutterfire/issues/18873)). ([f3d7cf68](https://github.com/firebase/flutterfire/commit/f3d7cf68deac07af529655165fc282105f19cfc1))
 - **FEAT**(android): detect built-in Kotlin instead of checking the AGP version ([#18355](https://github.com/firebase/flutterfire/issues/18355)). ([4376b824](https://github.com/firebase/flutterfire/commit/4376b824405005092630aef97a5b7f31a394aaa7))
 - **FEAT**(android): migrate plugins to built-in Kotlin on Flutter 3.44 ([#18922](https://github.com/firebase/flutterfire/issues/18922)). ([1abe0561](https://github.com/firebase/flutterfire/commit/1abe05614d03f22782f597f847c1fc9c8c57f016))

## 0.10.1

 - **FIX**(android): replace Groovy space-assignment in plugin build.gradle files ([#18837](https://github.com/firebase/flutterfire/issues/18837)). ([09e913ac](https://github.com/firebase/flutterfire/commit/09e913acd98fa25ea6ff547141e7caf421b7b02d))

## 0.10.0

> Note: This release has breaking changes.

 - **FIX**(android): build on Firebase BoM 35 and require minSdk 24 ([#18782](https://github.com/firebase/flutterfire/issues/18782)). ([7555707d](https://github.com/firebase/flutterfire/commit/7555707dec23382dfce1e7841c00446a21c9a406))
 - **FEAT**(in_app_messaging): add custom Flutter display for campaigns ([#18586](https://github.com/firebase/flutterfire/issues/18586)). ([efa14e08](https://github.com/firebase/flutterfire/commit/efa14e08e78a2cba06a72a47d4dccee01be0ac61))
 - **FEAT**(in_app_messaging): expose the message lifecycle events ([#18584](https://github.com/firebase/flutterfire/issues/18584)). ([a35e3dad](https://github.com/firebase/flutterfire/commit/a35e3dad23c32bf2b26a7029a2a71dfba38eb0cf))
 - **BREAKING** **FEAT**: bump Firebase iOS SDK to 13.0.0 ([#18771](https://github.com/firebase/flutterfire/issues/18771)). ([dbf7f754](https://github.com/firebase/flutterfire/commit/dbf7f7543a37386f7e8e314d8344be82b0483b77))

## 0.9.4

 - **FEAT**(core): bump Firebase iOS SDK to 12.19.0 ([#18683](https://github.com/firebase/flutterfire/issues/18683)). ([35e39637](https://github.com/firebase/flutterfire/commit/35e39637f4cbef0d70043047f80d6f6e80daf8fe))

## 0.9.3

 - **REFACTOR**(in_app_messaging): migrate platform channels to Pigeon ([#18529](https://github.com/firebase/flutterfire/issues/18529)). ([17c4d6fd](https://github.com/firebase/flutterfire/commit/17c4d6fda76cfe2010b22811fb71d8211b8bcca2))
 - **REFACTOR**(in_app_messaging): migrate iOS plugin to Swift ([#18528](https://github.com/firebase/flutterfire/issues/18528)). ([10cf4aa9](https://github.com/firebase/flutterfire/commit/10cf4aa9513d8d2b4c24281915483a27d24b04bb))
 - **REFACTOR**(in_app_messaging): migrate Android plugin to Kotlin ([#18526](https://github.com/firebase/flutterfire/issues/18526)). ([f8ec3482](https://github.com/firebase/flutterfire/commit/f8ec3482aa711488b42a107757e1992078db35eb))
 - **FIX**(ci): bump Kotlin Gradle plugin to 2.3.0 ([#18600](https://github.com/firebase/flutterfire/issues/18600)). ([4c3865e2](https://github.com/firebase/flutterfire/commit/4c3865e2e56bf59904a9f48a6e70f0f963df2cda))
 - **FIX**(ci): align Android toolchain and analyzer with Flutter 3.47 ([#18566](https://github.com/firebase/flutterfire/issues/18566)). ([87ace849](https://github.com/firebase/flutterfire/commit/87ace8496fec75c461f3b29a9b8a85d46e286957))
 - **FEAT**: bump Firebase iOS SDK to 12.18.0 ([#18596](https://github.com/firebase/flutterfire/issues/18596)). ([07febc37](https://github.com/firebase/flutterfire/commit/07febc37617ab8b4f6f06e7208baa6a15ce2ef70))

## 0.9.2+7

 - **FIX**(app_check): sync SPM pins to 12.17.0 and fix Windows Activate override after [#18505](https://github.com/firebase/flutterfire/issues/18505) ([#18515](https://github.com/firebase/flutterfire/issues/18515)). ([ce1f6e05](https://github.com/firebase/flutterfire/commit/ce1f6e05e2d2645c414f8e731d3d082436caa012))

## 0.9.2+6

 - Update a dependency to the latest release.

## 0.9.2+5

 - Update a dependency to the latest release.

## 0.9.2+4

 - Update a dependency to the latest release.

## 0.9.2+3

 - Update a dependency to the latest release.

## 0.9.2+2

 - Update a dependency to the latest release.

## 0.9.2+1

 - **REFACTOR**: move all packages to workspace ([#18182](https://github.com/firebase/flutterfire/issues/18182)). ([6cdfcb10](https://github.com/firebase/flutterfire/commit/6cdfcb103da7be46ccb190d7e107d8c537aa1ff8))

## 0.9.2

 - **FEAT**: use local firebase_core instead of remote SPM dependency ([#18141](https://github.com/firebase/flutterfire/issues/18141)). ([995caf40](https://github.com/firebase/flutterfire/commit/995caf400df80c0fde7151c651ccc6c0f756e381))

## 0.9.1

 - **FEAT**(ios): migrate iOS to UIScene lifecycle ([#18054](https://github.com/firebase/flutterfire/issues/18054)). ([3ffa4110](https://github.com/firebase/flutterfire/commit/3ffa411098132fd5182a84be4e7a226106bc7451))

## 0.9.0+7

 - Update a dependency to the latest release.

## 0.9.0+6

 - Update a dependency to the latest release.

## 0.9.0+5

 - Update a dependency to the latest release.

## 0.9.0+4

 - Update a dependency to the latest release.

## 0.9.0+3

 - Update a dependency to the latest release.

## 0.9.0+2

 - Update a dependency to the latest release.

## 0.9.0+1

 - Update a dependency to the latest release.

## 0.9.0

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**: bump iOS SDK to version 12.0.0 ([#17549](https://github.com/firebase/flutterfire/issues/17549)). ([b2619e68](https://github.com/firebase/flutterfire/commit/b2619e685fec897513483df1d7be347b64f95606))
 - **BREAKING** **FEAT**: bump Android SDK to version 34.0.0 ([#17554](https://github.com/firebase/flutterfire/issues/17554)). ([a5bdc051](https://github.com/firebase/flutterfire/commit/a5bdc051d40ee44e39cf0b8d2a7801bc6f618b67))

## 0.8.1+10

 - Update a dependency to the latest release.

## 0.8.1+9

 - Update a dependency to the latest release.

## 0.8.1+8

 - Update a dependency to the latest release.

## 0.8.1+7

 - Update a dependency to the latest release.

## 0.8.1+6

 - Update a dependency to the latest release.

## 0.8.1+5

 - Update a dependency to the latest release.

## 0.8.1+4

 - Update a dependency to the latest release.

## 0.8.1+3

 - Update a dependency to the latest release.

## 0.8.1+2

 - Update a dependency to the latest release.

## 0.8.1+1

 - Update a dependency to the latest release.

## 0.8.1

 - **FEAT**(in-app-messaging): Swift Package Manager support ([#16851](https://github.com/firebase/flutterfire/issues/16851)). ([e34bec4a](https://github.com/firebase/flutterfire/commit/e34bec4a3f8c09e4903dc7219e1a986f1c26bef2))

## 0.8.0+11

 - Update a dependency to the latest release.

## 0.8.0+10

 - Update a dependency to the latest release.

## 0.8.0+9

 - Update a dependency to the latest release.

## 0.8.0+8

 - Update a dependency to the latest release.

## 0.8.0+7

 - Update a dependency to the latest release.

## 0.8.0+6

 - Update a dependency to the latest release.

## 0.8.0+5

 - Update a dependency to the latest release.

## 0.8.0+4

 - Update a dependency to the latest release.

## 0.8.0+3

 - Update a dependency to the latest release.

## 0.8.0+2

 - Update a dependency to the latest release.

## 0.8.0+1

 - Update a dependency to the latest release.

## 0.8.0

> Note: This release has breaking changes.

 - **BREAKING** **REFACTOR**: android plugins require `minSdk 21`, auth requires `minSdk 23` ahead of android BOM `>=33.0.0` ([#12873](https://github.com/firebase/flutterfire/issues/12873)). ([52accfc6](https://github.com/firebase/flutterfire/commit/52accfc6c39d6360d9c0f36efe369ede990b7362))
 - **BREAKING** **REFACTOR**: bump all iOS deployment targets to iOS 13 ahead of Firebase iOS SDK `v11` breaking change ([#12872](https://github.com/firebase/flutterfire/issues/12872)). ([de0cea2c](https://github.com/firebase/flutterfire/commit/de0cea2c3c36694a76361be784255986fac84a43))
 - **BREAKING** **FIX**(analytics): fix typing of event parameters to `Map<String, Object>?` ([#12427](https://github.com/firebase/flutterfire/issues/12427)). ([3705ee1b](https://github.com/firebase/flutterfire/commit/3705ee1b35cd2194cca4ca1057384b04b48ccf90))

## 0.7.5+7

 - Update a dependency to the latest release.

## 0.7.5+6

 - Update a dependency to the latest release.

## 0.7.5+5

 - Update a dependency to the latest release.

## 0.7.5+4

 - Update a dependency to the latest release.

## 0.7.5+3

 - Update a dependency to the latest release.

## 0.7.5+2

 - Update a dependency to the latest release.

## 0.7.5+1

 - Update a dependency to the latest release.

## 0.7.5

 - **FEAT**(android): Bump `compileSdk` version of Android plugins to latest stable (34) ([#12566](https://github.com/firebase/flutterfire/issues/12566)). ([e891fab2](https://github.com/firebase/flutterfire/commit/e891fab291e9beebc223000b133a6097e066a7fc))

## 0.7.4+19

 - Update a dependency to the latest release.

## 0.7.4+18

 - Update a dependency to the latest release.

## 0.7.4+17

 - Update a dependency to the latest release.

## 0.7.4+16

 - Update a dependency to the latest release.

## 0.7.4+15

 - Update a dependency to the latest release.

## 0.7.4+14

 - Update a dependency to the latest release.

## 0.7.4+13

 - Update a dependency to the latest release.

## 0.7.4+12

 - Update a dependency to the latest release.

## 0.7.4+11

 - Update a dependency to the latest release.

## 0.7.4+10

 - Update a dependency to the latest release.

## 0.7.4+9

 - **DOCS**: change old documentation links of packages in README files ([#12136](https://github.com/firebase/flutterfire/issues/12136)). ([24b9ac7e](https://github.com/firebase/flutterfire/commit/24b9ac7ec29fc9ca466c0941c2cff26d75b8568d))

## 0.7.4+8

 - Update a dependency to the latest release.

## 0.7.4+7

 - Update a dependency to the latest release.

## 0.7.4+6

 - Update a dependency to the latest release.

## 0.7.4+5

 - Update a dependency to the latest release.

## 0.7.4+4

 - Update a dependency to the latest release.

## 0.7.4+3

 - Update a dependency to the latest release.

## 0.7.4+2

 - Update a dependency to the latest release.

## 0.7.4+1

 - Update a dependency to the latest release.

## 0.7.4

 - **FEAT**: Full support of AGP 8 ([#11699](https://github.com/firebase/flutterfire/issues/11699)). ([bdb5b270](https://github.com/firebase/flutterfire/commit/bdb5b27084d225809883bdaa6aa5954650551927))

## 0.7.3+7

 - Update a dependency to the latest release.

## 0.7.3+6

 - Update a dependency to the latest release.

## 0.7.3+5

 - Update a dependency to the latest release.

## 0.7.3+4

 - Update a dependency to the latest release.

## 0.7.3+3

 - Update a dependency to the latest release.

## 0.7.3+2

 - Update a dependency to the latest release.

## 0.7.3+1

 - Update a dependency to the latest release.

## 0.7.3

 - **FEAT**: update dependency constraints to `sdk: '>=2.18.0 <4.0.0'` `flutter: '>=3.3.0'` ([#10946](https://github.com/firebase/flutterfire/issues/10946)). ([2772d10f](https://github.com/firebase/flutterfire/commit/2772d10fe510dcc28ec2d37a26b266c935699fa6))

## 0.7.2

 - **FIX**: add support for AGP 8.0 ([#10901](https://github.com/firebase/flutterfire/issues/10901)). ([a3b96735](https://github.com/firebase/flutterfire/commit/a3b967354294c295a9be8d699a6adb7f4b1dba7f))
 - **FEAT**: upgrade to dart 3 compatible dependencies ([#10890](https://github.com/firebase/flutterfire/issues/10890)). ([4bd7e59b](https://github.com/firebase/flutterfire/commit/4bd7e59b1f2b09a2230c49830159342dd4592041))

## 0.7.1+1

 - Update a dependency to the latest release.

## 0.7.1

 - **FEAT**: bump dart sdk constraint to 2.18 ([#10618](https://github.com/firebase/flutterfire/issues/10618)). ([f80948a2](https://github.com/firebase/flutterfire/commit/f80948a28b62eead358bdb900d5a0dfb97cebb33))

## 0.7.0+16

 - Update a dependency to the latest release.

## 0.7.0+15

 - Update a dependency to the latest release.

## 0.7.0+14

 - Update a dependency to the latest release.

## 0.7.0+13

 - Update a dependency to the latest release.

## 0.7.0+12

 - Update a dependency to the latest release.

## 0.7.0+11

 - Update a dependency to the latest release.

## 0.7.0+10

 - Update a dependency to the latest release.

## 0.7.0+9

 - Update a dependency to the latest release.

## 0.7.0+8

 - Update a dependency to the latest release.

## 0.7.0+7

 - **FIX**: in app messages were suppressed on iOS ([#9959](https://github.com/firebase/flutterfire/issues/9959)). ([929e3686](https://github.com/firebase/flutterfire/commit/929e3686b76c1ce57cf87f19498cd52fb577a8c6))

## 0.7.0+6

 - Update a dependency to the latest release.

## 0.7.0+5

 - Update a dependency to the latest release.

## 0.7.0+4

 - Update a dependency to the latest release.

## 0.7.0+3

 - Update a dependency to the latest release.

## 0.7.0+2

 - Update a dependency to the latest release.

## 0.7.0+1

 - Update a dependency to the latest release.

## 0.7.0

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**: Firebase iOS SDK version: `10.0.0` ([#9708](https://github.com/firebase/flutterfire/issues/9708)). ([9627c56a](https://github.com/firebase/flutterfire/commit/9627c56a37d657d0250b6f6b87d0fec1c31d4ba3))

## 0.6.0+27

 - Update a dependency to the latest release.

## 0.6.0+26

 - Update a dependency to the latest release.

## 0.6.0+25

 - Update a dependency to the latest release.

## 0.6.0+24

 - Update a dependency to the latest release.

## 0.6.0+23

 - **REFACTOR**: update deprecated `Tasks.call()` to `TaskCompletionSource` API ([#9407](https://github.com/firebase/flutterfire/pull/9407)). ([837d68ea](https://github.com/firebase/flutterfire/commit/bb9b3b23c683d28730a1952f54384caed78674d7))
 - Update a dependency to the latest release.

## 0.6.0+22

 - Update a dependency to the latest release.

## 0.6.0+21

 - Update a dependency to the latest release.

## 0.6.0+20

 - Update a dependency to the latest release.

## 0.6.0+19

 - Update a dependency to the latest release.

## 0.6.0+18

 - **FIX**: bump `firebase_core_platform_interface` version to fix previous release. ([bea70ea5](https://github.com/firebase/flutterfire/commit/bea70ea5cbbb62cbfd2a7a74ae3a07cb12b3ee5a))

## 0.6.0+17

 - Update a dependency to the latest release.

## 0.6.0+16

 - **REFACTOR**: use "firebase" instead of "FirebaseExtended" as organisation in all links for this repository (#8791). ([d90b8357](https://github.com/firebase/flutterfire/commit/d90b8357db01d65e753021358668f0b129713e6b))
 - **DOCS**: point to "firebase.google" domain for hyperlinks in the usage section of `README.md` files (for the missing packages) (#8818). ([5bda8c92](https://github.com/firebase/flutterfire/commit/5bda8c92be1651a941d1285d36e885ee0b967b11))

## 0.6.0+15

 - **REFACTOR**: use `firebase.google.com` link for `homepage` in `pubspec.yaml` (#8734). ([9ce47865](https://github.com/firebase/flutterfire/commit/9ce47865e4fcba0aaf1a4558ba7ede13abcde21d))

## 0.6.0+14

 - Update a dependency to the latest release.

## 0.6.0+13

 - Update a dependency to the latest release.

## 0.6.0+12

 - Update a dependency to the latest release.

## 0.6.0+11

 - Update a dependency to the latest release.

## 0.6.0+10

 - Update a dependency to the latest release.

## 0.6.0+9

 - **FIX**: update all Dart SDK version constraints to Dart >= 2.16.0 (#8184). ([df4a5bab](https://github.com/firebase/flutterfire/commit/df4a5bab3c029399b4f257a5dd658d302efe3908))

## 0.6.0+8

 - Update a dependency to the latest release.

## 0.6.0+7

 - **FIX**: issue where Boolean value was always `true` for `setMessagesSuppressed ()` & `setAutomaticDataCollectionEnabled()` on iOS. (#7954). ([e397add5](https://github.com/firebase/flutterfire/commit/e397add52fc30d08bccad000237962ca3c903e49))
 - **FIX**: setup missing Firebase internal SDK headers (#7513). ([4c9d84cd](https://github.com/firebase/flutterfire/commit/4c9d84cdc3f491c7d9c1421e7651742e5c2ccc1e))

## 0.6.0+6

 - **FIX**: bump Android `compileSdkVersion` to 31 (#7726). ([a9562bac](https://github.com/firebase/flutterfire/commit/a9562bac60ba927fb3664a47a7f7eaceb277dca6))
 - **FIX**: lazily get the default `FirebaseInAppMessaging` instance on Android to allow for Firebase initialization via Dart only. ([88cfa0c8](https://github.com/firebase/flutterfire/commit/88cfa0c81543f639eb14c75a0d655806d9683bbf))
 - **FIX**: issue where Dart only initialization did not function correctly on iOS. ([5c6feb72](https://github.com/firebase/flutterfire/commit/5c6feb72c446cbe9632ff4ad6b963b63d92aec76))

## 0.6.0+5

 - Update a dependency to the latest release.

## 0.6.0+4

 - Update a dependency to the latest release.

## 0.6.0+3

 - Update a dependency to the latest release.

## 0.6.0+2

 - Update a dependency to the latest release.

## 0.6.0+1

 - Update a dependency to the latest release.

## 0.6.0

 - **FEAT**: Add plugin federation (#7345).

## 0.5.0+14

 - Update a dependency to the latest release.

## 0.5.0+13

 - Update a dependency to the latest release.

## 0.5.0+12

 - **REFACTOR**: update example app to use latest Firebase Analytics plugin APIs.

## 0.5.0+11

 - **REFACTOR**: remove deprecated Flutter Android v1 Embedding usages, including in example app (#7158).

## 0.5.0+10

 - Update a dependency to the latest release.

## 0.5.0+9

 - Update a dependency to the latest release.

## 0.5.0+8

 - Update a dependency to the latest release.

## 0.5.0+7

 - Update a dependency to the latest release.

## 0.5.0+6

 - Update a dependency to the latest release.

## 0.5.0+5

 - Update a dependency to the latest release.

## 0.5.0+4

 - Update a dependency to the latest release.

## 0.5.0+3

 - **DOCS**: Add missing homepage/repository links (#6054).

## 0.5.0+2

 - Update a dependency to the latest release.

## 0.5.0+1

 - Update a dependency to the latest release.

## 0.5.0

 - Migrate to null safety.

## 0.4.0+1

 - Update a dependency to the latest release.

## 0.4.0

 - This version is not null-safe but has been created to allow compatibility with other null-safe FlutterFire packages such as `firebase_core`.

## 0.3.0

 - **FEAT**: bump firebase-android-sdk BoM to 25.13.0.
 - **CHORE**: harmonize dependencies and version handling.
 - **BREAKING** **FEAT**: forward port to firebase-ios-sdk v7.3.0.
   - Due to this SDK upgrade, iOS 10 is now the minimum supported version by FlutterFire. Please update your build target version.

## 0.2.3

 - **FEAT**: bump android `com.android.tools.build` & `'com.google.gms:google-services` versions (#4269).
 - **CHORE**: publish packages.
 - **CHORE**: bump gradle wrapper to 5.6.4 (#4158).

## 0.2.2

 - **FEAT**: bump compileSdkVersion to 29 (#3975).
 - **FEAT**: bump `compileSdkVersion` to 29 in preparation for upcoming Play Store requirement.
 - **CHORE**: publish packages.
 - **CHORE**: publish packages.

## 0.2.1

 - **FEAT**: bump compileSdkVersion to 29 (#3975).
 - **FEAT**: update Firebase iOS SDK version to 6.33.0 (from 6.26.0).

## 0.2.0+3

 - Update a dependency to the latest release.

## 0.2.0+2

 - **FIX**: local dependencies in example apps (#3319).
 - **CHORE**: fix pod install error on example FIAM app (#3116).

## 0.2.0+1

* Fixed issue #3227 (Invalid podspec).

## 0.2.0

* Depend on `firebase_core` pre-release.
* Firebase iOS SDK versions are now locked to use the same version defined in
  `firebase_core`.
* Firebase Android SDK versions are now using the Firebase Bill of Materials (BoM)
  to specify individual SDK versions. BoM version is also sourced from
  `firebase_core`.
* Allow iOS to be imported as a module.
* Updated package of Android from `com.example.firebase_in_app_messaging` to
  `io.flutter.plugins.firebase.inappmessaging`.

## 0.1.2

* Update lower bound of dart dependency to 2.0.0.

## 0.1.1+3

* Replace deprecated `getFlutterEngine` call on Android.

## 0.1.1+2

* Make the pedantic dev_dependency explicit.

## 0.1.1+1

* Remove the deprecated `author:` field from pubspec.yaml
* Migrate the plugin to the pubspec platforms manifest.
* Bump the minimum Flutter version to 1.10.0.

## 0.1.1

* Updated the plugin API to v2.

## 0.1.0

* Updated README instructions for contributing for consistency with other Flutterfire plugins.

## 0.0.1+4

* Update example app with correct const constructors.

## 0.0.1+3

* Update AGP, gradle and inappmessaging-display versions on Android.

## 0.0.1+2

* Remove dependency `androidx.annotation:annotation:1.0.0`.

## 0.0.1+1

* Update google-services Android gradle plugin to 4.3.0 in documentation and examples.

## 0.0.1

* Initial release.
